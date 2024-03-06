// SPDX-License-Identifier: UNLICENSED
pragma solidity 0.8.23;

import "../WeightedByShares.sol";

contract WeightedBySharesMock is WeightedByShares {
    // Constructor is not needed for the mock, as it will inherit from the base contract

//    uint256 public totalPopulation;

    // Mocked functions

//    function shareWeight(uint256 shares) public view returns(uint256 weight)

    function incMinerPopulation(uint256 _shares) public {
        _incMinerPopulation(_shares);
    }

    function decMinerPopulation(uint256 _shares) public {
        _decMinerPopulation(_shares);
    }


    function findOom(uint256 number) public pure returns(uint256 order) {
        return _findOom(number);
    }


    function oomPopulation(uint256 oom) public view returns(uint256 pop) {
        return _oomPopulation(oom);
    }

    function percentile(uint256 _shares) public view returns(uint256 perc) {
        return _percentile(_shares);
    }

    function weight(uint256 perc) public pure returns(uint256 weight) {
        return _weight(perc);
    }

    function weightASM(uint256 perc) public pure returns(uint256 weight) {
        return _weightASM(perc);
    }

    function weightX(uint256 perc) public returns(uint256 weight) {
        return _weight(perc);
    }

    function weightASMX(uint256 perc) public returns(uint256 weight) {
        return _weightASM(perc);
    }

}
