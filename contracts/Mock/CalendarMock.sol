// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "../Calendar.sol";
contract CalendarMock is Calendar {
    constructor(
        address _genius,
        address _auction
    ) Calendar(_genius, _auction) {
//        LAUNCH_TIMESTAMP = block.timestamp;
    }

//    function daiSumPps(uint256 firstDay, uint256 endDay, bool policy) external view returns (uint256) {
//        uint256 totalPps;
//        for(uint256 i = firstDay; i < endDay; i++) {
//            GeniusDaySummaryCache memory summary;
//            _loadDaySummary(geniusDaySummaryStore[i], summary);
//            totalPps += _extractPps(i, summary, policy);
//        }
//        return totalPps;
//    }
}
