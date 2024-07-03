// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "../Vault.sol";

/*******************************************************************************
 *
 * Genius Contract Name Here
 *
 * Explanation of the purpose of this contract.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE ERRORS SPECIFIC TO THIS CONTRACT
 *
 * Only put errors here if there is a reason to not show these errors to the
 * public, such as Migration errors or errors that specifically refer to Genius
 * "version 1" or "version 2".  Genius v1 errors will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE INTERFACES SPECIFIC TO THIS CONTRACT
 *
 * Only put interfaces here if there's a reason to not show the interface data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE CONSTANTS SPECIFIC TO THIS CONTRACT
 *
 * Only put constants here if there's a reason to not show the constant data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract MockVault is Vault {
    /***************************************************************************
     *
     * Contract Construction: will always go at the top of the contract!
     *
     * Remove this comment block.  It is not necessary :)
     *
     **************************************************************************/

    constructor(uint256 nativeTokenRate) payable Vault(nativeTokenRate) {
       // Set version 1 contracts (if applicable)

       // Set version 2 contracts
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.

    /***************************************************************************
     *
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * Storage Data Structures
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * Memory Data Structures
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     * LEGACY
     * GENIUS V1 STATE DATA
     * --> These will all be deprecated
     *
     * TODO: delete this line after reading this: if there is no Genius v1 state
     * data, such as with brand new contracts or Genius v2-only contracts, then
     * this comment block is useless and should be removed entirely.
     *
     * The purpose of this coding section is to help with converting the Genius v1
     * contract to a Genius v2 contract.  We should organize the code so that we are
     * completely aware of which state data will *only* remain as Genius v1.  Once
     * we are done with the contract, all state variables under this section can be
     * removed to lessen the contract byte size.
     *
     **************************************************************************/

    /***************************************************************************
     *
     * PUBLIC ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Data that appears in both Genius v1 and v2

    // Genius v1

    // Genius v2

    /***************************************************************************
     *
     * INTERNAL ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Data that appears in both Genius v1 and v2

    // Genius v1

    // Genius v2

    /***************************************************************************
     *
     * PRIVATE STATE DATA -- Abstract Contracts ONLY!!!
     *
     * For abstract contracts, the private members will be within their very own
     * section.  If this contract is not abstract, do not implement private
     * members, and remove this comment block!
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT-PRIVILEGED EXTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * EXTERNAL VIEWS only for the UI (not internal, not public)
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    function v2CalendarMock() external view returns (address) {
        return address(_v2calendar);
    }

    function pauseCreditIssuanceMock(address token) external {
        _pauseCreditIssuance(token);
    }

    /**
     * @notice Updates the CreditAccountingStorage for a given address.
     * @param collateral The address of the collateral.
     * @param creditAccount The CreditAccountingStorage struct.
     */
    function updateCreditAccountingMock(
        address collateral,
        CreditAccountingStorage memory creditAccount
    ) external {
        creditAccounting[collateral] = creditAccount;
    }

    /**
     * @dev Handles all logic necessary for processing refunds; the accounting
     * and the remittance.
     * @param owner is the account that is the beneficiary (owner) of the refund
     * @param send is true when the refund will be sent to the owner
     * @return amount of the refund
     */
    function processRefundMock(address owner, bool send) external returns(uint88) {
        return _processRefund(owner, send);
    }

    function updateRefundMock(address user, RefundStorage calldata refundStorage) external {
        refund[user] = refundStorage;
    }

    function cacheRefundAccountingMock() external view returns(RefundAccounting memory ra)  {
        return _cacheRefundAccounting();
    }

    function saveRefundAccountingMock(RefundAccounting memory ra) external {
        _saveRefundAccounting(ra);
    }

    /**
     * @notice PUBLIC FACING
     * @param token contract's address
     * @return rate current issue rate
     */
    function issueRateMock(
        CreditAccountingStorage memory ca,
        CreditRateStorage memory col,
        IVaultPublic.TotalCreditStorage memory tc,
        address token
    ) external view returns(uint256 rate) {
        return _issueRate(ca, col, tc, token);
    }

    /**
     * @notice Updates the total credit storage
     * @param newTotalCredit The new total credit storage values
     */
    function updateTotalCreditMock(IVaultPublic.TotalCreditStorage memory newTotalCredit) external {
        totalCredit = newTotalCredit;
    }


    function geniusMaxSupplyMock() external view returns(uint256 maxSupply) {
        return _geniusMaxSupply();
    }

    function pumpIssueRateMock(
        uint256 currentRate,
        uint256 genius
    ) external view returns(uint256 newRate) {
        return _pumpIssueRate(currentRate, genius);
    }

    /**
     * @dev implemented to prevent stack-too-deep :)
     */
    function emitNewRedeemRateMock(address token, uint256 rate) external {
        _emitNewRedeemRate(token, rate);
    }

    /**
     * @dev implemented to prevent stack-too-deep :)
     */
    function emitMiningCreditClearMock(
        PackedClearGeniusCredit calldata param,
        IVaultPublic.MinerCreditStorage memory mc,
// TODO: gas optimization
// Since these are already packed/truncated later, let's just do that here?  If
// we can defeat the Stack Too Deep...
        uint256 collateralReturned,
        uint256 premium,
        uint256 netGeniusCredit
    ) external {
        _emitMiningCreditClear(
            param,
            mc,
            collateralReturned,
            premium,
            netGeniusCredit);
    }


    /**
     * @notice This is only internal so that the constructor can work with this
     * function and get around the extra gas and limitations :)
     *
     * @dev The Initial Issue Rate for any ERC20 asset can be calculated as:
     *
     * Init Rate = FLOOR(GENI price in USD / TOKEN price in USD
     *      * GENIUS_PRECISION * VAULT_PRECISION, 1)
     */
    function beginCreditIssuanceMock(address token, uint256 initRate) external {
        _beginCreditIssuance(token, initRate);
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     * PRIVATE FUNCTIONALITY -- Abstract Contracts ONLY!!!
     *
     * For abstract contracts, the private functionality will be within their
     * very own section.  If this contract is not abstract, do not implement
     * private functions, and remove this comment block!
     *
     **************************************************************************/
}
