// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import {IERC1618} from "./ERC1618/IERC1618.sol";
import "./Core.sol";
import "./WeightedByShares.sol";
import "hardhat/console.sol";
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

// The GENIUS_RATIO is the rate of daily inflation.  This number is written here
// should be PHI_PRECISION (currently 10^27) and it is the equivalent to the
// number: 11,525 / 99,999 / 1,000
uint256 constant GENIUS_RATIO = 115251152511525115251152;
// = 4.236% APY (phi^3 / 100) -- based on 360 days per year.
// = 4.3% APY (based on 365.24 days per year)
// = 4.299 033 081 (more precisely)

// Fun fact....
// 1/4444 =
// 2250 / 9,999 / 1,000 =
// 0.0002250(repeating)
// = 8.4369 79903 % APY (when APY is based on 360-day cycles)
uint256 constant BRILLIANT_RATIO = 225022502250225022502250;

//uint256 constant MAX_SHARE_RATE = type(uint64).max;
uint256 constant MAX_DAILY_INFLATION = type(uint64).max;
uint256 constant CALENDAR_MAX_DAYS = 2**24 - 1;
// These are the DAILY maximums
uint128 constant CALENDAR_MAX_ADV_PPS = type(uint112).max;
uint128 constant CALENDAR_MAX_BASIC_PPS = type(uint96).max;

// Precision values
uint256 constant PHI__TO__GENIUS_PRECISION = 10 ** 18;

/**
 * @dev Genius/Share Premium values and Miner weight calculations to obtain new
 * premium values.
 */
uint32 constant MAX_PREMIUM_LEVEL = type(uint32).max;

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
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.

    ICalendarV1 internal _v1calendar;

    /***************************************************************************
     *
     *
     * Event Logging
     *
     *
     **************************************************************************/

    /**
     * @notice This logged data will only be available on the daily summaries,
     * not on the periods for multiple days.  It is the duty for DAPPs to do
     * their own periodic summary off-chain.
     */
    event PerformanceSummary(
        address indexed beneficiary,
        uint24 indexed index,
        // Will be capped at PHI_NPOW_3 of the amount minted today
        uint64 rewarded,
        uint64 minted,
        uint88 revenue,
        uint112 advanced,
        uint112 basic,
        // Theoretical maximum in 1,000 years for Shares is ~88.7 bits
        uint96 advShares,
        // Although the theoretical maximum is ~88.7 bits, Basic Mining will be
        // capped at type(uint88).max by the Miners contract.
        uint88 basicShares,
        uint88 miningSupply,
        uint88 basicMining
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
    struct v1_GeniusDaySummaryCache {
        uint256 newInflation;
        uint256 redistribution;
        uint256 basicShares;
        uint256 advShares;
    }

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
        uint192 unused;
    }

    /**
     * @dev The maximum amount of Genius Performance Per Share, when the Genius
     * amount is scaled up an additional 9 digits of precision, which will now
     * be considered PPS_PRECISION (13 or 18 digits), is 128 bits.
     */
    struct PerformanceStorage {
        uint136 advanced;
        uint120 basic;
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
     **************************************************************************/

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
    PerformanceStorage[CALENDAR_MAX_DAYS] public forDayAccumulator;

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
        external DEVELOPMENT_ONLY onlyGrantor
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
    function getTempo() external DEVELOPMENT_ONLY view returns(uint256 tempo) {
        tempo = devDayTempo;
    }

    /**
     * @dev The ending stages of Forced Shutdown (distributing revenue)
     */
    function forcedShutdownCleanup(
        uint256 revenue,
        LibGenius.MinerStorage calldata miner
    ) external {
        if (msg.sender != GENIUS_CONTRACT_TOKEN) {
            revert EUnauthorized();
        }

        if (revenue != 0) {
            today.revenue += uint128(revenue);
        }
        _decPopulation(miner.share & MINER_SHARE_MASK_AMOUNT);
    }

    function forceShutdownDecPopulation(
        LibGenius.MinerStorage calldata miner
    ) external {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }
        _decPopulation(miner.share & MINER_SHARE_MASK_AMOUNT);
    }


    /**
     * @dev Increases the daily revenue accounting
     */
    function increaseRevenue(uint256 rev) external {
        if (msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_TOKEN)
        {
            revert EUnauthorized();
        }

        today.revenue += uint128(rev);
    }

    function stagePeriods() external DEVELOPMENT_ONLY {
        uint256 STAGING = 300;
        uint256 i = today.daySummaries + 1;
        PerformanceStorage memory myDay = PerformanceStorage({basic: 1, advanced:1});

        do {
            // ACCUMULATOR
            forDayAccumulator[i] = PerformanceStorage({
                advanced: forDayAccumulator[i - 1].advanced + myDay.advanced,
                basic: forDayAccumulator[i - 1].basic + myDay.basic
            });

            unchecked{ ++i; }
        } while(i <= STAGING + today.daySummaries);

        today = TodayStorage({
            revenue: uint128((STAGING + today.daySummaries)),
            premium: uint32(0),
            daySummaries: uint32((STAGING + today.daySummaries)),
            unused: 0
        });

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
        _summarizeAllPeriods(t, PackedCalendarEndMining({
            msgSender: beneficiary,
            lastDayServed: uint24(last),
            cgd: uint24(currentGeniusDay()),
            mintNft: mintNft == 0 ? false : true,
            unused: 0
        }));

        // STEP 2: calculate the full amount of rewards--and the proper revenue
        // split--gained from the Exiled Supply.
        dist = _rewardsDist(_totalPps(start, last, 1));

        // STEP 3: grab the portion of the rewards that will become revenue for
        // the Genius economy.
        today.revenue += uint128(dist.revenue);
    }

    /**
     * @dev CCC for Rewards contract's Force Shutdown functionality
     * @param miner is the raw miner data
     * @param caller is the msg.sender that called Rewards {forceShutdown}
     * @param mintNft true or false
     */
    function forceShutdownRewards(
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
        address owner,
        uint256 rewardShares,
        LibGenius.ShareSummary memory ss,
        bool mintNft
    ) external returns(CalendarResults memory results) {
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
        PackedCalendarEndMining calldata packed,
        LibGenius.MinerEndResults calldata miner
    ) external returns(LibGenius.RewardSummary memory rewardSummary) {

        // STEP 1: calculate the gross rewards earned by the Miner
        TodayStorage memory t = today;
        rewardSummary.premiumPoints = uint32(zeroFloorSub(
            t.premium,
            miner.data.premiumStart
        ));

        rewardSummary.rewards = miner.lastDayServed == 0
            ? 0
            : uint80((miner.data.share & MINER_SHARE_MASK_AMOUNT)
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

            // Calculate the premiums for ending early or late.
            if (miner.data.eraStart == 0) {
                rewardSummary = endMinerPremium(miner, PackedEndMinerPremium({
                    cgd: uint24(packed.cgd),
                    grossRewards: rewardSummary.rewards,
                    premiumLevel: t.premium,
                    unused: 0
                }));
            }

            // Else this is an ERA Miner.  These will only ever end LATE, and
            // the Premium can only come from the Miner's Genius.
            else {
                rewardSummary.premiumGenius
                    = uint64(eraRsPremium(miner.data.genius));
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


            _summarizeServedPeriods(t, packed);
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
     * @notice Makes a Genius Summary with the GENFT Ability
     * @param packed are the Calendar Summarize parameters
     * @return rewards is the amount of rewards granted for the Miner making the
     * summary calculations (via this call).
     */
    function makeGeniusSummary(
        LibGenius.PackedCalendarSummarize calldata packed
    ) external genftAbility returns(uint256 rewards) {

        // STEP 1: see if there is any work to perform
        TodayStorage memory t = today;

        unchecked {
            if (currentGeniusDay() == t.daySummaries) {
                // No rewards!
                return 0;
            }

// Increase the reward if it's % 10, % 100, and % 1,000.
            rewards = SUMMARY_REWARD_1_DAY * _summarizeGeniusDay(
                t, packed, _v2miners.shareSummary()).numPeriods;
        } // end unchecked

//        emit LibGenius.MiningActiveReward(
//            msg.sender,
////            GENIUS_CONTRACT_TOKEN,
//            uint24(miner.activeKey),
//            uint96(rewards),
//            ActiveRewards.SummaryCalculations
////            AR_CALENDAR_SUMMARY
//        );
    }

//  - 1: Make call will be external -- calls Local only if Local is able to tell
//      that Make called it.  Maybe there's an external and internal version of Local?
//  - 2: Local call is external -- privileged to 'this' contract (how do we know that
//      'this' contract is being called via Make call?)
//  - 3: Call the internal _summarize


    /**
     * @dev EXTERNAL VIEW, return share data snapshot
     */

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /**
     * @dev This function exists only to prevent Stack Too Deep.
     * @param packed parameters passed to {_summarizeGeniusDay}
     * @param perf is the Mining Performance Summary data for the day
     * @param t is the Calendar's Today state information in memory
     * @param shares is the most recent Mining Share Summary
     * @param localGeniusDay is the Genius Day being summarized
     * @param newInflation is the new Genius being minted to Exile for the day
     */
    function _emitPerformance(
        LibGenius.PackedCalendarSummarize memory packed,
        PerformanceStorage memory perf,
        TodayStorage memory t,
        LibGenius.ShareSummary memory shares,
        uint256 localGeniusDay,
        uint256 newInflation
    ) internal {
//        emit PerformanceSummary(
//            packed.summarizer,
//            uint24(localGeniusDay),
//            uint64(newInflation),
//            uint88(t.revenue),
//            // Note: the log size is the max size for the daily adv/basic PPS
//            uint112(perf.advanced),
//            uint96(perf.basic),
//            uint96(shares.advanced),
//            uint88(shares.basic),
//            uint88(packed.miningSupply),
//            uint88(shares.basicMining)
//        );
    }

    /**
     * @notice Fetches the Total PPS for a given range of Genius Days using the accumulator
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

    /**
     * @notice Fetches the Total PPS for a given range of Genius Days using the accumulator
     * @param startDay The beginning day in the range for which to fetch the PPS.
     * @param lastDayServed The last day in the range for which PPS has been served.
     * @param policy Determines which type of PPS data to fetch; 1 for 'advanced', otherwise 'basic'.
     * @return pps The total Performance Per Share for this policy's range
     */
    function _totalPps(uint256 startDay, uint256 lastDayServed, uint256 policy)
        internal view returns(uint256 pps)
    {
        unchecked {
            pps = policy == 0
                ? forDayAccumulator[lastDayServed].basic
                    - forDayAccumulator[zeroFloorSub(startDay, 1)].basic
                : forDayAccumulator[lastDayServed].advanced
                    - forDayAccumulator[zeroFloorSub(startDay, 1)].advanced;
        }
    }


    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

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
                        _v2nftController.mintNft(PackedMintNft({
                            recipient: packed.summarizer,
                            chances: uint96(PHI_PRECISION),
                            mode: 0,
                            weight: 0,
                            salt: uint40(10000 + i)
                        }));
                    }
                }

                // First calculate the Performance Per Share data to memory, and
                // then write to storage.
                PerformanceStorage memory perf = PerformanceStorage({
                    advanced: uint136(calculatePps(true, localGeniusDay, newInflation,
                        t.revenue, shares.advanced, shares.basic)),
                    basic: uint120(calculatePps(false, localGeniusDay, newInflation,
                        t.revenue, shares.advanced, shares.basic))
                });

                // The actual storage will include an accumulation of the
                // performance information for all prior days.
                unchecked {
                    forDayAccumulator[localGeniusDay]
                        = PerformanceStorage({
                            advanced:
                                forDayAccumulator[zeroFloorSub(localGeniusDay, 1)]
                                    .advanced
                                + perf.advanced,
                            basic:
                                forDayAccumulator[zeroFloorSub(localGeniusDay, 1)]
                                    .basic
                                + perf.basic
                        });
                }


                _emitPerformance(
                    packed,
                    perf,
                    t,
                    shares,
                    uint24(localGeniusDay),
                    uint64(newInflation)
                );

                unchecked {
                    if (localGeniusDay % 90 == 0) {
                        _decreasePremium(t);
                    }
                }

                // Reset daily count variables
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
                shareRateInc /= PHI__TO__GENIUS_PRECISION;
            }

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
                _v2miners.calendarSummarize(results.shareRateInc);
            }

            unchecked {
                if (packed.maxWork > 1) {
                    today.daySummaries += uint32(packed.maxWork);
                }
                else {
                    ++today.daySummaries;
                }
            } // end unchecked
        } // end if (currentGeniusDay() > t.daySummaries)
    }

    /**
     * @notice all periods within the SERVED DAYS are summarized
     * @dev define it as private so it can cost gas less than inernal
     * @param beneficiary the EOA that will receive any summary rewards.
     * @param startDay the Genius day that the miner started.
     * @param promiseDays the number of days the miner promised to serve.
     * @param mintNft if true, the end user has a chance of minting an NFT.
     */


    /**
     * @notice use this for Miners that are Ending Normally!
     * @dev Runs the summary calculations for all periods served by the Miner.
     */
    function _summarizeServedPeriods(

        TodayStorage memory t,
        PackedCalendarEndMining memory packed
//        LibGenius.MinerEnd memory miner
    ) internal {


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
    }

    function summarizeAllPeriods(address _beneficiary, bool _mintNft) external {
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
    ) internal {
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
        bool _policy,
        uint256 _dayIndex,
        uint256 _minted,
        uint256 _revenue,
        uint256 _advShares,
        uint256 _basicShares
    ) public pure returns(uint256 pps) {
        // STEP 1: calculate the tokens that were minted to the Genius Supply
        // for this day.  These are the tokens that were sent to the owner of
        // the Miner's wallet, directly.
        if (_dayIndex == 0) {
            // Neither policy performed on Day 0
            return 0;
        }
        uint256 summaryRewards = SUMMARY_REWARD_1_DAY;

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
                    // max value
                    //  = (2^64 - 1 - (10000*GENIUS_PRECISION)) * PHI_NPOW_3
                    //      / 10^27
                    //
                    // For theoretical sake, we'll break the rules and assume
                    // that Basic Miners receive the entire New Inflation
                    // minus the summary rewards.

                    // Therefore, the maximum performance for Basic Miners is
                    // = 2^64 - 1 - (10000 * GENIUS_PRECISION)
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

                unchecked {
                    pps = (
                        _minted + _revenue - summaryRewards - basicPerformance
                    ) * PPS_EXTRA_AND_SHARE_PRECISION / _advShares;
                }

                if (pps > CALENDAR_MAX_ADV_PPS) {
                    pps = CALENDAR_MAX_ADV_PPS;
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
                        * PPS_EXTRA_AND_SHARE_PRECISION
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
                        * PPS_EXTRA_AND_SHARE_PRECISION
                        / _basicShares;

                }

                if (pps > CALENDAR_MAX_BASIC_PPS) {
                    pps = CALENDAR_MAX_BASIC_PPS;
                }
            } // end if _basicShares == 0 / else if _advShares == 0 / else
        } // end if policy / else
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
