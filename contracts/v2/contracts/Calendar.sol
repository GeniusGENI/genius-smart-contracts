// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.23;
import {IERC1618} from "./ERC1618/IERC1618.sol";
import "./Core.sol";
import "./WeightedByShares.sol";

// TODO -- keep the old base 10 system, but implement a fib-based storage system on top of it

/*******************************************************************************
 *
 * Genius Calendar
 *
 * Responsible for all historical and periodic calculations, summaries, and
 * economic tracking.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE ERRORS SPECIFIC TO THIS CONTRACT
 *
 * Only put errors here if there is a reason to not show these errors to the
 * public, such as Migration errors or errors that specifically refer to Genius
 * "version 1" or "version 2".  Genius v1 errors will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

// There are not enough summaries to create a multi-day summary
error ENotEnoughSummaries();
error EInvalidStepSize(uint256 stepSize);

/*******************************************************************************
 *
 * PRIVATE INTERFACES SPECIFIC TO THIS CONTRACT
 *
 * Only put interfaces here if there's a reason to not show the interface data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

interface ICalendarV1 {
    function geniusDay() external view returns(uint256);
    function current10DayPeriod() external view returns(uint256);
    function current100DayPeriod() external view returns(uint256);
    function current1000DayPeriod() external view returns(uint256);

// TODO: Needs v1_Genius***
//    function geniusDaySummaryStore(uint256 lookup)
//        external view returns(v1_GeniusDaySummaryStore memory);
//    function genius10DaySummaryStore(uint256 lookup)
//        external view returns(v1_Genius10DaySummaryStore memory);
//    function genius100DaySummaryStore(uint256 lookup)
//        external view returns(v1_Genius100DaySummaryStore memory);
//    function genius1000DaySummaryStore(uint256 lookup)
//        external view returns(v1_Genius1000DaySummaryStore memory);

    // Migration: other Genius contracts will want to work with this information
//    function basicShares() external view returns(uint256);
//    function advShares() external view returns(uint256);
//    function burnedSupply() external view returns(uint256);
    // ^-- the *SharesNext data is not necessary for v2.
    // Also, 'dailyPenalties' is not necessary for v2.  All that is needed for
    // v2 is historical or summarized data--not "current" data tracking.  v2
    // will only track its own current data.

// TODO: until the exodus "deadline day", the basic summarizing GENI will also
// force the read of Genius v1 data.  If the v1 data does not exist, then there
// will be an error that the v1 data must be summarized before the user can
// continue with their action, such as starting or ending a miner.
//
// Hmm, the Total PPS function may have to do the "exodus days" differently.
// For example, the PPS should be re-calculated and formatted for Genius v2.
// Here's an example calculation that should be researched and studied:
//
// Genius v2 Genius Day Summary Store:
//      - minted: this is the v2 new inflation amount, only.  This depends on
//          Genius v2's supply accounting to be UP-TO-DATE BEFORE V2 STARTS!
//      - revenue: before and ON the deadline day, this will be the v1
//          redistribution and the v2 revenue.  Only after the deadline will
//          this be only the v2 revenue.
//      - basicShares: v1 basicShares + v2 basicShares until AFTER the deadline,
//          where it will be only the v2 basicShares.  Note that ON the day of
//          the deadline, this value will be calculated using v1 and v2.
//      - advShares: v1 advShares + v2 advShares until AFTER the deadline, where
//          it will be only the v2 basicShares.  Note that ON the day of the
//          deadline, it will still be v1 + v2.
}

/*******************************************************************************
 *
 * PRIVATE CONSTANTS SPECIFIC TO THIS CONTRACT
 *
 * Only put constants here if there's a reason to not show the constant data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

// Each day, there's a daily incentive paid to the Genius Miner who first called
// the summary function.  When calculating the total performance for the day to
// be distributed to all Miners, we need to only distribute the *remainder* of
// the new supply, minus ALL summary rewards paid out.

// TODO: WHEN INCREASING THE EXILED SUPPLY WHILE SUMMARIZING, DO NOT ADD THE
// SUMMARY REWARDS (FOR THAT DAY) TO THE EXILED SUPPLY!!!  For example, when day
// 10 is summarized, we are only able to increase the Genius Supply by the 1_DAY
// reward, which was paid out to the caller of the summarize function.  Thus,
// the Genius Supply is incremented by SUMMARY_REWARD_1_DAY, and the Exiled
// Supply is incremented by New Inflation Minted - SUMMARY_REWARD_1_DAY.
//
// In the above example, "day 10 is summarized" means the 10th index of the
// Performance storage data is created.  In the future, Mining rewards will be
// extracted from the New Inflation Minted for index 10 by the function that
// will summarize a period of 10 days.  When the 10-day, 100-day, and 1,000-day
// summaries are created, their reward must be extracted from the Exiled Supply
// directly, meaning that instead of increasing both the Genius Supply and the
// Exiled Supply within the transaction, these period summarization functions
// must increase the Genius Supply by the SUMMARY_REWARD_* constant and
// decrease the Exiled Supply by the SUMMARY_REWARD_* constant.
//
// As for the 10th index created, the amount distributed to all other Genius
// Miners will not be the usual New Inflation Minted - SUMMARY_REWARD_1_DAY, but
// it will be the New Inflation Minted minus ALL SUMMARY REWARDS THAT WILL OCCUR
// ON THAT SUMMARIZED DAY.  For example, for the 100th index, summary rewards
// will be paid for the 1-day, 10-day, and 100-day summarization.  Similarly,
// for all index days equally divisible by 1000 will have rewards distributed to
// all Genius Miners in the amount of the New Inflation Minted minus all of the
// summary rewards, combined.
//
// This is where the constants, below, come in handy.

uint256 constant SUMMARY_REWARD_TOTAL_MOD_10
    = SUMMARY_REWARD_1_DAY
    + SUMMARY_REWARD_10_DAYS;

uint256 constant SUMMARY_REWARD_TOTAL_MOD_100
    = SUMMARY_REWARD_1_DAY
    + SUMMARY_REWARD_10_DAYS
    + SUMMARY_REWARD_100_DAYS;

uint256 constant SUMMARY_REWARD_TOTAL_MOD_1000
    = SUMMARY_REWARD_1_DAY
    + SUMMARY_REWARD_10_DAYS
    + SUMMARY_REWARD_100_DAYS
    + SUMMARY_REWARD_1000_DAYS;

// The GENIUS_RATIO is the rate of daily inflation.  This number is written here
// should be PHI_PRECISION (currently 10^27) and it is the equivalent to the
// number: 11,525 / 99,999 / 1,000
uint256 constant GENIUS_RATIO = 115251152511525115251152;
// = 4.236% APY (phi^3 / 100) -- based on 360 days per year.
// = 4.3% APY (based on 365.24 days per year)
// = 4.299 033 081 (more precisely)

// TODO: remove this :)
// Fun fact....
// 1/4444 =
// 2250 / 9,999 / 1,000 =
// 0.0002250(repeating)
// = 8.4369 79903 % APY (when APY is based on 360-day cycles)
uint256 constant BRILLIANT_RATIO = 225022502250225022502250;

//uint256 constant MAX_SHARE_RATE = type(uint64).max;
uint256 constant MAX_DAILY_INFLATION = type(uint64).max;
// ^-- TODO: instead of calling this "INFLATION", let's call it "mintable".
//           ...even BETTER to call it "Mine-able", since this is the maximum
//           amount that can granted to miners per day.
//
// New objective is to get rid of the word "inflation" and call it something like
// "new resources that can be mined".

uint256 constant CALENDAR_MAX_DAYS = 2**24 - 1;
uint256 constant CALENDAR_MAX_PERIODS = 2**16 - 1;
uint128 constant CALENDAR_MAX_PPS = type(uint128).max;

// Precision values
uint256 constant PHI__TO__GENIUS_PRECISION = 10 ** 18;

/**
 * @dev Genius/Share Premium values and Miner weight calculations to obtain new
 * premium values.
 */
uint32 constant MAX_PREMIUM_LEVEL = type(uint32).max;

// Fibonacci
uint8 constant TOTAL_STEP_SIZES = 18;

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract Calendar is GeniusCore, WeightedByShares {
    constructor() {
        _v1calendar = ICalendarV1(V1_GENIUS_CONTRACT_CALENDAR);

// TODO: migration
        // Migrate Genius V1 contract state -- and all state data.
        // Damn, this gone be expensive :(
//        premiumLevel =

        // When migrating the summary days, we will likely have to recreate them
        // entirely due to the new summary day format :|  incentivize the crowd
        // to create these instead of the deployer?
    }

/**
 * @notice The first 18 Fibonacci numbers, used as step sizes for data storage.
 * @dev Using Fibonacci numbers as step sizes allows for efficient data aggregation
 * and retrieval by leveraging the properties of the Fibonacci sequence.
 * The sequence starts with 1, 2 (instead of the traditional 1, 1) to better align with
 * the use case of storing performance data. The largest step size is 4181, which is
 * the 18th Fibonacci number, and is chosen to fit within a uint16 data type.
 */
//    uint16[TOTAL_STEP_SIZES] public stepSizes = [
//        1, 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181
//    ];


    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.

    ICalendarV1 internal _v1calendar;

    /***************************************************************************
     *
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/

    /**
     * @dev The performance for the Day -- these performance metrics are *NOT*
     * summarized, and therefore, they will be emitted separately.
     */
    event PerformanceDay(
        uint24 index,
        uint64 minted,
        uint88 revenue,
        // Theoretical maximum in 1,000 years for Advanced Shares is ~88.7 bits
        uint96 advShares,
        // Although the theoretical maximum is ~88.7 bits, Basic Mining will be
        // capped at type(uint88).max by the Miners contract.
// TODO: --^
        uint88 basicShares,
        uint88 advMining,
        uint88 basicMining
    );

    /**
     * @dev This logged data will only be available on the daily summaries, not
     * on the periods for multiple days.
     */
    event New1daySummary(
        address beneficiary,
        uint24 index,
// TODO: update public documentation on 112 -> 128 change
        uint128 advPps,
        uint128 basicPps
    );

    /**
     * @dev 10-, 100-, and 1,000-day period summaries.  Note that there is less
     * data, and some of the available data must be larger in storage size.
     */
    event New10daySummary(
        address beneficiary,
        uint24 index,
// TODO: JOHNATHAN: the minted/revenue won't be included in the logging.  What is the UI
// to do about this?  Will the UI be fine building a 10/100/1000 day summary for the past
// 12 years of data by using the graph or even storing the user's client data into the
// browser storage?
//
// Also, update the public docs on this change :)
//
//        uint72 minted,
//        uint88 revenue,
        uint128 advPps,
        uint128 basicPps
    );

    event New100daySummary(
        address beneficiary,
        uint24 index,
// TODO: JOHNATHAN: same note
//        uint72 minted,
//        uint88 revenue,
        uint128 advPps,
        uint128 basicPps
    );

    event New1000daySummary(
        address beneficiary,
        uint24 index,
// TODO: JOHNATHAN: same note
//        uint80 minted,
//        uint88 revenue,
        uint128 advPps,
        uint128 basicPps
    );

    // Fibonacci Storage
    /**
     * @dev Event emitted when a new PPS summary is added to the Fibonacci Storage.
     * The event includes the step size, beneficiary address, index, and the advanced
     * and basic performance points (PPS) for the period.
     */
    event FibPpsSummary(
        uint16 indexed stepSize,
        address indexed beneficiary,
        uint256 indexed index,
        uint128 advancedPps,
        uint128 basicPps
    );

    event PremiumIncrease(uint32 newLevel);
    event PremiumDecrease(uint32 newLevel);

    /***************************************************************************
     *
     *
     * Storage Data Structures
     *
     *
     **************************************************************************/

    // GENIUS V1 - For Exodus purposes
// TODO remove all Cache structs for v1 (if they remain unused with the exodus),
// If they remain, move them to the Memory Data Structures section.
    struct v1_GeniusDaySummaryCache {
        uint256 newInflation;
        uint256 redistribution;
        uint256 basicShares;
        uint256 advShares;
    }

    struct v1_GeniusDaySummaryStore {
        uint64 newInflation;
        uint80 redistribution;
        uint96 basicShares;
        uint96 advShares;
    }

// TODO remove all Cache structs for v1 (if they remain unused with the exodus),
// If they remain, move them to the Memory Data Structures section.
    struct v1_Genius10DaySummaryCache {
        uint256 newInflation;
        uint256 redistribution;
        uint256 basicPayoutPerShare;
        uint256 advPayoutPerShare;
    }

    struct v1_Genius10DaySummaryStore {
        uint72 newInflation;
        uint80 redistribution;
        uint104 basicPayoutPerShare;
        uint104 advPayoutPerShare;
    }

// TODO remove all Cache structs for v1 (if they remain unused with the exodus),
// If they remain, move them to the Memory Data Structures section.
    struct v1_Genius100DaySummaryCache {
        uint256 newInflation;
        uint256 redistribution;
        uint256 basicPayoutPerShare;
        uint256 advPayoutPerShare;
    }

    struct v1_Genius100DaySummaryStore {
        uint72 newInflation;
        uint88 redistribution;
        uint104 basicPayoutPerShare;
        uint104 advPayoutPerShare;
    }

// TODO remove all Cache structs for v1 (if they remain unused with the exodus),
// If they remain, move them to the Memory Data Structures section.
    struct v1_Genius1000DaySummaryCache {
        uint256 basicPayoutPerShare;
        uint256 advPayoutPerShare;
    }

    struct v1_Genius1000DaySummaryStore {
        uint104 basicPayoutPerShare;
        uint104 advPayoutPerShare;
    }

    /***************************************************************************
     *
     *  GENIUS V2 DATA STORAGE STRUCTURES
     *
     **************************************************************************/

    struct TodayStorage {
// NOTE: this was uint256 public dailyPenalties;
// must be at least uint88
        uint128 revenue;
// NOTE: this *was* the 'penalty counter'
        uint32 premium;

        // NOTE: when all available periods have been summarized, the "Current
        // Genius Day" is at least the summary count.  For the most recent
        // Genius Day, regardless of the number of summaries built, use
        // {currentGeniusDay}.
        //
        // Therefore, if all of the days possible to be summarized were just
        // summarized and written to storage, and if {currentGeniusDay} returns
        // the value 10, then the value of `daySummaries` will be 10, meaning
        // that the last day to be summarized was Genius Day 9.  All Genius Days
        // start on day 0.  Only the UI will add 1 to this number simply because
        // people get weird-ed out when they see a 0th day :)
        uint32 daySummaries;

        // The number of periods (by day) that have been summarized
        uint16 _10daySummaries;
        uint16 _100daySummaries;
        uint16 _1000daySummaries;
// TODO: set to 'unused' if it will remain unused.  I believe it is better that
// the name "reserved" is kept after development to indicate that that data can
// be used in the future.  (And will have access functions!)
        uint16 unused;
    }

    /**
     * @dev The maximum amount of Genius Performance Per Share, when the Genius
     * amount is scaled up an additional 9 digits of precision, which will now
     * be considered PPS_PRECISION (13 or 18 digits), is 128 bits.
     */
    struct PerformanceStorage {
        uint128 advanced;
// TODO: research:
// We may be able to stuff more info in here... such as the extra revenue =X
// Since Basic PPS is capped at a certain level under the Advanced PPS, the
// size may be down-sized to uint80, thus freeing up resources for other data
// storage.
        uint128 basic;
    }

    /***************************************************************************
     *
     *
     * Memory Data Structures
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     * LEGACY
     * GENIUS V1 STATE DATA
     * --> These will all be deprecated
     *
     * TODO: delete this line after reading this: if there is no Genius v1 state
     * data, such as with brand new contracts or Genius v2-only contracts, then
     * this comment block is useless and should be removed entirely.
     *
     * The purpose of this coding section is to help with converting the Genius v1
     * contract to a Genius v2 contract.  We should organize the code so that we are
     * completely aware of which state data will *only* remain as Genius v1.  Once
     * we are done with the contract, all state variables under this section can be
     * removed to lessen the contract byte size.
     *
     **************************************************************************/

    // Information about the current day period

// NOTE: the minimum share rate in 1000 years is 2^58.016
// ...but the Share rate will depend on how much interest miners will have made
// in the future.  Including extra revenue!  Therefore, it is quite unpredictable
// how high the share rate can get.  Below, the max share rate is set to 2^80-1,
// but it is also possible that we can safely deal with a max share rate of
// 2^64 or 2^72, right? :)
//
// Since the maximum GENI to convert to shares is 4.444 Billion GENI, or 2^61.9,
// And if we set the max share rate to 2^64-1, then this is like saying that the
// maximum-sized miner is only able to get...like 4 shares.  And mining that is
// smaller than that will have fractions of a share.

// TODO V2: is it more optimal to have this be uint24 => Struct?  Since the
// maximum number of days Genius will run is capped at ~16.7 million...
//
// TODO: which is the best way to store this?
//      - fixed array (2^24-1 elements!)
//      - dynamic array
//      - mapping (as it currently is)
//
// ^-- Answer: better to store it as a fixed array.

    mapping(uint256 => v1_GeniusDaySummaryStore) public geniusDaySummaryStore;
    mapping(uint256 => v1_Genius10DaySummaryStore) public genius10DaySummaryStore;
    mapping(uint256 => v1_Genius100DaySummaryStore)
        public genius100DaySummaryStore;
    mapping(uint256 => v1_Genius1000DaySummaryStore)
        public genius1000DaySummaryStore;

    // Fibonacci Mappings
    /**
     * @notice Mapping from step size to day to PerformanceStorage, storing aggregated performance data.
     * @dev This mapping allows for efficient retrieval of aggregated performance data based on
     * the step size and day. For example, `performanceData[13][26]` stores the aggregated
     * performance data for days 14 to 26 using step size 13.
     */
    mapping(uint256 => mapping(uint256 => PerformanceStorage)) public performanceData;

    /**
     * @notice Mapping to store the count of summaries for each step size.
     * @dev This mapping can be used to track how many summaries have been aggregated for each step size.
     * For example, `nextSummaryIndex[13]` would be 0 if only thirteen days have been summarized using step size 13.
     */
    mapping(uint256 => uint256) public nextSummaryIndex;


    /***************************************************************************
     *
     * PUBLIC ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Data that appears in both Genius v1 and v2

    // Genius v1

    // Genius v2
    TodayStorage public today;
    PerformanceStorage[CALENDAR_MAX_DAYS] public forDay;
    PerformanceStorage[CALENDAR_MAX_PERIODS] public for10day;
    PerformanceStorage[CALENDAR_MAX_PERIODS] public for100day;
    PerformanceStorage[CALENDAR_MAX_PERIODS] public for1000day;
// ^-- make groups of 9, 67, and 9*67 ???

    /***************************************************************************
     *
     * INTERNAL ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Data that appears in both Genius v1 and v2

    // Genius v1

    // Genius v2

    /***************************************************************************
     *
     * PRIVATE STATE DATA -- Abstract Contracts ONLY!!!
     *
     * For abstract contracts, the private members will be within their very own
     * section.  If this contract is not abstract, do not implement private
     * members, and remove this comment block!
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT-PRIVILEGED EXTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

// DEVELOPMENT MODE
    uint256 public devDayTempo;

// DEVELOPMENT MODE
    function setTempo(uint256 daySizeInSeconds)
        external forDevelopment onlyGrantor
    {
        uint256 tempo = devDayTempo;
        if (tempo != 0 && daySizeInSeconds > devDayTempo) {
            // Only allow the tempo to be increased.  If we decrease the tempo,
            // then this will be like "going back in time", and this can be very
            // troublesome!  Lots of unexpected and unanticipated (and un-
            // supported) results will come if we decrease the tempo.
            devDayTempo = daySizeInSeconds;
        }
    }


// DEVELOPMENT MODE
    function getTempo() external forDevelopment view returns(uint256 tempo) {
        tempo = devDayTempo;
    }

    /**
     * @dev Increases the daily revenue accounting
     */
    function increaseRevenue(uint256 rev) external {
// TODO: does this need to be nonReentrant?
        if (msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_TOKEN)
        {
            revert EUnauthorized();
        }

        today.revenue += uint128(rev);
    }

    /**
     * @dev Decreases the Mining population (based on Mining Shares)
     */
    function decPopulation(uint256 shares) external {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }
        _decPopulation(shares);
    }

    /**
     * @dev Performs all necessary functions when a Miner accesses rewards early
     * @param beneficiary the beneficiary of any Summary Rewards
     * @param start the day to start collecting rewards
     * @param last the last day to collect rewards
     * @param mintNft will only be used if the caller earns Summary Rewards
     * @return dist is the distribution amounts per account
     */
    function eraMiningRewards(
        address beneficiary,
        uint256 start,
        uint256 last,
        uint256 mintNft
    ) external returns(RewardsDist memory dist) {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        // STEP 1: ensure that *all* summary periods are up to date
        TodayStorage memory t = today;
// TODO: research
// Is it better to call {_summarizeServedPeriods} ?  Check the note above that
// function declaration to determine if the functions should be refactored,
// combined, etc.
//
// TODO: CCC policy
// This function calls Genius to payout the rewards.  Perhaps the function can
// be modified to NOT call the Genius contract and instead pass the necessary
// data here so that the calling function (from the Rewards contract) can
// batch all of the data over to Genius?
        _summarizeAllPeriods(t, PackedCalendarEndMining({
            msgSender: beneficiary,
            lastDayServed: uint24(last),
            cgd: uint24(currentGeniusDay()),
            mintNft: mintNft == 0 ? false : true,
            unused: 0
        }));

        // this also calculates the day summaries redundantly
        // use _summarizeAllFibPeriodsThrough to do no day calcs
        // Fibonacci Storage
//        _calculateAndSummarizeAllFibPeriodsThrough(t, PackedCalendarEndMining({
//            msgSender: beneficiary,
//            lastDayServed: uint24(last),
//            cgd: uint24(currentGeniusDay()),
//            mintNft: mintNft == 0 ? false : true,
//            unused: 0
//        }), type(uint256).max);

        // STEP 2: calculate the full amount of rewards--and the proper revenue
        // split--gained from the Exiled Supply.
// TODO: gas optimization
// Since the Payout only needs to be concerned with the `reward` and `treasury`
// amount, make another Genius Core pure function to handle only calculating these
// 2 variables.
        dist = _rewardsDist(_totalPps(start, last, 1));

        // STEP 3: grab the portion of the rewards that will become revenue for
        // the Genius economy.
// TODO: gas optimization -- is there any way to write this value without the warm
// update?  I don't think there is, but good for another dev to review :|
        today.revenue += uint128(dist.revenue);
    }

    /**
     * @dev CCC for Rewards contract's Force Shutdown functionality
     * @param miner is the raw miner data
     * @param caller is the msg.sender that called Rewards {forceShutdown}
     * @param mintNft true or false
     */
    function forceShutdownRewards(
// TODO: possible future gas optimization
// May wanna pack these.  (Future proof.)
        LibGenius.MinerStorage memory miner,
        address caller,
        bool mintNft
    ) external returns (uint256 pps) {
        // NOTE: ultimately, this call originates from the Rewards contract,
        // which calls the Miners contract before calling this function.
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }
//        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
//            revert EUnauthorized();
//        }

        // STEP 1: summarize all periods so that their rewards are available
        TodayStorage memory t = today;
        _summarizeAllPeriods(t, PackedCalendarEndMining({
            msgSender: caller,
            lastDayServed: uint24(miner.startDay + miner.promiseDays - 1),
            cgd: uint24(currentGeniusDay()),
            mintNft: mintNft,
            unused: 0
        }));

        // this also calculates the day summaries redundantly
        // use _summarizeAllFibPeriodsThrough to do no day calcs
        // Fibonacci Storage
//        _calculateAndSummarizeAllFibPeriodsThrough(t, PackedCalendarEndMining({
//            msgSender: caller,
//            lastDayServed: uint24(miner.startDay + miner.promiseDays - 1),
//            cgd: uint24(currentGeniusDay()),
//            mintNft: mintNft,
//            unused: 0
//        }), type(uint256).max);

        // STEP 2: with a forced shutdown, we are decreasing the mining
        // population.
        _decPopulation(miner.share & MINER_SHARE_MASK_AMOUNT);

        // STEP 3: calculate the total Mining Performance Per Share
        pps = _totalPps(
            miner.eraStart == 0
                ? miner.startDay
                : miner.eraStart,
            miner.startDay + miner.promiseDays - 1,
            miner.share & MINER_SHARE_POLICY
        );
    }

    /**
     * @dev Registers a new Miner with the Calendar and all of its Calendar data
     * @return results is the results of summarizing the days.  Even if there
     * are no results, this struct is guaranteed to have the most current,
     * global Premium Level.
     */
    function newMiner(
// TODO: gas optimization: pack the owner, rewardShares, and mintNft values?
// They are exactly 256 bits...!
        address owner,
        uint256 rewardShares,
        LibGenius.ShareSummary memory ss,
        bool mintNft
// TODO: since creating a new Miner will most likely call the Genius contract
// in some way or form, we can grab the Genius Supply data from parameter input.
    ) external returns(CalendarResults memory results) {
// TODO: ensure no reentrancy attack
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        // STEP 1: save the premium level, as we will be reporting that to the
        // Miners contract.
        TodayStorage memory t = today;

        // STEP 2: increase the Miner population
        _incPopulation(rewardShares);

        // STEP 3: run calculations to summarize all prior single days.
        LibGenius.PackedCalendarSummarize memory sumPacked
            = LibGenius.PackedCalendarSummarize({
                mintNft: mintNft ? 1 : 0,
                summarizer: owner,
                // The necessary supply variables will be set automatically when we
                // set the reserve supply to 0.
// TODO: accept the miningSupply and the reserveSupply
// TODO: rename 'reserveSupply' to 'entireSupply' (search and rename! ...but make sure that's on this branch lawlz)
                miningSupply: 0,
                maxWork: 0,
                period: 1,
                reserveSupply: 0
            });

        // FINALLY: Ensure that the results have the latest premium
        results = _summarizeGeniusDay(t, sumPacked, ss);
        if (results.numPeriods == 0) {
            results.premiumLevel = t.premium;
        }
    }

    /**
     * @dev Prepares "end mining" data for the Rewards contract.
     */
    function endMining(
// TODO: gas optimization: we can definitely refactor the parameters passed here
// for better gas optimization.  This can be done now that the `miner` parameter
// structure was redefined.
        PackedCalendarEndMining calldata packed,
// TODO: SERIOUSLY need to pack MinerEnd
        LibGenius.MinerEndResults calldata miner
    ) external returns(LibGenius.RewardSummary memory rewardSummary) {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        // STEP 1: calculate the gross rewards earned by the Miner
        TodayStorage memory t = today;
// TODO: remove _subLimit0 for the subZeroFloor assembly function
        rewardSummary.premiumPoints = uint32(_subLimit0(
            t.premium,
            miner.data.premiumStart
        ));

// TODO: update... Isn't the PPS now a different base?  Like an extra precision?
// UPDATE IT!  Note that the ()'s must be used for & to yield the proper calculation.

// TODO: SERIOUS ISSUE!!!  It is possible that a (Basic) Miner will end on the
// day that it starts.  Under this condition, `lastDayServed` will be 0, meaning
// that rewards for this miner should not be calculated.

        rewardSummary.rewards = miner.lastDayServed == 0
            ? 0
            : uint80((miner.data.share & MINER_SHARE_MASK_AMOUNT)
// TODO: if overflow is not possible, then unchecked {}
// TODO: rename this to _minerTotalPerformance (it's less ambiguous)
// TODO: gas optimization: consider _totalPps parameter being uint8 or
// something instead of boolean ?
                * _totalPps(
                    miner.data.eraStart == 0
                        ? miner.data.startDay
                        : miner.data.eraStart,
                    miner.lastDayServed,
                    miner.data.share & MINER_SHARE_POLICY == 0 ? 0 : 1
                ) / SHARE_PRECISION
            );

        // Only when miners are early will they trigger to increase the
        // economy's Premium.
        if (miner.servedDays < miner.data.promiseDays) {
            _increasePremium(t, miner.data.share & MINER_SHARE_MASK_AMOUNT);
        }

        // STEP 2: calculate miner Early End (or Late End) Mining Premiums

        // if the miner is ending early OR the miner is ending beyond the grace period...
        unchecked {
        if (
            miner.servedDays < miner.data.promiseDays
            || miner.data.startDay + miner.data.promiseDays + 6 < packed.cgd
        ) {
            _summarizeAllPeriods(t, packed);

            // this also calculates the day summaries redundantly
            // use _summarizeAllFibPeriodsThrough to do no day calcs
            // Fibonacci Storage
//            _calculateAndSummarizeAllFibPeriodsThrough(t, packed, type(uint256).max);

            // Calculate the premiums for ending early or late.
            if (miner.data.eraStart == 0) {
                rewardSummary = endMinerPremium(miner, PackedEndMinerPremium({
                    cgd: uint24(packed.cgd),
                    grossRewards: rewardSummary.rewards,
// TODO: this is 1 read from storage =X  I do not believe we can get around it...
// but if there's a way... let's discuss!
                    premiumLevel: t.premium,
                    unused: 0
                }));
            }

            // Else this is an ERA Miner.  These will only ever end LATE, and
            // the Premium can only come from the Miner's Genius.
            else {
                rewardSummary.premiumGenius
                    = uint64(eraRsPremium(miner.data.genius));
// TODO: do we need to set Premium Rewards here to 0?  Or is it already set to
// zero?
            }
        }

        // Else the miner is ending on time
        else {
            // NOTE: when the miner ends "on-time", we won't catch-up and
            // summarize every single day, 10-day, 100-day, and 1,000-day
            // period summary.  Instead, since the owner of the miner was a
            // "good end user" and did the "good thing" by ending on-time, we
            // will only summarize the days and periods that enclose the days
            // served.
            //
            // Therefore, we must do this before we calculate the Total PPS and
            // rewards:
            //
            // 1) summarize all single-day summaries: only summarize the served
            //    days that have not yet been summarized.

            // NOTE: lastSummarizedDay = today.daySummaries - 1

// TODO: gas optimization: will be save any more than 4 bytes if we cache today's
// daySummaries?  Also, allocating that memory does not guarantee that we will save
// gas unless we are able to know whether or not the condition (below) is true.
//
// Seems like the UI can help us save gas by informing us whether or not to cache
// this value.  However, is the 4 pips of gas ever going to be cumulative and worth
// the efforts?

// TODO: gas optimization: it's possible we only need to pass the packed.lastDayServed
// (LAST DAY SERVED) here :)
// TODO: it looks like this functionality actually belongs in the Calendar...:)
// implement it here instead.

            _summarizeServedPeriods(t, packed);
            // this also calculates the day summaries redundantly
            // use _summarizeAllFibPeriodsThrough to do no day calcs
            // Fibonacci Storage
//            _calculateAndSummarizeAllFibPeriodsThrough(t, packed, packed.lastDayServed);
        }
        } // end unchecked

        // STEP 3: Premium Management
        //
        // Decrease the Mining Population for this level of Shares.  Notice that
        // if the premium was increased due to early ending, then this function
        // is deliberately performed afterwards.
        _decPopulation(
            miner.data.share & MINER_SHARE_MASK_AMOUNT);
    }

    /***************************************************************************
     *
     *
     * EXTERNAL VIEWS only for the UI (not internal, not public)
     *
     *
     **************************************************************************/

// TODO: gas optimization / CCC policy
// For any Genius contract functions that use this, is there a way to combine
// CCCs so that `today` is not read from disk again?
    function newGeniusDayTimestamp() external view returns(uint256 timestamp) {
        unchecked {
            timestamp = GENIUS_LAUNCH_TIME + today.daySummaries * 1 days;
        }
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev Gate to allow other contracts access to the abstract's Weight data
     */
    function shareWeight(uint256 shares) external view returns(uint256 w) {
        w = _shareWeight(shares);
    }

    /**
     * @notice Makes a Genius Summary with the Active Miner
     *
     * @dev Both packed parameters have a `mintNft` property.  Since this call
     * is all about making summaries, the `mintNft` property for the Packed
     * Calendar Summarize calldata will be used and `mintNft` for `miner` will
     * be ignored.
     *
     * @param miner is the Packed Active Miner information -- must be active!
     * @param packed are the Calendar Summarize parameters
     * @return rewards is the amount of rewards granted for the Miner making the
     * summary calculations (via this call).
     */
    function makeGeniusSummary(
        LibGenius.PackedActiveMiner calldata miner,
// TODO: since the parameters to run a calendar summary require an 'active miner',
// let's add the active miner data to PackedCalendarSummarize.
        LibGenius.PackedCalendarSummarize calldata packed
    ) external returns(uint256 rewards) {
// TODO: nonReentrant ???

// TODO: implementation: new rule is that users must have a Miner to do these
// things.  Perhaps the "active" revenue earned by miners should be recorded
// Emitted for the user's information? ;x  For example, if they get GENI from
// summarizing days (from creating a new miner) then it'll be kick ass to let
// the end user know that they made EVEN MORE SHIZ from their Miner ;D  By
// default, pick the "oldest miner"? ;x  Or the newest one? ;x  Probably the
// 'oldest known miner' will be the best one to know about -.-  Newest will be
// better (if that newest miner is still mining) because it shows the end user
// as making far more revenue than they thought!!  And it's more truthful!
//
// I believe the Miners contract should do this -- but if that contract is
// filled too much, than it makes sense. Having the Mining contract call this
// allows Miners contract to quickly check if the end user has Miners ;x

// TODO: gas optimization: we could possibly make another {active} function that
// will also return information useful for summarizing...such as the Mining
// supply :)

        // STEP 1: ensure that the user's Miner is active
// TODO: CCC policy
// How can we determine that the miner passed via parameter is an active miner
// while simultaneously calling the _v2miners contract?  Consider refactoring
// this part.
//
// If packed.period != 1, then load the miner and determine whether it's active
//
// Else: have the _v2miners.shareSummary() accept parameters to see if the Miner
// is active.  Hmmm, remember, we want to accomplish 2 things here:
//      1. This call to consume as less gas as possible (only 1 CCC to Miners)
//      2. The Miners contract size cannot go over the limitation!

//        if (_v2miners.active(msg.sender, miner.activeKey) == 0) {
// TODO: implement
        if (false) {
            revert EActiveMinerRequired();
        }

        // STEP 2: summarize the specified period
        TodayStorage memory t = today;

        unchecked {
        if (packed.period == 1) {
// TODO: test that this works!
            if (currentGeniusDay() == t.daySummaries) {
                revert ENo1daySummaryWork();
            }
// TODO: CCC policy
            rewards = SUMMARY_REWARD_1_DAY * _summarizeGeniusDay(
                t, packed, _v2miners.shareSummary()).numPeriods;
        }
        else if (packed.period == 10) {
// TODO: gas optimization: if the only possibility to revert is that
// daySummaries / 10 == _10daySummaries, then use == instead of <= for all of
// the if conditions within this function.
            if (t.daySummaries / 10 <= t._10daySummaries) {
                revert ENo10daySummaryWork();
            }
            rewards = SUMMARY_REWARD_10_DAYS * _summarize10days(t, packed);
        }
        else if (packed.period == 100) {
            if (t.daySummaries / 100 <= t._100daySummaries) {
                revert ENo100daySummaryWork();
            }
            rewards = SUMMARY_REWARD_100_DAYS * _summarize100days(t, packed);
        }
        else if (packed.period == 1000) {
            if (t.daySummaries / 1000 <= t._1000daySummaries) {
                revert ENo1000daySummaryWork();
            }
            rewards = SUMMARY_REWARD_1000_DAYS * _summarize1000days(t, packed);
        }
        else {
            revert DevInvalidPeriod(packed.period);
        }
        } // end unchecked

        // STEP 3: log an event that this Miner earned an Active reward

// TODO: research: if it is possible for newPeriods to be 0, then implement an
// if statement to stop the following, unnecessary gas expenditures!

// TODO: discuss: should the user be able to just choose any miner they want to
// get all of the active rewards?  Or should we just automatically have the
// 'oldest miner key' in the Miner Account keep track of all of the rewards? =X
// if we do this, we're going to want to call the _v2miners function at the
// very end... AND we are going to definitely want to nonReentrant =X  I'm pretty
// sure of it!
//
// TODO: JOHNATHAN: how does the ABI identify this event?  Since this event is
// not GeniusCore, I feel that the event will simply be whatever ABI for whatever
// contract emits it.  Therefore, any LibGenius events *may* want to become a part
// of GeniusCore, should contract size permit...

// TODO: discuss
// Perhaps put this to Genius (where the rewards are actually paid out)
// This will be easy if the miner.activeKey is available to the
// {_updateSupplyBySummary} function.
        emit LibGenius.MiningActiveReward(
            msg.sender,
//            GENIUS_CONTRACT_TOKEN,
            uint24(miner.activeKey),
            uint96(rewards),
            ActiveRewards.SummaryCalculations
//            AR_CALENDAR_SUMMARY
        );
    }

// TODO: ^-- Summarize flow will be...
//  - 1: Make call will be external -- calls Local only if Local is able to tell
//      that Make called it.  Maybe there's an external and internal version of Local?
//  - 2: Local call is external -- privileged to 'this' contract (how do we know that
//      'this' contract is being called via Make call?)
//  - 3: Call the internal _summarize

    /**
     * @dev EXTERNAL VIEW, return genius day summary array specified by start and end index offsets
     * @param offset start index of snapshot
     * @param length of snapshot
     */
// NOTE: used by the UI
//    function geniusSummarySnapshot(uint256 startIndex, uint256 endIndex)
    function geniusSummarySnapshot(uint256 offset, uint256 length)
        external view returns(PerformanceStorage[] memory summaries)
    {
        if (length > 0) {
            uint256 i;
            summaries = new PerformanceStorage[](length);
            do {
                unchecked {
                    summaries[i] = forDay[offset + i];
                    ++i;
                }
            } while(i < length);
        }
    }

    /**
     * @dev EXTERNAL VIEW, return genius 10 day summary array specified by start and end index offsets
     * @param offset start index of snapshot
     * @param length of snapshot
     */
// NOTE: used by the UI
//    function genius10DaySummarySnapshot(uint256 startIndex, uint256 endIndex)
    function genius10DaySummarySnapshot(uint256 offset, uint256 length)
        external view returns(PerformanceStorage[] memory summaries)
    {
        if (length > 0) {
            uint256 i;
            summaries = new PerformanceStorage[](length);
            do {
                unchecked {
                    summaries[i] = for10day[offset + i];
                    ++i;
                }
            } while(i < length);
        }
    }

    /**
     * @dev EXTERNAL VIEW, return genius 100 day summary array specified by start and end index offsets
     * @param offset start index of snapshot
     * @param length of snapshot
     */
// NOTE: used by the UI
//    function genius100DaySummarySnapshot(uint256 startIndex, uint256 endIndex)
    function genius100DaySummarySnapshot(uint256 offset, uint256 length)
        external view returns(PerformanceStorage[] memory summaries)
    {
        if (length > 0) {
            uint256 i;
            summaries = new PerformanceStorage[](length);
            do {
                unchecked {
                    summaries[i] = for100day[offset + i];
                    ++i;
                }
            } while(i < length);
        }
    }

    /**
     * @dev EXTERNAL VIEW, return genius 1000 day summary array specified by start and end index offsets
     * @param offset start index of snapshot
     * @param length of snapshot
     */
// NOTE: used by the UI
    function genius1000DaySummarySnapshot(uint256 offset, uint256 length)
        external view returns(PerformanceStorage[] memory summaries)
    {
        if (length > 0) {
            uint256 i;
            summaries = new PerformanceStorage[](length);
            do {
                unchecked {
                    summaries[i] = for1000day[offset + i];
                    ++i;
                }
            } while(i < length);
        }
    }

// TODO -- optimize
// Fibonacci data storage
/**
     * @notice Retrieves a snapshot of performance data for a given step size, offset, and length.
     * @dev This function returns an array of PerformanceStorage structs containing the performance
     * data for the specified range. The function requires that the step size is valid, as defined
     * by the isValidStepSize function.
     * @param stepSize The step size for which to retrieve the performance data.
     * @param offset The starting index of the snapshot.
     * @param length The number of data points to include in the snapshot.
     * @return summaries An array of PerformanceStorage structs containing the performance data.
     */
    function geniusFibSnapshot(uint16 stepSize, uint256 offset, uint256 length)
        external view returns (PerformanceStorage[] memory summaries)
    {
        require(isValidStepSize(stepSize), "Invalid step size");
        if (!isValidStepSize(stepSize)){
            revert EInvalidStepSize(stepSize);
        }
        if (length > 0) {
            summaries = new PerformanceStorage[](length);
            for (uint256 i = 0; i < length; ++i) {
                summaries[i] = performanceData[stepSize][offset + i];
            }
        }
    }

// TODO -- optimize
// Fibonacci data storage
    /**
     * @dev Checks if a given step size is valid (i.e., present in the stepSizes array).
     * @param stepSize The step size to check.
     * @return bool True if the step size is valid, false otherwise.
     */
    function isValidStepSize(uint16 stepSize) private view returns (bool) {
        uint256[TOTAL_STEP_SIZES] memory stepSizes = [
            uint256(1), 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181
        ];
        for (uint256 i = 0; i < TOTAL_STEP_SIZES; i++) {
            if (stepSizes[i] == stepSize) {
                return true;
            }
        }
        return false;
    }


    /**
     * @dev EXTERNAL VIEW, return share data snapshot
     */
// TODO: JOHNATHAN:
// You will need to grab this information from the Miners contract

// NOTE: used by the UI
// TODO: does the UI need this?  if so, the UI can grab this information from
// the Miners contract.  Likewise, the Miners contract may have enough byte
// space remaining to have this implemented.
//    function sharesSnapshot()
//        external
//        view
//        returns (
//            uint256,
//            uint256,
//            uint256,
//            uint256,
//            uint256,
//            uint256,
//            uint256
//        )
//    {
//        return (
//            shareRate,
//            basicShares,
//            basicSharesNext,
//            advShares,
//            advSharesNext,
//            basicShares + advShares,
//            basicSharesNext + advSharesNext
//        );
//    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /**
     * @notice Fetches the Total PPS for a given range of Genius Days
     * @param packed parameters:
     *      - uint64 startDay
     *      - uint64 lastDayServed
     *      - uint128 policy
     * @return pps the total Performance Per Share for this policy's range
     */
    function totalPps(LibGenius.PackedTotalPps calldata packed)
        external view returns(uint256 pps)
    {
        pps = _totalPps(packed.startDay, packed.lastDayServed, packed.policy);
    }

    // Fibonacci Storage
    /**
     * @notice Fetches the Total PPS for a given range of Genius Days
     * @param packed parameters:
     *      - uint64 startDay
     *      - uint64 lastDayServed
     *      - uint128 policy
     * @return pps the total Performance Per Share for this policy's range
     */
    function totalPpsFib(LibGenius.PackedTotalPps calldata packed)
        external view returns(uint256 pps)
    {
        pps = _totalPps(packed.startDay, packed.lastDayServed, packed.policy);
    }


    function _totalPps(uint256 startDay, uint256 lastDayServed, uint256 policy)
        internal view returns(uint256 pps)
    {
// TODO: gas efficiency: is it faster to return uint256 ?
        // Each Genius "Period" (p) will be either 1, 10, 100, or 1000.  We will
        // uint16 because it will consume 7x less gas than uint256[].
        uint16[7] memory p = [1, 10, 100, 1000, 100, 10, 1];

// TODO: test cases:
// consider making a spreadsheet for all of these calculations, and go by each
// possible miner serving day (to see if there are any issues!)

        // Since Genius only supports ~1,000 years of operation, `offset` will
        // be a day number that fits into 24 bits.
        uint256 offset = startDay;

        // Reads is equal to the maximum period's number of days (1,000)
        uint256 reads;
        uint256 i;

        do {
            // PART 1: find the offset day to start reading from
            if (offset != 0) {
                unchecked {
// TODO: gas efficiency: which is faster? offset = offset + ? or offset += ?
                    offset += p[i - 1] * reads;
//                    offset = offset + p[i - 1] * reads;
                }
            }

            // FLOOR((
            //      MIN(StartOffset(i, x[i])+(x[i]*10-MOD(StartOffset(i, x[i]),x[i]*10)),
            //          last_served_day+1)
            //      - StartOffset(i, x[i])
            //  ) / x[i], 1
            // )

            // If the period we are inspecting is any period other than the
            // 1000-day period...
// TODO: gas optimization:
// There will be 7 possibilities, and we are looping through all of them.  Is it
// better on gas to short circuit the if condition with 'i == 3' and then else?
// Or is it better to start with 'i != 3' ?

            // PART 2: find the number of days to read from (and including) this
            // offset until the next period's offset day.
            if (i != 3) {
//                uint256 nextOffset = offset[i]
//                    + (p[i] * 10 - (offset[i] % (p[i] * 10)));
//                uint256 minValue = nextOffset < endDay ? nextOffset : endDay;
//                uint256 checkPoint = (_min(nextOffset, endDay) - offset[i]) / p[i];
                reads = (
                    _min(
                        offset + (p[i] * 10 - offset % (p[i] * 10)),
                        lastDayServed + 1 // endDay
                    ) - offset) / p[i];

                if (reads > 9) {
                    reads = 0;
                }
            }

            // Else if this is the 1000-day period (3)
            else {
                // Since we know this is the 1000-day period, we can simply
                // replace `p[i]` with 1000.  No need to use extra gas :)
                unchecked {
                    // (End Day - Offset) / 1000
                    reads = (lastDayServed + 1 - offset) / 1000;
                }
            }

            // PART 3: read the PPS calculations for the period.
            //
            // If we have no PPS calculations to read for this period, then move
            // onto the next period! :)
            if (reads != 0) {
                // `j` is the summary record index for the PPS summary period
                uint256 j = offset / p[i];
// TODO: gas optimization:
// is it worth it to save to memory?  At the most, 'end' will be calculated 10 times,
// and therefore, if the math operation cost * 10 is less than the memory for storage,
// then it is better that we do not store this variable.  Otherwise, and my intuition
// tells me this is a better option for gas consumption, we will store the value of the
// finished record to where WE WILL READ ALL PRIOR RECORDS.
                uint256 finished = j + reads;

                do {
                    if (p[i] == 1) {
                        unchecked {
                            pps += policy == 0
                                ? forDay[j].basic
                                : forDay[j].advanced;
                        }
                    }
                    else if (p[i] == 10) {
                        unchecked {
                            pps += policy == 0
                                ? for10day[j].basic
                                : for10day[j].advanced;
                        }
                    }
                    else if (p[i] == 100) {
                        unchecked {
                            pps += policy == 0
                                ? for100day[j].basic
                                : for100day[j].advanced;
                        }
                    }

                    // Must be reading the 1000-day periods
                    else {
                        unchecked {
                            pps += policy == 0
                                ? for1000day[j].basic
                                : for1000day[j].advanced;
                        }
                    }

                    unchecked {
                        ++j;
                    }
                } while(j < finished);
            }

            unchecked {
                ++i;
            }
        } while(i < 7);
    }

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    // Fibonacci Storage
    // TODO -- optimize
    /**
     * @notice Calculates the total performance points (PPS) between the specified start and end days.
     * @dev This function iterates through the available step sizes to efficiently calculate the sum
     * of performance data for the given range. It uses the performanceData mapping to retrieve the
     * stored values for each step size. The policy parameter determines whether to sum basic or advanced
     * performance data.
     * @param startDay The starting day for the calculation.
     * @param lastDayServed The ending day for the calculation.
     * @param policy The policy to determine which type of performance data to sum (0 for basic, 1 for advanced).
     * @return pps The total sum of performance points for the specified range and policy.
     */
    function _totalPpsFib(uint256 startDay, uint256 lastDayServed, uint256 policy)
        internal view returns (uint256 pps)
    {
        uint256 remainingDays = lastDayServed - startDay + 1;
        uint256[TOTAL_STEP_SIZES] memory stepSizes = [
            uint256(1), 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181
        ];
        while (remainingDays > 0) {
            uint256 selectedStepSize = 0;
            for (uint256 i = stepSizes.length - 1; i > 0; i--) { // Start from i > 0 to skip step size 1
                uint256 stepSize = stepSizes[i];
                if (remainingDays >= stepSize) {
                    selectedStepSize = stepSize;
                    break;
                }
            }

            if (selectedStepSize != 0) {
                uint256 index = (startDay - 1) / selectedStepSize;
                PerformanceStorage storage data = performanceData[selectedStepSize][index + 1];
                pps += (policy == 1) ? data.advanced : data.basic;
                startDay += selectedStepSize;
                remainingDays -= selectedStepSize;
            }
        }

        return pps;
    }


    /**
     * @dev internal function to store and summarize genius day accounting
     * @param t cached "today" data that must be written to storage
     * @param packed Data necessary for this function (see struct declaraction)
     * @param shares information on Genius Advanced/Basic Shares
     * @return results  structure of Calendar Results
     */
    function _summarizeGeniusDay(
        TodayStorage memory t,
        LibGenius.PackedCalendarSummarize memory packed,
        LibGenius.ShareSummary memory shares
    ) internal returns(CalendarResults memory results) {
        // GAS INTENTION:
        //
        // We will put more gas expenses onto the callers who are summarizing a
        // day versus the callers who are FORCED to summarize a day because they
        // are starting / ending mining.  Do this because the ones who merely
        // call the Calendar contract functions are doing it for the incentive.
        // The intention is for Miners to pay less in gas.

        if (currentGeniusDay() > t.daySummaries) {
            // Gas: this becomes a "warm" read and is +100 gas instead of +2100
            uint256 localGeniusDay = t.daySummaries;
            uint256 cgd = currentGeniusDay();

            unchecked {
                if (packed.maxWork == 0 || packed.maxWork > cgd - localGeniusDay) {
                    packed.maxWork = uint16(cgd - localGeniusDay);
                }
            }

            // If we do not have the Reserve Supply amounts, under the
            // circumstance where the Genius contract was not the caller of this
            // function, then grab them from the Genius contract directly, here.
// TODO: rename to 'entire supply' since that's what we are calling it now...!
            if (packed.reserveSupply == 0) {
                IERC1618.SupplyAccounting memory s = _v2genius.supply();
                packed.miningSupply = uint88(s.mining);
                packed.reserveSupply = calculateReserveSupply(s);
            }

            // Assume when 'advanced' is 0, this means that we need to load the
            // system share information and that it has not been loaded from the
            // function that message sender.  Of course, this only becomes
            // redundant at the very beginning of GENI--when the total Advanced
            // Shares within the system actually *is* zero!
            if (shares.advanced == 0) {
                shares = _v2miners.shareSummary();
            }

            uint256 newInflation;
            uint256 shareRateInc;
            // although it's tempting to remove `i`, we'll need it with this do/
            // while loop.
            uint256 i;

            do {
                // Overflow not possible:
                // max value = (2^88 - 1) * 10^27 --> 177.69 bits
                unchecked {
                    newInflation = packed.reserveSupply * GENIUS_RATIO
                        / PHI_PRECISION;
                }

                if (newInflation > MAX_DAILY_INFLATION) {
                    newInflation = MAX_DAILY_INFLATION;
                }

                if (packed.mintNft != 0) {
                    unchecked {
// TODO: why not pack the summarizer in with the PackedMintNft data?
                        _v2nftController.mintNft(packed.summarizer, PackedMintNft({
                            chances: uint96(PHI_PRECISION),
                            mode: 0,
                            weight: 0,
                            salt: uint40(10000 + i),
                            unused: 0
                        }));
                    }
                }

                // Write the Performance Per Share to storage
                PerformanceStorage memory perf = PerformanceStorage({
                    advanced: uint128(calculatePps(true, localGeniusDay, newInflation,
// TODO: update dailyPenalties to hold the revenue amount ;x where do we store that???
// TODO: now definitely consider storing 'today' ... because we do keep accessing it...
// but is it worth the 96 bytes per 1 extra slot of memory?  reading from storage again
// will only be 100 bytes each time, because the storage is now considered "warn" after
// it is first read within a transaction...
                        t.revenue, shares.advanced, shares.basic)),
                    basic: uint128(calculatePps(false, localGeniusDay, newInflation,
                        t.revenue, shares.advanced, shares.basic))
                });
                forDay[localGeniusDay] = perf;

                // Fibonacci Storage
//                performanceData[1][localGeniusDay] = perf;

// TODO: since we are already calculating the basic/adv PPS, will it make sense to save
// those values to storage?  Alternatively, we can re-calculate them again; however, if
// the gas costs for the math operations will cost more than 2100 gas, then it will be
// worth storing the values and reading them from disk later.

                // If msg.sender comes from a contract, it will be either miner or genius contract
                // contract calls forward msg.sender to _summarizer
                // If it comes from EOA, then msg.sender is a _summarizer as beneficiary
// TODO: re-strategize the logs -- talk w/ Johnathan
//                emit NewDaySummary(_summarizer, localGeniusDay,
//                    newInflation, geniusDaySummary.redistribution,
//                    basicPps, advPps,
//                    basicShares, advShares,
//                    _v2genius.basicLockedSupply(), _v2genius.advLockedSupply());

// TODO: JOHNATHAN: should we even log the advPps and basicPps?  We can save more gas
// for the end user by not logging that data (and the UI can grab the data from the
// contract state...)
                emit New1daySummary(
                    packed.summarizer,
                    uint24(localGeniusDay),
                    uint112(perf.advanced),
                    uint112(perf.basic)
                );

                // NOTE: these logs were broken up because of Stack Too Deep :(
// TODO: can this also emit the APY for basic and advanced miners?
                emit PerformanceDay(
                    uint24(localGeniusDay),
                    uint64(newInflation),
                    uint88(t.revenue),
                    uint96(shares.advanced),
                    uint88(shares.basic),
                    uint88(uint256(packed.miningSupply) - shares.basicMining),
                    uint88(shares.basicMining)
                );

                unchecked {
                    if (localGeniusDay % 90 == 0) {
                        _decreasePremium(t);
                    }
                }

// TODO: grab the "next" values from the Miners contract
// (or the packed variable?

                // STEP ___________: reset daily count variables

                if (shares.advancedPending != 0 || shares.basicPending != 0) {
                    if (shares.advancedPending != 0) {
                        unchecked {
                            shares.advanced += shares.advancedPending;
                        }
                        shares.advancedPending = 0;
                    }

                    if (shares.basicPending != 0) {
                        unchecked {
                            shares.basic += shares.basicPending;
                        }
                        shares.basicPending = 0;
                    }
                }

                // Avoid an unnecessary update (write) operation
                if (t.revenue != 0) {
                    today.revenue = 0;
                }

                // For now, the amount that the Share Rate increases will be a
                // PHI_PRECISION'd number.  Later, we'll adjust the precision :)
                unchecked {
                    // Overflow not possible since the `maxWork` that we can
                    // summarize is limited to the max amount of Genius Days.
                    // log2((phi*10^27 * ((2^24-1) / 360 + 1)) * (2^24-1)) ~ 129
                    shareRateInc += PHI * (localGeniusDay / 360 + 1);
                    ++localGeniusDay;
                    ++i;
                }
            } while(i < packed.maxWork);
            // ^-- for (uint256 i = 0; i < packed.maxWork; i++)

            // We divide by 10**18 at the end because PHI is at 27 precision,
            // and we need to scale down to GENIUS_PRECISION :) 27 - 18 = 9
            // decimals for the share rate.
            unchecked {
                // Maximum value of `shareRateInc` is ~40 bits:
                // log2((phi*10^27 * ((2^24-1) / 360 + 1)) * (2^24-1) / 10^27)
                //
                // And therefore, we will not lose any significant bits upon
                // truncating the larger bits :)
// TODO: doesn't the increase need to be divided by PHI and *then* divided by
// Genius Precision?  Makes sense since it'd be a precision of 27 -> 18, so
// perhaps a better name is PHI__TO__GENIUS_PRECISION ???
                shareRateInc /= PHI__TO__GENIUS_PRECISION;
            }

// TODO: gas optimization: is it better on gas to set the values as
//      1. = CalendarResults({ ... }); ?
//      or...
//      2. results.minted = ..., results.shareRateInc = ... etc. ?
            results.minted = uint128(newInflation);
            results.shareRateInc = uint64(shareRateInc);
            results.numPeriods = uint32(packed.maxWork);
            results.premiumLevel = t.premium;

            if (msg.sender == GENIUS_CONTRACT_MINERS) {
                // The Miners contract executed this function, and therefore,
                // execute all necessary Genius contract accounting.
                _v2genius.updateSupplyBySummary(
                    packed.summarizer, packed.period, results);
            }
            else {
                // The Genius contract executed this function, and therefore,
                // execute all necessary Mining contract daily updates in one
                // single CCC.
// TODO: is it possible to combine this into 1 CCC ?  We are already (possibly)
// calling the function above.  Maybe it is unavoidable... :(
                _v2miners.activatePendingShares();
                _v2miners.increaseShareRate(results.shareRateInc);
            }

            unchecked {
                if (packed.maxWork > 1) {
                    today.daySummaries += uint32(packed.maxWork);
                }
                else {
                    ++today.daySummaries;
                }
                // Fibonacci Storage
                nextSummaryIndex[1] += today.daySummaries;
            } // end unchecked
        } // end if (currentGeniusDay() > t.daySummaries)
// TODO: ^-- for solidity's sake, do we still need to set shareRateInc = 0 ?
    }

    /**
     * @dev INTERNAL, do necessary calculations for a 10 day summary and store
     * @return the amount of periods summarized
     */
//    function _summarize10Days(uint256 periodsMax, address summarizer, bool mintNft) internal returns(uint256) {
    function _summarize10days(
        TodayStorage memory t,
        LibGenius.PackedCalendarSummarize memory packed
    ) internal returns(uint256) {
// TODO: Johnathan: do we even need to return anything?  Does the UI benefit?  For
// example, does the UI use this value?  Can it derive the value from somewhere else,
// such as the live emit logs?
//
// Johnathan's answer:
// No, UI does not need a return value.
        uint256 maxSummaries;
        unchecked {
            maxSummaries = t.daySummaries / 10;
        }
        uint256 num10daySummaries = t._10daySummaries;

// TODO: if it's impossible for the value to be <, then let's just do ==
        if (maxSummaries <= num10daySummaries) {
            return 0;
        }

        // the number of "periods remaining" that are available to be summarized
        // is maxSummaries - num10daySummaries.
        unchecked {
        if (packed.maxWork == 0 ||
            packed.maxWork > maxSummaries - num10daySummaries)
        {
            packed.maxWork = uint16(maxSummaries - num10daySummaries);
        }

        // what if there are no new 10-day periods to summarize, then exit
        if (t.daySummaries < (num10daySummaries + packed.maxWork) * 10) {
// TODO: test that this condition fails if all 10-day summaries have been created so far :)
            revert ENotEnoughSummaries();
// TODO: are we sure we need to revert?  Many functions are depending on this functionality
// and it's probably better to just RETURN to the external function...
        }

        uint256 startDay;
        uint256 i;
        do {

// TODO: gas optimization: can all of these uint256s be declared within the
// following 'for j' loop?  Their value does not need to persist through the
// 'for i' loop.  See TODO note within the 'for j' loop.
//
// It looks like the answer is "yes".  And some 'if' conditions (below) can
// be refactored to avoid useless gas loss.
//            uint256 dayBasicPayout;
//            uint256 dayAdvPayout;
//            uint256 dayBasicPayPerShare;
//            uint256 dayAdvPayPerShare;

//            v1_Genius10DaySummaryCache memory summary;
// TODO: verify that this one's value resets every time ;)  i believe it does.....
// if it didn't, then these values will just continuously increase for each new
// 10-day record that is written.
            startDay = i * 10;

//            for (uint256 j = startDay; j < (startDay + 10); j++) {
            uint256 j = startDay;
            uint256 advSumPps;
            uint256 basicSumPps;
            do {
// TODO: gas optimization: is it less expensive to loop and add these up into a PerformanceStorage
// struct's properties directly?  Or is the allocated memory for 2 uint256 variables sufficient and
// better on gas for summarization?
                advSumPps += forDay[j].advanced;
                basicSumPps += forDay[j].basic;
                ++j;
            } while (j < startDay + 10);
//            for (uint256 j = startDay; j < (startDay + 10); j++) {

            PerformanceStorage memory new10daySummary = PerformanceStorage({
                advanced: uint128(advSumPps),
                basic: uint128(basicSumPps)
            });
            for10day[i] = new10daySummary;

            if (packed.mintNft != 0) {
                _v2nftController.mintNft(packed.summarizer, PackedMintNft({
                    chances: uint96(PHI_PRECISION),
                    mode: 0,
                    weight: 0,
                    salt: uint40(20000 + i),
                    unused: 0
                }));
            }

            // if policy == true, advPps will be increased with summary.advPayoutPerShare else basicPps will do with summary.basicPayoutPerShare
            emit New10daySummary(
                packed.summarizer,
                uint24(i),
                uint112(advSumPps),
                uint112(basicSumPps)
            );

            ++i;
        } while(i < num10daySummaries + packed.maxWork);
//        for (
//            uint256 i = num10daySummaries;
//            i < num10daySummaries + packed.maxWork;
//            i++
//        ) {

        if (packed.maxWork > 1) {
            today._10daySummaries += uint16(packed.maxWork);
        }
        else {
            ++today._10daySummaries;
        }

        return packed.maxWork;
        } // end unchecked
    }

    /**
     * @dev INTERNAL, do necessary calculations for a 100 day summary and store
     * @return the amount of periods summarized
     */
//    function _summarize100Days(uint256 periodsMax, address summarizer, bool mintNft) internal returns(uint256) {
    function _summarize100days(
        TodayStorage memory t,
        LibGenius.PackedCalendarSummarize memory packed
    ) internal returns(uint256) {
// TODO: can the _summarize10, 100, and 1000 Days functions become one function that
// refer to a private function that does the summarizing and passes arguments to it? =X
// Arguments such as:
//      - storage point (e.g. today._100daySummaries)
//      - period length (e.g. 100)

        uint256 maxSummaries;
        unchecked {
            maxSummaries = t.daySummaries / 100;
        }
        uint256 num100daySummaries = t._100daySummaries;

        if (maxSummaries <= num100daySummaries) {
            return 0;
        }

        // the number of "periods remaining" that are available to be summarized
        // is maxSummaries - num100daySummaries.
        unchecked {
        if (packed.maxWork == 0 ||
            packed.maxWork > maxSummaries - num100daySummaries)
        {
            packed.maxWork = uint16(maxSummaries - num100daySummaries);
        }

// TODO: for all of these summarizations, is this condition even possible?
// Research this, and if it is not possible, then remove it.
        if (today._10daySummaries < (num100daySummaries + packed.maxWork) * 10) {
            revert ENotEnoughSummaries();
// TODO: are we sure we need to revert?  Many functions are depending on this functionality
// and it's probably better to just RETURN to the external function...
// ^-- this goes for all multi-day summaries
        }

        uint256 startPeriod;
        uint256 i;
        do {
            startPeriod = i * 10;
//            v1_Genius100DaySummaryCache memory summary;

//            for (uint256 j = startPeriod; j < (startPeriod + 10); j++) {
            uint256 j = startPeriod;
            uint256 advSumPps;
            uint256 basicSumPps;
            do {
                advSumPps += for10day[j].advanced;
                basicSumPps += for10day[j].basic;
//                summary.basicPayoutPerShare += genius10DaySummaryStore[j]
//                    .basicPayoutPerShare;
//                summary.advPayoutPerShare += genius10DaySummaryStore[j]
//                    .advPayoutPerShare;
//                summary.newInflation += genius10DaySummaryStore[j].newInflation;
//                summary.redistribution += genius10DaySummaryStore[j].redistribution;

                ++j;
            } while(j < startPeriod + 10);

            // Save the summary to storage
            PerformanceStorage memory new100daySummary = PerformanceStorage({
                advanced: uint128(advSumPps),
                basic: uint128(basicSumPps)
            });
            for100day[i] = new100daySummary;

            if (packed.mintNft != 0) {
                _v2nftController.mintNft(packed.summarizer, PackedMintNft({
                    chances: uint96(PHI_PRECISION),
                    mode: 0,
                    weight: 0,
                    salt: uint40(30000 + i),
                    unused: 0
                }));
            }

            emit New100daySummary(
                packed.summarizer,
                uint24(i),
                uint112(advSumPps),
                uint112(basicSumPps)
            );

            ++i;
        } while(i < num100daySummaries + packed.maxWork);
//        for (
//            uint256 i = num100daySummaries;
//            i < (num100daySummaries + packed.maxWork);
//            i++
//        ) {

        if (packed.maxWork > 1) {
            today._100daySummaries += uint16(packed.maxWork);
        }
        else {
            ++today._100daySummaries;
        }

        return packed.maxWork;
        } // end unchecked
    }

    /**
     * @dev INTERNAL, do necessary calculations for a 1000 day summary and store
     * @return the amount of periods summarized
     */
//    function _summarize1000Days(uint256 periodsMax, address summarizer, bool mintNft) internal returns(uint256) {
    function _summarize1000days(
        TodayStorage memory t,
        LibGenius.PackedCalendarSummarize memory packed
    ) internal returns(uint256) {
        uint256 maxSummaries;
        unchecked {
            maxSummaries = today.daySummaries / 1000;
        }
        uint256 num1000daySummaries = today._1000daySummaries;

        if (maxSummaries <= num1000daySummaries) {
            return 0;
        }

        // the number of "periods remaining" that are available to be summarized
        // is maxSummaries - num1000daySummaries.
        unchecked {
        if (packed.maxWork == 0 ||
            packed.maxWork > maxSummaries - num1000daySummaries)
        {
            packed.maxWork = uint16(maxSummaries - num1000daySummaries);
        }

        if (today._100daySummaries < (num1000daySummaries + packed.maxWork) * 10) {
            revert ENotEnoughSummaries();
        }

        uint256 startPeriod;
        uint256 i;
        do {
            startPeriod = i * 10;
//            v1_Genius1000DaySummaryCache memory summary;

            uint j = startPeriod;
            uint256 advSumPps;
            uint256 basicSumPps;
            do {
//                summary.basicPayoutPerShare += genius100DaySummaryStore[j]
//                    .basicPayoutPerShare;
//                summary.advPayoutPerShare += genius100DaySummaryStore[j]
//                    .advPayoutPerShare;
//                newInflation += genius100DaySummaryStore[j].newInflation;
//                redistribution += genius100DaySummaryStore[j].redistribution;

                advSumPps += for100day[j].advanced;
                basicSumPps += for100day[j].basic;
                ++j;
            } while(j < startPeriod + 10);
//            for (uint256 j = startPeriod; j < (startPeriod + 10); j++) {

// TODO: gas optimization: is this faster to define new1000daySummary before the
// main do...while loop (where `i` increments) and simply set the advanced and
// basic property as new1000daySummary.advanced = uint128(etc...)  ??
//
// If so, we need to update this here and for each other _summarize1*day function
            PerformanceStorage memory new1000daySummary = PerformanceStorage({
                advanced: uint128(advSumPps),
                basic: uint128(basicSumPps)
            });
            for1000day[i] = new1000daySummary;

            if (packed.mintNft != 0) {
                _v2nftController.mintNft(packed.summarizer, PackedMintNft({
                    chances: uint96(PHI_PRECISION),
                    mode: 0,
                    weight: 0,
                    salt: uint40(40000 + i),
                    unused: 0
                }));
            }

            emit New1000daySummary(
                msg.sender,
                uint24(i),
                uint112(advSumPps),
                uint112(basicSumPps)
            );

            ++i;
// TODO: HELP!  Shouldn't the while statement simply be while (i < packed.maxWork) ?
// If this is the case, then all of our "do while" loops while (i < XYZ) need to be
// updated, too.
        } while(i < num1000daySummaries + packed.maxWork);
//        for (
//            uint256 i = num1000daySummaries;
//            i < (num1000daySummaries + packed.maxWork);
//            i++
//        ) {

        if (packed.maxWork > 1) {
            today._1000daySummaries += uint16(packed.maxWork);
        }
        else {
            ++today._1000daySummaries;
        }

        return packed.maxWork;
        } // end unchecked
    }

    /**
     * @notice all periods within the SERVED DAYS are summarized
     * @dev define it as private so it can cost gas less than inernal
     * @param beneficiary the EOA that will receive any summary rewards.
     * @param startDay the Genius day that the miner started.
     * @param promiseDays the number of days the miner promised to serve.
     * @param mintNft if true, the end user has a chance of minting an NFT.
     */

// TODO: the Rewards contract may also need privileged access to this
// functionality so that ERA mining will calculate a Miner's Total PPS properly.
// Note that any summaries that are fetched (and have not yet been created) will
// result in 0 PPS for the Miner.

    /**
     * @notice use this for Miners that are Ending Normally!
     * @dev Runs the summary calculations for all periods served by the Miner.
     */
// TODO: what is the difference between this and {_summarizeAllPeriods} ?  It is
// possible that the code-base can benefit from combining the functions or by
// removing one of them.
    function _summarizeServedPeriods(
// TODO: check all calls for this function (and the other summarized functions)
// and determine: is it better that the calling function passes the TodayStorage
// struct and/or ShareSummary struct?
//
// WAIT, if the Calendar contract is calling this... then we need to just simply
// implement this into the calendar contract! xD

        TodayStorage memory t,
        PackedCalendarEndMining memory packed
//        LibGenius.MinerEnd memory miner

// TODO: pack this stuff based on End Miners' needs.  because.
// the following necessary parameters are available in PackedCalendarEndMining:
//        address beneficiary,    --> packed.msgSender
//        uint256 startDay,       --> mining.startDay
//        uint256 promiseDays,    --> mining.promiseDays
//        bool mintNft            --> packed.mintNft
    ) internal {

// TODO: wait... do we even NEED `shares` for the multi-day summaries? o.O
// do the values need to update?

        LibGenius.PackedCalendarSummarize memory sumPacked
            = LibGenius.PackedCalendarSummarize({
                mintNft: packed.mintNft ? 1 : 0,
                summarizer: packed.msgSender,
                // `miningSupply` and `reserveSupply` will remain at 0 to signal for
                // the final internal function loads this data itself.
                miningSupply: 0,
                maxWork: 0,
                period: 1,
                reserveSupply: 0
            });

        // STEP 1: calculate the number of days that require summarization, i.e.
        // the number of "Periods that Require Summarization" (PRS).  Note: the
        // "last day summarized" is the index minus 1.
        if (t.daySummaries <= packed.lastDayServed) {
            // {_summarizeGeniusDay} requires `shares`.  We will keep it blank
            // so that the function will load this necessary data itself.
            LibGenius.ShareSummary memory shares;

            // Set the maximum amount of work (days to summarize) as the PRS.
            unchecked {
                sumPacked.maxWork = uint16(
                    packed.lastDayServed - t.daySummaries + 1);
                t.daySummaries += uint32(
                    _summarizeGeniusDay(t, sumPacked, shares).numPeriods);
            }
        }

        // Last Served Day = Start Day + Served Days - 1;
        // number of periods to summarize =
        //      Last Served Day - Last Summarized Day Period

        // STEP 2: calculate the number of 10-day periods needing summarization
        if (t.daySummaries / 10 > t._10daySummaries) {
            sumPacked.period = 10;
            unchecked {
                sumPacked.maxWork = uint16(
                    t.daySummaries / 10 - t._10daySummaries);
                t._10daySummaries += uint16(_summarize10days(t, sumPacked));
            }
        }

        // STEP 3: calculate the  number of 100-day periods to summarize
        if (t._10daySummaries / 10 > t._100daySummaries) {
            sumPacked.period = 100;
            unchecked {
                sumPacked.maxWork = t._10daySummaries / 10 - t._100daySummaries;
                t._100daySummaries += uint16(_summarize100days(t, sumPacked));
            }
        }

        // STEP 4: calculate the  number of 1,000-day periods to summarize
        if (t._100daySummaries / 10 > t._1000daySummaries) {
            sumPacked.period = 1000;
            unchecked {
                sumPacked.maxWork = t._100daySummaries / 10 - t._1000daySummaries;
            }
            // We do not need to store the new cached 1000-day summaries total
            _summarize1000days(t, sumPacked);
        }
    }

    function summarizeAllPeriods(address _beneficiary, bool _mintNft) external {
// TODO: do we need to gate this? ;x  This is currently only used by Rewards; however,
// we may want to gate it... OR we may want to save the gas by not involving msg.sender
// TODO: reentrancy guard?  (Are any external NON-GENIUS contracts even being called?)
        TodayStorage memory t = today;
        _summarizeAllPeriods(t, PackedCalendarEndMining({
            msgSender: _beneficiary,
            // Unused
            lastDayServed: 0,
            // Also unused
            cgd: 0, // uint24(currentGeniusDay()),
            mintNft: _mintNft,
            unused: 0
        }));
    }

    /**
     * @notice use this for Miners that are Ending Early or Late.  The extra gas
     * they will pay may be compensated with summaries, and as well, the initial
     * costs to End Mining during times that go against the Miner's original
     * commitment (promise days) must do extra work for the Genius economy.
     *
     * @dev Runs the summary calculations for all periods served by the Miner.
     */
    function _summarizeAllPeriods(
        TodayStorage memory t,
        PackedCalendarEndMining memory packed
//        address beneficiary,
//        bool mintNft
// TODO: implement Packed parameter structure if it saves us gas <3
    ) internal {
// TODO: maybe this will be available for the ERA Scraping functions?  In other
// words, for any miners that are scraping rewards early, we may want to require
// that *all* summary calculations are up-to-date.
//        if (msg.sender != GENIUS_CONTRACT_CALENDAR) {
//            revert EUnauthorized();
//        }

// TODO: why the heck are we setting this???  Maybe this is old code that was
// meant as a temporary reference and needs to be removed.  In the mean time,
// I'm going to comment this out.
        LibGenius.PackedCalendarSummarize memory params
            = LibGenius.PackedCalendarSummarize({
                mintNft: packed.mintNft ? 1 : 0,
                summarizer: packed.msgSender,
                // This will be set later within the final internal function
                miningSupply: 0,
                maxWork: 0,
                period: 1,
                // Setting to 0 will force the internal summarize functionality to
                // load this data.
                reserveSupply: 0 // calculateReserveSupply(s)
            });

        // Setting this to a blank ShareSummary will ultimately have the final
        // internal function load this data.  There is no need to load this data
        // here--it would be redundant.
        LibGenius.ShareSummary memory shares;
        if (t.daySummaries < currentGeniusDay()) {
            unchecked {
                t.daySummaries +=
                    uint32(_summarizeGeniusDay(t, params, shares).numPeriods);
            }
        }

        // Last Served Day = Start Day + Served Days - 1;
        // number of periods to summarize = Last Served Day - Last Summarized Day Period

        // STEP 2: calculate the number of 10-day periods needing summarization
// TODO: prove this calculation method works
        if (t.daySummaries / 10 > t._10daySummaries) {
            params.period = 10;
// TODO: wait... do we even NEED `shares` for the multi-day summaries? o.O
// do the values need to update?
            unchecked {
                t._10daySummaries += uint16(_summarize10days(t, params));
            }
        }

        // STEP 3: calculate the  number of 100-day periods to summarize
        if (t._10daySummaries / 10 > t._100daySummaries) {
            params.period = 100;
            unchecked {
                t._100daySummaries += uint16(_summarize100days(t, params));
            }
        }

        // STEP 4: calculate the  number of 1,000-day periods to summarize
        if (t._100daySummaries / 10 > t._1000daySummaries) {
            params.period = 1000;
            _summarize1000days(t, params);
        }
    }



    /**
     * @notice Calculates and summarizes performance data up to the specified end day.
     * @dev This function calculates the geniusDay up to min(endDay, currentGeniusDay),
     * and then continues to make summaries for the rest of the Fibonacci storage system.
     * calling this with endDay= currentGeniusDay (or above) will do all the calculations.
     * @param _beneficiary  // TODO -- add details. Receiver of NFTs
     * @param _mintNft true to mint nft for each period summarized.
     * @param endDay The last day to be summarized.
     */
    function calculateAndSummarizeAllFibPeriodsThrough(address _beneficiary, bool _mintNft, uint256 endDay) external {
// TODO: do we need to gate this? ;x  This is currently only used by Rewards; however,
// we may want to gate it... OR we may want to save the gas by not involving msg.sender
// TODO: reentrancy guard?  (Are any external NON-GENIUS contracts even being called?)
        TodayStorage memory t = today;
        _calculateAndSummarizeAllFibPeriodsThrough(t, PackedCalendarEndMining({
            msgSender: _beneficiary,
            // Unused
            lastDayServed: 0,
            // Also unused
            cgd: 0, // uint24(currentGeniusDay()),
            mintNft: _mintNft,
            unused: 0
        }),  endDay);
    }


    // TODO -- optimize
    // Fibonacci Storage
    /**
     * @notice Calculates and summarizes performance data up to the specified end day.
     * @dev This function calculates the geniusDay up to min(endDay, currentGeniusDay),
     * and then continues to make summaries for the rest of the Fibonacci storage system.
     * calling this with endDay= currentGeniusDay (or above) will do all the calculations.
     * @param t A `TodayStorage` instance containing the current state.
     * @param packed A `PackedCalendarEndMining` instance containing parameters for the summarization.
     * @param endDay The last day to be summarized.
     */
    function _calculateAndSummarizeAllFibPeriodsThrough(
        TodayStorage memory t,
        PackedCalendarEndMining memory packed,
        uint256 endDay
//        address beneficiary,
//        bool mintNft
    ) internal {

        uint256 cgd = currentGeniusDay();
        if (cgd < endDay) {
            endDay = cgd;
        }

        LibGenius.PackedCalendarSummarize memory params
            = LibGenius.PackedCalendarSummarize({
                mintNft: packed.mintNft ? 1 : 0,
                summarizer: packed.msgSender,
                // This will be set later within the final internal function
                miningSupply: 0,
                maxWork: 0,
                period: 1,
                // Setting to 0 will force the internal summarize functionality to
                // load this data.
                reserveSupply: 0 // calculateReserveSupply(s)
            });

        uint256 daySummaries = nextSummaryIndex[1];

        // Setting this to a blank ShareSummary will ultimately have the final
        // internal function load this data.  There is no need to load this data
        // here--it would be redundant.
        LibGenius.ShareSummary memory shares;
        if (daySummaries < endDay) {
            unchecked {
                // TODO -- review off by one possibility
                params.maxWork = uint16(endDay - daySummaries + 1);
                _summarizeGeniusDay(t, params, shares);
            }
        }

        _summarizeAllFibPeriodsThrough(endDay, params.mintNft == 1 ? true: false, packed.msgSender);
    }



    // TODO -- optimize
    // Fibonacci Storage
    /**
     * @notice Summarizes performance data for a single period up to the specified end day for a given step size.
     * @dev This function aggregates performance data for the given step size, starting from the period
     * after the last summarized period. It updates the `performanceData` mapping with the aggregated data.
     * The aggregation logic differs for step size 2 (doubling the values from the previous step size) and
     * for other step sizes (summing the values from the previous two step sizes).
     * @param stepSizeIndex The stepSize index for which to summarize the data.
     * @param endDay The last day to be summarized.
     * @param mintNft true: mint to nftReceiver; false, no mint.
     * @param nftReceiver address to mint nft to.
     * @return periodsWorked The number of periods worked during the aggregation.
     */
    function _summarizeFibPeriodThrough(uint16 stepSizeIndex, uint256 endDay, bool mintNft, address nftReceiver) internal returns (uint256 periodsWorked) {
        uint256 cgd = currentGeniusDay();
        if (cgd < endDay) {
            endDay = cgd;
        }

        uint256[TOTAL_STEP_SIZES] memory stepSizes = [
            uint256(1), 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181
        ];
        uint256 stepSize = stepSizes[stepSizeIndex];
//        uint256 periods = endDay / stepSize;
        uint256 startPeriod = nextSummaryIndex[stepSize];

        for (uint256 j = startPeriod; j < (endDay / stepSize); j++) {
//            uint128 advancedPps = 0;
//            uint128 basicPps = 0;
            PerformanceStorage memory myPps;

            if (stepSize == 2) {
                myPps.advanced = performanceData[1][j].advanced * 2;
                myPps.basic = performanceData[1][j].basic * 2;
            } else {
                myPps.advanced = performanceData[stepSizes[stepSizeIndex - 1]][j].advanced
                            + performanceData[stepSizes[stepSizeIndex - 2]][j].advanced;
                myPps.basic = performanceData[stepSizes[stepSizeIndex - 1]][j].basic
                         + performanceData[stepSizes[stepSizeIndex - 2]][j].basic;
            }

            // update performanceData mapping
            performanceData[stepSize][j] = myPps;

            // Emit the PpsSummary event with the placeholder variables
            emit FibPpsSummary(uint16(stepSize), nftReceiver, j+1, myPps.advanced, myPps.basic);
        }

        if (mintNft) {
            // TODO -- Bulk mint NFT to nftReceiver
        }

        periodsWorked = (endDay / stepSize) - startPeriod;
        nextSummaryIndex[stepSize] += periodsWorked; // Update nextSummaryIndex here

        return periodsWorked;
    }

    // TODO -- optimize
    // Fibonacci Storage
    /**
     * @notice Summarizes performance data for all periods up to the specified end day.
     * @dev This function iterates over each step size and calls _summarizeFibPeriodThrough to aggregate
     * the performance data. It also updates the `nextSummaryIndex` mapping with the new count of
     * summarized periods for each step size.
     * @param endDay The last day to be summarized.
     * @param mintNft true: mint to nftReceiver; false, no mint.
     * @param nftReceiver address to mint nft to.
     */
    function _summarizeAllFibPeriodsThrough(uint256 endDay, bool mintNft, address nftReceiver) internal {
        uint256[TOTAL_STEP_SIZES] memory stepSizes = [
            uint256(1), 2, 3, 5, 8, 13, 21, 34, 55, 89, 144, 233, 377, 610, 987, 1597, 2584, 4181
        ];

        for (uint256 i = 1; i < stepSizes.length; i++) {
            uint256 stepSize = stepSizes[i];
            _summarizeFibPeriodThrough(uint16(i), endDay, mintNft, nftReceiver);
        }
    }




    /**
     * @dev Calculates the Performance Per Share, depending on many variables!
     * @param _policy true if the Mining policy is Advanced
     * @param _dayIndex is the Genius Day (starting with 0)
     * @param _minted is the *gross* amount of Genius minted for this `dayIndex`
     * @param _revenue is the revenue earned by the Genius Economy for `dayIndex`
     * @param _advShares Advanced Genius Shares that were mining
     * @param _basicShares Basic Genius Shares that were mining
     * @return pps (Performance Per Share) is a PPS_PRECISION number
     */
    function calculatePps(
// TODO: gas optimization: set policy to uint
        bool _policy,
        uint256 _dayIndex,
        uint256 _minted,
        uint256 _revenue,
        uint256 _advShares,
        uint256 _basicShares
// TODO: wait, shouldn't this be 'internal' ?  Well, we can give this function
// to the DAPP if contract space permits.
    ) public pure returns(uint256 pps) {
        // STEP 1: calculate the tokens that were minted to the Genius Supply
        // for this day.  These are the tokens that were sent to the owner of
        // the Miner's wallet, directly.
        if (_dayIndex == 0) {
            // Neither policy performed on Day 0
            return 0;
        }

        uint256 summaryRewards;
        unchecked {
            // Overflow from Modulus is not possible since we are using uint256
            if (_dayIndex % 1000 == 0) {
                summaryRewards = SUMMARY_REWARD_TOTAL_MOD_1000;
            }
            else if (_dayIndex % 100 == 0) {
                summaryRewards = SUMMARY_REWARD_TOTAL_MOD_100;
            }
            else if (_dayIndex % 10 == 0) {
                summaryRewards = SUMMARY_REWARD_TOTAL_MOD_10;
            }
            else {
                summaryRewards = SUMMARY_REWARD_1_DAY;
            }
        }

        // TODO -- Calculate Summary Rewards for Fibonacci Storage
        // Fibonacci Storage
        // summaryRewards =

        // STEP 2: calculate the Performance Per Share for Advanced Miners
        if (_policy) {
            // The Advanced Mining Policy
            if (_advShares == 0) {
                return 0;
            }
            else {
                // Calculate the total tokens paid out to Basic Miners.  We must
                // make this calculation whether the PPS we're calculating is
                // for Basic Mining (obviously) or Advanced Mining.
                uint256 basicPerformance;
                if (_basicShares != 0) {
                    /**
                     *  (Day Summary Inflation - Daily Incentive)
                     *      * MIN(
                     *          φ^-3,
                     *          φ^-3 * Total Basic Shares Actively Mining
                     *              / Total Advanced Shares Actively Mining)
                     */

                    // Overflow not possible.  Check the notes within the last
                    // 'else' scope of this entire function.
                    unchecked {
                        basicPerformance = (_minted - summaryRewards)
                            * _min(
                                PHI_NPOW_3,
                                PHI_NPOW_3 * _basicShares / _advShares)
                            / PHI_PRECISION;
                    }

                    // NOTE: the maximum value of the total Basic Mining
                    // Performance is...
                    // max value = (2^64 - 1 - 10000) * PHI_NPOW_3 / 10^27
                    //
                    // For theoretical sake, we'll break the rules and assume
                    // that Basic Miners receive the entire New Inflation
                    // minus the summary rewards.

                    // Therefore, the maximum performance for Basic Miners is
                    // = 2^64 - 1 - 10000
                    // Or: 18.44 * 10^18 (64 bits)

                    // When we calculate the Advanced Miners' performance,
                    // here is the best possible chance of overflowing:
                    // adv performance = (2^64 - 1) + revenue - summaryRewards
                    //      - (2^64 - 1 - summaryRewards)
                    // OR:
                    //      - (2^64 - 1) + summaryRewards
                    // The maximum Basic Performance --^
                    //
                    // This evaluates to the same value as `revenue`, a positive
                    // or 0 number.

                    // THEREFORE, OVERFLOW DUE TO THE VALUE OF THE BASIC MINER
                    // PERFORMANCE IS NOT POSSIBLE.
                }

                // Advanced PPS is the Advanced Performance divided by the
                // number of Advanced Shares.  The actual performance amount
                // is required to have extra precision.

                // Overflow not possible.
                // max value = (max minted + max revenue - rewards - basic)
                // Evaluates to: 2^64 - 1 + 2^88 - 1 - 10k - 0
                // Or: 3.1 * 10^26 (barely over 88 bits)
                //      * PPS_EXTRA_PRECISION (101.28 bits)
                //      * SHARE_PRECISION (161.08 bits)
                //      / _advShares (minimum value of 1 -- still 161.08 bits!)
                //
                // Also, if Basic Performance is the largest it can become,
                // theoretically (150 bits), then we do risk this number going
                // below zero.

// TODO: research:
// need more research on PPS -- with the 'extra precision' (currently at 4) we
// must ensure that the payout amount does not get too large.  It appears that
// the amount can be greater than 160 bits, but this also requires there to be
// a very small number of issued shares.  Alternatively, I believe a system cap
// of PPS is acceptable, because this will only affect Miners if there is a
// small population.  And this small population encourages others to "join in"
// and get great pay :)
                unchecked {
                    pps = (
                        _minted + _revenue - summaryRewards - basicPerformance
                    ) * PPS_EXTRA_PRECISION * SHARE_PRECISION / _advShares;
                }
            } // end if _advShares == 0 / else
        }

        // STEP 3: calculate the Performance Per Share for Basic Miners
        else {
            // The Basic Mining policy
            if (_basicShares == 0) {
                // No need to set pps to 0 -- just return 0!
                return 0;
            }
            else if (_advShares == 0) {
                // This Basic Miners will earn everything left over from the
                // rewards summary.  ANY AMOUNT OF REVENUE EARNED FOR THE DAY
                // CANNOT BE CAPTURED BY ADVANCED MINERS, and therefore, it will
                // remain in the Exiled Supply, indefinitely! :D

                // Overflow not possible.
                // max value = (2^64 - 1) * 10^4 * 10^18 (137.08 bits)
                //      / (minimum basic shares = 1) (137.08 bits)
                unchecked {
                    pps = (_minted - summaryRewards)
                        * PPS_EXTRA_PRECISION
                        * SHARE_PRECISION
                        / _basicShares;
                }
            }
            else {
                // The Basic Miners can only earn a maximum of PHI_NPOW_3 of the
                // remaining performance after the rewards summary has been
                // taken by the Miner who summarized the day.

                // Overflow not possible.  Although, the value gets extremely
                // close to the possibility of overflowing!  Here's the math:
                // 88
                // max value = (max minted - 10k) * (PHI_NPOW_3 * maxBasicShares
                //      / minAdvancedShares)
                //      / PHI_PRECISION
                //      * PPS_EXTRA_PRECISION
                //      * SHARE_PRECISION
                //      / _basicShares
                //
                // max value = (2^64 - 1) * (10^26.4 * (2^88 - 1) / 1)
                // Evaluates to: ~1.4 * 10^72, or 239.69 bits!
                //      / PHI_PRECISION (150 bits)
                //      * PPS_EXTRA_PRECISION (163.29 bits)
                //      * SHARE_PRECISION (223.08 bits!)
                //      / _basicShares (135.08 bits)
                //
                // ^-- NOTE!  Please exercise best practices when changing the
                // value of any constant :)  Such as searching the entire code-
                // base for where that constant is used and checking for over-
                // flows!

                // NOTE: this formula intentionally loses precision by dividing
                // by PHI_PRECISION.  After this operation, the performance is
                // calculated to the nearest Genito, and then the following
                // operations scale up to then divide those Genitos among a
                // population of Basic Miners (by their Share amounts).
                unchecked {
                    pps = (_minted - summaryRewards)
                        * _min(
                            PHI_NPOW_3,
                            PHI_NPOW_3 * _basicShares / _advShares)
                        / PHI_PRECISION
                        * PPS_EXTRA_PRECISION
                        * SHARE_PRECISION
                        / _basicShares;

                }
            } // end if _basicShares == 0 / else if _advShares == 0 / else
        } // end if policy / else

        // This is only done because it is theoretically possible.
        if (pps > CALENDAR_MAX_PPS) {
            pps = CALENDAR_MAX_PPS;
        }
    }


    /**
     * @dev Calculates the Performance Per Share, depending on many variables!
     * @param _policy true if the Mining policy is Advanced
     * @param _dayIndex is the Genius Day (starting with 0)
     * @param _minted is the *gross* amount of Genius minted for this `dayIndex`
     * @param _revenue is the revenue earned by the Genius Economy for `dayIndex`
     * @param _advShares Advanced Genius Shares that were mining
     * @param _basicShares Basic Genius Shares that were mining
     * @return pps (Performance Per Share) is a PPS_PRECISION number
     */
    function calculatePpsFib(
// TODO: gas optimization: set policy to uint
        bool _policy,
        uint256 _dayIndex,
        uint256 _minted,
        uint256 _revenue,
        uint256 _advShares,
        uint256 _basicShares
// TODO: wait, shouldn't this be 'internal' ?  Well, we can give this function
// to the DAPP if contract space permits.
    ) public pure returns(uint256 pps) {
        // STEP 1: calculate the tokens that were minted to the Genius Supply
        // for this day.  These are the tokens that were sent to the owner of
        // the Miner's wallet, directly.
        if (_dayIndex == 0) {
            // Neither policy performed on Day 0
            return 0;
        }

        uint256 summaryRewards;
        unchecked {
//            // Overflow from Modulus is not possible since we are using uint256
//            if (_dayIndex % 1000 == 0) {
//                summaryRewards = SUMMARY_REWARD_TOTAL_MOD_1000;
//            }
//            else if (_dayIndex % 100 == 0) {
//                summaryRewards = SUMMARY_REWARD_TOTAL_MOD_100;
//            }
//            else if (_dayIndex % 10 == 0) {
//                summaryRewards = SUMMARY_REWARD_TOTAL_MOD_10;
//            }
//            else {
//                summaryRewards = SUMMARY_REWARD_1_DAY;
//            }
        // TODO -- Calculate Summary Rewards for Fibonacci Storage
        // Fibonacci Storage
        // summaryRewards =

        }


        // STEP 2: calculate the Performance Per Share for Advanced Miners
        if (_policy) {
            // The Advanced Mining Policy
            if (_advShares == 0) {
                return 0;
            }
            else {
                // Calculate the total tokens paid out to Basic Miners.  We must
                // make this calculation whether the PPS we're calculating is
                // for Basic Mining (obviously) or Advanced Mining.
                uint256 basicPerformance;
                if (_basicShares != 0) {
                    /**
                     *  (Day Summary Inflation - Daily Incentive)
                     *      * MIN(
                     *          φ^-3,
                     *          φ^-3 * Total Basic Shares Actively Mining
                     *              / Total Advanced Shares Actively Mining)
                     */

                    // Overflow not possible.  Check the notes within the last
                    // 'else' scope of this entire function.
                    unchecked {
                        basicPerformance = (_minted - summaryRewards)
                            * _min(
                                PHI_NPOW_3,
                                PHI_NPOW_3 * _basicShares / _advShares)
                            / PHI_PRECISION;
                    }

                    // NOTE: the maximum value of the total Basic Mining
                    // Performance is...
                    // max value = (2^64 - 1 - 10000) * PHI_NPOW_3 / 10^27
                    //
                    // For theoretical sake, we'll break the rules and assume
                    // that Basic Miners receive the entire New Inflation
                    // minus the summary rewards.

                    // Therefore, the maximum performance for Basic Miners is
                    // = 2^64 - 1 - 10000
                    // Or: 18.44 * 10^18 (64 bits)

                    // When we calculate the Advanced Miners' performance,
                    // here is the best possible chance of overflowing:
                    // adv performance = (2^64 - 1) + revenue - summaryRewards
                    //      - (2^64 - 1 - summaryRewards)
                    // OR:
                    //      - (2^64 - 1) + summaryRewards
                    // The maximum Basic Performance --^
                    //
                    // This evaluates to the same value as `revenue`, a positive
                    // or 0 number.

                    // THEREFORE, OVERFLOW DUE TO THE VALUE OF THE BASIC MINER
                    // PERFORMANCE IS NOT POSSIBLE.
                }

                // Advanced PPS is the Advanced Performance divided by the
                // number of Advanced Shares.  The actual performance amount
                // is required to have extra precision.

                // Overflow not possible.
                // max value = (max minted + max revenue - rewards - basic)
                // Evaluates to: 2^64 - 1 + 2^88 - 1 - 10k - 0
                // Or: 3.1 * 10^26 (barely over 88 bits)
                //      * PPS_EXTRA_PRECISION (101.28 bits)
                //      * SHARE_PRECISION (161.08 bits)
                //      / _advShares (minimum value of 1 -- still 161.08 bits!)
                //
                // Also, if Basic Performance is the largest it can become,
                // theoretically (150 bits), then we do risk this number going
                // below zero.

// TODO: research:
// need more research on PPS -- with the 'extra precision' (currently at 4) we
// must ensure that the payout amount does not get too large.  It appears that
// the amount can be greater than 160 bits, but this also requires there to be
// a very small number of issued shares.  Alternatively, I believe a system cap
// of PPS is acceptable, because this will only affect Miners if there is a
// small population.  And this small population encourages others to "join in"
// and get great pay :)
                unchecked {
                    pps = (
                        _minted + _revenue - summaryRewards - basicPerformance
                    ) * PPS_EXTRA_PRECISION * SHARE_PRECISION / _advShares;
                }
            } // end if _advShares == 0 / else
        }

        // STEP 3: calculate the Performance Per Share for Basic Miners
        else {
            // The Basic Mining policy
            if (_basicShares == 0) {
                // No need to set pps to 0 -- just return 0!
                return 0;
            }
            else if (_advShares == 0) {
                // This Basic Miners will earn everything left over from the
                // rewards summary.  ANY AMOUNT OF REVENUE EARNED FOR THE DAY
                // CANNOT BE CAPTURED BY ADVANCED MINERS, and therefore, it will
                // remain in the Exiled Supply, indefinitely! :D

                // Overflow not possible.
                // max value = (2^64 - 1) * 10^4 * 10^18 (137.08 bits)
                //      / (minimum basic shares = 1) (137.08 bits)
                unchecked {
                    pps = (_minted - summaryRewards)
                        * PPS_EXTRA_PRECISION
                        * SHARE_PRECISION
                        / _basicShares;
                }
            }
            else {
                // The Basic Miners can only earn a maximum of PHI_NPOW_3 of the
                // remaining performance after the rewards summary has been
                // taken by the Miner who summarized the day.

                // Overflow not possible.  Although, the value gets extremely
                // close to the possibility of overflowing!  Here's the math:
                // 88
                // max value = (max minted - 10k) * (PHI_NPOW_3 * maxBasicShares
                //      / minAdvancedShares)
                //      / PHI_PRECISION
                //      * PPS_EXTRA_PRECISION
                //      * SHARE_PRECISION
                //      / _basicShares
                //
                // max value = (2^64 - 1) * (10^26.4 * (2^88 - 1) / 1)
                // Evaluates to: ~1.4 * 10^72, or 239.69 bits!
                //      / PHI_PRECISION (150 bits)
                //      * PPS_EXTRA_PRECISION (163.29 bits)
                //      * SHARE_PRECISION (223.08 bits!)
                //      / _basicShares (135.08 bits)
                //
                // ^-- NOTE!  Please exercise best practices when changing the
                // value of any constant :)  Such as searching the entire code-
                // base for where that constant is used and checking for over-
                // flows!

                // NOTE: this formula intentionally loses precision by dividing
                // by PHI_PRECISION.  After this operation, the performance is
                // calculated to the nearest Genito, and then the following
                // operations scale up to then divide those Genitos among a
                // population of Basic Miners (by their Share amounts).
                unchecked {
                    pps = (_minted - summaryRewards)
                        * _min(
                            PHI_NPOW_3,
                            PHI_NPOW_3 * _basicShares / _advShares)
                        / PHI_PRECISION
                        * PPS_EXTRA_PRECISION
                        * SHARE_PRECISION
                        / _basicShares;

                }
            } // end if _basicShares == 0 / else if _advShares == 0 / else
        } // end if policy / else

        // This is only done because it is theoretically possible.
        if (pps > CALENDAR_MAX_PPS) {
            pps = CALENDAR_MAX_PPS;
        }
    }



    /***************************************************************************
     *
     * PRIVATE FUNCTIONALITY -- Abstract Contracts ONLY!!!
     *
     * For abstract contracts, the private functionality will be within their
     * very own section.  If this contract is not abstract, do not implement
     * private functions, and remove this comment block!
     *
     **************************************************************************/

// TODO: this functionality will likely be useful to reference when grabbing
// Genius v1 performance data.

//    /**
//     * @dev loads values from a 10 day summary store into a 10 day summary store cache
//     * @param summaryStore "Genius10DaySummaryStore" object to be loaded
//     * @param summary "Genius10DaySummaryCache" object to be populated with storage data
//     */
//    function _load10daySummary(
//        v1_Genius10DaySummaryStore storage summaryStore,
//        v1_Genius10DaySummaryCache memory summary
//    ) internal view {
//        summary.newInflation = summaryStore.newInflation;
//        summary.redistribution = summaryStore.redistribution;
//        summary.advPayoutPerShare = summaryStore.advPayoutPerShare;
//        summary.basicPayoutPerShare = summaryStore.basicPayoutPerShare;
//    }
//
//    /**
//     * @dev saves values from a 10 day summary store cache into a 10 day summary store
//     * @param summaryStore "Genius10DaySummaryStore" object to be saved
//     * @param summary "Genius10DaySummaryCache" object with saved values
//     */
//    function _save10daySummary(
//        v1_Genius10DaySummaryStore storage summaryStore,
//        v1_Genius10DaySummaryCache memory summary
//    ) internal {
//        summaryStore.newInflation = uint72(summary.newInflation);
//        summaryStore.redistribution = uint80(summary.redistribution);
//        summaryStore.advPayoutPerShare = uint104(summary.advPayoutPerShare);
//        summaryStore.basicPayoutPerShare = uint104(summary.basicPayoutPerShare);
//    }
//
//    /**
//     * @dev loads values from a 100 day summary store into a 100 day summary store cache
//     * @param summaryStore "Genius100DaySummaryStore" object to be loaded
//     * @param summary "Genius100DaySummaryCache" object to be populated with storage data
//     */
//    function _load100daySummary(
//        v1_Genius100DaySummaryStore storage summaryStore,
//        v1_Genius100DaySummaryCache memory summary
//    ) internal view {
//        summary.newInflation = summaryStore.newInflation;
//        summary.redistribution = summaryStore.redistribution;
//        summary.advPayoutPerShare = summaryStore.advPayoutPerShare;
//        summary.basicPayoutPerShare = summaryStore.basicPayoutPerShare;
//    }
//
//    /**
//     * @dev saves values from a 100 day summary store cache into a 100 day summary store
//     * @param summaryStore "Genius100DaySummaryStore" object to be saved
//     * @param summary "Genius100DaySummaryCache" object with saved values
//     */
//    function _save100daySummary(
//        v1_Genius100DaySummaryStore storage summaryStore,
//        v1_Genius100DaySummaryCache memory summary
//    ) internal {
//        summaryStore.newInflation = uint72(summary.newInflation);
//        summaryStore.redistribution = uint88(summary.redistribution);
//        summaryStore.advPayoutPerShare = uint104(summary.advPayoutPerShare);
//        summaryStore.basicPayoutPerShare = uint104(summary.basicPayoutPerShare);
//    }
//
//    /**
//     * @dev loads values from a 1000 day summary store into a 1000 day summary store cache
//     * @param summaryStore "Genius1000DaySummaryStore" object to be loaded
//     * @param summary "Genius1000DaySummaryCache" object to be populated with storage data
//     */
//    function _load1000daySummary(
//        v1_Genius1000DaySummaryStore storage summaryStore,
//        v1_Genius1000DaySummaryCache memory summary
//    ) internal view {
//        summary.advPayoutPerShare = summaryStore.advPayoutPerShare;
//        summary.basicPayoutPerShare = summaryStore.basicPayoutPerShare;
//    }
//
//    /**
//     * @dev saves values from a 1000 day summary store cache into a 1000 day summary store
//     * @param summaryStore "Genius1000DaySummaryStore" object to be saved
//     * @param summary "Genius1000DaySummaryCache" object with saved values
//     */
//    function _save1000daySummary(
//        v1_Genius1000DaySummaryStore storage summaryStore,
//        v1_Genius1000DaySummaryCache memory summary
//    ) internal {
//        summaryStore.advPayoutPerShare = uint104(summary.advPayoutPerShare);
//        summaryStore.basicPayoutPerShare = uint104(summary.basicPayoutPerShare);
//    }

    /**
     * @dev Increases the Premium Level depending on the Miner's Weight.
     * Premiums increase when a Miner wants to do something that affects the
     * entire Genius economy.  The premium will rise based on `mode` that the
     * premium should be affected by (Miner Genius amount or Share amount) and
     * the Miner's weight for that given mode.  Currently, this function will
     * only support MODE_SHARES :)  The new Premium is written to storage and
     * the parameter's memory pointer.
     *
     * @param t is the TodayStorage information loaded into memory
     * @param weight is first set to the Miner's NUMBER OF SHARES, but within
     * the function, the value of this parameter will ultimately be used to
     * calculate the WEIGHT of the miner.
     */
    function _increasePremium(TodayStorage memory t, uint256 weight)
        internal
    {
        if (t.premium == MAX_PREMIUM_LEVEL) {
            return;
        }

        // STEP 1: get the weight of the Miner's Genius Shares.  Convert the
        // current `weight` value to the weight in shares.
        unchecked {
// TODO: make note proving that Overflow is not possible
            weight = t.premium + _shareWeight(weight);
        }

        // STEP 2: prevent overflow
        if (weight > MAX_PREMIUM_LEVEL) {
            weight = MAX_PREMIUM_LEVEL;
        }

        // STEP 3: write the new premium to storage/memory :)
        t.premium = uint32(weight);
        today.premium = t.premium;
        emit PremiumIncrease(uint32(weight));
    }

    /**
     * @dev Decreases the Premium Level by 1 phi'th.  The new value is written
     * to storage and modified in the `t` memory variable.
     */
    function _decreasePremium(TodayStorage memory t) internal {
        if (t.premium != 0) {
            unchecked {
                t.premium = uint32(t.premium * PHI_NPOW_1 / PHI_PRECISION);
            }

            // The value is saved to memory and storage
            today.premium = t.premium;
            emit PremiumDecrease(t.premium);
        }
    }
}
