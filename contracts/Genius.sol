// SPDX-License-Identifier: MIT
pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";


contract Genius is ERC20, ReentrancyGuard, ERC20Burnable {
    using Counters for Counters.Counter;

    constructor() ERC20("Genius", "GENI") {}

    uint maxSupply = 240000000000;

    uint8 policies = 0; // 0 = Simple, 1 = Advanced  

    Counters.Counter private supply;
    Counters.Counter private burnedSupply;

    mapping(address => uint) public minerStore;



    // New Genius Miner

    function newGeniusMiner(uint _geniPrinciple, uint8 _miningPolicy, uint _promiseDays) public {
        policies = _miningPolicy; 
        
        // If days promised is greater than 90 subtract the principle amount from the max supply & add principle amount to burnedSupply
       
        if(_promiseDays > 90) {
            _geniPrinciple - maxSupply;

            // Next genius day
            for(uint day = _promiseDays; day < _promiseDays; day++) {

            }

            burnedSupply.increment();

            minerStore;
        } 

    
        



    }

    

}
