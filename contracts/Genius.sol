pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "./ISacrificeList.sol";


contract Genius is ERC20, ReentrancyGuard, ERC20Burnable {
    using Counters for Counters.Counter;

    // Store sacrificed users in this interface
    ISacrificeList sacrifices;

    constructor(address sacrificeList, uint _maxSacrificedAddresses) ERC20("Genius", "GENI") {
        maxSacrificedAddresses = _maxSacrificedAddresses;
        sacrifices = ISacrificeList(sacrificeList);
    }

    // Global variables
    uint public maxSacrificedAddresses;
    // 06-21-2022-22-00-09
    uint public GENIUS_DAY = 1655861463;
    // total amount of address sacrificed
    uint public numAddressesSacrificed;


    // Starting total of GENI
    uint startingTotal = 240000000000;
    
    uint policies = 0; // 0 = Simple, 1 = Advanced  

    // min/max lockup days
    uint[3] day = [0, 4444, 90];

    // Miner Data Struct
    struct Miner {
        uint principle;
        uint promiseDays;
        uint promiseEndDay;
        uint rewardShares;
        uint shareRate;
        uint startDay;
    }

    Counters.Counter private supply;
    Counters.Counter private burnedSupply;

    mapping(address => uint) public minerStore;
    mapping(address => bool) public sacrificedAddresses;

    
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
        require(block.timestamp > GENIUS_DAY + 1, "The genius day is not current");

        // Reward shares calc


        // Burn GENI principle upon miner creation
        burn(_geniPrinciple);
        minerStore += 1;
        } 
    
        // Rewards Calculation
    function rewardSharesCalc() private pure {

    }

    // Retrieve the current Geni Day
     function _currentGeniusDay()
        internal
        view
        returns (uint)
    {
        return (block.timestamp - GENIUS_DAY / 1 days);
    }


    // Add an array of already sacrificed users to be able to claim their GENI
    function addAddressToSacrificeList(address[] calldata) public {

        require(!sacrificedAddresses[msg.sender], "Sender has already been sacrificed");
        require(numAddressesSacrificed < maxSacrificedAddresses, "More addresses cant be added, limit reached");

        sacrificedAddresses[msg.sender] = true;
        numAddressesSacrificed += 1;
    }

    // Sacrificed Users will be able to claim thier GENI using this
    function claimGeni(address to, uint amount, bytes32[] calldata proof) public {
        require(sacrifices.sacrificedAddresses(msg.sender), "You have not sacrificed");

    // Send users their claimed GENI
        
    _mint(to, amount);

    emit Claim(to, amount);
    }

}

    


