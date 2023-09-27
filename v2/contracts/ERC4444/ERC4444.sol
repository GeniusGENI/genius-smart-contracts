// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;

import {IERC4444} from "./IERC4444.sol";
// TODO: include similar data here
// import {IERC20Metadata} from "./extensions/IERC20Metadata.sol";
// import {Context} from "../../utils/Context.sol";
// import {IERC20Errors} from "../../interfaces/draft-IERC6093.sol";

// TODO: the above license should be MIT (anything open source and free for otherws...)

// Inspired by OpenZeppelin's documentation...
// https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/README.adoc
// https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/ERC20.sol

/**
 * @dev A gas-lean, ERC20-compatible standard for fungible mining tokens.
 *
 * Mining tokens have more complex accounting.  That will be documented here
 * further in the future.
 */

// TODO: biggest question!  Will this be compatible with existing RRC and GENFTs?  They should be since these
// contracts are ultimately using the Genius contract, directly, along with the ERC20 wrapper -- which the
// ERC4444 wrapper will support with compatibility for ERC20 calls.  Definitely double check that all RRC and
// GENFTs that use ERC20 functionality are doing so properly.

// TODO: propose that this is ERC "quad 4", i.e. ERC-Quad4
abstract contract ERC4444 {
//    uint256 private _totalSupply;

    struct SupplyAccountingStorage {
        // The Total Supply's max storage size (with `overage`) is 85 bits.
        // If the digit precision is 18, then the maximum value is a little over
        // ~38.6 Million fungible tokens.  It is recommended to use a precision
        // of 8 or 9 digits, maximum.  Using 9 digits gives a maximum Total
        // Supply of ~38.6 Quintillion fungible tokens.
        uint80 total;

        // TODO: the Miners contract will keep track of the Basic Supply that
        // locked up.  This way, with just 1 read from Supply Storage, we can
        // determine both the Advanced and Basic Supply.
        //
        // Therefore,
        //
        //      Adv Supply = SupplyStorage.locked - MinerContract#basicSupply

        // The Locked Supply's max storage size (with `overage`) is 85 bits.
        // {_lock} moves the total supply to the locked supply, and
        // {_unlock} moves the locked supply to the total supply.
        uint80 locked;

        // This should be considered the burned (or unminted) supply.  The
        // Unminted Supply's max storage size (with `overage`) is 86 bits.
        // {_unmint} moves the total supply to the unminted supply,
        // {_lockUnmint} "unmints the locked supply" moves the locked supply to
        //      the unminted supply, and
        // {_remint} moves the unminted supply back to the total supply.

// TODO: with Genius v1, do we ever move the "burned supply" to the "locked
// supply"?  I believe we do this when ending a miner that had an EOA call
// Release Shares.  I think the term for this action was, "revive" or something.
// Actually, no... I'm pretty sure that when we release shares, the locked
// supply is moved to both the total supply (the Release Shares reward) and the
// burned supply (the principal that is waiting to possibly be minted again...)
//
// If we keep this behavior (instead of what is proposed below), can we have an
// implemented function:
//      {_lockUnmintUnlock}(A, B)
//      Moves the A tokens from the locked supply to the unminted supply and the
//          B tokens from the locked supply to the total supply.
//
// PROPOSAL:
// But will it work to simply "unlock" the Release Shares reward...?
//
// See Lucid Chart:
//      GENI v2 -> Published Documents -> End Miner -> EM_06A Manage Payouts
//
// Linked Here:
// https://lucid.app/lucidchart/4daebc97-9dfe-4fa4-9ff8-809f0e89eba6/edit?viewport_loc=-1640%2C-194%2C3154%2C1746%2C0_0&invitationId=inv_539d3c90-a214-4d57-bdd2-be6ee5d0e367

        // which will remove a supply from the
        // minted Total Supply and put it into the unminted supply.  Note that
        // there is also {_burn}, which simply removes from the total supply and
        // affects the values of no other account.
        //
        uint80 unminted;

        // This is the amount of bits that are allowed to go over the uint80
        // storage amount.
        //
        // Bits 1-5: the Total Supply's bits 81 through 85 (+5 bits extra)
        // Bits 6-10: the Locked Supply's bits 81 through 85 (+5 bits extra)
        // Bits 11-16: the Unminted Supply's bits 81 through 86 (+6 bits extra)
        uint16 overage;
    }

    // This memory-intended structure does not store the "overage".  The overage
    // is not meant to be handled by child contracts.
    struct SupplyAccounting {
        uint256 total;
        uint256 locked;
        uint256 unminted;
    }

// TODO: use the single underscore naming convention again -.-
    SupplyAccountingStorage private _supplyStorage;
//    mapping(address account => uint256) private _balances;
//    mapping(address account => mapping(address spender => uint256)) private _allowances;
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;

    uint256 internal constant MAX_TOTAL_SUPPLY = 2**85 - 1;
    uint256 internal constant MAX_LOCKED_SUPPLY = 2**85 - 1;
    uint256 internal constant MAX_UNMINTED_SUPPLY = 2**86 - 1;

// TODO: if the Lock Account is set during construction, then there is no need
// to store it as a state variable, thus saving a ton on gas... ;)
    address private immutable _lockAccount;
    string private _name;
    string private _symbol;

    /**
     * @dev Sets the values for {name} and {symbol}.
     *
     * All two of these values are immutable: they can only be set once during
     * construction.
     */
    constructor(string memory name_, string memory symbol_, address lockAccount_) {
        if (lockAccount_ == address(0)) {
            // TODO: implement this error
            revert ERC4444NullLockAccount();
        }

        _name = name_;
        _symbol = symbol_;
        _lockAccount = lockAccount_;
    }

//// TODO: move this to where internal functions belong (at the bottom!)
//    function _setLockAccount(address account) internal {
//// TODO: well, why not allow the lock account to be address 0?  probably because
//// all sorts of extra problems will happen with the implementation... :|
////        if (account == address(0)) {
////            revert ERC4444InvalidLockAccount(account);
////        }
//        _lockAccount = account;
//    }

// TODO:
// Since this directly calls _supply(), it should be public, right?
    function supply() external view virtual returns(SupplyAccounting memory) {
        return _supply();
    }

// TODO: move this to where internal functions belong (at the bottom!)
    function _supply()
        internal
        view
        returns(SupplyAccounting memory supply)
    {
        // TODO: does this read a total of 4-slots from storage?  I'm assuming
        // this implementation only reads 1 slot to put together the cache.  To
        // be safe, I'll leave this commented and implement it the way I believe
        // is necessary for gas savings.

        SupplyAccountingStorage memory cache = _supplyStorage;

        supply = SupplyAccounting({
            total: cache.total,
            locked: cache.locked,
            unminted: cache.unminted
        });

        if (cache.overage > 0) {
            // TODO: test that this is even proper solidity implementation xD
            // TODO: make some test cases.

            // TODO: a test case can simply count a uint256 from 2^80 - 10
            // and all of the way to 2^80 + 10 to make sure it's stored in
            // proper.
            //
            // Then do from 2^81 - 10 to 2^81 + 10, and finally 2^82 -/+ 10
            // and 2^83 -/+ 10.

            // STEP 1: Increase Total Supply if necessary

            // Are any bits for the Total Supply set?  Then increase it!
            // Bits 1-5 are bits 1, 2, 4, 8, 16 = 31
            //if (cache.overage & 1 || cache.overage & 2) {
            if (cache.overage & 31) {
                supply.total |= (cache.overage & 31) << 80;
            }


            // STEP 2: Increase Locked Supply if necessary
            // Bits 6-10 are bits 32, 64, 128, 256, 512 = 992
            //if (s.overage & 4 || s.overage & 8) {
            if (cache.overage & 992) {
                supply.locked |= (cache.overage & 992) << 80;
            }

            // STEP 3: increase Unminted Supply if necessary
            // Bits 11-16 are bits 1024, 2048, 4096, 8192, 16384, 32768
            // = 64512
            //if (s.overage & 16 || s.overage & 32) {
            if (cache.overage & 64512) {
                supply.unminted |= (cache.overage & 64512) << 80;
            }
        }

        return supply;
    }

// TODO: move this to where the private functions below (super bottom!)
    function _saveSupply(SupplyAccounting calldata supply) private {
        // TODO: needs test cases
        _supplyStorage = SupplyAccountingStorage({
            total: uint80(supply.total),
            unlocked: uint80(supply.locked),
            unminted: uint80(supply.unminted),
            overage: _overageBits(supply)
        });
    }

    /**
     * @dev calculates the `overage` bits from the supply accounts
     */
    function _overageBits(SupplyAccounting calldata supply) private pure
        returns(uint16)
    {
        // TODO: needs test cases
        uint16 overage;

        // STEP 1: is Total over the max?
        if (supply.total > MAX_TOTAL_SUPPLY) {
            // PART A: get the bits for the amount over
            // PART B: zero all bits above 5 bits.
            // PART C: put the bits into position 1-5 of overage
            // NOTE: 2^5 - 1 = 31
            overage |= (supply.total >> 80) & 31;
        }

        // STEP 2: is Locked over the max?
        if (supply.locked > MAX_LOCKED_SUPPLY) {
            uint8 bits = supply.locked >> 80;
            bits &= 31;
            // NOTE: shift 5 bits to the left so bits are in positions 6-10
            overage |= ((supply.locked >> 80) & 31) << 5;
        }

        // STEP 3: is Unminted over the max?
        if (supply.unminted > MAX_UNMINTED_SUPPLY) {
            // NOTE: 2^6 - 1 = 63
            // Shift 10 bits to the left so bits are in positions 11-16
            overage |= ((supply.unminted >> 80) & 63) << 10;
        }

        return overage;
    }

    /**
     * @dev Returns the name of the token.
     */
    function name() public view virtual returns(string memory) {
        return _name;
    }

    /**
     * @dev Returns the symbol of the token, usually a shorter version of the
     * name.
     */
    function symbol() public view virtual returns(string memory) {
        return _symbol;
    }

    /**
     * @dev Returns the number of decimals used to get its user representation.
     * For example, if `decimals` equals `2`, a balance of `505` tokens should
     * be displayed to a user as `5.05` (`505 / 10 ** 2`).
     *
     * Tokens usually opt for a value of 18, imitating the relationship between
     * Ether and Wei. This is the default value returned by this function, unless
     * it's overridden.
     *
     * NOTE: This information is only used for _display_ purposes: it in
     * no way affects any of the arithmetic of the contract, including
     * {IERC20-balanceOf} and {IERC20-transfer}.
     */
    function decimals() public view virtual returns(uint8) {
        return 9;
    }

    function maxLock() external view virtual returns(uint256) {
        // The maximum number of tokens that can be locked
        return _maxLock();
    }

// TODO: is this redundant?  is setting "public" the same exact thing? when
// the external function does exactly the same and only calls the internal
// function?
//
// TODO: and if this function will remain here (instead of using 'public')
// then should this also be 'virtual'?
    function _maxLock() internal view returns(uint256) {
        // 4.444 Billion * 10^9 decimal precision
        return 4444000000000000000;
    }

    /**
     * @dev See {IERC20-totalSupply}.
     */
    function totalSupply() external view returns(uint256) {
        SupplyAccounting memory s = _supply();
        return s.total;
    }

    function lockedSupply() external view returns(uint256) {
        SupplyAccounting memory s = _supply();
        return s.locked;
    }

    function unmintedSupply() external view returns(uint256) {
        SupplyAccounting memory s = _supply();
        return s.unminted;
    }

    /**
     * @dev See {IERC20-balanceOf}.
     */
    function balanceOf(address account) public view virtual returns(uint256) {
        // NOTE: the read cost remains the same, plus some extra gas for memory
        // and logic.  However, there is never the initial write cost for the
        // first person that locks up tokens xD
        if (account == _lockAccount) {
            SupplyAccounting memory supply = _supply();
            return supply.locked;
        }
        return _balances[account];
    }

    /**
     * @dev See {IERC20-transfer}.
     *
     * Requirements:
     *
     * - `to` cannot be the zero address.
     * - the caller must have a balance of at least `value`.
     */
    function transfer(address to, uint256 value) public virtual returns(bool) {
        // All of the security rules are listed for `transfer` when the Locked
        // Account is involved.  Check out the rules on the "Locked Supply
        // Security" sheet for this Google Document:
        //
        // https://docs.google.com/spreadsheets/d/1dG0mKwubzsVSVx-wW4ZJ_jbwBcmtqDhqVU3JBaJSlD4/edit?usp=sharing
        address owner = _msgSender();

        if (owner == _lockAccount) {
            // This complex logic will be performed by the internal function.
            return _transferSenderIsLockAccount(_lockAccount, to, value);
        }
        else if (to == _lockAccount) {
            // Sender is NOT the Lock Account, so we do not use complex logic.
            // Therefore, the from account is also not the Lock Account.  When
            // executing {_lock}, the `to` will always be the Locked Account.
            _lock(owner, value);
            return true;
        }

        _transfer(owner, to, value);
        return true;
    }

// TODO: hmmm, should this also be virtual?  shouldn't the developer that overrides transfer() know that they need to
// also work with the _transferOwnerIsLockAccount function?
//
// May want to make this "_transferLockAccount" to handle all transfers that involve the locked account.  In this case,
// then we need the address parameters: from, to, sender ... followed by the uint256 value.
    function _transferSenderIsLockAccount(address from, address to, uint256 value) internal returns(bool) {
        // See full security, transaction, and accounting rules here:
        // https://docs.google.com/spreadsheets/d/1dG0mKwubzsVSVx-wW4ZJ_jbwBcmtqDhqVU3JBaJSlD4/edit?usp=sharing
        if (from != _lockAccount && to == _lockAccount) {
            _lock(from, value);
        }
        else if (from == _lockAccount && to != _lockAccount) {
            _unlock(to, value);
        }
        else {
// TODO: implement the error :)
            revert ERC4444TransferNotAllowed();
        }

        return true;
    }

    /**
     * @dev See {IERC20-allowance}.
     */
    function allowance(address owner, address spender) public view virtual returns(uint256) {
        if (spender == _lockAccount) {
            // It makes more sense to return the maximum allowance per
            // transaction because that's the maximum that the Lock Account is
            // allowed to do.  Therefore, we will not return MAX_LOCKED_SUPPLY.
            return _maxLock();
        }
        return _allowances[owner][spender];
    }

    /**
     * @dev See {IERC20-approve}.
     *
     * NOTE: If `value` is the maximum `uint256`, the allowance is not updated on
     * `transferFrom`. This is semantically equivalent to an infinite approval.
     *
     * Requirements:
     *
     * - `spender` cannot be the zero address.
     */
    function approve(address spender, uint256 value) public virtual returns(bool) {
        // NOTE: the Lock Account gate is handled within the internal function.
        address owner = _msgSender();
        _approve(owner, spender, value);
        return true;
    }

    /**
     * @dev See {IERC20-transferFrom}.
     *
     * Emits an {Approval} event indicating the updated allowance. This is not
     * required by the EIP. See the note at the beginning of {ERC20}.
     *
     * NOTE: Does not update the allowance if the current allowance
     * is the maximum `uint256`.
     *
     * Requirements:
     *
     * - `from` and `to` cannot be the zero address.
     * - `from` must have a balance of at least `value`.
     * - the caller must have allowance for ``from``'s tokens of at least
     * `value`.
     */
    function transferFrom(address from, address to, uint256 value) public virtual returns(bool) {
        address spender = _msgSender();

        if (spender == _lockAccount) {
            // This complex logic will be performed by the internal function.
            return _transferSenderIsLockAccount(_lockAccount, to, value);
        }
        else if (from == _lockAccount) {
            // Only the Lock Account is permitted to spend ("unlock") its tokens
            revert ERC20InsufficientAllowance(spender, currentAllowance, value);
        }

        // Else: both the from and to address are NOT the Lock Account.  This
        // functionality is permitted by all users, and the transfer procedure
        // can proceed :)

        _spendAllowance(from, spender, value);
        _transfer(from, to, value);
        return true;
    }

    /**
     * @dev Moves a `value` amount of tokens from `from` to `to`.
     *
     * This internal function is equivalent to {transfer}, and can be used to
     * e.g. implement automatic token fees, slashing mechanisms, etc.
     *
     * Emits a {Transfer} event.
     *
     * NOTE: This function is not virtual, {_update} should be overridden instead.
     */
    function _transfer(address from, address to, uint256 value) private {
// TODO: discuss
// Changed from internal to private
// This was changed to private to prevent the developer from specifying the Lock Account as the `from` or `to` address.
        // The ERC4444 contract will have to be crazy to call this internal
        // function to do a transfer to/from the Lock Account.  We will prevent
        // it here for the developer's sake.
        //
        // Instead of using this function directly, the developer should have
        // the ERC4444 contract use the {_lock} and {_unlock} functions.

        if (from == address(0)) {// || from == _lockAccount) {
            revert ERC20InvalidSender(address(0));
        }
        if (to == address(0)) {// || to == _lockAccount) {
            revert ERC20InvalidReceiver(address(0));
        }
        _update(from, to, value);
    }

    /**
     * @dev Transfers a `value` amount of tokens from `from` to `to`, or alternatively mints (or burns) if `from`
     * (or `to`) is the zero address. All customizations to transfers, mints, and burns should be done by overriding
     * this function.
     *
     * Emits a {Transfer} event.
     */
    function _update(address from, address to, uint256 value) private {
// TODO: discuss
// Changed from internal virtual to private.
// This was changed to private to prevent the developer from specifying the Lock Account as the `from` or `to` address.

// TODO: if the _lockAccount is involved, do not do _balances update

// TODO: DO NOT DO THINGS LIKE THIS!!! if there was overage, then the overage amount is lost here.
// Instead, we need to simply do supply = _supply() and modify from there, and at the end of this
// function we will need to do _saveSupply(supply);

        if (from == address(0)) {
            SupplyAccounting memory supply = _supply();
            // Overflow check required: The rest of the code assumes that totalSupply never overflows
//            _totalSupply += value;
            supply.total += value;
            // Total Supply cannot overflow its maximum supported size :(  (85 bits)
            if (supply.total > MAX_TOTAL_SUPPLY) {
                revert ERC4444Overflow();
            }

            // _saveSupply handle proper storage of the supply accounts
            _saveSupply(supply);
        }
        else {
            uint256 fromBalance = _balances[from];
            if (fromBalance < value) {
                revert ERC20InsufficientBalance(from, fromBalance, value);
            }
            unchecked {
                // Overflow not possible: value <= fromBalance <= totalSupply.
                _balances[from] = fromBalance - value;
            }
        }

        if (to == address(0)) {
            SupplyAccounting memory supply = _supply();
            unchecked {
                // Overflow not possible: value <= totalSupply or value <= fromBalance <= totalSupply.
//                _totalSupply -= value;
                supply.total -= value;
            }
            // _saveSupply handle proper storage of the supply accounts
            _saveSupply(supply);
        }
        else {
            unchecked {
                // Overflow not possible: balance + value is at most totalSupply, which we know fits into a uint256.
                _balances[to] += value;
            }
        }

        emit Transfer(from, to, value);
    }

    /**
     * @dev Creates a `value` amount of tokens and assigns them to `account`, by transferring it from address(0).
     * Relies on the `_update` mechanism
     *
     * Emits a {Transfer} event with `from` set to the zero address.
     *
     * NOTE: This function is not virtual, {_update} should be overridden instead.
     */
    function _mint(address account, uint256 value) internal {
        if (account == address(0) || account == _lockAccount) {
            revert ERC20InvalidReceiver(address(0));
        }
        _update(address(0), account, value);
    }

    /**
     * @dev Destroys a `value` amount of tokens from `account`, lowering the total supply.
     * Relies on the `_update` mechanism.
     *
     * Emits a {Transfer} event with `to` set to the zero address.
     *
     * NOTE: This function is not virtual, {_update} should be overridden instead
     */
    function _burn(address account, uint256 value) internal {
        if (account == address(0) || account == _lockAccount) {
            revert ERC20InvalidSender(address(0));
        }
        _update(account, address(0), value);
    }

    /**
     * @dev moves value from the total supply to the locked supply.  The Lock
     * Account has access to call this function by calling ERC4444.transfer() or
     * ERC4444.transferFrom().
     */
    function _lock(address from, uint256 value) internal {
        // STEP 1: lock restrictions are that the `from` account isn't null.
        // We also may not lock a supply that is already locked.
        if (from == address(0) || from == _lockAccount) {
            revert ERC20InvalidSender(address(0));
        }

// TODO: implement error
        if (_maxLock() < value) {
// TODO: alternatively, we could also adjust the amount, but crazy things may
// happen as a result since the developer will not be aware of the adjustment.
// It's also better that the developer does not anticipate an adjustment.
            revert ERC4444MaxLockTxOverflow();
        }

        // STEP 2: check that account balances are sufficient.
        SupplyAccounting memory supply = _supply();

        uint256 fromBalance = _balances[from];
        if (fromBalance < value) {
            revert ERC20InsufficientBalance(from, fromBalance, value);
        }

        // STEP 3: transact and adjust accounting
        unchecked {
            // Overflow not possible: value <= fromBalance <= totalSupply.
            _balances[from] = fromBalance - value;
            supply.total -= value;

// TODO:
// but wait, many areas suggest this is not possible.  the entire "reserve"
// supply will be >82 bits in 1,000 years...  these checks are probably not
// possible.  All we need to do is gate the "total supply".  As for the "unmint"
// supply, this is where we must be careful when unminting to total supply.
//        if (supply.locked + value > MAX_LOCKED_SUPPLY) {
//            revert ERC4444VaultFull();
//        }
//
// TODO: perhaps only overflow check when the Total Supply is increasing.

            // Overflow not possible: balance + value is at most totalSupply, which we know fits into a uint256 and
            // uint80 + 5 bits allowed overage.
            // `to` is the lockAccount -- its balance is stored in the supply.
            supply.locked += value;

            // Since the locked account is directly within SupplyAccounting, we
            // do not modify _balances[_lockAccount];
            // _balances[_lockAccount] += value;
        }

        // FINALLY: save and log data updates
        _saveSupply(supply);
        emit Transfer(from, _lockAccount, value);
    }

    /**
     * @dev moves value from the locked supply to the total supply.  The Lock
     * Account has access to call this function by calling ERC4444.transfer() or
     * ERC4444.transferFrom().
     */
    function _unlock(address to, uint256 value) internal {
        // STEP 1: unlock restrictions are that the `from` account isn't null.
        if (to == address(0) || to == _lockSupply) {
            revert ERC20InvalidReceiver(address(0));
        }

        // TODO: finish implementation and needs testing
// TODO: dang, isn't this extra gas since we are doing this in memory? >.< well
// damn, I guess if we want to protect developers, we need to spend the extra
// gas every single time to protect this.  That'd be nice if the address could
// be set during construction...or if the address could be modified... but then
// again, what's the worst that'll happen if the developer doesn't specify the
// correct account until AFTER some of these functions are called?  I believe
// the worst that'll happen is nothing....lawlz...
//
// TODO: therefore, don't even check the locked account.
//        address from = _lockAccount;
// nah, don't 'TODO revert' anymore :)
        // TODO: revert if invalid

// TODO: do accounting updates yourself!  remember, that's what we are supposed
// to do here... so don't do the _update thing.
//        _update(from, to, value);

        // STEP 2: check that account balances are sufficient.
        SupplyAccounting memory supply = _supply();
        // Since the locked account is directly within Supply Accounting, we
        // will save gas by not directly modifying _balances[_lockAccount];
        if (supply.locked < value) {
// TODO: implement this error
            revert ERC4444LockedSupplyInsufficient();
        }

        // STEP 3: transact and adjust accounting
        unchecked {
            // Overflow not possible: balance + value is at most the totalSupply, which we know fits into a uint256 and
            // uint80 + 5 bits allowed overage.
            _balances[to] += value;
            supply.locked -= value;
            supply.total += value;
        }

        // FINALLY: save and log data updates
        _saveSupply(supply);
        emit Transfer(_lockAccount, to, value);
    }

//    function unmint(address from, uint256 value) external virtual {
//// TODO: discuss if we need this.  This can allow separate contracts permission
//// to "unmint" a supply.
//
//// TODO: implement everything below so there are no errors :)
//        if (_msgSender() != GENIUS_CALENDAR_CONTRACT) {
//            revert ERC4444Unauthorized();
//        }
//        _unmint(from, value);
//    }

    /**
     * @dev increases the unminted supply, and optionally removes value from the
     * total supply.  This is like a {_burn} except the amount is still stored
     * in the supply accounting.  This is also like a {_mint} except the supply
     * remains accounted for in its unminted state.
     */
    function _unmint(address from, uint256 value) internal {
        // STEP 1: unmint restrictions require that the `from` account is not
        // the Lock Account.  If the desire is to "unmint" from the lock account
        // to the unminted supply, then the developer wants to use the function
        // {_lockUnmint}.
        if (from == _lockAccount) {
            revert ERC4444DeveloperMustLockUnmint();
        }

        // STEP 2: check that account balances are sufficient.
        uint256 fromBalance;
        if (from != address(0)) {
            fromBalance = _balances[from];
            if (fromBalance < value) {
                revert ERC20InsufficientBalance(from, fromBalance, value);
            }
        }
        // else if the from address is null, then the "unmint" only increases
        // the unmint supply.

        // STEP 3: transact and adjust accounting
        SupplyAccounting memory supply = _supply();
        unchecked {
            // Overflow not possible: value <= fromBalance <= totalSupply.
            if (from != address(0)) {
                _balances[from] = fromBalance - value;
            }

            supply.total -= value;
            supply.unminted += value;
        }
// TODO: perhaps the "unminted supply" should be the Miner Collect account?
// Or the Calendar contract?  Since the Calendar contract is the one creating
// the base "unminted" supply of revenue... ;x
//
// The only problem is that will make deployment and this ERC4444 contract more
// complex.  Still do-able.  Oh ya, the "transfer" function will get way more
// complicating too... that security logic was cray :(

        // FINALLY: save and log data updates
        _saveSupply(supply);
        emit Transfer(from, address(0), value);
    }

    /**
     * @dev moves supply from the locked supply to the unminted supply.
     */
    function _lockUnmint(uint256 value) internal {
        // STEP 1: check that account balances are sufficient.
        SupplyAccounting memory supply = _supply();
        if (supply.locked < value) {
            revert ERC20InsufficientBalance(_lockAccount, supply.locked, value);
        }

        // STEP 2: transact and adjust accounting
        unchecked {
            supply.locked -= value;
            supply.unminted += value;
        }

        // FINALLY: save and log data updates
        _saveSupply(supply);
        emit Transfer(_lockAccount, address(0), value);
    }

    /**
     * @dev moves supply from the unminted supply to the total supply.
     */
    function _remint(address to, uint256 value) internal {
        // STEP 1: account restrictions are that the `to` account is not null
        // nor is it the Lock Account.
        if (to == address(0) || to == _lockAccount) {
            revert ERC20InvalidReceiver(address(0));
        }

        // STEP 2: check that account balances are sufficient.
        SupplyAccounting memory supply = _supply();
        if (supply.unminted < value) {
// TODO: make this error :D
            revert ERC4444UnmintedSupplyInsufficient();
        }

        // STEP 3: transact and adjust accounting
        unchecked {
            _balances[to] += value;
            supply.unminted -= value;
            supply.total += value;
        }

        // FINALLY: save and log data updates
        _saveSupply(supply);
        emit Transfer(address(0), to, value);
    }

    /**
     * @dev moves value from the locked supply in the amounts of `valueA` to the
     * unminted supply and `valueB` to the total supply.
     */
    function _lockUnmintUnlock(address to, uint256 valueA, uint256 valueB) internal {
        // STEP 2: check that account balances are sufficient.
        // STEP 3: transact and adjust accounting
        // FINALLY: save and log data updates

        // STEP 1: account restrictions are that the to account is not null nor
        // is it the Lock Account.
        if (to == address(0) || to == _lockAccount) {
            revert ERC20InvalidReceiver(address(0));
        }

        // STEP 2: check that account balances are sufficient.
        SupplyAccounting memory supply = _supply();
        if (supply.locked < valueA + valueB) {
// TODO: make this error :D
            revert ERC4444LockedSupplyInsufficient();
        }

        // STEP 3: transact and adjust accounting
        unchecked {
            supply.locked -= valueA + valueB;
            supply.unminted += valueA;
            supply.total += valueB;
            _balances[to] += valueB;
        }

        // FINALLY: save and log data updates
        _saveSupply(supply);
        emit Transfer(add
    }

    /**
     * @dev Sets `value` as the allowance of `spender` over the `owner` s tokens.
     *
     * This internal function is equivalent to `approve`, and can be used to
     * e.g. set automatic allowances for certain subsystems, etc.
     *
     * Emits an {Approval} event.
     *
     * Requirements:
     *
     * - `owner` cannot be the zero address.
     * - `spender` cannot be the zero address.
     *
     * Overrides to this logic should be done to the variant with an additional `bool emitEvent` argument.
     */
    function _approve(address owner, address spender, uint256 value) internal {
        // NOTE: the Lock Account gate is handled within the internal function.
        _approve(owner, spender, value, true);
    }

    /**
     * @dev Variant of {_approve} with an optional flag to enable or disable the {Approval} event.
     *
     * By default (when calling {_approve}) the flag is set to true. On the other hand, approval changes made by
     * `_spendAllowance` during the `transferFrom` operation set the flag to false. This saves gas by not emitting any
     * `Approval` event during `transferFrom` operations.
     *
     * Anyone who wishes to continue emitting `Approval` events on the`transferFrom` operation can force the flag to
     * true using the following override:
     * ```
     * function _approve(address owner, address spender, uint256 value, bool) internal virtual override {
     *     super._approve(owner, spender, value, true);
     * }
     * ```
     *
     * Requirements are the same as {_approve}.
     */
    function _approve(address owner, address spender, uint256 value, bool emitEvent) internal virtual {
// TODO: hmmm, I feel like we should only gate the public function; however,
// maybe it's safe to gate this, too?  well, if we only gate the internal function,
// then perhaps it's not necessary to gate the public function?
        if (owner == address(0) || owner == _lockAccount) {
            // NOTE: specifying the owner account as the Lock Account is invalid
            // because it is unnecessary.  Besides, why would a developer ever
            // need to do this?  They can skip the step.
            //
            // TODO: should we remove the owner == _lockAccount check so that
            // we do not confuse the developer?  Or is it better to use the
            // "Unnecessary" error?  (See comments below.)
            revert ERC20InvalidApprover(address(0));
        }

        if (spender == address(0)) {
            revert ERC20InvalidSpender(address(0));
        }

        // Inform the developer that this step is not necessary for ERC4444
        if (spender == _lockAccount) {
            // TODO: should we also have || owner == _lockAccount ?
            revert ERC4444LockAccountApprovalUnnecessary();
        }

        _allowances[owner][spender] = value;
        if (emitEvent) {
            emit Approval(owner, spender, value);
        }
    }

    /**
     * @dev Updates `owner` s allowance for `spender` based on spent `value`.
     *
     * Does not update the allowance value in case of infinite allowance.
     * Revert if not enough allowance is available.
     *
     * Does not emit an {Approval} event.
     */
    function _spendAllowance(address owner, address spender, uint256 value) internal virtual {
        if (spender == _lockAccount) {
            // Developers are not allowed to revoke (or "spend all" of) the
            // Locked Account's allowance.
            revert ERC4444NotAllowed();
        }

        uint256 currentAllowance = allowance(owner, spender);
        if (currentAllowance != type(uint256).max) {
            if (currentAllowance < value) {
                revert ERC20InsufficientAllowance(spender, currentAllowance, value);
            }
            unchecked {
                _approve(owner, spender, currentAllowance - value, false);
            }
        }
    }

    function _msgSender() internal view virtual returns(address) {
        return msg.sender;
    }

    function _msgData() internal view virtual returns(bytes calldata) {
        return msg.data;
    }
}
