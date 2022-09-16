// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.

pragma solidity ^0.8.4;
interface IPenaltyCounter {

    struct testStruct {
        address a;
        uint256 b;
    }

    function dailyPenalties() external view returns (uint256);

    function penaltyCounter() external view returns (uint256);

    function increaseDailyPenalties(uint256 _increased) external;

    function penaltyMultiplier(uint256 pDelta) external view returns(uint256);

    function resetDailyPenalties() external;

    function decreasePenaltyCounter() external;

    function increasePenaltyCounter(uint256 _genitoPrincipal) external;

    function deltaPenaltyCounter(uint256 _genitoPrincipal) external view returns (uint256);


    function getTestStruct() external pure returns(testStruct memory);

}