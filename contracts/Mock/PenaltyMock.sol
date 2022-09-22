// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.

pragma solidity ^0.8.4;

import "../Penalty.sol";

contract PenaltyCounterMock is PenaltyCounter {
    constructor(address _geniusAddress, address _calendarAddress) PenaltyCounter(_geniusAddress, _calendarAddress) {}

    function lemDailyFee(IMiner.Miner memory miner, uint256 rewards, uint256 phiPolicy) public
        view returns(uint256) {
        return _lemDailyFee(miner, rewards, phiPolicy);
    }

    function lemClaimed(IMiner.Miner memory miner, uint256 firstLateDay, uint256 phiPolicy) public
        view returns(uint256) {
        return _lemClaimed(miner, firstLateDay, phiPolicy);
    }
}
