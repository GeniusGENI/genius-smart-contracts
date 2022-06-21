// SPDX-License-Identifier: MIT
pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";


contract Genius is ERC20, ReentrancyGuard, ERC20Burnable {
    using Counters for Counters.Counter;

    constructor() ERC20("Genius", "GENI") {}

    // Global variables

    uint startingTotal = 240000000000;

    uint8 policies = 0; // 0 = Simple, 1 = Advanced  

    uint256[3] day = [0, 4444, 90];


    Counters.Counter private supply;
    Counters.Counter private burnedSupply;

    mapping(address => uint) public minerStore;

    
    // New Genius Miner

    function newGeniusMiner(uint _geniPrinciple, uint8 _miningPolicy, uint _promiseDays) public {
        policies = _miningPolicy; 
        
        // If days promised is greater than 90 subtract the principle amount from the max supply & add principle amount to burnedSupply

        require(_geniPrinciple > day[0], "Genious principle amount should be greater than 0");
        require(_promiseDays <= day[1], "Promise days cannot exceed 4444 days");
        require(_promiseDays > day[0], "Promise days must be more than 0");

        if(policies > 0) {
            require(_promiseDays <= day[2], "Promise days must be greater than 90 when Advanced is selected");
        } 

            minerStore;
        } 

    
        



    }

    


