// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";


import "./interfaces/IPenaltyCounter.sol";

interface IGeniusAuction {
    struct Auction {
        bool active;
        address owner;
        uint256 firstBid;
        uint256 highestBid;
        address highestBidder;
        uint256 end;
        uint256 minerIndex;
    }

    function getGeniusAuctionState(address owner, uint256 minerIndex)
        external
        returns (Auction memory);

    function cancelAuction(address owner, uint256 minerIndex) external;

    function verifyAuctionNoBid(address owner, uint256 minerIndex)
        external
        returns (bool);
}

interface IStabilityPool {

    struct CollateralMiner {
        address collateralToken;
    }

    function getMinerColAddress(address owner, uint256 minerIndex) external returns (address);

    function clearGeniusDebt(Utilities.Miner calldata miner, uint256 principalAvailable, uint256 minerIndex, address owner, uint256 currentGeniusDay) external returns (uint256);

    function settleGeniusDebt(address token, uint256 amount, uint256 settlementFeeDays) external;

    function setOaGrantor(address grantor) external;

    function setOaBeneficiary(address beneficiary) external;
}

interface IGeniusCalendar {
    struct GeniusDaySummaryStore {
        uint256 newInflation;
        uint256 redistribution;
        uint256 basicShares;
        uint256 advShares;
    }

    function getDaySummary(uint256 localGeniusDay)
        external
        view
        returns (GeniusDaySummaryStore memory summary);

    function makeGeniusDaySummary(uint256 _summarizeLimit) external;

    function decreaseBurnedSupply(uint256 _amount) external;

    function increaseBurnedSupply(uint256 _amount) external;

    function getBurnedSupply() external view returns (uint256);

    function calcDayBasicPayout(uint256 _geniusDay)
        external
        view
        returns (uint256);

    function calcDayAdvPayout(uint256 _geniusDay, uint256 _basicPayout)
        external
        view
        returns (uint256);

    function decAdvShares(uint256 _amount) external;

    function decBasicShares(uint256 _amount) external;

    function getShareRate() external view returns (uint256);

    function localSummarizeGeniusDay(
        uint256 _summarizeLimit,
        address _summarizer
    ) external;

    function local10daySummary(uint256 _summarizeLimit, address _summarizer) external;

    function local100daySummary(uint256 _summarizeLimit, address _summarizer) external;

    function local1000daySummary(uint256 _summarizeLimit, address _summarizer) external;

    function incAdvSharesNext(uint256 _amount) external;

    function incBasicSharesNext(uint256 _amount) external;

    function getGeniusDay() external view returns (uint256);

    function setShareRate(uint256 _shareRate) external;

    function minerTotalPps(uint256 startDay, uint256 lastServedDay, bool minerPolicy) external view returns(uint256);
}

contract Utilities {
    IERC20 legacyGeni;

    // claims root for airdrop
    /** @notice MAKE CONSTANT FOR PRODUCTION */
    bytes32 public MERKLE_ROOT =
        0xcad71776a60b1a4ca80bfa5452bfc50beeb645b7f64e97f5c464ef45a41d548d;

    // TODO DELETE FOR DEPLOYMENT
    bytes32 public constant MERKLE_TEST_ROOT =
        0x95d98fab589ca5f481ae3b4ec76d983a8f881d919fbab6983ca5d74fa90d5dc0;

    // TODO DELETE FOR DEPLOYMENT
    // This will signal that we are in a special "BETA" mode.
    // @notice this needs to be defined twice, once on utilities and once on calendar
    bool BETA_MODE = false;

    /* ~ Variables ~ */
    
    uint256 public advLockedSupply;
    uint256 public basicLockedSupply;
    //this is the mapping to store miner principals order of magnitudes and their population
    mapping(uint256 => uint256) public minerPopulation;
    // TODO daily penalties are a calculated value depending on the miner.

    address public stabilityPoolAddress;
    IStabilityPool stabilityPoolContract;

    address public auctionAddress;
    IGeniusAuction auctionHouse;

    address public calendarAddress;
    IGeniusCalendar calendar;

    address public penaltyCounterAddress;
    IPenaltyCounter penaltyCounterImpl;

    // Origin Address Wallet
    address public oaGrantor;
    address public oaBeneficiary;

    /** Sacrifice merkle claims tracker */
    mapping(address => bool) public claimed;

    mapping(address => Miner[]) public minerStore;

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
        uint256 debtIssueRate;
        //for Policy below, true == advanced, false (default) == basic
        bool policy;
        bool auctioned;
        bool exodus;
        //has the miner been ended?
        bool ended;
        // has this miner been transferred to another user?
        bool transferred;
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
    event ClaimPost180(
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
    event EndMiner(address owner, uint256 minerIndex, bool benevolence);

}
