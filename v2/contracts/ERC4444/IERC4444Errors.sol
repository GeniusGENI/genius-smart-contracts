// SPDX-License-Identifier: MIT
pragma solidity ^0.8.4;


/**
 * @dev Standard ERC4444 Errors
 */
interface IERC4444Errors {
    /**
     * @dev Indicates an error related to the current `balance` of a `sender`. Used in transfers.
     * @param sender Address whose tokens are being transferred.
     * @param balance Current balance for the interacting account.
     * @param needed Minimum amount required to perform a transfer.
     */
    error ERC4444InsufficientBalance(address sender, uint256 balance, uint256 needed);

    /**
     * @dev Indicates a failure with the token `sender`. Used in transfers.
     * @param sender Address whose tokens are being transferred.
     */
    error ERC4444InvalidSender(address sender);

    /**
     * @dev Indicates a failure with the token `receiver`. Used in transfers.
     * @param receiver Address to which tokens are being transferred.
     */
    error ERC4444InvalidReceiver(address receiver);

    /**
     * @dev Indicates a failure with the `spender`’s `allowance`. Used in transfers.
     * @param spender Address that may be allowed to operate on tokens without being their owner.
     * @param allowance Amount of tokens a `spender` is allowed to operate with.
     * @param needed Minimum amount required to perform a transfer.
     */
    error ERC4444InsufficientAllowance(address spender, uint256 allowance, uint256 needed);

    /**
     * @dev Indicates a failure with the `approver` of a token to be approved. Used in approvals.
     * @param approver Address initiating an approval operation.
     */
    error ERC4444InvalidApprover(address approver);

    /**
     * @dev Indicates a failure with the `spender` to be approved. Used in approvals.
     * @param spender Address that may be allowed to operate on tokens without being their owner.
     */
    error ERC4444InvalidSpender(address spender);

    /**
     * @dev Indicates a failure with the `owner` to be approved for spending. Used in {_spendAllowance}.
     * @param spender Address that may be allowed to operate on tokens without being their owner.
     */
    error ERC4444InvalidOwner(address owner);

    /**
     * @dev Indicates that a null Lock Account was specified.
     */
    error ERC4444NullLockAccount();

    /**
     * @dev Indicates that the supply.total overflowed (85 bits) or the unminted
     * supply overflowed (86 bits).  Note that the supply accounts values have
     * bit sizes 85, 85, and 86 for supply accounts total, locked, and unminted,
     * respectively.
     */
    error ERC4444Overflow();

    /**
     * @dev Indicates that value specified to lock tokens went over the per-
     * transaction limit size.
     */
    error ERC4444MaxLockTxOverflow();

    /**
     * @dev Indicates that the Lock Account contract attempted to move tokens
     * from one account to another and neither of the accounts were the Lock
     * Account.  The Lock Account is not permitted to have an allowance to
     * transfer tokens between accounts other than the Lock Account.
     */
    error ERC4444TransferNotAllowed();

    error ERC4444LockAccountApprovalUnnecessary();

    error ERC4444LockedSupplyInsufficient();

    error ERC4444UnmintedSupplyInsufficient();

    error ERC4444DeveloperMustLockUnmint();

    error ERC4444DeveloperMustUnlock();
}
