// SPDX-License-Identifier: MIT
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

contract Utilities {
    IERC20 legacyGeni;
    /** PHI Constants
     * @notice all of the above constants (PHI & GENIUS_RATIO) have 21 decimals of precision
     */
    /* ~ CONSTANTS ~ */
    uint256 internal constant PHI = 1618033988749895000000;
    // PHI^-1 = 0.61803398874989484820458683436563811772030917980576
    uint256 internal constant PHI_NPOW_1 = 618033988749894900000;
    // PHI^-2 = 0.38196601125010515179541316563436188227969082019424
    uint256 internal constant PHI_NPOW_2 = 381966011250105150000;
    // PHI^-3 = 0.23606797749978969640917366873127623544061835961153
    uint256 internal constant PHI_NPOW_3 = 236067977499789700000;
    // PHI^-3.5 = 0.18558516575586807029616916594610619486184991016702
    uint256 internal constant PHI_NPOW_35 = 185585165755868060000;
    // PHI^-4 = 0.14589803375031545538623949690308564683907246058271
    uint256 internal constant PHI_NPOW_4 = 145898033750315460000;
    // PHI^-5 = 0.090169943749474241022934171828190588601545899028814
    uint256 internal constant PHI_NPOW_5 = 90169943749474240000;
    // PHI^2 = 2.6180339887498948482045868343656381177203091798058
    uint256 internal constant PHI_POW_2 = 2618033988749895000000;
    // (PHI^-2)^(PHI^2) = 0.080487142517897946254532029503920678775067116764515
    uint256 internal constant PHI_SUB_2_POW_PHI_SUB_2 = 80487142517897940000;
    // PHI^PHI = 2.1784575679375991473725457028712458518070433016933
    uint256 internal constant PHI_POW_PHI = 2178457567937599000000;
    // PHI*(10^-1) = 0.16180339887498948482045868343656381177203091798058
    uint256 internal constant PHI_ORDER_NPOW_1 = 161803398874989480000;
    // PHI*(10^8) = 161803398.87498948482045868343656381177203091798058
    uint256 internal constant PHI_ORDER_POW_8 = 161803398874989480000000000000;
    // 11525 / 99999 / 1000 = 0.00011525115251152511525115251152511525115251152511525
    uint256 internal constant GENIUS_RATIO = 115251152511525120;

    uint256 internal constant PHI_PRECISION = 1000000000000000000000;

    // TODO: LAUNCH TIMESTAMP HAS TO BE UDPATED FOR MAINNET DEPLOYMENT
    // TODO make constant for deployment
    uint256 public LAUNCH_TIMESTAMP = 1656233899;

    address public constant dead = 0x000000000000000000000000000000000000dEaD;

    uint256 internal constant SHARE_RATE = 2618030000000;

    uint256 internal constant GENIUS_PRECISION = 1000000000;

    // claims root for airdrop
    bytes32 public constant MERKLE_ROOT =
        0xcad71776a60b1a4ca80bfa5452bfc50beeb645b7f64e97f5c464ef45a41d548d;

    // TODO DELETE FOR DEPLOYMENT
    bytes32 public constant MERKLE_TEST_ROOT =
        0x95d98fab589ca5f481ae3b4ec76d983a8f881d919fbab6983ca5d74fa90d5dc0;

    uint256 internal MAX_MINTABLE_1 = 35000000000000000000;
    uint256 internal MAX_MINTABLE_5 = 1469480000000000000;
    uint256 internal MAX_MINTABLE_9 = 874560000000000000;
    uint256 internal MAX_MINTABLE_13 = 711840000000000000;
    uint256 internal MAX_MINTABLE_17 = 549120000000000000;
    uint256 internal MAX_MINTABLE_21 = 386400000000000000;
    uint256 internal MAX_MINTABLE_25 = 223680000000000000;
    uint256 internal MAX_MINTABLE_29 = 60960000000000000;
    uint256 internal MAX_MINTABLE_33 = 20280000000000000;

    // Legacy Genius has 18 decimals
    uint256 internal MAX_BURNABLE_1 = 35000000000000000000000000;
    uint256 internal MAX_BURNABLE_5 = 1700000000000000000000000;
    uint256 internal MAX_BURNABLE_REST = 1200000000000000000000000;
    /* ~ Variables ~ */

    uint256 public _geniusDay;
    uint256 public _burnedSupply;
    uint256 public _totalSupply;
    // reservedSupply should be a utility function that always returns a calculated value (this is in the tech spec)
    // uint256 public RESERVED_SUPPLY = 240000000000;
    uint256 public _simpleShares;
    uint256 public _simpleSharesNext;
    uint256 public _advShares;
    uint256 public _advSharesNext;
    uint256 public _penaltyCounter;
    // TODO daily penalties are a calculated value depending on the miner.
    uint256 public _dailyPenalties;

    // Origin Address Wallet
    address originAddressPrivileged;
    address originAddress;

    // TODO refactor, these are all the same values? Where are they necessary?
    uint256 public totalReturns;
    uint256 public sharesTotalNext = 1000000000000000000000;
    uint256 public sharesTotal = 1000000000000000000000;
    uint256 public advancedPrincipalNext = 1000000000000000000000;
    uint256 public advancedPrincipal = 1000000000000000000000;
    uint256 public simplePrincipalNext = 1000000000000000000000;
    uint256 public simplePrincipal = 1000000000000000000000;

    bool public underAuction;
    bool public transferAuctionStatus;

    Mint[] public mintStore;

    mapping(address => bool) public claimed;
    mapping(address => NewAuction[]) auctionStore;
    mapping(address => uint256) public pendingReturns;
    mapping(address => Miner[]) public minerStore;
    mapping(uint256 => GeniusDaySummaryStore) public geniusDaySummaryStore;

    MintSummary public _mintSummary =
        MintSummary({
            periodStart: 0,
            periodEnd: 0,
            maxBurnableLegacy: 0,
            bonusMultiplier: 0,
            actualBurned: 0,
            bonusLostForever: 0
        });

    uint256 public oaLegacyGeniusMintableBalanace;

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
        //for Policy below, true == advanced, false (default) == simple
        bool policy;
        bool underAuction;
    }
    //Auction struct
    struct Auction {
        uint256 minerID;
        uint256 bids;
    }

    struct NewAuction {
        uint128 minerId;
        uint40 startingBid;
        uint40 SPNR;
        uint40 highestBid;
        address highestBidder;
        uint40 timeStart;
        uint40 timeEnd;
        uint40 bids;
    }

    struct Mint {
        uint256 periodStart;
        uint256 periodEnd;
        uint256 maxMINTABLELegacy;
        uint256 bonusMultiplier;
        uint256 actualBurned;
        uint256 bonusLostForever;
    }
    /**
        Mint Struct
        @notice This will eventually be a list of 9 Mint Summary data structures.
     */

    struct GeniusDaySummaryStore {
        uint256 newInflation;
        uint256 redistribution;
        uint256 simpleShares;
        uint256 advShares;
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
    event Bid(
        address indexed bidder,
        address indexed prevBidder,
        uint256 value,
        uint256 returnValue,
        uint256 addedValue,
        uint256 auction
    );
    // could emit a lot more here, depends on what the people want.
    event NewGeniusMiner(address indexed owner, uint256 principal);
    event LemRewardsClaimEvent(
        address executorRewardAddress,
        uint256 executorReward
    );
    event ShutdownExecutorReward(
        uint256 minerReleased,
        address executorRewardAddress,
        uint256 executorReward
    );
    event MintSummaryRecord(MintSummary mintSummary, uint256 bonusLostForever);
}
