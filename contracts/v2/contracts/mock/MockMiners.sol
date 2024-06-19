// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "../Miners.sol";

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

    /**
     * @dev Privileged function to allow contracts to specify how much the
     * share rate will increase.  This "increase" amount is calculated (or
     * received) by the originating contract.
     * @param increase the amount of Genitos to raise the global share rate
     */
    function increaseShareRateMock(uint64 increase) external {
        _increaseShareRate(increase, 0);
    }



    function activatePendingSharesMock() external {
        // Shares 'pending' will be added onto the accounted shares
        _activatePendingShares();
    }


    function setPendingShares(uint256 _g_share, uint256 _g_basicShare) external {
            g_share.pending = uint96(_g_share);
            g_basicShare.amount = uint88(_g_basicShare);
    }

    function delegateBurnMock(address owner, uint256 genftId) external {
        IGenftAccess(_v2nftController.currentEditionAddress())
            .burn(owner, genftId, 1);
    }


}
