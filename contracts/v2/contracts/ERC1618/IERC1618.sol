// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

// TODO: why not put constants within the interface?

/**
 * @dev Interface of the ERC1618 standard as defined in the Genius Standard.
 *
 * https://geni.app
// TODO: double check that the new whitepaper is at this link
 * https://geni.to/whitepaper
 * https://geni.to/smartcontract
 * https://geni.to/upgrades
 */
interface IERC1618 {
    /**
     * @dev Emitted when `value` tokens are moved from one account (`from`) to
     * another (`to`).
     *
     * Note that `value` may be zero.
     */
    event Transfer(address indexed from, address indexed to, uint256 value);

//    /**
//     *
//     */
//    event MultiTransfer(address indexed
//
//Dev notes:
//    * indexed from (do we need to do array from?)
//    * indexed to the 'to'?  hmmmm
//    * use data0 and data1 to communicate the amounts being transferred.

    /**
     * @dev Emitted when the allowance of a `spender` for an `owner` is set by
     * a call to {approve}. `value` is the new allowance.
     */
    event Approval(address indexed owner, address indexed spender, uint256 value);

    /**
     * @dev This memory-intended structure does not store the "overage".  The
     * overage is not meant to be handled by child contracts.
     */
    struct SupplyAccounting {
        uint256 normal;
        uint256 mining;
        uint256 exiled;
    }

// TODO: discuss using AccountingEntry items as int88 or int256 :(
//
// TODO: does 2 slots versus 5 slots even help on gas?  The idea is that the
// number of accounting entries could become quite expensive if (for example) 4
// journal entries are all 256 bits instead of a smaller size.
    // 2 slots versus 5 slots
    struct AccountingEntry {
        // The account balance that will have its Genius debited/credited.  This
        // is the only EOA that has its balance mapping updated.  When we have a
        // non-null `account` value, the `normal` account's balance will be
        // adjusted.
        address account;
        int88 normal;
// TODO: the `mining` account has not been adjusted in any code, yet.  This is
// expected to happen in the functions that work with accounting while a miner
// is still in storage.
        int88 mining;
        int88 exiled;

        // When a supply from an account is burned, or a supply to an account is
        // minted, this is the debit/credit for the NULL_ACCOUNT.  Since 'null'
        // is a keyword, the property name "none" will be used :)  This property
        // (account) value will not have an affect on the accounting; it is only
        // used to ensure that the entry accounting is balanced.  Extra gas is
        // spent to ensure that the developer is doing a job well done :)  And
        // therefore, we may want to *NOT* do those extra operations when the
        // ERC1618 is no-longer in 'development' mode...
        int88 none;
    }

    // Parameters to pass to {_batch} for emitting any Transfer event logs
    struct TransferEvent {
        address from;
        address to;
        uint256 value;
    }

// TODO: discuss whether this should be uint256 or uint96
    struct BatchTx {
        address to;
        uint256 amount;
    }

    struct BatchTxFrom {
        address from;
        address to;
// TODO: discuss whether this should be uint256 or uint192
        uint256 amount;
    }

    /**
     * @dev Returns the ERC standard :)  It's the developers responsibility to
     * know what this standard is capable of! :)
     */
// TODO: is it possible that this is just a useless idea for a function? :)
    function erc() external view returns(uint16);

    /**
     * @dev Returns the name of the token.
     */
    function name() external view returns(string memory);

    /**
     * @dev Returns the symbol of the token, usually a shorter version of the
     * name.
     */
    function symbol() external view returns(string memory);

    /**
     * @dev Returns the decimals of precision for _display_ purposes.
     */
    function decimals() external pure returns(uint8);

    /**
     * @dev Returns the maximum tokens that can be locked per transaction.
     */
// TODO: consider NOT implementing/interfacing this.  It should be Genius's
// responsibility alone to manage this, NOT a standard!
    function maxMining() external pure returns(uint256);

    /**
     * @dev Returns the accounting of tokens in existence.
     */
    function supply() external view returns(SupplyAccounting memory);

    function virtualSupply() external view returns(uint256);

    function totalSupply() external view returns(uint256);

    function circulatingSupply() external view returns(uint256);

    function miningSupply() external view returns(uint256);

    /**
     * @dev ERC1618 introduced a burned supply that is recorded within its
     * accounting.  With ERC20, the "burned supply" is not accounted for, but in
     * the ERC1618 standard, the burned supply that is accounted for is called
     * the "exiled" supply.  It is accounted for because the tokens may or may
     * not enter the market via "Mining" rewards or via "Staking" rewards.
     */
    function exiledSupply() external view returns(uint256);

    /**
     * @dev The maximum amount of tokens that will ever exist in the lifetime of
     * the token.  This is analogous to the fully diluted shares in the stock
     * market.  ERC1618 introduces a "virtual" supply, and although this supply
     * is accounted for, the virtual supply is not included in the max supply
     * because it is not intended for the virtual tokens to ever enter the
     * public market.  Virtual tokens represent the ERC1618 equivalent of other
     * tokens that intimately work within the ERC1618 contract ecosystem.
     */
    function maxSupply() external view returns(uint256);

// TODO: update public docs
    /**
     * @dev The *entire* supply of Genius tokens -- includes the virtual tokens
     * as well as the supply that may be extracted by Mining.
     */
    function entireSupply() external view returns(uint88);

    /**
     * @dev Market insight views.  These are all 'external' because it is
     * intended that these functions are not used by their own contracts,
     * except for {price} since most market insight views require this for
     * their own calculations.
     *
     * @param token is the contract address for the base ERC20 token for the
     * ERC1618's market data.
     */

    /**
     * @dev Price is the market price of GENI relative to the token parameter.
     * This is also known as the "Redeem" rate, or the price floor rate.
     */
    function price(address token) external view returns(uint256);

    /**
     * @dev Market Cap
     */
    function marketcap(address token) external view returns(uint256);

    /**
     * @dev Fully-Diluted Market Cap
     */
    function fdmc(address token) external view returns(uint256);

    /**
     * @dev Total Value Locked
     */
    function tvl(address token) external view returns(uint256);

    /**
     * @dev Returns the value of tokens owned by `account`.
     */
    function balanceOf(address account) external view returns(uint256);

    /**
     * @dev Moves a `value` amount of tokens from the caller's account to `to`.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * Emits a {Transfer} event.
     */
    function transfer(address to, uint256 value) external returns(bool);
//    function transfer(uint256 packed) external returns(bool);

    /**
     * @dev Transfers the accounts entire balance.  This is useful for contracts that
     * can now save the gas expense of an additional cross-contract call when
     * a function requires an account to be emptied.  See: {transfer}
     */
// TODO: is this even necessary?  The UI should read the balance and then
// specify the entire amount.  However, this can signal that the ENTIRE
// account balance had been transferred...
    function transferAll(address to) external returns(bool);

    function batchTx(BatchTx[] calldata txs) external returns(bool);

    // TODO -- Why not build this into the standard by overriding _mintMining instead?
    /**
     * @dev Complex special accounting features.  If the developer / implementer
     * of ERC1618 overrides either of these functions, they must take caution to
     * ensure that they are only allowing the Lock Account to have access to
     * these functions.
     */
    function mintMining(uint256 value) external;

//    function burnMining(uint256 value) external;

    /**
     * @dev Returns the remaining number of tokens that `spender` will be
     * allowed to spend on behalf of `owner` through {transferFrom}. This is
     * zero by default.
     *
     * This value changes when {approve} or {transferFrom} are called.
     */
    function allowance(address owner, address spender) external view returns(uint256);

    /**
     * @dev Sets a `value` amount of tokens as the allowance of `spender` over the
     * caller's tokens.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * IMPORTANT: Beware that changing an allowance with this method brings the risk
     * that someone may use both the old and the new allowance by unfortunate
     * transaction ordering. One possible solution to mitigate this race
     * condition is to first reduce the spender's allowance to 0 and set the
     * desired value afterwards:
     * https://github.com/ethereum/EIPs/issues/20#issuecomment-263524729
     *
     * Emits an {Approval} event.
     */
    function approve(address spender, uint256 value) external returns(bool);

    /**
     * @dev Moves a `value` amount of tokens from `from` to `to` using the
     * allowance mechanism. `value` is then deducted from the caller's
     * allowance.
     *
     * Returns a boolean value indicating whether the operation succeeded.
     *
     * Emits a {Transfer} event.
     */
    function transferFrom(address from, address to, uint256 value)
        external returns(bool);
// TODO: pack it all if we save gas
//    function transferFrom(address from, uint256 packed) external returns(bool);

    /**
     * @dev Transfers the accounts entire balance.  This is useful for contracts that
     * can now save the gas expense of an additional cross-contract call when
     * a function requires an account to be emptied.  See: {transfer}
     */
    function transferAllFrom(address from, address to) external returns(bool);
}
