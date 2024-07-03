// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.pragma solidity 0.8.23;

import "../WeightedByShares.sol";

contract WeightedBySharesMock is WeightedByShares {
    // Constructor is not needed for the mock, as it will inherit from the base contract

    //////////////////////
    /// variables
    //////////////////////

    //    uint256 public totalPopulation;


    //////////////////////////////
    /// Existing Public Functions
    /////////////////////////////

    //    function shareWeight(uint256 shares) public view returns(uint256 weight)


    //////////////////////////////////////////////////////////
    /// New Functions for private/external data/functions
    //////////////////////////////////////////////////////////

    function sharesPopulation() public view returns(SharesPopulationStorage memory) {
        return _sharesPopulation;
    }

    function incPopulation(uint256 _shares) public {
        _incPopulation(_shares);
    }

    function decPopulation(uint256 _shares) public {
        _decPopulation(_shares);
    }


//    function findOom(uint256 number) public pure returns(uint256 order) {
//        return _findOom(number);
//    }


    function oomPopulation(uint256 oom) public view returns(uint256 pop) {
        return _oomPopulation(oom);
    }

    function percentile(uint256 _shares) public view returns(uint256 perc) {
        return _percentile(_shares);
    }

    // same as shareWeight
    function weight(uint256 perc) public pure returns(uint256 weight) {
        return _weight(perc);
    }



    // new testing functions

//   function weightASM(uint256 perc) public pure returns(uint256 weight) {
//        return _weightAsm(perc);
//    }

    function weightX(uint256 perc) public pure returns(uint256 weight) {
        return _weight(perc);
    }

//    function weightAsmX(uint256 perc) public returns(uint256 weight) {
//        return _weightAsm(perc);
//    }

//    function incMinerPopulationV2(uint256 _shares) public {
//        _incOrDecMinerPopulation(_shares, true);
//    }

//    function incMinerPopulationASM(uint256 _shares) public {
//        _incOrDecMinerPopulation(_shares, true);
//    }


//    function findOomX(uint256 number) public returns(uint256 order) {
//        return _findOom(number);
//    }

}
