// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;

import "../Miners.sol";

// @Dev in order to deploy this, you may have to use viaIR: true in hardhat settings

/*******************************************************************************
 *
 * MockMiners
 *
 * This contract is a mock implementation of the Miners contract for testing purposes.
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

enum MinerStateFlags {
    Era,           // Bit 0: ERA state
    Exodus,        // Bit 1: EXODUS state
    Reserved,      // Bit 2: Flag marking to allow access to reserved data
    LemClaim,      // Bit 3: LEM claim
    NoTx,          // Bit 4: Flag marking "do not transfer"
    RuAccess,      // Bit 5: Flag marking to allow Registered User access
    Auction,       // Bit 6: Auction state
    Guaranteed     // Bit 7: Guaranteed state
}

enum MinerShareLogFlags {
    ReservedA,     // Bit 0: Reserved
    ReservedB,     // Bit 1: Reserved
    EEM,           // Bit 2: The miner ended early
    Beneficiary,   // Bit 3: The rewards were sent to the miner's beneficiary, not the owner
    CoAccess,      // Bit 4: Co-access
    LemClaim,      // Bit 5: LEM claim
    Credit,        // Bit 6: Credit
    Policy         // Bit 7: Policy
}

contract MockMiners is Miners {
    /***************************************************************************
     *
     * Contract Construction: will always go at the top of the contract!
     *
     **************************************************************************/

    constructor() {
        // Pre-Genius Contracts
        // _legacyGenius = IERC20(GENIUS_CONTRACT_LEGACY);

        // Genius contracts
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);
        // TODO: calling a function by using _v2gift will add 40 bytes of contract byte code
        // _v2gift = IGiftPublic(GENIUS_CONTRACT_GIFT_TOKEN);

        // Migration Genius v1 contract state
        g_share.rate = uint64(ICalendarV1(V1_GENIUS_CONTRACT_CALENDAR).shareRate());
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
    // TODO: Only during development will these contracts remain as public. After
    // the QA phrase is complete, these contracts will become internal again.

    // Genius v2 -- should be internal. If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
    // TODO: Only during development will these contracts remain as public. After
    // the QA phrase is complete, these contracts will become internal again.

    /***************************************************************************
     *
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library? This will
     * allow us to publicize all events. Then again, maybe that's not a good
     * idea for people to use our events...? Could it mess with our UIs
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
     * contract to a Genius v2 contract. We should organize the code so that we are
     * completely aware of which state data will *only* remain as Genius v1. Once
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
     * we will re-use and is compatible with Genius v1. Compatibility does not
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
     * we will re-use and is compatible with Genius v1. Compatibility does not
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
     * section. If this contract is not abstract, do not implement private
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
     **************************************************************************/

    /**
     * @notice Retrieves the MinerReservedStorage for a given address and id.
     * @param user The address of the user.
     * @param id The id of the reserved storage.
     * @return The MinerReservedStorage structure.
     */
    function getReservedStorageMock(address user, uint256 id) public view returns (MinerReservedStorage memory) {
        return _reservedStorage[user][id];
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     **************************************************************************/

    /**
     * @dev Combines both {activatePendingShares} and {increaseShareRate} so
     * that the Calendar can do only 1 CCC instead of 2.
     */
    function calendarSummarizeMock(uint256 increase) external {
        _updateShares(increase);
    }


    function setPendingSharesMock(uint256 _g_share, uint256 _g_basicShare) external {
            g_share.pending = uint96(_g_share);
            g_basicShare.amount = uint88(_g_basicShare);
    }

// TODO -- currentEditionAddress was removed from INftControllerAccess
// INftControllerAccess is what is used in core
    function delegateBurnMock(address owner, uint256 genftId) external {
//IGenftController
//        IGenftAccess(_v2nftController.currentEditionAddress())
//            .burn(owner, genftId, 1);
    }


    /**
     * @notice Sets or unsets the state flags for a given miner.
     * @param user The address of the user.
     * @param key The uint256 key identifying the specific miner.
     * @param flags The array of MinerStateFlags to set or unset.
     * @param values The array of boolean values corresponding to the flags.
     */
    function setMinerStateFlagsMock(address user, uint256 key, MinerStateFlags[] memory flags, bool[] memory values) external {
        require(flags.length == values.length, "Flags and values array length mismatch");

        // Get the current state
        uint8 state = minerStorage[user][key].state;

        // Loop through the flags and set or unset the corresponding bits
        for (uint256 i = 0; i < flags.length; i++) {
            uint8 flagBit = uint8(flags[i]);
            if (values[i]) {
                // Set the bit
                state |= uint8(1 << flagBit);
            } else {
                // Unset the bit
                state &= ~uint8(1 << flagBit);
            }
        }

        // Update the state in the MinerStorage
        minerStorage[user][key].state = state;
    }

    /**
     * @notice Updates the g_share and g_basicShare variables.
     * @param newGShare The new AdvShareStorage values.
     * @param newGBasicShare The new BasicShareStorage values.
     */
    function updateShares(
        AdvShareStorage memory newGShare,
        BasicShareStorage memory newGBasicShare
    ) external {
        g_share = newGShare;
        g_basicShare = newGBasicShare;
    }

}
