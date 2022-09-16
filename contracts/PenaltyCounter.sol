// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.

pragma solidity ^0.8.4;

import "./interfaces/IPenaltyCounter.sol";
import "./interfaces/IGenius.sol";
import "./GeniusGlobalBase.sol";

contract PenaltyCounter is IPenaltyCounter, GeniusGlobalBase {

    uint256 public override dailyPenalties;
    uint256 public override penaltyCounter;
    IGenius _geniusContract;
    constructor(address geniusContract) {
        _geniusContract = IGenius(geniusContract);
    }
    function resetDailyPenalties() public override {

    }

    function decreasePenaltyCounter() public override {

    }

    function increasePenaltyCounter() public override {

    }

    function deltaPenaltyCounter(uint256 principal) public override returns (uint256) {
        return 0;
    }       

// Test using a struct defiend in its interface
    function getTestStruct() public pure override returns(testStruct memory) {
        testStruct memory t = testStruct({a:address(0), b:0});
        return t;
    }
}