// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;
import {IERC1618} from "./IERC1618.sol";
import {IERC1618Errors} from "./IERC1618Errors.sol";
// TODO -- consider making ERC1618 stripped of Genius
import "../LibGenius.sol";

/*******************************************************************************
 *
 * ERC-1618 Wish List
 *
 *      1. {balanceOf} always reports 1 less unit (to prevent an account from
 *          completely draining itself and incurring greater future gas costs)
 *          -- But how will this work with modern DEXes???
 *          -- Is it compatible?
 *      2. "empty" method to empty an account completely, and therefore,
 *          the caller receives the gas discount...
 *      3. {distribute} method to save a ton of gas and payout a ton of GENI to
 *          many people.  Promote it as something merchants can use? ;x  Also
 *          great with mixing / coin join? ;x (nahhh...)
 *
 ******************************************************************************/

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

// TODO: need to implement IERC1618Permit !
abstract contract ERC1618 is IERC1618, IERC1618Errors {

    constructor(
        string memory name_,
        string memory symbol_,
        address _exiledAccount,
        address _miningAccount
    ) {
        _name = name_;
        _symbol = symbol_;

        if (_miningAccount == _exiledAccount){
            revert ERC1618InvalidSystemAddress();
        }

// TODO -- add appropriate if and custom error, if wanted
// TODO any further restriction?
        ERC1618_EXILED_ACCOUNT = _exiledAccount;
        ERC1618_MINING_ACCOUNT = _miningAccount;
    }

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

    // internal values
    uint256 constant OVERAGE_MASK_NORMAL = 0x1f;
    uint256 constant OVERAGE_MASK_GENIUS = 0x1f;
    uint256 constant OVERAGE_MASK_MINING = 0x3e0;
    uint256 constant OVERAGE_MASK_EXILED = 0xfc00;
    uint256 constant OVERAGE_BITS = 80;
    uint256 constant OVERAGE_BITS_NORMAL = 85;
    uint256 constant OVERAGE_BITS_MINING = 85;
    uint256 constant OVERAGE_BITS_EXILED = 86;
    // The position for the NORMAL overage bits is 0.
    uint256 constant OVERAGE_BITS_POSITION_MINING = 5;
    uint256 constant OVERAGE_BITS_POSITION_EXILED = 10;

    // This is the maximum bit size for the supply variables before they must
    // use the overflow bits.
    uint256 internal constant MAX_SUPPLY_BITS = 2**OVERAGE_BITS - 1;

    // If any values go over this, they will be considered to have "overflown"
    uint256 internal constant MAX_NORMAL_SUPPLY = 2**OVERAGE_BITS_NORMAL - 1;
    uint256 internal constant MAX_MINING_SUPPLY = 2**OVERAGE_BITS_MINING - 1;
    // Look carefully: this max bits is 86, not 85 like the prior 2 maxes
    uint256 internal constant MAX_EXILED_SUPPLY = 2**OVERAGE_BITS_EXILED - 1;
// TODO: can this exiled account be public?  like, if we make it public, does that give
// external contracts the ability to read this constant? :D  We want external contracts
// to be able to read this value.
    address public constant ERC1618_EXILED_ACCOUNT =
        0x11ED000000000000000000000000000000000000;
    // The account that will hold all "mining" supply.  THIS MUST BE SET AND CANNOT BE NULL_ACCOUNT !!!
// TODO: consider giving these the ERC1618_ prefix.
// TODO: definitely do this --^
    address public constant MINING_ACCOUNT = GENIUS_CONTRACT_MINERS;
// TODO: will we really want the NULL_ACCOUNT to be public? o.O  maybe another implementation of ERC1618 desires to have
// this functionality be public.....
    address public constant NULL_ACCOUNT = address(0);
// ^-- note!  The code may not need to distinguish address(0) from the NULL_ACCOUNT ...
// at times, address 0 is not allowed *AND* there are times when the "null account" is considered
// some other account.  For example, the null account may be considered the 0xdead account:
// 0x000000000000000000000000000000000000dEaD

// TODO: does this really need to be public?  Just setting this to internal for now...
    address internal immutable ERC1618_EXILED_ACCOUNT;
    address internal immutable ERC1618_MINING_ACCOUNT;


    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

    // TODO -- I think this can be removed, but there are lots of notes that may want to be saved
    struct SupplyAccountingStorage {
        // The Normal Supply's max storage size (with `overage`) is 85 bits.
        // If the digit precision is 18, then the maximum value is a little over
        // ~38.6 Million fungible tokens.  It is recommended to use a precision
        // of 8 or 9 digits, maximum.  Using 9 digits gives a maximum Normal
        // Supply of ~38.6 Quintillion fungible tokens.
        uint80 normal;

// TODO: ^-- rename this to "normal".  This is the token's "normal" state, or
// a state other than "mining" or "exiled" :)  It is "normal" for the tokens to
// be "admitted" (no-longer in exile) as that is the goal for the human beings:
// to have the supply NOT exiled and NOT mining, which will be given a default
// name such as "normal".

        // TODO: for the ERC1618 standard, this will simply be called the
        // "transferable" supply.  It is the supply that is transferable in only
        // 1 transaction.  The other supplies take more than 1 transaction:
        //
        //      1. Normal Supply: requires only 1 transaction to transfer
        //          Transfer time takes 1 network block.
        //      2. Mining Supply: requires 2-3 transactions to transfer
        //          Transfer time can take 24-25 hours.
        //      3. Exiled Supply: requires 2 transactions to transfer
        //          Transfer time takes at least 24 hours, but it can also take
        //          over 100,000 hours depending on the contract's policy!
        //
        // Furthermore, the contract may not be able to determine how much of
        // the Exiled Supply can be transferred.
        uint80 genius;

        // TODO: the Miners contract will keep track of the Basic Supply that
        // locked up.  This way, with just 1 read from Supply Storage, we can
        // determine both the Advanced and Basic Supply.
        //
        // Therefore,
        //
        //      Adv Supply = SupplyStorage.mining - MinerContract#basicSupply

        // The Mining Supply's max storage size (with `overage`) is 85 bits.
        // {_lock} moves the normal supply to the mining supply, and
        // {_unlock} moves the mining supply to the normal supply.
        uint80 mining;

        // TODO -- semantics:  _exileLock or _exileLocked seems clearer as names
        // This should be considered the burned (or exiled) supply.  The
        // Exiled Supply's max storage size (with `overage`) is 86 bits.
        // {_exile} moves the normal supply to the exiled supply,
        // {_lockExile} "exiles the mining supply" moves the mining supply to
        //      the exiled supply, and
        // {_admit} moves the exiled supply back to the normal supply.

// When a Genius user performs Release Shares on a Miner, the mining supply is
// moved to both the normal supply (the Release Shares reward) and the burned
// supply (the principal that is waiting to possibly be minted again...)
//
// If we keep this behavior (instead of what is proposed below), can we have an
// implemented function:
//      {_lockExiledAndNormal}(A, B)
//      Moves the A tokens from the mining supply to the exiled supply and the
//          B tokens from the mining supply to the normal supply.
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
        // minted Normal Supply and put it into the exiled supply.  Note that
        // there is also {_burn}, which simply removes from the normal supply and
        // affects the values of no other account.
        //
        uint80 exiled;

        // This is the amount of bits that are allowed to go over the uint80
        // storage amount.
        //
        // Bits 1-5: the Normal Supply's bits 81 through 85 (+5 bits extra)
        // Bits 6-10: the Mining Supply's bits 81 through 85 (+5 bits extra)
        // Bits 11-16: the Exiled Supply's bits 81 through 86 (+6 bits extra)
        uint16 overage;
    }

    /***************************************************************************
     *
     *
     * Memory Data Structs
     *
     *
     **************************************************************************/

//    /**
//     * @dev Genius Accounting Batch
//     * Positive values will increase the supply; negative values will decrease.  All
//     * account values must sum to 0 (balanced).
//     */
//// TODO: will it really cost more gas to do uint88 instead of uint256?
//    struct ERC1618Accounting {
//        int256 normal;
//        int256 mining;
//        int256 exiled;
//    }

    /***************************************************************************
     *
     *
     * PRIVATE STATE DATA
     *
     *
     **************************************************************************/

    string private _name;
    string private _symbol;

    // This replaces ERC20's uint256 private _totalSupply.  This state variable
    // is private because it's important that the data is unpacked properly.
    uint256 private _encapsulatedSupply;
    mapping(address => mapping(address => uint256)) private _allowances;
    // Setting this to 'internal' so that Genius is allowed to perform bulk
    // accounting operations.
    mapping(address => uint256) internal _balances;

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

    /**
     * @dev Use this when the function does not permit a System Receiver to
     * receive a credit into their account with this modified function.  The
     * System Receivers are the null, Exiled, and Mining accounts.
     * @param to is the receiver.
     */
    modifier notToSystem(address to) {
        if (
// TODO -- confirm we want address(0) and not NULL_ACCOUNT (here and other places)
            to == address(0) ||
            to == ERC1618_EXILED_ACCOUNT ||
            to == ERC1618_MINING_ACCOUNT
        ) {
            revert ERC1618InvalidReceiver(to);
        }
        _;
    }

    /**
     * @dev Use this when the function does not permit a System Sender to credit
     * an account with the modified function.  The System Senders are the null,
     * Exiled, and Mining accounts.
     * @param from is the sender.
     */
    modifier notFromSystem(address from) {
        if (
            from == address(0) ||
            from == ERC1618_EXILED_ACCOUNT ||
            from == ERC1618_MINING_ACCOUNT
        ) {
            revert ERC1618InvalidSender(from);
        }
        _;
    }

// TODO: maybe implement the modifier versions for approvals?  only if DRY.

    /***************************************************************************
     *
     *
     * EXTERNAL CONTRACT, PRIVILEGED FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev Miners contract's access to mint to the Mining supply
     */
// TODO: does this need an entrancy guard?  I don't think so since Open Zeppelin doesn't...
// <reply> if this or Genius ecosystem calls to this do not also call external functions in the flow, then it is not needed
    function mintMining(uint256 value) external override {
        if (_msgSender() != ERC1618_MINING_ACCOUNT) {
            revert ERC1618MustUseMiningAccount();
        }

        _mintMining(value);
    }

// TODO -- this was added out of a need to have an internal function
/// consider adding a virtual class to ERC1618
    /**
     * @dev mint to the Mining Supply
     */
    function _mintMining(uint256 value) internal {
        if (maxMining() < value) {
            revert ERC1618MaxMiningOverflow();
        }

        SupplyAccounting memory s = supply();
        unchecked {
            s.mining += value;
        }

        _checkOverflow(s);
        _saveSupply(s);
        emit Transfer(address(0), ERC1618_MINING_ACCOUNT, value);
    }

/**
 * NOTE!!!!!! the function below may not be necessary at all, due to accounting changes with Genius.  Look back into
 * this in the future.
 */

// TODO: Genius credit is burned when a Genius Miner clears its credit, right?
// So then, the GENI portion due to the owner is regularly _unlock'd; however,
// (double check this!) if the Collateral portion is due, that GENI is Credit,
// and when it is unlocked, it must be burned.
//
// TODO: ...does this need entrancy guard?
    /**
     * @dev burn from the locked supply.  Since any {virtualSupply} will be
     * stored in the Mining Supply, it may be necessary for the contract that
     * implements this abstract to be able to have this amount of the supply
     * be removed from accounting ("burned").
     */
// TODO: move this to the internal section
    function _burnMining(uint256 amount) internal {
// TODO: this may be REDUNDANT!  Consider updating 'burn' to handle burning from any supply.
// TODO: we may need to gate this within the Genius contract
// TODO: It may be only the Collateral Vault or Rewards contract that can feasibly
// do this.  Determine the best past with our CCC policy!
//        if (_msgSender() != MINING_ACCOUNT) {
//            revert ERC1618MustUseMiningAccount();
//        }

        if (maxMining() < amount) {
            revert ERC1618MaxMiningOverflow();
        }

        SupplyAccounting memory s = supply();
        if (s.mining < amount) {
            revert ERC1618MiningSupplyInsufficient();
        }

// TODO: we should consider some vulnerability research: is there a way to
// overflow (with unchecked overflows) any of these accounting values?  The
// only overflows that should be possible are ones that are CHECKED and
// prevented natively by solidity <3 :)

        unchecked {
            s.mining -= amount;
        }

        // NOTE: we will not _checkOverflow(s) because any other overflow here
        // is not possible.
        _saveSupply(s);
        emit Transfer(ERC1618_MINING_ACCOUNT, address(0), amount);
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /**
     * @dev Returns uint16(1618).  Even though ERC1618 is implemented to be
     * backwards compatible with ERC20, {isERC1618} is implemented so that it
     * can be determined that the token is ERC1618 and also ERC20 backwards
     * compatible.
     */
    function erc() public pure virtual override returns(uint16) {
        return 1618;
    }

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
    function decimals() public pure virtual override returns(uint8) {
        return 9;
    }

    function maxMining() public pure virtual override returns(uint256) {
        // The maximum number of tokens that can be mining
        // 4.444 Billion * 10^9 decimal precision
        return 4444000000000000000;
    }

    function supply() public view override returns(SupplyAccounting memory) {
        // Extract the bits for each value
        uint256 normal;
        uint256 mining;
        uint256 exiled;

        unchecked {
// TODO: gas optimization
// Wouldn't this be faster to use an & mask and just 1 bit shift?
// For example, mining = _encapsulatedSupply & ERC1618_MINING_SUPPLY_MASK << 85;
            normal = _encapsulatedSupply & ((1 << 85) - 1);
            mining = (_encapsulatedSupply >> 85) & ((1 << 85) - 1);
            exiled = (_encapsulatedSupply >> 170) & ((1 << 86) - 1);
        }

// TODO: discuss
// would probably be better on gas to simply return a tuple of 3 uint256's
// ....right? ;x Let's do the thing that is less gas ;x
//
// Also, we do not need to check the math, right? Please use unchecked here.
        // Return the SupplyAccounting struct
        return SupplyAccounting({
            normal: normal,
            mining: mining,
            exiled: exiled
        });
    }

    /**
     * @dev Token Supply
     */

    // TODO -- consider raising a NOTIMPLEMENTED error here and other code sections that NEED to be overwritten
    // and defining this in Genius.sol. We can do the same for decimals, maxMining, etc
    /**
     * @dev Token Virtual Supply.  Functions here should all be overridden by
     * the child contract so that it can provide the proper data and method of
     * calculation.
     *
     * {virtualSupply} must enforce that its value is not greater than the
     * Mining Supply because all virtual supply is intended to live inside of
     * the Mining Supply.  Therefore, this ERC1618 implementation assumes that
     * any virtual amount, such as all Issued Credit that belongs to the Mining
     * supply, is added entirely to the Mining Supply.
     */
// TODO: is the 'override' keyword necessary?
    function virtualSupply() public view virtual override returns(uint256) {
// TODO: research:
//
// We have a big problem.  When the Release Shares function is executed for a
// Miner, the Miner's Genius is moved to the exiled supply.  The purpose of this
// is so that the APY calculations are as accurate as possible.  This becomes
// problematic and inaccurate when calculating performance by APY.
//
// Proposal: when someone Releases Shares, keep the Genius Credit in the Mining
// Supply!  This simplifies things; however, the APY calculations will be
// inaccurate, unfortunately :(
//
// Research: is there a solution for being able to calculate the APY?  We can
// possibly just give an estimate with the PerformanceDay event.
        revert ERC1618NotImplemented();

//        return 0;
    }

    /**
     * @dev See {IERC1618-totalSupply}.
     *
     * This formula is compliant with most Price / Listing aggregate data
     * websites, which consider the total supply to be a supply that is liquid
     * or can be transacted.  In the words of Coin Market Cap .com:
     *
     * "Total supply = Total coins created - coins that have been burned (if
     * any).  It is comparable to outstanding shares in the stock market."
     *
     * Therefore, this is sum of the following supplies: Normal and Mining.  In
     * the formula, below, the {virtualSupply} amount is removed because this is
     * a "virtual" supply of tokens that is represented by the deposit of other
     * tokens.  These virtual tokens are never part of the Total Supply.
     *
     *      Normal Supply + Mining Supply - Virtual Supply
     *
     * For ERC1618, virtual supply is expected to be accounted in the contract
     * that implements this abstract or accounting in the contract supporting
     * the contract that implements this abstract.
     *
     * To get the amount of tokens currently in circulation, see:
     * {circulatingSupply}.
     */
    function totalSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();
        unchecked {
            // Overflow not possible as long as the virtual supply (in the imple
// TODO: overflow MAY be possible with the Genius implementation!  Why?  Because
// with how the Rewards moves the Genius Credit supply from Mining -> Exiled...
// ...how can we handle this?  Perhaps we just show a total supply of 0?  Which would mean that
// the supply cannot be determined yet because of the virtual supply?  (i.e. because of the
// Genius Vault's credit settlement status...)
            return s.normal + s.mining - virtualSupply();
        }
    }

    /**
     * @dev For those who wish to know the true "circulating supply" at any
     * given moment, call this view.  The developer should be aware that this
     * "circulating supply" can change in a moment's instant--with simply 1
     * transaction--and it should not be used to calculate the token's Market
     * Cap.  The rapid changes in the Circulating / Total Supply is a mechanic
     * of Genius's rebasing its supply due to end user actions.
     *
     * According to Coin Market Cap .com, and most token and dex aggregators,
     * the Circulating Supply is defined as:
     *
     * "The amount of coins that are circulating in the market and are in
     * public hands. It is analogous to the flowing shares in the stock market."
     *
     * By definition, this is also an ERC1618's "total supply".  The Normal
     * Supply and the Mining Supply are both in circulation until the supply is
     * Exiled, where it will remain out of supply until it is extracted by a
     * Genius Miner.
     */
    function circulatingSupply() public view override returns(uint256) {
// TODO: gas optimization: will it cost less gas to just paste the {totalSupply}
// code into this function?

// TODO: shouldn't this be (which is different than the current calculation for
// {totalSupply} the Normal + Mining - credit issued supply? ;x
// Credit supply won't be in the supply until the miner is done; however, the
// is no guarantee that the supply will ever come to the market...
        return totalSupply();
    }

    function miningSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();
        return s.mining;
    }

    function exiledSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();
        return s.exiled;
    }

//
//    /**
//     * @dev only used when the Supply Accounting does not need to be loaded.
//     */
//    function _entireSupply(SupplyAccounting memory s)
//        internal pure returns(uint88 reserve)
//    {
//        reserve = s.normal + s.mining + s.exiled;
//    }

    /**
     * @dev For Aggregate websites that want to know the token's "Maximum
     * Supply", use this.  This can be used to calculate the token's Fully-
     * Diluted Market Cap.
     */
    function maxSupply() public view override returns(uint256) {
        SupplyAccounting memory s = supply();

        // Although the actual "Max Supply" should be:
        // (2^85-1) * 2 + (2^86-1) = 2^87-1
        //
        // It is hard-capped at the MAX_EXILED_SUPPLY due to packing.
        // Which is currently 86 bits :)

        // {virtualSupply} must enforce that its value is not greater than the
        // Mining Supply.  Therefore, this ERC1618 implementation assumes that
        // any Credit amount issued (and not settled) is added to the Mining
        // Supply.
        unchecked {
// TODO: test case:
// Prove that this function is actually calling Genius.virtualSupply() to
// calculate the Max Supply.

            // This will be the Normal + Mining + Exiled - GROSS CREDIT ISSUED
            return s.normal + s.mining + s.exiled - virtualSupply();
        }
    }

// TODO: research:
// Possible tokenomics vulnerability!
// What happens to inflation when...
// --> 1. Inflation is based on the Entire Supply (it already is)
// --> 2. Issuing Genius Credit Miners inflates the Entire Supply (Genius Credit is added to Mining Supply)
// -->      NO: THIS CONCLUSION IS FALSE:
//              3. Settling Genius Credit allows the Entire Supply to be inflated even more (This raises
//                  the 'maxSystemCredit' further...)
//          Correction: when Genius Credit is settled, maxSupply doesn't change;
//              3. Settling Genius Credit does not raise the Entire Supply by allowing more Credit to be
//                  issued.
    function entireSupply() public view override returns(uint88 reserve) {
        SupplyAccounting memory s = supply();
        unchecked {
            reserve = uint88(s.normal + s.mining + s.exiled);
        }
// TODO: is this faster (more gas efficient) to use named return variable?
// Or not?
    }

    /**
     * @dev See {IERC1618-balanceOf}.
     */
    function balanceOf(address account) public view override returns(uint256) {
// TODO: when checking the 'balance of' an exiled or mining account...should we put
// 'ifs' in here to handle that?  Or will that just simply cause extra gas? ;(
        // Note: if a system account is specified for `account`, then their
        // balances are never saved, and therefore will return 0.  Developers
        // should know to use the functions {miningSupply} and {exiledSupply}
        // when they want the accounting balance.
// TODO: research how this affects reporting on block explorer websites like
// Etherscan.io.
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
// TODO: wait a sec!  Cannot the Mining contract simply call a "privileged"
// function for Genius to just do all of the lock/unlock shiz that it wants? o.O
// as in, there really is no need to do these _transferSenderIsMiningAccount kinda
// things.......... <reply> i don't understand the question.
    function transfer(address to, uint256 value) public override returns(bool) {
        // All of the security rules are listed for `transfer` when the Locked
        // Account is involved.  Check out the rules on the "Mining Supply
        // Security" sheet for this Google Document:
        //
        // https://docs.google.com/spreadsheets/d/1dG0mKwubzsVSVx-wW4ZJ_jbwBcmtqDhqVU3JBaJSlD4/edit?usp=sharing
        if (_msgSender() == ERC1618_MINING_ACCOUNT) {
            // This complex logic will be performed by the internal function.
            return _transferSenderIsMiningAccount(ERC1618_MINING_ACCOUNT, to, value);
        }
        else if (to == ERC1618_MINING_ACCOUNT) {
            // Sender is NOT the Mining Account, so we do not use complex logic.
            // Therefore, the from account is also not the Mining Account.  When
            // executing {_lock}, the `to` will always be the Mining Account.
            _lock(_msgSender(), value);
            return true;
        }

        _transfer(_msgSender(), to, value);
        return true;
    }

    function transferAll(address to) public override returns(bool) {
        return transfer(to, _balances[_msgSender()]);
    }

    /**
     * @dev allows a single Genius account to send multiple transfers to other
     * accounts.  The intent is to save gas on the transaction overhead, such as
     * the overhead from a contract spending the extra gas to simply call the
     * ERC1618 contract multiple times.
     */
    function batchTx(BatchTx[] calldata txs) public override returns(bool) {
        uint256 i;
        do {
            transfer(txs[i].to, txs[i].amount);
            unchecked { ++i; }
        } while(i < txs.length);

        return true;
    }
// TODO: what about implementation a logged event for the transferring of multiple token
// amounts and destinations?

//    /**
//     * @dev There is also a packed version of {transfer}, and this version only
//     * accepts 1 uint256 as the parameter.  This is the parameters packed into
//     * a single array.  Very little gas savings, but who is to say that won't be
//     * a tremendous amount of gas savings in the future?
//     *
//     * NOTE: the only way for this to work is to implement the function so that
//     * it puts no variables into memory.  The private function that is called
//     * should be prepended with "_implemented" so that it is known that the core
//     * implementation resides in that function.
//     *
//     * Having 1 less parameter, even with bit-shifting, saves ~223 gas when we
//     * both public functions call the private _implemented function, and we save
//     * ~175 gas when the packed function calls the original public function.  We
//     * spend more gas when the original public function packs the parameters to
//     * call the packed function.
//     *
//     * This gas saved is the amount saved FOR EACH PARAMETER LESS by calling the
//     * packed parameters function instead of the standard public function.
//     *
//     * To put this into perspective, with the following Ethereum gas rates and
//     * USD rates of ETH, this is how much ~223 gas will save you:
//     *
//     * $1,600 @ 10 gwei: $0.0036
//     * $1,600 @ 40 gwei: $0.0143
//     * $3,000 @ 15 gwei: $0.01
//     *
//     * And the price during a typical "market rush" where everyone's trying to
//     * liquidate...
//     *
//     * $2,000 @ 120 gwei: $0.0535
//     * $2,500 @ 180 gwei: $0.1004
//     *
//     * Worth it?  Probably much more worth it when many more than 2 parameters
//     * turn into just 1 parameter :)  Other than that, probably not worth it!
//     *
//     * Packed:
//     *      address `to`        --> address(uint160(packed >> 96))
//     *      uint96 `value`      --> uint96(packed)
//     */
//// TODO: Johnathan, do you have an easy way to pack?  like is there a front end version
//// of abi.encodePacked ? (the one that doesn't 0-pad the beginning of all variables.)
//    function transfer(uint256 packed) public override returns(bool) {
//// TODO: test case to determine if this saves any gas compared to transfer(to, value);
//        // All of the security rules are listed for `transfer` when the Locked
//        // Account is involved.  Check out the rules on the "Mining Supply
//        // Security" sheet for this Google Document:
//        //
//        // https://docs.google.com/spreadsheets/d/1dG0mKwubzsVSVx-wW4ZJ_jbwBcmtqDhqVU3JBaJSlD4/edit?usp=sharing
//        if (_msgSender() == ERC1618_MINING_ACCOUNT) {
//            // This complex logic will be performed by the internal function.
//            return _transferSenderIsMiningAccount(
//                ERC1618_MINING_ACCOUNT, address(uint160(packed >> 96)), uint96(packed));
//        }
//        else if (address(uint160(packed >> 96)) == ERC1618_MINING_ACCOUNT) {
//            // Sender is NOT the Mining Account, so we do not use complex logic.
//            // Therefore, the from account is also not the Mining Account.  When
//            // executing {_lock}, the `to` will always be the Mining Account.
//            _lock(_msgSender(), uint96(packed));
//            return true;
//        }
//
//        _transfer(_msgSender(), address(uint160(packed >> 96)), uint96(packed));
//        return true;
//    }

    /**
     * @dev See {IERC1618-allowance}.  This cannot be packed because 2 addresses
     * cannot be packed into 1 parameter.
     */
    function allowance(address owner, address spender) public view override returns(uint256) {
        if (spender == ERC1618_MINING_ACCOUNT) {
            // It makes more sense to return the maximum allowance per
            // transaction because that's the maximum that the Mining Account is
            // allowed to do.  Therefore, we will not return MAX_MINING_SUPPLY.
            return maxMining();
        }

        // NOTE: the Null and Exiled Account will always be 0.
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
     * - `spender` cannot be the zero address or the Mining Account.
     */
    function approve(address spender, uint256 value) public override returns(bool) {
        // NOTE: the System Account gates are handled within the internal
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
    function transferFrom(address from, address to, uint256 value)
        public override returns(bool)
    {
        if (_msgSender() == ERC1618_MINING_ACCOUNT) {
            // This complex logic will be performed by the internal function.
            return _transferSenderIsMiningAccount(from, to, value);
        }
        else if (from == ERC1618_MINING_ACCOUNT) {
            // Only the Mining Account is permitted to spend ("unlock") its tokens
            revert ERC1618DeveloperMustUnlock();
        }
        else if (from != address(0) && to == ERC1618_MINING_ACCOUNT) {
            // In this scenario, tokens are coming from an account other than
            // a reserved account (null address / Mining Account) to the Lock
            // Account.
            //
            // Although this may never be economical for the end user, it is
            // also permitted.  The only intention on not gating (and thus
            // permitting) this logic is in case this new fungible mining token
            // standard has an unexpected issue that could cause the Mining
            // Supply to underflow as a result of unlocking supply.
            _lock(from, value);
            return true;
        }

        // Else: both the from and to address are NOT the Mining Account.  This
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

// TODO: create a function "is permitable contract"(from, to) public returns(bool)
// --> public because the UI can check whether or not doing an approval is
// necessary?
//
// Also function that tells us the list of permittable spenders?
//
// Implements TODOs listed here, and it can be overridden by the contract that
// inherits this abstract :)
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

    function transferAllFrom(address from, address to)
        public override returns(bool)
    {
        return transferFrom(from, to, _balances[from]);
    }

//    /**
//     * @dev the packed version of of {IERC1618-approve}.  There is no need to
//     * call a separate _unpacked{function} because there is already an internal
//     * function for this.
//     *
//     * Non-packed:
//     *      address `from`
//     *
//     * Packed:
//     *      address `to`        --> address(uint160(packed >> 96))
//     *      uint96 `value`      --> uint96(packed)
//     */
// TODO: Johnathan, do you have an easy way to pack?  like is there a front end version
// of abi.encodePacked ? (the one that doesn't 0-pad the beginning of all variables.)
//    function transferFrom(address from, uint256 packed) public override returns(bool) {
//// TODO: test case to determine if this saves any gas compared to transfer(to, value);
//        if (_msgSender() == ERC1618_MINING_ACCOUNT) {
//            // This complex logic will be performed by the internal function.
//            return _transferSenderIsMiningAccount(
//                ERC1618_MINING_ACCOUNT, address(uint160(packed >> 96)), uint96(packed));
//        }
//        else if (from == ERC1618_MINING_ACCOUNT) {
//            // Only the Mining Account is permitted to spend ("unlock") its tokens
//            revert ERC1618DeveloperMustUnlock();
//        }
//        else if (from != address(0) && address(uint160(packed >> 96)) == ERC1618_MINING_ACCOUNT) {
//            // In this scenario, tokens are coming from an account other than
//            // a reserved account (null address / Mining Account) to the Lock
//            // Account.
//            //
//            // Although this may never be economical for the end user, it is
//            // also permitted.  The only intention on not gating (and thus
//            // permitting) this logic is in case this new fungible mining token
//            // standard has an unexpected issue that could cause the Mining
//            // Supply to underflow as a result of unlocking supply.
//            _lock(from, uint96(packed));
//            return true;
//        }
//
//        // Else: both the from and to address are NOT the Mining Account.  This
//        // functionality is permitted by all users, and the transfer procedure
//        // can proceed :)
//
//// TODO: copy 'TODO: SECURITY!!!' and 'TODO: NOTE:' functionality from the non-
//// packed {transferFrom} and paste it here.
//
//        _spendAllowance(from, _msgSender(), uint96(packed));
//        // NOTE: _transfer prevents specifying the null address as the sender
//        // and/or receiver.
//        _transfer(from, address(uint160(packed >> 96)), uint96(packed));
//        return true;
//    }

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    function _transferSenderIsMiningAccount(address from, address to, uint256 value) internal returns(bool) {
        // See full security, transaction, and accounting rules here:
        // https://docs.google.com/spreadsheets/d/1dG0mKwubzsVSVx-wW4ZJ_jbwBcmtqDhqVU3JBaJSlD4/edit?usp=sharing

        // Not allowed to lock/unlock with the null address.  Both {_lock} and
        // {_unlock} already manage this restriction.

        if (from != ERC1618_MINING_ACCOUNT && to == ERC1618_MINING_ACCOUNT) {
            _lock(from, value);
        }
        else if (from == ERC1618_MINING_ACCOUNT && to != ERC1618_MINING_ACCOUNT) {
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
     * @dev Creates a `value` amount of tokens and assigns them to `account`, by transferring it from NULL_ACCOUNT.
     * @dev Creates a `value` amount of tokens and assigns them to `account`, by transferring it from address(0).
     * Relies on the `_update` mechanism
     *
     * Emits a {Transfer} event with `from` set to the zero address.
     *
     * NOTE: This function is not virtual, {_update} should be overridden instead.
     */
    function _mint(address account, uint256 value) internal notToSystem(account) {
        _update(address(0), account, value);
    }

    /**
     * @dev Destroys a `value` amount of tokens from `account`, lowering the normal supply without
     * accounting for how much was destroyed.
     *
     * Emits a {Transfer} event with `to` set to the zero address.
     */
    function _burn(address account, uint256 value) internal notToSystem(account) {
        _update(account, address(0), value);
    }

    /**
     * @dev moves value from the normal supply to the mining supply.  The Lock
     * Account has access to call this function by calling ERC1618.transfer() or
     * ERC1618.transferFrom().
     */
    function _lock(address from, uint256 value) internal notFromSystem(from) {
        // There is an important limit to how much can be locked (sent to the
        // mining rigs) per functional transaction.  If the development goal is
        // REALLY to lock up more within the same transaction, call this
        // function twice in your implementation.
        if (maxMining() < value) {
            revert ERC1618MaxMiningOverflow();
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
            // Overflow not possible: value <= fromBalance <= normalSupply.
            _balances[from] = fromBalance - value;
            s.normal -= value;

            // Overflow not possible: balance + value is at most the sum of all
            // supply variables, which we know fits into a uint80 + 6 bits of
            // allowed overage.  Furthermore, `to` is the lockAccount -- its
            // balance is stored in the supply.
            s.mining += value;

            // Since the locked account is directly within SupplyAccounting, we
            // do not modify _balances[ERC1618_MINING_ACCOUNT];
            // _balances[ERC1618_MINING_ACCOUNT] += value;
        }

        // FINALLY: save and log data updates
        _saveSupply(s);
        emit Transfer(from, ERC1618_MINING_ACCOUNT, value);
    }

    /**
     * @dev moves value from the mining supply to the normal supply.  The Lock
     * Account has access to call this function by calling ERC1618.transfer() or
     * ERC1618.transferFrom().
     */
    function _unlock(address to, uint256 value) internal notToSystem(to) {
        // Cannot unlock more than the permissible amount that can be locked.
        if (maxMining() < value) {
            revert ERC1618MaxMiningOverflow();
        }

        // STEP 1: check that account balances are sufficient.
        SupplyAccounting memory s = supply();

        if (s.mining < value) {
            revert ERC1618MiningSupplyInsufficient();
        }

        // STEP 2: transact and adjust accounting
        unchecked {
            // Overflow not possible: balance + value is at most the normalSupply, which we know fits into a uint256 and
            // uint80 + 5 bits allowed overage.
            _balances[to] += value;
            s.mining -= value;
            s.normal += value;
            // Since the locked account is directly within Supply Accounting, we
            // will save gas by not directly modifying _balances[MINING_ACCOUNT]
        }

        // FINALLY: save and log data updates
        _saveSupply(s);
        emit Transfer(ERC1618_MINING_ACCOUNT, to, value);
    }

    /**
     * @dev increases the exiled supply, and optionally removes value from the
     * normal supply.  This is like a {_burn} except the amount is still stored
     * in the supply accounting.  This is also like a {_mint} except the supply
     * remains accounted for in its exiled state.
     *
     * NOTE: exile restrictions require that the `account` is not the
     * Mining Account nor the Exiled Account.  If the desire is to "exile" from
     * the lock account to the exiled supply, then the developer wants to use
     * the function {_lockExile}.
     *
     * Also, it is acceptable to exile from the null `account`.  In these
     * situations, the Exiled Supply is only increasing to reserve the tokens to
     * be (possibly) minted in the future.
     *
     * @param account is any account but the Mining Account and Exiled Account.
     */
    function _exile(address account, uint256 value) internal {
        // STEP 1: account transaction restrictions
        if (account == ERC1618_EXILED_ACCOUNT || account == ERC1618_MINING_ACCOUNT) {
            revert ERC1618InvalidSender(account);
        }

        // STEP 2: check that account balances are sufficient.
        uint256 accountBalance;
        // NOTE: if the account is the address(0), then we are minting a new
        // supply into the Exiled Account, such as with Genius inflation.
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
            // Overflow not possible: value <= accountBalance <= geniusSupply.
        if (account != NULL_ACCOUNT) {
            // Overflow not possible: value <= accountBalance <= normalSupply.
            unchecked {
                _balances[account] = accountBalance - value;
                s.normal -= value;
                s.exiled += value;
            }
        }
        else {
            // This is the same as minting, except tokens are minted into the
            // exiled supply instead of the normal supply.  Therefore, an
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
// TODO:
// maybe the exile address is something like...
// 0x17e00000... or 0x11e 00000 ?  Use this account so that people know it was
// exiled and not burned...
//
// But market cap things will show this as the "biggest holder" and people will
// get confused -.-   ...and if they don't use this function's normalSupply, and
// they determine the normal supply by ............ ok cool.
//
// LOOK INTO "MAX SUPPLY"!  That's the fully diluted, right?  Don't we want the
// market cap to be as close to the fully diluted market value as possible...?
        emit Transfer(account, ERC1618_EXILED_ACCOUNT, value);
    }

// TODO: consider renaming "locked" to "mining" everywhere.  This keeps the
// implementation language consistent.

    /**
     * @dev moves supply from the mining supply to the exiled supply.
     */
// TODO: consider naming this exileLocked ? (verb + object form)  Or is it better to name the function
// with _{account1}{account2}, where account 1 is the source account of the tokens, and account 2 is the
// destination of the tokens.
// TODO: rename all "lock" to "mining".  Just makes good sense that we need right now!
    function _lockExiled(uint256 value) internal {
        // STEP 1: check that account balances are sufficient.
        SupplyAccounting memory s = supply();
        if (s.mining < value) {
            revert ERC1618InsufficientBalance(ERC1618_MINING_ACCOUNT, s.mining, value);
        }

        // STEP 2: transact and adjust accounting
        unchecked {
            s.mining -= value;
            s.exiled += value;
        }

        // FINALLY: save and log data updates
        // NOTE: we will not _checkOverflow(s) because any other overflow here
        // is not possible.  It's not possible because no new supply is being
        // introduced.
        _saveSupply(s);
        emit Transfer(ERC1618_MINING_ACCOUNT, ERC1618_EXILED_ACCOUNT, value);
    }

    /**
     * @dev moves supply from the exiled supply to the normal supply.
     */
    function _admit(address to, uint256 value) internal notToSystem(to) {
        // STEP 1: check that account balances are sufficient.
        SupplyAccounting memory s = supply();
        if (s.exiled < value) {
            revert ERC1618ExiledSupplyInsufficient();
        }

        // STEP 2: transact and adjust accounting
        unchecked {
            _balances[to] += value;
            s.exiled -= value;
            s.normal += value;
        }

        // FINALLY: save and log data updates
        // NOTE: we will not _checkOverflow(s) because any other overflow here
        // is not possible.  It's not possible because no new supply is being
        // introduced.
        _saveSupply(s);
        emit Transfer(ERC1618_EXILED_ACCOUNT, to, value);
    }

// TODO: do we need a _batchSingle ?
//    function _batchSingle(AccountingEntry memory entry, TransferEvent

    function _batch(AccountingEntry memory entry, TransferEvent memory t)
        internal
    {
        SupplyAccounting memory s = supply();
        // Overflow check required -- 2^88 * 3 > 256 bits
        if (entry.normal + entry.mining + entry.exiled != 0) {
            revert ERC1618EntryNotBalanced();
        }

        // STEP 1: handle the 'normal' supply change
        if (entry.normal != 0) {
            if (entry.account == address(0) || entry.account == MINING_ACCOUNT ||
                entry.account == EXILED_ACCOUNT)
            {
                revert ERC1618EntryNormalRequiresAccount();
            }

            uint256 amount = _positive(entry.normal);
            if (entry.normal < 0) {
                // Overflow check required on balances
                _balances[entry.account] -= amount;
                unchecked {
                    s.normal -= amount;
                }
            }

            // Else: entry.normal != 0 was already handled in the prior scope
            else {
                // Overflow check required on balances
// TODO: research!  I do not believe it is possible to overflow when adding supply
// to an account's balance.  This also needs to be researched for the other {_batch}
// function which accepts array parameters.
                _balances[entry.account] += amount;
                unchecked {
                    s.normal += amount;
                }
            }
        }

        // STEP 2: handle the 'mining' and 'exiled' supply change
        // Overflow check on the Mining and Exiled Supply will be done with the
        // ERC1618 internal function.
        unchecked {
            if (entry.mining != 0) {
                s.mining += _positive(entry.mining);
            }

            if (entry.exiled != 0) {
                s.exiled += _positive(entry.exiled);
            }
        }

        // STEP 3: send out the (optional) Transfer Event
// TODO: at this point, since it is just 1 parameter, we may as well just pass
// the `to`, `from`, and `value` straight to the function instead of wrapping it
// with the TransferEvent struct.
        if (t.value != 0) {
            emit Transfer(t.from, t.to, t.value);
        }

        // FINALLY: check overflow and save supply accounts
        _checkOverflow(s);
        _saveSupply(s);
    }

    /**
     * @dev adjusts all supply accounts with values specified in the Accounting
     * Entry data structure.  If multiple accounts are used, then multiple array
     * elements should be used--one account per array element.
     *
     * NOTE: the length of the journal does not need to match the array length
     * of `t`.
     */
// TODO: inspect code -- are we still even using TransferEvent from the function
// that calls this?  Or is the calling function implementing its own Transfer?
    function _batch(AccountingEntry[] memory journal, TransferEvent[] memory t)
        internal
    {
// TODO: need unit tests :(
        SupplyAccounting memory s = supply();

        if (journal.length == 0) {
            return;
        }

        uint256 i;
        do {
            AccountingEntry memory j = journal[i];

            // STEP 1: ensure that the journal entry is balanced!
            // Overflow check required -- 2^88 * 3 > 256 bits!
            if (j.normal + j.mining + j.exiled != 0) {
// TODO: ^-- will this condition throw an overflow if each value == 2^87 ?
// I'm expecting that it will... if not, we gotta catch this!  Also, if it does
// not catch an overflow, then the implementation (below) will be required to check
// for overflow when supply accounting math is done (look at the `s` variable)
                revert ERC1618EntryNotBalanced();
            }

            // An account balance must be updated...
            // WARNING: The developer must not specify the locked account,
            // null account, nor the exiled account!
            if (j.normal != 0) {
// TODO : the null account is not always the zero address -- REVIEW
                if (j.account == address(0) || j.account == ERC1618_MINING_ACCOUNT ||
                    j.account == ERC1618_EXILED_ACCOUNT)
                {
                    revert ERC1618EntryNormalRequiresAccount();
                }

                uint256 amount = _positive(j.normal);
                // Overflow check on Normal Supply will be done with the ERC1618
                // internal function.
                if (j.normal < 0) {
                    // Overflow check required on balances
                    _balances[j.account] -= amount;
                    unchecked {
                        s.normal -= amount;
                    }
                }

                // Else: entry.normal != 0 was handled in the prior scope
                else {
                    // Overflow check required on balances
                    _balances[j.account] += amount;
                    unchecked {
                        s.normal += amount;
                    }
                }
            }

            // Overflow check on the Mining and Exiled Supply will be done with
            // the ERC1618 internal function.
            // TODO -- review these and add in full functionality
            // If abs(j.mining) or abs(j.exiled) is >= 2**87, below will overflow
            // TODO -- REVIEW -- these will increase value even when negative
            unchecked {
                if (j.mining != 0) {
                    s.mining += _positive(j.mining);
                }

                if (j.exiled != 0) {
                    s.exiled += _positive(j.exiled);
                }
            }

            // NOTE: journal[i].none only used to check that the accounting is
            // balanced.  Its value does not adjust any supply account.  If part
            // of the batched accounting involves sending tokens from one
            // account to another, we can avoid multiple CCCs by temporarily
            // transferring coins in and out of the NULL account :)

            // TODO: ^-- test that this is better than simply calling Transfer
            // multiple times.  I think it'll be good because we avoid more than
            // 1 CCC (~2600 gas, each) at the expense of emitting another
            // Transfer log.
            unchecked { ++i; }
        } while(i < journal.length);

        if (t.length > 0) {
            i = 0;
            do {
                emit Transfer(t[i].from, t[i].to, t[i].value);
                unchecked { ++i; }
            } while(i < t.length);
        }

        _checkOverflow(s);
        _saveSupply(s);
    }

    function _positive(int88 number) internal pure returns(uint256 converted) {
        unchecked {
            if (number < 0) {
                converted = uint256(int(number * -1));
            }
            else {
                converted = uint256(int(number));
            }
        }
    }

// TODO: implement a batchTxFrom
//    function batchTransferFrom(BatchTxFrom[] calldata txs)
//        external virtual returns(bool[] memory success)
//    {
//// TODO: does this need to be non-reentrant? ;x
//    }

    /**
     * @dev Batches a bunch of Genius transfers for use between smart contracts
     * that intimately work with this contract and have safe, privileged access.
     * This saves the calling contract from doing multiple Cross-Contract Calls
     * to conduct business.
     */
    function _batchTxFrom(BatchTxFrom[] calldata txs)
        internal virtual returns(bool)
    {
// TODO: can this be more "lean and mean" since we are trusting the sources?
// for example, do we allow the privileged contract to specify ANY destination
// that they want?
        uint256 i;
        do {
// TODO: if any of these revert because there is not enough allowance, we should
// simply skip that transaction.  Therefore, we may want to return an array of
// boolean to the calling contract/EOA -- this way, the contract will not fail
// and lose gas, but instead, the contract must implement a way to handle the
// accounts that did not have balances transferred.
            _update(txs[i].from, txs[i].to, txs[i].amount);
            // TODO: This looks like an infinite loop
            unchecked { ++i; }
        } while(i < txs.length);

        return true;
    }

// TODO: only implement if this is useful for Genius / Miners / Calendar, etc
//    function _entry(AccountingEntry memory entry) internal {
//    }

    /**
     * @dev moves value from the mining supply in the amounts of `valueA` to the
     * exiled supply and `valueB` to the normal supply.
     * @param to may not be a system account
     * @param valueA is the amount that will go to Exile
     * @param valueB is the amount that will go to the user's account
     */
// TODO: it is more appropriate to implement this function within the contract that
// implements this abstract!  And rename to _lockedNormalExiled
    function _lockExiledAndNormal(address to, uint256 valueA, uint256 valueB)
        internal notToSystem(to)
    {
        // STEP 1: check that account balances are sufficient.
        SupplyAccounting memory s = supply();
        if (s.mining < valueA + valueB) {
            revert ERC1618MiningSupplyInsufficient();
        }

        // STEP 2: transact and adjust accounting
        unchecked {
            s.mining -= valueA + valueB;
            s.exiled += valueA;
            s.normal += valueB;
            _balances[to] += valueB;
        }

        // FINALLY: save and log data updates
        // NOTE: we will not _checkOverflow(s) because any other overflow here
        // is not possible.  It's not possible because no new supply is being
        // introduced.
        _saveSupply(s);
        emit Transfer(ERC1618_MINING_ACCOUNT, ERC1618_EXILED_ACCOUNT, valueA);
        emit Transfer(ERC1618_MINING_ACCOUNT, to, valueB);
    }

// TODO: remove? develop?  does not appear to be used...
// TODO: will also need to remove ERC1618Accounting :(
//
//    /**
//     * @dev batches accounting to do complex accounting in 1 function call.
//     * NOTE: This does not emit an event log!  You must implement this yourself
//     * based on the context of the transactions.
//     */
//    function _batch(ERC1618Accounting memory journal) internal {
//        // STEP 1: enforce that the journal is balanced
//        if (journal.normal + journal.mining + journal.exiled != 0) {
//            revert ERC1618AccountingNotBalanced();
//        }
//
//        // STEP 2: adjust batched journal
//        SupplyAccounting memory s = supply();
//        unchecked {
//            // Need to cast s.normal to int256 so that addition can happen with
//            // signed variables.
//            // TODO: try removing int256 -- must we use it?
//            s.normal = uint256(int256(s.normal) + journal.normal);
//            s.mining = uint256(int256(s.normal) + journal.mining);
//            s.exiled = uint256(int256(s.normal) + journal.exiled);
//        }
//
//        _checkOverflow(s);
//        _saveSupply(s);
//    }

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
        // NOTE: the System Account gates are handled within the internal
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
// TODO: integrate the Exiled Supply
    function _approve(address owner, address spender, uint256 value, bool emitEvent) internal virtual {
        if (owner == address(0)) {
            revert ERC1618InvalidApprover(owner);
        }

        if (spender == address(0)) {
            revert ERC1618InvalidSpender(owner);
        }

        // NOTE: specifying the owner account as the Mining Account is invalid
        // because it is unnecessary.  Besides, why would a developer ever
        // need to do this?  They can skip the step.
        //
        // Inform the developer that this step is not necessary for ERC1618
        if (owner == ERC1618_MINING_ACCOUNT || spender == ERC1618_MINING_ACCOUNT) {
            revert ERC1618MiningAccountApprovalUnnecessary();
        }

        if (owner == ERC1618_EXILED_ACCOUNT || spender == ERC1618_EXILED_ACCOUNT) {
            revert ERC1618ExiledAccountApprovalUnnecessary();
        }

        // Since the "unlimited" allowance for packed functions is the maximum
        // of uint96, if the allowance is set to the max of uint96, it will be
        // considered to be the max of uint256.
// TODO: since we likely will NOT use packed functions anymore, this condition
// and its code can be removed if we decide not to use the packed functions.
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
     * spender account is the null address or Mining Account.
     *
     * Does not emit an {Approval} event.
     */
// TODO: integrate the Exiled Supply
    function _spendAllowance(address owner, address spender, uint256 value) internal virtual {
        // Since contract developers can use this contract, the 'internal'
        // function visibility can be a problem and introduce bugs for the
        // developer.  Recommendation to OpenZeppelin: change the visibility to
        // 'private' (non-virtual) or check here to ensure the owner and spender
        // are both not special accounts such as the Null Address or the Lock
        // Account.
        if (
            owner == address(0) ||
            owner == ERC1618_MINING_ACCOUNT ||
            owner == ERC1618_EXILED_ACCOUNT
        ) {
            revert ERC1618InvalidOwner(owner);
        }

        if (
            spender == address(0) ||
            spender == ERC1618_MINING_ACCOUNT ||
            spender == ERC1618_EXILED_ACCOUNT
        ) {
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
     *
     * Use "_transfer" when you want to gate sending to/from ALL system accounts.
     * Use "_update" when you want to gate only the MINING account
     *
     */
// TODO: integrate the Exiled Supply
    function _update(address from, address to, uint256 value) internal virtual {
// TODO: gas optimization
// When doing a batch transfer, the 'from' account only needs to be deducted once.  Therefore, to save
// gas, the batchTx should not use {_update}, or perhaps a different _update implementation can be used
// that only accepts parameters (address to, uint256 value) ?

// TODO: shouldn't 'update' handle the mining account?
        if (from == ERC1618_MINING_ACCOUNT || to == ERC1618_MINING_ACCOUNT) {
// TODO: ...another solution is to just unlock that shiz here :D
            revert ERC1618DeveloperMustUnlock();
        }

        if (from == address(0)) {
            SupplyAccounting memory s = supply();
            // Overflow check required: The rest of the code assumes that the Normal supply never overflows
            s.normal += value;
            _checkOverflow(s);
            _saveSupply(s);
        }
        else {
            uint256 fromBalance = _balances[from];

            if (fromBalance < value) {
                revert ERC1618InsufficientBalance(from, fromBalance, value);
            }
            unchecked {
                // Overflow not possible: value <= fromBalance <= normalSupply.
                _balances[from] = fromBalance - value;
            }
        }

        if (to == address(0)) {
            SupplyAccounting memory s = supply();
            unchecked {
                // Overflow not possible: value <= normalSupply or value <= fromBalance <= normalSupply.
                s.normal -= value;
            }
            // _saveSupply handle proper storage of the supply accounts
            _saveSupply(s);
        }
        else {
            unchecked {
                // Overflow not possible: balance + value is at most normalSupply, which we know fits into a uint256.
                _balances[to] += value;
            }
        }

        emit Transfer(from, to, value);
    }

    /**
     * @notice Saves the supply accounting details by packing them into a single
     * storage slot.  The math is not checked, so if the supply must be checked
     * for overflow, use {_checkOverflow}.
     *
     * @dev This function packs the `genius`, `mining`, and `exiled` supply
     * values into the `_encapsulatedSupply` storage slot.  Each value is
     * truncated to fit into its allocated space within the 256-bit storage
     * slot.
     *
     * @param s The supply accounting details to be saved
     */
    function _saveSupply(SupplyAccounting memory s) internal {
        // Extract the first 85 bits of each value
        // Pack the bits into _encapsulatedSupply
// TODO: probably must better to use (supply & mask) << placement
        unchecked {
            _encapsulatedSupply = (s.normal & ((1 << 85) - 1))
                | ((s.mining & ((1 << 85) - 1)) << 85)
                | ((s.exiled & ((1 << 86) - 1)) << 170);
        }
    }



    /***************************************************************************
     *
     *
     * PRIVATE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev calculates the `overage` bits from the supply accounts
     */
    function _overageBits(SupplyAccounting memory s) private pure
        returns(uint16 overage)
    {
// TODO: needs test cases
        // Check if any account overflows its overage bit size
        if (
            s.genius > MAX_GENIUS_SUPPLY ||
            s.mining > MAX_MINING_SUPPLY ||
            s.exiled > MAX_EXILED_SUPPLY
        ) {
            revert ERC1618Overflow();
        }

        // STEP 1: is Genius supply over the max?
        if (s.genius > MAX_SUPPLY_BITS) {
            // PART A: get the bits for the amount over
            // PART B: zero all bits above 5 bits.
            // PART C: put the bits into position 1-5 of overage
            // NOTE: 2^5 - 1 = 31 (OVERAGE_MASK_GENIUS)
// TODO: check that OVERAGE_MASK_GENIUS is the same as 0x001f
// TODO: also check that these order of operations is the same as (s.genius >> 80) & OVERAGE_MASK_GENIUS
// If it's the same as s.genius >> 80 & OVERAGE_MASK_GENIUS, then don't use the extra parenthesis...
// instead: LEARN THIS!!!!! :)
            overage |=
                uint16((s.genius >> OVERAGE_BITS) & OVERAGE_MASK_GENIUS);
        }

        // STEP 2: is Mining supply over the max?
        if (s.mining > MAX_SUPPLY_BITS) {
            // NOTE: shift 5 bits to the left so bits are in positions 6-10
// TODO: do these operations (and the like) benefit by being unchecked{} ?
// TODO: check that OVERAGE_MASK_GENIUS is the same as 0x001f
            overage |=
                uint16(((s.mining >> OVERAGE_BITS) & OVERAGE_MASK_GENIUS) << OVERAGE_BITS_POSITION_MINING);
        }

        // STEP 3: is Exiled over the max?
        if (s.exiled > MAX_SUPPLY_BITS) {
            // NOTE: 2^6 - 1 = 63
            // Shift 10 bits to the left so bits are in positions 11-16
// TODO: check that 0x3f is the same as 0x003f (63)
// TODO: order of ops
            overage |=
                uint16(((s.exiled >> OVERAGE_BITS) & OVERAGE_MASK_MINING) << OVERAGE_BITS_POSITION_EXILED);
        }
    }

    // TODO -- Review if this is still needed, having changed supply to use full encapsulation
    /**
     * @dev The combined supplies cannot be greater than the maximum exiled
     * supply.  Ultimately, this prevents the Total supply from ever overflowing
     * its 85-bit limit.
     */
// TODO: rename to something more descriptive... _checkSupplyOverflow?
    function _checkOverflow(SupplyAccounting memory s) internal pure {
        if (
            MAX_EXILED_SUPPLY <
            s.normal + s.mining + s.exiled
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
     * Use "_transfer" when you want to gate sending to/from ALL system accounts.
     * Use "_update" when you want to gate only the MINING account
     *
     * NOTE: This function is not virtual, {_update} should be overridden instead.
     */
// TODO: integrate the Exiled Supply ?  Depends on dev discussion
    function _transfer(address from, address to, uint256 value) internal {
        // NOTE: from OpenZeppelin's ERC20 standard, this function was changed
        // to private (from internal) so that any transfers must go through the
        // non-private functions, where they are prevented from using the Mining
        // Account.  If you wish to change this function back to internal, then
        // you should add the Mining Account checks, commented below.
        //
        // Otherwise, the ERC1618 contract will have to be mistaken to call this
        // internal function to do a transfer to/from the Mining Account.
        //
        // Instead of using this function directly, the developer should have
        // the ERC1618 contract use the {_lock} and {_unlock} functions.

        // if (from == address(0) || from == ERC1618_MINING_ACCOUNT || from == ERC1618_EXILED_ACCOUNT) {
        if (from == address(0) || from == ERC1618_EXILED_ACCOUNT) {
            revert ERC1618InvalidSender(from);
        }

        // if (to == address(0) || to == ERC1618_MINING_ACCOUNT || to == ERC1618_EXILED_ACCOUNT) {
        if (to == address(0) || to == ERC1618_EXILED_ACCOUNT) {
            revert ERC1618InvalidReceiver(to);
        }
        _update(from, to, value);
    }
}
