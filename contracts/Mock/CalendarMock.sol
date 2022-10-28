// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "../Calendar.sol";
contract CalendarMock is Calendar {
    constructor (
        address _genius, address _auction
    ) Calendar(_genius, _auction) {
        LAUNCH_TIMESTAMP = block.timestamp;
        BETA_MODE = false;
    }
}
