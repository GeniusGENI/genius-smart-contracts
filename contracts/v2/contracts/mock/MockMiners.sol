// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "../Miners.sol";

// @Dev in order to deploy this, you may have to use viaIR: true in hardhat settings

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
    constructor() {
        // Pre-Genius Contracts
//        _legacyGenius = IERC20(GENIUS_CONTRACT_LEGACY);

        // Genius contracts
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);
// TODO: calling a function by using _v2gift will add 40 bytes of contract byte code
//        _v2gift = IGiftPublic(GENIUS_CONTRACT_GIFT_TOKEN);

        // Migration Genius v1 contract state
        g_share.rate = uint64(ICalendarV1(V1_GENIUS_CONTRACT_CALENDAR).shareRate());
    }

    /**
     * @notice Retrieves the MinerReservedStorage for a given address and id.
     * @param user The address of the user.
     * @param id The id of the reserved storage.
     * @return The MinerReservedStorage structure.
     */
    function getReservedStorageMock(address user, uint256 id) public view returns (MinerReservedStorage memory) {
        return _reservedStorage[user][id];
    }

// Deprecated
//    /**
//     * @dev Privileged function to allow contracts to specify how much the
//     * share rate will increase.  This "increase" amount is calculated (or
//     * received) by the originating contract.
//     * @param increase the amount of Genitos to raise the global share rate
//     */
//    function increaseShareRateMock(uint64 increase) external {
//        _increaseShareRate(increase, 0);
//    }


// Deprecated
//    function activatePendingSharesMock() external {
//        // Shares 'pending' will be added onto the accounted shares
//        _activatePendingShares();
//    }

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

    function delegateBurnMock(address owner, uint256 genftId) external {
        IGenftAccess(_v2nftController.currentEditionAddress())
            .burn(owner, genftId, 1);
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
