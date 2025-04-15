// SPDX-License-Identifier: MIT
pragma solidity 0.8.26;

/**
 * @dev Standard ERC1618 Errors
 */
interface IERC1618Errors {
    /**
     * @dev Indicates an error related to the current `balance` of a `sender`. Used in transfers.
     * @param sender Address whose tokens are being transferred.
     * @param balance Current balance for the interacting account.
     * @param needed Minimum amount required to perform a transfer.
     */
    error ERC1618InsufficientBalance(address sender, uint256 balance, uint256 needed);

    /**
     * @dev Indicates a failure with the token `sender`. Used in transfers.
     * @param sender Address whose tokens are being transferred.
     */
    error ERC1618InvalidSender(address sender);

    /**
     * @dev Indicates a failure with the token `receiver`. Used in transfers.
     * @param receiver Address to which tokens are being transferred.
     */
    error ERC1618InvalidReceiver(address receiver);

    /**
     * @dev Indicates a failure with the `spender`’s `allowance`. Used in transfers.
     * @param spender Address that may be allowed to operate on tokens without being their owner.
     * @param allowance Amount of tokens a `spender` is allowed to operate with.
     * @param needed Minimum amount required to perform a transfer.
     */
    error ERC1618InsufficientAllowance(address spender, uint256 allowance, uint256 needed);

    /**
     * @dev Indicates a failure with the `approver` of a token to be approved. Used in approvals.
     * @param approver Address initiating an approval operation.
     */
    error ERC1618InvalidApprover(address approver);

    /**
     * @dev Indicates a failure with the `spender` to be approved. Used in approvals.
     * @param spender Address that may be allowed to operate on tokens without being their owner.
     */
    error ERC1618InvalidSpender(address spender);

    /**
     * @dev Indicates a failure with the `owner` to be approved for spending. Used in {_spendAllowance}.
     * @param owner Address that is not allowed to operate on tokens without being their owner.
     */
    error ERC1618InvalidOwner(address owner);

    /**
     * @dev Indicates that the supply.normal overflowed (85 bits) or the unminted
     * supply overflowed (86 bits).  Note that the supply accounts values have
     * bit sizes 85, 85, and 86 for supply accounts normal, mining, and exiled,
     * respectively.
     */
    error ERC1618Overflow();

    /**
     * @dev Indicates that value specified to lock tokens went over the per-
     * transaction limit size.
     */
    error ERC1618MaxMiningOverflow();

    /**
     * @dev Indicates that the Lock Account contract attempted to move tokens
     * from one account to another and neither of the accounts were the Lock
     * Account.  The Lock Account is not permitted to have an allowance to
     * transfer tokens between accounts other than the Lock Account.
     */
    error ERC1618TransferNotAllowed();

    error ERC1618MiningAccountApprovalUnnecessary();

    error ERC1618ExiledAccountApprovalUnnecessary();

    error ERC1618MiningSupplyInsufficient();

    error ERC1618ExiledSupplyInsufficient();

    error ERC1618DeveloperMustUnlock();

    error ERC1618MustUseMiningAccount();

    /**
     * @dev Batched accounting must be balanced.  If it will not be balanced,
     * then the developer will need to use other functions besides the batch
     * accounting function, such as _mint or _burn.
     */
    error ERC1618EntryNotBalanced();

    // With Batched accounting, when the Normal Supply will be modified, an
    // account must be specified the debit or credit its balance.
    error ERC1618EntryGeniusRequiresAccount();

    /**
     * @dev Feature not implemented but required.
     */
    error ERC1618NotImplemented();


    /**
     * @dev Error raised during constructor when invalid arguments are sent for system addresses.
     */
    error ERC1618InvalidSystemAddress();


    error ERC1618EntryNormalRequiresAccount();
}
