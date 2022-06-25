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

    constructor() ERC20("Genius", "GENI") {}

    // Events

    event Claim(address indexed to, uint amount);
    event lemRewardsClaimEvent(address minerReleased, address executorRewardAddress, uint executorReward);
    event shutdownExecutorReward(uint minerReleased, address executorRewardAddress, uint executorReward);

    // Global variables
    // 06-21-2022-22-00-09
    uint public GENIUS_DAY = 1655861463;
    // Starting share rate
    uint public SHARE_RATE = 2618;
    // total amount of address sacrificed
    uint public numAddressesSacrificed;
    //Phi
    uint public phi = (1 + 5**0.5) / 2;

    address[2] initialClaims =
    [ 0x95C4081Fe47Ad81052982c020d4fCc3e00d6e657, 0x176C3320dEE62FbfD9760758aab07D6034A64779 ];

    uint[2] initClaimsAmounts = [ 48435515473803900000, 35362363039975800000];


    // Starting total of GENI
    uint startingTotal = 240000000000;

    uint policies = 0; // 0 = Simple, 1 = Advanced

    // min/max lockup days
    uint[3] day = [0, 4444, 90];

    // Miner Data Struct
    struct Miner {
        uint minerID;
        uint principle;
        uint promiseDays;
        uint promiseEndDay;
        uint rewardShares;
        uint shareRate;
        uint startDay;
        uint lemRewardsClaimed;
        uint forceShutdownDay;
        uint minerEndDay;
        //for Policy below, true == advanced, false (default) == simple
        bool policy;
        bool underAuction;
    }

    Counters.Counter private supply;
    Counters.Counter private burnedSupply;

    mapping(address => uint) public minerStore;
    mapping(address => bool) public sacrificedAddresses;
    mapping(address => bool) public hasClaimed;

    // New Genius Miner

    function newGeniusMiner(uint _geniPrinciple, uint8 _miningPolicy, uint _promiseDays) public {
        policies = _miningPolicy;

        // If days promised is greater than 90 subtract the principle amount from the max supply & add principle amount to burnedSupply
        require(_geniPrinciple > day[0], "Genious principle amount should be greater than 0");
        require(_promiseDays <= day[1], "Promise days cannot exceed 4444 days");
        require(_promiseDays > day[0], "Promise days must be more than 0");

        if(policies > 0) {
            require(_promiseDays >= day[2], "Promise days must be 90 days or more when Advanced is selected");
        }
        if(block.timestamp > GENIUS_DAY) {
            GENIUS_DAY + 1;
        }

        // Reward shares calc


        // Burn GENI principle upon miner creation
        burn(_geniPrinciple);
        minerStore;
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

        require(!sacrificedAddresses[msg.sender], "Sender has already sacrificed");
        sacrificedAddresses[msg.sender] = true;
        numAddressesSacrificed += 1;
    }

    function addAmountToWallet(uint amount, address[] calldata) public {
        require(sacrificedAddresses[msg.sender] = true, "Sender has not sacrificed");

        _mint(address(this), amount);
    }

    function sacrificeList() private view returns()  {
       return sacrificeList;
    }



    //Release shares function
    function releaseShares(uint minerID) public {

        //Will not execute if Genius day is before Miner Promise End Day
        uint localCurrentGeniusDay = _currentGeniusDay();
        require(minerStore[minerID].promiseEndDay <= localCurrentGeniusDay);
        //Will not run if LEM Claim Day is set
        require(minerStore[minerID].lemClaimDay != 0)

        //checking if/policy is true == advanced, if false then simple
        if(!minerStore[minerID].policy){ //policy is Simple
        //setting global simple totals
            simplePrincipal -= minerStore[minerID].principal;
            simplePrincipalNext -= minerStore[minerID].principal;
            simpleShares -= minerStore[minerID].rewardShares;
            simpleSharesNext -= minerStore[minerID].rewardShares;
        }
        if(minerStore[minerID].policy){ //policy is Advanced
        //setting global advanced totals
            advancedPrincipal -= minerStore[minerID].principal;
            advancedPrincipalNext -= minerStore[minerID].principal;
            advancedShares -= minerStore[minerID].rewardShares;
            advancedSharesNext -= minerStore[minerID].rewardShares;
        }
        //global share totals adjustments
        sharesTotal -= minerStore[minerID].rewardShares;
        sharesTotalNext -= minerStore[minerID].rewardShares;

        //"calculateMinerFinalRewards" is a placeholder function
        //Supposed to be "saved" unsure what is being referenced here
        uint minerFinalRewards = calculateMinerFinalRewards(minerStore[minerID]);
        //Caculate Payout
        uint payout = minerStore[minerID].principal + minerFinalRewards;

        //establishing variable for Miner Daily Late Fee
        uint minerDailyLateFee;

        //Calculating miner daily late fees
        if(!minerStore[minerID].policy){ //simple miner
        //need to ask about ceiling in solidity, don't think it has it
            minerDailyLateFee = min(payout, ceiling(payout * phi / 7 / 100, 1))
        }
        if(minerStore[minerID].policy){//advanced miner
        //need to ask about ceiling in solidity, don't think it has it
            minerDailyLateFee = min(payout, ceiling(payout * phi**2 / 7 / 100, 1))
        }

        //calculating and setting Miner LEM Rewards Claimed
        minerStore[minerID].lemRewardsClaimed = min(payout, max(0, localCurrentGeniusDay - minerStore[minerID].promiseEndDay - 6) * minerDailyLateFee);

        //Calculating and setting the Miner Force Shutdown Day
        minerStore[minerID].forceShutdownDay = payout/minerDailyLateFee + 1;

        //Setting Miner LEM Claim day to the current genius day
        minerStore[minerID].lemClaimDay = localCurrentGeniusDay;

        //checking if miner is under auction and removing from Auction Pool if zero bids
        if(minerStore[minerID].underAuction && auction.minerStore[minerID].bids == 0){ // need to double check this notation for auction bids
            removeMinerFromAuctionPool(minerID);
        }

        //Sending LEM Rewards Claimed to executor of function
        safeTransfer(msg.sender, minerID.lemRewardsClaimed);
        //Using Custom event to be more descriptive of what's happening (advised by Jose)
        emit lemRewardsClaimEvent(address minerReleased, address executorRewardAddress, uint executorReward)

    }

    //Begin shutdownMiner function
    function shutdownMiner(uint minerID) public {
        //setting local Genius day
        uint localGeniusDay = _currentGeniusDay();
        //Make sure current genius day is greater than forceShutdownDay but also not zero, if zero (default) this first requirement doesn't run
        if(minerStore[minerID].forceShutdownDay > 0){
            require(minerStore[minerID].forceShutdownDay >= localGeniusDay)
        }
        //Making sure that if the current genius day isn't greater than miner PED + 268 for advanced or miner PED + 433 for simple for function to run
        require((minerStore[minerID].policy && localGeniusDay >= minerStore[minerID].promiseEndDay + 268) || (!minerStore[minerID].policy && localGeniusDay >= minerStore[minerID].promiseEndDay + 433));

        //setting up Remaining Late Fees var
        uint remainingLateFees;
        //setting up executor rewards
        uint executorRewards;

        remainingLateFees = minerStore[minerID].principal + minerStore[minerID].finalRewards - minerStore[minerID].lemRewardsClaimed;
        executorRewards = remainingLateFees * phi**-3;

        //sending reward to executor of the call
        safeTransfer(msg.sender, executorRewards);
        emit shutdownExecutorReward(minerID, msg.sender, executorRewards);

        //distributing remainder via penalty distribution function placeholder for now
        penaltyDistribution(remainingLateFees - executorRewards);

        minerStore[minerID].minerEndDay = localGeniusDay;

    }

}



