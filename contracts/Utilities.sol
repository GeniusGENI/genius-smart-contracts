// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

interface IGeniusAuction {
    function getGeniusAuctionState(address owner, uint256 minerIndex)
        external
        returns (IAuction.Auction memory);

    function removeAuctionFromPool(address owner, uint256 minerIndex) external;

    function getGeniusAuctionInfo(address auctionAddress, uint256 minerIndex)
        external
        returns (IAuction.Auction memory);

    function verifyAuctionNoBid(address owner, uint256 minerIndex)
        external
        returns (bool);
}

interface IAuction {
    struct Auction {
        bool active;
        address owner;
        uint256 firstBid;
        uint256 highestBid;
        address highestBidder;
        uint256 end;
        uint256 minerIndex;
    }
}

contract Utilities {
    IERC20 legacyGeni;
    /** PHI Constants
     * @notice all of the above constants (PHI & GENIUS_RATIO) have 21 decimals of precision
     */
    /* ~ CONSTANTS ~ */
    // PHI = 1.618033988749894848205
    uint256 internal constant PHI = 1618033988749894848205;
    // PHI^-1 = 0.61803398874989484820458683436563811772030917980576
    uint256 internal constant PHI_NPOW_1 = 618033988749894848204;
    // PHI^-2 = 0.38196601125010515179541316563436188227969082019424
    uint256 internal constant PHI_NPOW_2 = 381966011250105151795;
    // PHI^-3 = 0.23606797749978969640917366873127623544061835961153
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409;
    // PHI^-3.5 = 0.18558516575586807029616916594610619486184991016702
    uint256 internal constant PHI_NPOW_35 = 185585165755868070296;
    // PHI^-4 = 0.14589803375031545538623949690308564683907246058271
    uint256 internal constant PHI_NPOW_4 = 145898033750315455386;
    // PHI^-5 = 0.090169943749474241022934171828190588601545899028814
    uint256 internal constant PHI_NPOW_5 = 90169943749474241022;
    // PHI^2 = 2.6180339887498948482045868343656381177203091798058
    uint256 internal constant PHI_POW_2 = 2618033988749894848204;
    // PHI^3.5 = 5.3883617040570534648963845568983923341930682411958
    uint256 internal constant PHI_POW_35 = 5388361704057053280792;
    // PHI^PHI = 2.1784575679375991473725457028712458518070433016933
    uint256 internal constant PHI_POW_PHI = 2178457567937599147372;
    // PHI*(10^-1) = 0.16180339887498948482045868343656381177203091798058
    uint256 internal constant PHI_ORDER_NPOW_1 = 161803398874989484820;
    // PHI*(10^8) = 161803398.87498948482045868343656381177203091798058
    uint256 internal constant PHI_ORDER_POW_8 = 161803398874989484820458683436;

    // 11525 / 99999 / 1000 = 0.00011525115251152511525115251152511525115251152511525
    uint256 internal constant GENIUS_RATIO = 115251152511525115;

    uint256 internal constant PHI_PRECISION = 1000000000000000000000;

    // TODO: LAUNCH TIMESTAMP HAS TO BE UDPATED FOR MAINNET DEPLOYMENT
    // use: https://www.unixtimestamp.com/
    //
    // TODO make constant for deployment
    // Tue Aug 12 2022 00:00:00 UTC

    uint256 public LAUNCH_TIMESTAMP = 1660262400;

    uint256 internal constant INITIAL_SHARE_RATE = 2618033988749;

    // 10 ** 12
    uint256 internal constant SHARE_PRECISION = 1000000000000;

    // claims root for airdrop
    /** @notice MAKE CONSTANT FOR PRODUCTION */
    bytes32 public MERKLE_ROOT =
        0xcad71776a60b1a4ca80bfa5452bfc50beeb645b7f64e97f5c464ef45a41d548d;

    // TODO DELETE FOR DEPLOYMENT
    bytes32 public constant MERKLE_TEST_ROOT =
        0x95d98fab589ca5f481ae3b4ec76d983a8f881d919fbab6983ca5d74fa90d5dc0;

    // TODO DELETE FOR DEPLOYMENT
    // This will signal that we are in a special "BETA" mode.
    bool BETA_MODE = true;

    /* ~ Variables ~ */
    uint256 public geniusDay;
    uint256 public last10DayPeriod;
    uint256 public last100DayPeriod;
    uint256 public last1000DayPeriod;

    uint256 public burnedSupply;
    uint256 public simpleShares;
    uint256 public simpleSharesNext; // for local testing = 1111000000000000;

    uint256 public advShares;
    uint256 public advSharesNext; // for local testing = 981790700000000000;

    uint256 public penaltyCounter;
    //this is the mapping to store miner principals order of magnitudes and their population
    mapping(uint256 => uint256) public minerPopulation;
    // TODO daily penalties are a calculated value depending on the miner.
    uint256 public dailyPenalties;
    uint256 public shareRate = INITIAL_SHARE_RATE;

    address public treasuryAddress;

    address public auctionAddress;
    IGeniusAuction auctionHouse;

    // Origin Address Wallet
    address public oaGrantor;
    address public oaBeneficiary;

    /** Sacrifice merkle claims tracker */
    mapping(address => bool) public claimed;

    mapping(address => Miner[]) public minerStore;
    mapping(uint256 => GeniusDaySummaryStore) public geniusDaySummaryStore;
    mapping(uint256 => Genius10DaySummaryStore) public genius10DaySummaryStore;
    mapping(uint256 => Genius100DaySummaryStore)
        public genius100DaySummaryStore;
    mapping(uint256 => Genius1000DaySummaryStore)
        public genius1000DaySummaryStore;

    MintSummary public mintSummary =
        MintSummary({
            periodStart: 0,
            periodEnd: 3,
            maxBurnableLegacy: 35000000000000000000000000, // 35,000,000 * 10**18
            bonusMultiplier: 10000,
            actualBurned: 0,
            bonusLostForever: 0
        });

    uint256 public oaMintableBalanace;
    uint256 public oaLegacyGeniusMintableBalance;

    /* ~ DATA STRUCTS ~ */
    // TODO daily penalties are a calculated value depending on the miner.
    // TODO miner ID?
    struct Miner {
        uint256 principal; // in genitos (10^9)
        uint256 promiseDays;
        uint256 shareRate;
        uint256 rewardShares;
        uint256 startDay;
        uint256 lemClaimDay;
        uint256 penaltyDelta;
        //for Policy below, true == advanced, false (default) == simple
        bool policy;
        bool auctioned;
        bool exodus;
        //has the miner been ended?
        bool ended;
    }

    struct GeniusDaySummaryStore {
        uint256 newInflation;
        uint256 redistribution;
        uint256 simpleShares;
        uint256 advShares;
    }

    struct Genius10DaySummaryStore {
        uint256 totalInflation;
        uint256 redistribution;
        uint256 simplePayoutPerShare;
        uint256 advPayoutPerShare;
    }

    struct Genius100DaySummaryStore {
        uint256 simplePayoutPerShare;
        uint256 advPayoutPerShare;
    }

    struct Genius1000DaySummaryStore {
        uint256 simplePayoutPerShare;
        uint256 advPayoutPerShare;
    }

    struct MintSummary {
        uint256 periodStart;
        uint256 periodEnd;
        uint256 maxBurnableLegacy;
        uint256 bonusMultiplier;
        uint256 actualBurned;
        uint256 bonusLostForever;
    }

    /* ~ EVENTS STRUCTS ~ */
    event Claim(address indexed claimant, uint256 amount);
    event ClaimPost720(
        address indexed benefactor,
        address indexed claimant,
        uint256 amount
    );
    // could emit a lot more here, depends on what the people want.
    event NewGeniusMiner(address indexed owner, Miner miner);
    event MintGeniusMiner(address indexed owner, Miner principal);

    event LemRewardsClaimEvent(
        address indexed executorRewardAddress,
        uint256 executorReward
    );
    event ShutdownExecutorReward(
        uint256 minerReleased,
        address indexed executorRewardAddress,
        uint256 executorReward
    );
    event MintSummaryRecord(MintSummary mintSummary, uint256 bonusLostForever);

    // bit packing events
    /*  ClaimPacked

        uint160           destination       -->  data0 [ 159:  0]
        uint72            amount            -->  data0 [ 231:160]
    */    
    event ClaimPacked(uint256 data0);
    
    /*  ClaimPost720Packed

        uint160           benefactor       -->  data0 [ 159:  0]
        uint160           claimant         -->  data1 [ 159:  0]
        uint72            amount           -->  data1 [ 231:160]
    */   
    event ClaimPost720Packed(uint256 data0, uint256 data1);

    /*  NewGeniusMinerPacked

        uint160          owner                      -->  data0 [ 159:   0]
        bool             miner.policy               -->  data0 [ 167: 160]
        bool             miner.auctioned            -->  data0 [ 175: 168]
        bool             miner.exodus               -->  data0 [ 183: 176]
        bool             miner.ended                -->  data0 [ 191: 184]
        uint72           miner.principal            -->  data1 [ 71:    0]
        uint16           miner.promiseDays          -->  data1 [ 87:   72]
        uint64           miner.shareRate            -->  data1 [ 151:  88]
        uint64           miner.rewardShares         -->  data1 [ 215: 152]
        uint16           miner.startDay             -->  data1 [ 231: 216]
        uint16           miner.lemClaimDay          -->  data1 [ 247: 232]
        uint256          miner.penaltyDelta         -->  data2 [ 255:   0]
       
    */   
    event NewGeniusMinerPacked(uint256 data0, uint256 data1, uint256 data2);
    
    /*  LemRewardsClaimEventPacked

        uint160           executorRewardAddress     -->  data0 [ 159:   0]
        uint72            executorReward            -->  data0 [ 231: 160]       
    */   
    event LemRewardsClaimEventPacked(uint256 data0);

    /*  ShutdownExecutorRewardPacked
        uint256           minerReleased             -->  data0 [ 255:   0]
        uint160           executorRewardAddress     -->  data1 [ 159:   0]
        uint88            executorRewards            -->  data1 [ 247: 160]       
    */   
    event ShutdownExecutorRewardPacked(uint256 data0, uint256 data1);

    /*  MintSummaryRecordPacked

        uint16           mintSummary.periodStart        -->  data0 [  15:   0]
        uint16           mintSummary.periodEnd          -->  data0 [  31:  16]
        uint88           mintSummary.maxBurnableLegacy  -->  data0 [ 119:  32]
        uint16           mintSummary.bonusMultiplier    -->  data0 [ 135: 120]
        uint88           mintSummary.actualBurned       -->  data0 [ 223: 136]
        uint72           mintSummary.bonusLostForever   -->  data1 [  71:   0]
        uint72           bonusLostForever               -->  data1 [ 143:  72]
    */   
    event MintSummaryRecordPacked(uint256 data0, uint256 data1);
}
