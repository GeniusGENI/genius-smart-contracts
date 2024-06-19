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

}
