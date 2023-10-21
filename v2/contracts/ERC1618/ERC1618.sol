// SPDX-License-Identifier: MIT
pragma solidity ^0.8.4;
import {IERC1618} from "./IERC1618.sol";
import {IERC1618Errors} from "./IERC1618Errors.sol";
import "../GeniusLib.sol";

/*******************************************************************************
 *
 * @dev A gas-lean, ERC20-compatible standard for fungible mining tokens.
 * Mining tokens--a version of Staking tokens that also "mine" for a supply that
 * is waiting to be minted--have more complex accounting than ERC20's and the
 * general Staking tokens.  This ERC1618 addresses this complex accounting in a
 * gas-efficient manner.  Note: this will add about 281 bytes to your contract!
 *
 * ERC1618
 *
 * Inspired by OpenZeppelin's documentation...
 * https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/README.adoc
 * https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/ERC20.sol
 *
 ******************************************************************************/

// TODO: biggest question!  Will this be compatible with existing RRC and GENFTs?  They should be since these
// contracts are ultimately using the Genius contract, directly, along with the ERC20 wrapper -- which the
// ERC1618 wrapper will support with compatibility for ERC20 calls.  Definitely double check that all RRC and
// GENFTs that use ERC20 functionality are doing so properly.

abstract contract ERC1618 is IERC1618, IERC1618Errors {
    /***************************************************************************
     *
     * PRIVATE CONSTANTS SPECIFIC TO THIS CONTRACT
     *
     * Only put constants here if there's a reason to not show the constant
     * data, such as Migration-specific functions within other contracts or
     * interfaces only for Genius v1.  Genius v1 information will not be made
     * public in the Genius Library.
     *
     **************************************************************************/

    // This is the maximum bit size for the supply variables before they must
    // use the overflow bits.
    uint256 internal constant MAX_SUPPLY_BITS = 2**80 - 1;

    // If any values go over this, they will be considered to have "overflown"
    uint256 internal constant MAX_TOTAL_SUPPLY = 2**85 - 1;
    uint256 internal constant MAX_LOCKED_SUPPLY = 2**85 - 1;

    // Look carefully: this max bits is 86, not 85 like the prior 2 maxes.  For
    // most ERC1618 accounting, the Exiled Supply is also the maximum value of
    // the total + locked supply, which also must be the max supply of all 3
    // accounts combined.
    uint256 internal constant MAX_EXILED_SUPPLY = 2**86 - 1;

    // The account that will hold all "locked" supply.  THIS MUST BE SET AND CANNOT BE address(0) !!!
    address internal constant _lockAccount = GENIUS_CONTRACT_MINERS;

    /**
     * @dev Sets the values for {name} and {symbol}.
     */
    constructor(string memory name_, string memory symbol_) {
        _name = name_;
        _symbol = symbol_;
    }

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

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

        // This should be considered the burned (or exiled) supply.  The
        // Exiled Supply's max storage size (with `overage`) is 86 bits.
        // {_exile} moves the total supply to the exiled supply,
        // {_lockExile} "exiles the locked supply" moves the locked supply to
        //      the exiled supply, and
        // {_admit} moves the exiled supply back to the total supply.

// When a Genius user performs Release Shares on a Miner, the locked supply is
// moved to both the total supply (the Release Shares reward) and the burned
// supply (the principal that is waiting to possibly be minted again...)
//
// If we keep this behavior (instead of what is proposed below), can we have an
// implemented function:
//      {_lockExileAndTotal}(A, B)
//      Moves the A tokens from the locked supply to the exiled supply and the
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
        // minted Total Supply and put it into the exiled supply.  Note that
        // there is also {_burn}, which simply removes from the total supply and
        // affects the values of no other account.
        //
        uint80 exiled;

        // This is the amount of bits that are allowed to go over the uint80
        // storage amount.
        //
        // Bits 1-5: the Total Supply's bits 81 through 85 (+5 bits extra)
        // Bits 6-10: the Locked Supply's bits 81 through 85 (+5 bits extra)
        // Bits 11-16: the Exiled Supply's bits 81 through 86 (+6 bits extra)
        uint16 overage;
    }

    /***************************************************************************
     *
     *
     * Memory Structs
     *
     *
     **************************************************************************/

    /**
     * @dev Genius Accounting Batch
     * Positive values will increase the supply; negative values will decrease.  All
     * account values must sum to 0 (balanced).
     */
// TODO: will it really cost more gas to do uint88 instead of uint256?
    struct ERC1618Accounting {
        int256 total;
        int256 locked;
        int256 exiled;
    }

    /***************************************************************************
     *
     *
     * INTERNAL ACCESS STATE DATA
     *
     *
     **************************************************************************/

    string internal _name;
    string internal _symbol;

    /***************************************************************************
     *
     *
     * PRIVATE STATE DATA -- Abstract Contracts ONLY!!!
     *
     *
     **************************************************************************/

    // This replaces ERC20's uint256 private _totalSupply.  This state variable
    // is private because it's important that the data is unpacked properly.
    SupplyAccountingStorage private _supplyStorage;
    mapping(address => uint256) private _balances;
    mapping(address => mapping(address => uint256)) private _allowances;

    /***************************************************************************
     *
     *
     * PRIVILEGED ACCESS FUNCTIONS
     *
     *
     **************************************************************************/

// TODO: does this need an entrancy guard?  I don't think so since Open Zeppelin doesn't...
    /**
     * @dev mint to the locked supply
     */
    function mintLock(uint256 value) external override {
        if (_msgSender() != _lockAccount) {
            revert ERC1618MustUseLockAccount();
        }

        if (maxLock() < value) {
            revert ERC1618MaxLockTxLimit();
        }

        SupplyAccounting memory s = supply();
        // Since we are minting, enforce the overflow check
        s.locked += value;

        _checkOverflow(s);
        _saveSupply(s);
        emit Transfer(address(0), _lockAccount, value);
    }

// TODO: Genius credit is burned when a Genius Miner clears its credit, right?
// So then, the GENI portion due to the owner is regularly _unlock'd; however,
// (double check this!) if the Collateral portion is due, that GENI is Credit,
// and when it is unlocked, it must be burned.
//
// TODO: ...does this need entrancy guard?
    /**
     * @dev burn from the locked supply
     */
    function burnLock(uint256 value) external override {
        // Collateral Vault
        if (_msgSender() != _lockAccount) {
            revert ERC1618MustUseLockAccount();
        }

        if (maxLock() < value) {
            revert ERC1618MaxLockTxLimit();
        }

        SupplyAccounting memory s = supply();
        if (s.locked < value) {
            revert ERC1618LockedSupplyInsufficient();
        }

// TODO: we should consider some vulnerability research: is there a way to
// overflow (with unchecked overflows) any of these accounting values?  The
// only overflows that should be possible are ones that are CHECKED and
// prevented natively by solidity <3 :)
        unchecked {
            s.locked -= value;
        }

        _checkOverflow(s);
        _saveSupply(s);
        emit Transfer(_lockAccount, address(0), value);
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /**
     * @dev Returns the name of the token.
     */
    function name() public view override returns(string memory) {
        return _name;
    }

    /**
     * @dev Returns the symbol of the token, usually a shorter version of the
     * name.
     */
    function symbol() public view override returns(string memory) {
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
     * {IERC1618-balanceOf} and {IERC1618-transfer}.
     */
    function decimals() public pure override returns(uint8) {
        return 9;
    }

    function maxLock() public pure override returns(uint256) {
        // The maximum number of tokens that can be locked
        // 4.444 Billion * 10^9 decimal precision
        return 4444000000000000000;
    }

    function supply() public view override returns(SupplyAccounting memory) {
        SupplyAccountingStorage memory cache = _supplyStorage;

        SupplyAccounting memory s = SupplyAccounting({
            total: cache.total,
            locked: cache.locked,
            exiled: cache.exiled
        });

        if (cache.overage > 0) {
// TODO: make some test cases.
// TODO: a test case can simply count a uint256 from 2^80 - 10
// and all of the way to 2^80 + 10 to make sure it's stored in
// proper.
//
// Then do from 2^81 - 10 to 2^81 + 10, and finally 2^82 -/+ 10
// and 2^83 -/+ 10.

            // STEP 1: Increase Total Supply if necessary
            // Are any bits for the Total Supply set?  Then increase it!
            // Bits 1-5 are bits 1, 2, 4, 8, 16 = 31 (0x1f)
            //if (cache.overage & 1 || cache.overage & 2) {
            if (cache.overage & 0x1f > 0) {
// TODO: does 0x1f mask the same as 0x001f ?
                s.total |= (cache.overage & 0x1f) << 80;
            }


            // STEP 2: Increase Locked Supply if necessary
            // Bits 6-10 are bits 32, 64, 128, 256, 512 = 992 (0x3e0)
            //if (s.overage & 4 || s.overage & 8) {
            if (cache.overage & 0x3e0 > 0) {
// TODO: does 0x3e0 mask the same as 0x03e0 ?
                s.locked |= (cache.overage & 0x3e0) << 80;
            }

            // STEP 3: increase Exiled Supply if necessary
            // Bits 11-16 are bits 1024, 2048, 4096, 8192, 16384, 32768
            // = 64512 (0xfc00)
            if (cache.overage & 0xfc00 > 0) {
                s.exiled |= (cache.overage & 0xfc00) << 80;
            }
        }

        return s;
    }

    /**
     * @dev Token Credit Supply.  Functions here should all be overridden by
     * the child contract so that it can provide the proper data and method of
     * calculation.
     */

    function creditUnsettled() public view virtual returns(uint256);

    /**
     * @dev Token Supply
     */

    /**
     * @dev See {IERC1618-totalSupply}.
     *
     * Since most Price / Listing aggregate data websites consider the "total
     * supply" to be the liquid amount that is readily available for transacting
     * to/from other accounts, this ERC20-compatible function will return just
     * that.
     *
     * However, with fungible mining tokens, the way to calculate the liquid
     * supply is very different than an ERC20's stored `_totalSupply`.  With
     * the ERC1618 standard, the liquid supply is calculated as:
     *
     *      Total Supply + Locked Supply - Genius Unsettled Credit.
     *
     * To get the amount of tokens currently in circulation, with the under-
     * standing that this supply can change within 1 single transaction, see
     * {circulatingSupply}.
     */
    function totalSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();
        return s.total + s.locked - creditUnsettled();
    }

    /**
     * @dev For those who wish to know the true "circulating supply" at any
     * given moment, call this view.  The developer should be aware that this
     * "circulating supply" can change in a moment's instant--with simply 1
     * transaction--and it should not be used to calculate the token's Market
     * Cap.
     */
    function circulatingSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();
        return s.total;
    }

    function lockedSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();
        return s.locked;
    }

    function exiledSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();
        return s.exiled;
    }

    function reserveSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();
        return s.total + s.locked + s.exiled;
    }

    /**
     * @dev For Aggregate websites that want to know the token's "Maximum
     * Supply", use this.  This can be used to calculate the token's Fully-
     * Diluted Market Cap.
     */
    function maxSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();
        return s.total + s.locked - creditUnsettled() + s.exiled;
    }

    /**
     * @dev See {IERC1618-balanceOf}.
     */
    function balanceOf(address account) public view override returns(uint256) {
        // NOTE: the read cost remains the same, plus some extra gas for memory
        // and logic.  However, there is never the initial write cost for the
        // first person that locks up tokens xD
        if (account == _lockAccount) {
//            SupplyAccounting memory s = supply();
//            return s.locked;
// TODO: test if we can actually do this :D
            return supply().locked;
        }
        return _balances[account];
    }

    /**
     * @dev See {IERC1618-transfer}.
     *
     * Requirements:
     *
     * - `to` cannot be the zero address.
     * - the caller must have a balance of at least `value`.
     */
    function transfer(address to, uint256 value) public override returns(bool) {
        // All of the security rules are listed for `transfer` when the Locked
        // Account is involved.  Check out the rules on the "Locked Supply
        // Security" sheet for this Google Document:
        //
        // https://docs.google.com/spreadsheets/d/1dG0mKwubzsVSVx-wW4ZJ_jbwBcmtqDhqVU3JBaJSlD4/edit?usp=sharing
        if (_msgSender() == _lockAccount) {
            // This complex logic will be performed by the internal function.
            return _transferSenderIsLockAccount(_lockAccount, to, value);
        }
        else if (to == _lockAccount) {
            // Sender is NOT the Lock Account, so we do not use complex logic.
            // Therefore, the from account is also not the Lock Account.  When
            // executing {_lock}, the `to` will always be the Locked Account.
            _lock(_msgSender(), value);
            return true;
        }

        _transfer(_msgSender(), to, value);
        return true;
    }

    /**
     * @dev There is also a packed version of {transfer}, and this version only
     * accepts 1 uint256 as the parameter.  This is the parameters packed into
     * a single array.  Very little gas savings, but who is to say that won't be
     * a tremendous amount of gas savings in the future?
     *
     * NOTE: the only way for this to work is to implement the function so that
     * it puts no variables into memory.  The private function that is called
     * should be prepended with "_implemented" so that it is known that the core
     * implementation resides in that function.
     *
     * Having 1 less parameter, even with bit-shifting, saves ~223 gas when we
     * both public functions call the private _implemented function, and we save
     * ~175 gas when the packed function calls the original public function.  We
     * spend more gas when the original public function packs the parameters to
     * call the packed function.
     *
     * This gas saved is the amount saved FOR EACH PARAMETER LESS by calling the
     * packed parameters function instead of the standard public function.
     *
     * To put this into perspective, with the following Ethereum gas rates and
     * USD rates of ETH, this is how much ~223 gas will save you:
     *
     * $1,600 @ 10 gwei: $0.0036
     * $1,600 @ 40 gwei: $0.0143
     * $3,000 @ 15 gwei: $0.01
     *
     * And the price during a typical "market rush" where everyone's trying to
     * liquidate...
     *
     * $2,000 @ 120 gwei: $0.0535
     * $2,500 @ 180 gwei: $0.1004
     *
     * Worth it?  Probably much more worth it when many more than 2 parameters
     * turn into just 1 parameter :)  Other than that, probably not worth it!
     *
     * Packed:
     *      address `to`        --> address(uint160(packed >> 96))
     *      uint96 `value`      --> uint96(packed)
     */
    function transfer(uint256 packed) public override returns(bool) {
// TODO: test case to determine if this saves any gas compared to transfer(to, value);
        // All of the security rules are listed for `transfer` when the Locked
        // Account is involved.  Check out the rules on the "Locked Supply
        // Security" sheet for this Google Document:
        //
        // https://docs.google.com/spreadsheets/d/1dG0mKwubzsVSVx-wW4ZJ_jbwBcmtqDhqVU3JBaJSlD4/edit?usp=sharing
        if (_msgSender() == _lockAccount) {
            // This complex logic will be performed by the internal function.
            return _transferSenderIsLockAccount(
                _lockAccount, address(uint160(packed >> 96)), uint96(packed));
        }
        else if (address(uint160(packed >> 96)) == _lockAccount) {
            // Sender is NOT the Lock Account, so we do not use complex logic.
            // Therefore, the from account is also not the Lock Account.  When
            // executing {_lock}, the `to` will always be the Locked Account.
            _lock(_msgSender(), uint96(packed));
            return true;
        }

        _transfer(_msgSender(), address(uint160(packed >> 96)), uint96(packed));
        return true;
    }

    /**
     * @dev See {IERC1618-allowance}.  This cannot be packed because 2 addresses
     * cannot be packed into 1 parameter.
     */
    function allowance(address owner, address spender) public view override returns(uint256) {
        if (spender == _lockAccount) {
            // It makes more sense to return the maximum allowance per
            // transaction because that's the maximum that the Lock Account is
            // allowed to do.  Therefore, we will not return MAX_LOCKED_SUPPLY.
            return maxLock();
        }
        return _allowances[owner][spender];
    }

    /**
     * @dev See {IERC1618-approve}.
     *
     * NOTE: If `value` is the maximum `uint256`, the allowance is not updated on
     * `transferFrom`. This is semantically equivalent to an infinite approval.
     *
     * Requirements:
     *
     * - `spender` cannot be the zero address or the Lock Account.
     */
    function approve(address spender, uint256 value) public override returns(bool) {
        // NOTE: the Lock Account gate is handled within the internal function.
        _approve(_msgSender(), spender, value);
        return true;
    }

    /**
     * @dev See {IERC1618-transferFrom}.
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
    function transferFrom(address from, address to, uint256 value) public override returns(bool) {
        if (_msgSender() == _lockAccount) {
            // This complex logic will be performed by the internal function.
            return _transferSenderIsLockAccount(_lockAccount, to, value);
        }
        else if (from == _lockAccount) {
            // Only the Lock Account is permitted to spend ("unlock") its tokens
            revert ERC1618DeveloperMustUnlock();
        }
        else if (from != address(0) && to == _lockAccount) {
            // In this scenario, tokens are coming from an account other than
            // a reserved account (null address / Lock Account) to the Lock
            // Account.
            //
            // Although this may never be economical for the end user, it is
            // also permitted.  The only intention on not gating (and thus
            // permitting) this logic is in case this new fungible mining token
            // standard has an unexpected issue that could cause the Locked
            // Supply to underflow as a result of unlocking supply.
            _lock(from, value);
            return true;
        }

        // Else: both the from and to address are NOT the Lock Account.  This
        // functionality is permitted by all users, and the transfer procedure
        // can proceed :)

// TODO: SECURITY!!!
//
// This TODO is reserved for when the code matures more -- it is to be answered
// in the future.  The intent here is to allow any of the 'spenders' to simply
// spend *IF* they are a known Genius Core contract.  Note: the DAO contracts
// and all Genius Edition NFT contracts may not have this ability for security
// purposes.  All other Genius Core contracts are permitted to spend because
// they will all be verified by teams to not maliciously spend from a user's
// account.
        if (
            // TODO: start with the most common contracts first
            // Populate this during development...  and remove the 'false' once
            // those contracts start getting put into here :)
            false
//            (sender == to == GENIUS_CONTRACT_NFT_CONTROLLER) || ...
//            (sender == to == _AUCTION) || ...
//            ... == _CALENDAR || ...
//            ... == _COLLATERAL_VAULT || ...
//            ... == _TOKEN || ...
//            ... == _MINERS || ...
//            ... == _CALENDAR || ...
//            ... == _MIGRATION??? || ...
        ) {
            // _transfer here
            // return true;
            // ^-- thereby we skip _spendAllowance (next scope) without checking
            // the logic for EVERY SINGLE CONDITION.
        }

// TODO: NOTE:
// We can save gas by not passing _msgSender context... =X

        _spendAllowance(from, _msgSender(), value);
        // NOTE: _transfer prevents specifying the null address as the sender
        // and/or receiver.
        _transfer(from, to, value);
        return true;
    }

    /**
     * @dev the packed version of of {IERC1618-approve}.  There is no need to
     * call a separate _unpacked{function} because there is already an internal
     * function for this.
     *
     * Non-packed:
     *      address `from`
     *
     * Packed:
     *      address `to`        --> address(uint160(packed >> 96))
     *      uint96 `value`      --> uint96(packed)
     */
    function transferFrom(address from, uint256 packed) public override returns(bool) {
// TODO: test case to ensure that things sent from the "lock account" act as expected

// TODO: test case to determine if this saves any gas compared to transfer(to, value);
        if (_msgSender() == _lockAccount) {
            // This complex logic will be performed by the internal function.
            return _transferSenderIsLockAccount(
                _lockAccount, address(uint160(packed >> 96)), uint96(packed));
        }
        else if (from == _lockAccount) {
            // Only the Lock Account is permitted to spend ("unlock") its tokens
            revert ERC1618DeveloperMustUnlock();
        }
        else if (from != address(0) && address(uint160(packed >> 96)) == _lockAccount) {
            // In this scenario, tokens are coming from an account other than
            // a reserved account (null address / Lock Account) to the Lock
            // Account.
            //
            // Although this may never be economical for the end user, it is
            // also permitted.  The only intention on not gating (and thus
            // permitting) this logic is in case this new fungible mining token
            // standard has an unexpected issue that could cause the Locked
            // Supply to underflow as a result of unlocking supply.
            _lock(from, uint96(packed));
            return true;
        }

        // Else: both the from and to address are NOT the Lock Account.  This
        // functionality is permitted by all users, and the transfer procedure
        // can proceed :)

// TODO: copy 'TODO: SECURITY!!!' and 'TODO: NOTE:' functionality from the non-
// packed {transferFrom} and paste it here.

        _spendAllowance(from, _msgSender(), uint96(packed));
        // NOTE: _transfer prevents specifying the null address as the sender
        // and/or receiver.
        _transfer(from, address(uint160(packed >> 96)), uint96(packed));
        return true;
    }

    function _transferSenderIsLockAccount(address from, address to, uint256 value) internal returns(bool) {
        // See full security, transaction, and accounting rules here:
        // https://docs.google.com/spreadsheets/d/1dG0mKwubzsVSVx-wW4ZJ_jbwBcmtqDhqVU3JBaJSlD4/edit?usp=sharing

        // Not allowed to lock/unlock with the null address.  Both {_lock} and
        // {_unlock} already manage this restriction.

        if (from != _lockAccount && to == _lockAccount) {
            _lock(from, value);
        }
        else if (from == _lockAccount && to != _lockAccount) {
            _unlock(to, value);
        }
        else {
            // `from` and `to` are both from a non-reserved account.  The Lock
            // Account is not permitted to do these types of transfers.  Ever.
            revert ERC1618TransferNotAllowed();
        }

        return true;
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
            revert ERC1618InvalidReceiver(address(0));
        }
        _update(address(0), account, value);
    }

    /**
     * @dev Destroys a `value` amount of tokens from `account`, lowering the total supply without
     * accounting for how much was destroyed.
     *
     * Emits a {Transfer} event with `to` set to the zero address.
     */
    function _burn(address account, uint256 value) internal {
        if (account == address(0) || account == _lockAccount) {
            revert ERC1618InvalidSender(address(0));
        }

        _update(account, address(0), value);
    }

    /**
     * @dev Destroys a `value` amount of tokens from `account`, lowering the total supply without accounting
     * for the amount "exiled".
     */
// TODO: This is "burned" when total -> NULL.  Why not consider "exiled" to be...
// total -> exiled ?  Anything "exiled" can be brought back, but it can only be
// brought back by a miner.
//
// If this happens...
//
// The "exiled" supply will become "exiled".  This makes more sense :)
//      -> "remint" becomes "admit" (the exiled supply becomes admitted, just like the 'locked' supply becomes unlocked)
//      -> other functions get another name xD
//
// The "burn" function will actually do this.  BE CAREFUL WITH ACCOUNTING!!!  Must update all "burn" calls (if any)
// to be changed to "exile" if their amount intends to go to the "exiled" amount".
//
//
//    function _exile(address account, uint256 value) internal {
//        if (account == address(0) || account == _lockAccount) {
//            revert ERC1618InvalidSender(address(0));
//        }
//
//        _update(account, address(0), value);
//    }

    /**
     * @dev moves value from the total supply to the locked supply.  The Lock
     * Account has access to call this function by calling ERC1618.transfer() or
     * ERC1618.transferFrom().
     */
    function _lock(address from, uint256 value) internal {
        // STEP 1: lock restrictions are that the `from` account isn't null.
        // We also may not lock a supply that is already locked.
        if (from == address(0) || from == _lockAccount) {
            revert ERC1618InvalidSender(address(0));
        }

        if (maxLock() < value) {
            revert ERC1618MaxLockTxLimit();
        }

        // NOTE: there is no overflow for 85 bits < value.  Although this may
        // never be possible with Genius, developers who extend ERC1618 should
        // consider handling this overflow.

        // STEP 2: check that account balances are sufficient.
        SupplyAccounting memory s = supply();

        uint256 fromBalance = _balances[from];
        if (fromBalance < value) {
            revert ERC1618InsufficientBalance(from, fromBalance, value);
        }

        // STEP 3: transact and adjust accounting
        unchecked {
            // Overflow not possible: value <= fromBalance <= totalSupply.
            _balances[from] = fromBalance - value;
            s.total -= value;

            // Overflow not possible: balance + value is at most the sum of all
            // supply variables, which we know fits into a uint80 + 6 bits of
            // allowed overage.  Furthermore, `to` is the lockAccount -- its
            // balance is stored in the supply.
            s.locked += value;

            // Since the locked account is directly within SupplyAccounting, we
            // do not modify _balances[_lockAccount];
            // _balances[_lockAccount] += value;
        }

        // FINALLY: save and log data updates
        _saveSupply(s);
        emit Transfer(from, _lockAccount, value);
    }

    /**
     * @dev moves value from the locked supply to the total supply.  The Lock
     * Account has access to call this function by calling ERC1618.transfer() or
     * ERC1618.transferFrom().
     */
    function _unlock(address to, uint256 value) internal {
        // STEP 1: unlock restrictions are that the `from` account isn't null
        // and that we cannot unlock to the Lock Account.
        if (to == address(0) || to == _lockAccount) {
            revert ERC1618InvalidReceiver(address(0));
        }

        if (maxLock() < value) {
            revert ERC1618MaxLockTxLimit();
        }

        // STEP 2: check that account balances are sufficient.
        SupplyAccounting memory s = supply();
        // Since the locked account is directly within Supply Accounting, we
        // will save gas by not directly modifying _balances[_lockAccount];
        if (s.locked < value) {
            revert ERC1618LockedSupplyInsufficient();
        }

        // STEP 3: transact and adjust accounting
        unchecked {
            // Overflow not possible: balance + value is at most the totalSupply, which we know fits into a uint256 and
            // uint80 + 5 bits allowed overage.
            _balances[to] += value;
            s.locked -= value;
            s.total += value;
        }

        // FINALLY: save and log data updates
        _saveSupply(s);
        emit Transfer(_lockAccount, to, value);
    }

    /**
     * @dev increases the exiled supply, and optionally removes value from the
     * total supply.  This is like a {_burn} except the amount is still stored
     * in the supply accounting.  This is also like a {_mint} except the supply
     * remains accounted for in its exiled state.
     */
    function _exile(address account, uint256 value) internal {
        // STEP 1: exile restrictions require that the `account` is not the
        // Lock Account.  If the desire is to "exile" from the lock account to
        // the exiled supply, then the developer wants to use the function
        // {_lockExile}.
        //
        // NOTE: it is acceptable to exile from the null `account`.  In these
        // situations, the Exiled Supply is only increasing to reserve the
        // tokens to be (possibly) minted in the future.
        if (account == _lockAccount) {
            revert ERC1618DeveloperMustLockExile();
        }

        // STEP 2: check that account balances are sufficient.
        uint256 accountBalance;
        if (account != address(0)) {
            accountBalance = _balances[account];
            if (accountBalance < value) {
                revert ERC1618InsufficientBalance(
                    account, accountBalance, value);
            }
        }

        // STEP 3: transact and adjust accounting
        SupplyAccounting memory s = supply();

        if (account != address(0)) {
            // Overflow not possible: value <= accountBalance <= totalSupply.
            unchecked {
                _balances[account] = accountBalance - value;
                s.total -= value;
                s.exiled += value;
            }
        }
        else {
            // This is the same as minting, except tokens are minted into the
            // exiled supply instead of the total supply.  Therefore, an
            // overflow check is required.
            s.exiled += value;
            _checkOverflow(s);
        }

// TODO: perhaps the "exiled supply" should be the Miner Collect account?
// Or the Calendar contract?  Since the Calendar contract is the one creating
// the base "exiled" supply of revenue... ;x
//
// The only problem is that will make deployment and this ERC1618 contract more
// complex.  Still do-able.  Oh ya, the "transfer" function will get way more
// complicating too... that security logic was cray :(

        // FINALLY: save and log data updates
        _saveSupply(s);
        // NOTE: when reserving a supply that can (possibly) be minted in the
        // future, the from 'account' will also be address(0).  See above notes.
        emit Transfer(account, address(0), value);
    }

    /**
     * @dev moves supply from the locked supply to the exiled supply.
     */
    function _lockExile(uint256 value) internal {
        // STEP 1: check that account balances are sufficient.
        SupplyAccounting memory s = supply();
        if (s.locked < value) {
            revert ERC1618InsufficientBalance(_lockAccount, s.locked, value);
        }

        // STEP 2: transact and adjust accounting
        unchecked {
            s.locked -= value;
            s.exiled += value;
        }

        // FINALLY: save and log data updates
        _saveSupply(s);
        emit Transfer(_lockAccount, address(0), value);
    }

    /**
     * @dev moves supply from the exiled supply to the total supply.
     */
    function _admit(address to, uint256 value) internal {
        // STEP 1: account restrictions are that the `to` account is not null
        // nor is it the Lock Account.
        if (to == address(0) || to == _lockAccount) {
            revert ERC1618InvalidReceiver(address(0));
        }

        // STEP 2: check that account balances are sufficient.
        SupplyAccounting memory s = supply();
        if (s.exiled < value) {
            revert ERC1618ExiledSupplyInsufficient();
        }

        // STEP 3: transact and adjust accounting
        unchecked {
            _balances[to] += value;
            s.exiled -= value;
            s.total += value;
        }

        // FINALLY: save and log data updates
        _checkOverflow(s);
        _saveSupply(s);
        emit Transfer(address(0), to, value);
    }

// TODO: only implement if this is useful for Genius / Miners / Calendar, etc
//    function _batchAccountsReceivable(
//        int256[] total,
//        int256[] locked,
//        int256[] exiled,
//        address[] calldata receiver
//    ) internal {
//        // NOTE: the length of all arrays must match
//
//        revert ERC1618BatchAccountingMismatch();
//
//        revert ERC1618BatchAccountingUnbalanced();
//    }

    /**
     * @dev moves value from the locked supply in the amounts of `valueA` to the
     * exiled supply and `valueB` to the total supply.
     */
    function _lockExileAndTotal(address to, uint256 valueA, uint256 valueB) internal {
        // STEP 1: account restrictions are that the to account is not null nor
        // is it the Lock Account.
        if (to == address(0) || to == _lockAccount) {
            revert ERC1618InvalidReceiver(address(0));
        }

        // STEP 2: check that account balances are sufficient.
        SupplyAccounting memory s = supply();
        if (s.locked < valueA + valueB) {
            revert ERC1618LockedSupplyInsufficient();
        }

        // STEP 3: transact and adjust accounting
        unchecked {
            s.locked -= valueA + valueB;
            s.exiled += valueA;
            s.total += valueB;
            _balances[to] += valueB;
        }

        // FINALLY: save and log data updates
        _saveSupply(s);
        emit Transfer(_lockAccount, address(0), valueA);
        emit Transfer(_lockAccount, to, valueB);
    }

    /**
     * @dev batches accounting to do complex accounting in 1 function call.
     * NOTE: This does not emit an event log!  You must implement this yourself
     * based on the context of the transactions.
     */
    function _batch(ERC1618Accounting memory accounting) internal {
        // STEP 1: enforce that the accounting is balanced
        if (accounting.total + accounting.locked + accounting.exiled != 0) {
            revert ERC1618AccountingNotBalanced();
        }

        // STEP 2: adjust batched accounting
        SupplyAccounting memory s = supply();
        unchecked {
            s.total = uint256(int256(s.total) + accounting.total);
            s.locked = uint256(int256(s.total) + accounting.locked);
            s.exiled = uint256(int256(s.total) + accounting.exiled);
        }

        _checkOverflow(s);
        _saveSupply(s);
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
        if (owner == address(0)) {
            revert ERC1618InvalidApprover(address(0));
        }

        if (spender == address(0)) {
            revert ERC1618InvalidSpender(address(0));
        }

        // NOTE: specifying the owner account as the Lock Account is invalid
        // because it is unnecessary.  Besides, why would a developer ever
        // need to do this?  They can skip the step.
        //
        // Inform the developer that this step is not necessary for ERC1618
        if (owner == _lockAccount || spender == _lockAccount) {
            revert ERC1618LockAccountApprovalUnnecessary();
        }

        // Since the "unlimited" allowance for packed functions is the maximum
        // of uint96, if the allowance is set to the max of uint96, it will be
        // considered to be the max of uint256.
        if (value == type(uint96).max) {
            value = type(uint256).max;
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
     * Revert if not enough allowance is available, or revert if the owner or
     * spender account is the null address or Lock Account.
     *
     * Does not emit an {Approval} event.
     */
    function _spendAllowance(address owner, address spender, uint256 value) internal virtual {
        // Since contract developers can use this contract, the 'internal'
        // function visibility can be a problem and introduce bugs for the
        // developer.  Recommendation to OpenZeppelin: change the visibility to
        // 'private' (non-virtual) or check here to ensure the owner and spender
        // are both not special accounts such as the Null Address or the Lock
        // Account.
        if (owner == address(0) || owner == _lockAccount) {
            revert ERC1618InvalidOwner(owner);
        }

        if (spender == address(0) || spender == _lockAccount) {
            revert ERC1618InvalidSpender(spender);
        }

        uint256 currentAllowance = allowance(owner, spender);
        if (currentAllowance != type(uint256).max) {
            if (currentAllowance < value) {
                revert ERC1618InsufficientAllowance(spender, currentAllowance, value);
            }
            unchecked {
                _approve(owner, spender, currentAllowance - value, false);
            }
        }
    }

    function _msgSender() internal view virtual returns(address) {
        return msg.sender;
    }

    function _msgData() internal view virtual returns(bytes memory) {
        return msg.data;
    }

    /**
     * @dev Transfers a `value` amount of tokens from `from` to `to`, or alternatively mints (or burns) if `from`
     * (or `to`) is the zero address. All customizations to transfers, mints, and burns should be done by overriding
     * this function.
     *
     * Emits a {Transfer} event.
     */
    function _update(address from, address to, uint256 value) internal virtual {
        if (from == _lockAccount || to == _lockAccount) {
            revert ERC1618DeveloperMustUnlock();
        }

        if (from == address(0)) {
            SupplyAccounting memory s = supply();
            // Overflow check required: The rest of the code assumes that the total supply never overflows
            s.total += value;
            _checkOverflow(s);
            _saveSupply(s);
        }
        else {
            uint256 fromBalance = _balances[from];
            if (fromBalance < value) {
                revert ERC1618InsufficientBalance(from, fromBalance, value);
            }
            unchecked {
                // Overflow not possible: value <= fromBalance <= totalSupply.
                _balances[from] = fromBalance - value;
            }
        }

        if (to == address(0)) {
            SupplyAccounting memory s = supply();
            unchecked {
                // Overflow not possible: value <= totalSupply or value <= fromBalance <= totalSupply.
                s.total -= value;
            }
            // _saveSupply handle proper storage of the supply accounts
            _saveSupply(s);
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
     * @dev The combined supplies cannot be greater than the maximum exiled
     * supply.  Ultimately, this prevents the Total supply from ever overflowing
     * its 85-bit limit.
     */
    function _checkOverflow(SupplyAccounting memory s) internal pure {
        if (
            MAX_EXILED_SUPPLY <
            s.total + s.locked + s.exiled
        ) {
            revert ERC1618Overflow();
        }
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
        // NOTE: from OpenZeppelin's ERC20 standard, this function was changed
        // to private (from internal) so that any transfers must go through the
        // public functions, where they are prevented from using the Lock
        // Account.  If you wish to change this function back to internal, then
        // you should add the Lock Account checks, commented below.
        //
        // Otherwise, the ERC1618 contract will have to be mistaken to call this
        // internal function to do a transfer to/from the Lock Account.
        //
        // Instead of using this function directly, the developer should have
        // the ERC1618 contract use the {_lock} and {_unlock} functions.

        // if (from == address(0) || from == _lockAccount) {
        if (from == address(0)) {
            revert ERC1618InvalidSender(address(0));
        }

        // if (to == address(0) || to == _lockAccount) {
        if (to == address(0)) {
            revert ERC1618InvalidReceiver(address(0));
        }
        _update(from, to, value);
    }

    function _saveSupply(SupplyAccounting memory s) private {
// TODO: needs test cases
        _supplyStorage = SupplyAccountingStorage({
            total: uint80(s.total),
            locked: uint80(s.locked),
            exiled: uint80(s.exiled),
            overage: _overageBits(s)
        });
    }

    /**
     * @dev calculates the `overage` bits from the supply accounts
     */
    function _overageBits(SupplyAccounting memory s) private pure
        returns(uint16)
    {
// TODO: needs test cases
        // Check if any additional account overflows its bit size
        if (
            s.total > MAX_TOTAL_SUPPLY ||
            s.locked > MAX_LOCKED_SUPPLY ||
            s.exiled > MAX_EXILED_SUPPLY
        ) {
            revert ERC1618Overflow();
        }

        uint16 overage;

        // STEP 1: is Total over the max?
        if (s.total > MAX_SUPPLY_BITS) {
            // PART A: get the bits for the amount over
            // PART B: zero all bits above 5 bits.
            // PART C: put the bits into position 1-5 of overage
            // NOTE: 2^5 - 1 = 31 (0x1f)
// TODO: check that 0x1f is the same as 0x001f
            overage |= uint16((s.total >> 80) & 0x1f);
        }

        // STEP 2: is Locked over the max?
        if (s.locked > MAX_SUPPLY_BITS) {
            // NOTE: shift 5 bits to the left so bits are in positions 6-10
// TODO: check that 0x1f is the same as 0x001f
            overage |= uint16(((s.locked >> 80) & 0x1f) << 5);
        }

        // STEP 3: is Exiled over the max?
        if (s.exiled > MAX_SUPPLY_BITS) {
            // NOTE: 2^6 - 1 = 63
            // Shift 10 bits to the left so bits are in positions 11-16
// TODO: check that 0x3f is the same as 0x003f (63)
            overage |= uint16(((s.exiled >> 80) & 0x3f) << 10);
        }

        return overage;
    }
}
