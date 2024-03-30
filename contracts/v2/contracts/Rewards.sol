// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.23;
import "./Core.sol";

// TODO: version 1 errors -- consider using what's in LibGenius instead
error ErrorCannotReleaseShares();
error ErrorCannotReleaseAuctionedShares();
error ErrorNotLaunchedYet();
error NoClaimExists();
error CannotShutdown();

/*******************************************************************************
 *
 * Rewards Contract
 *
 * Manages all accounting and actions that can happen with the Miner's Rewards.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 *
 * PRIVATE ERRORS SPECIFIC TO THIS CONTRACT
 *
 *
 ******************************************************************************/

/*******************************************************************************
 *
 *
 * PRIVATE CONSTANTS SPECIFIC TO THIS CONTRACT
 *
 *
 ******************************************************************************/

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract Rewards is GeniusCore {
    constructor() {
// TODO:
// Jayyyyzuz!  On Ethereum, it'll be 10 cents just to see if the user is
// subscribed -.-  Maybe cache this value?  It'll be just 50 cents to cache it,
// thus beginning our convention for "cached cross-contract calls".
//
// TODO: implement the 'subscription' within this contract instead.
        _v1royalty = IRoyaltyReceiverPublic(GENIUS_CONTRACT_NFT_ROYALTIES);
        // TODO: test that this is a valid Royalty Receiver contract.  Check to
        // see if there's the public subscription member?

//        _v2auctions = IAuctionsAccess(GENIUS_CONTRACT_AUCTIONS);
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
//        _v2collateralAuctions = ICollateralAuctionsAccess(
//            GENIUS_CONTRACT_COLLATERAL_AUCTIONS);
        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     *
     **************************************************************************/

// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    IRoyaltyReceiverPublic internal immutable _v1royalty;
// TODO: ^-- if royalty v1 is still not in use, remove it
//    IAuctionsAccess internal immutable _v2auctions;
    ICalendarAccess internal immutable _v2calendar;
//    ICollateralAuctionsAccess internal immutable _v2collateralAuctions;
    IVaultAccess internal immutable _v2vault;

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

// TODO: consider removing
    event RewardSubscription(address subscriber, uint256 expiration);

// Legacy Events

    // TODO V2: wouldn't it be nice to know the number of days SERVED? :D
    // ...without having to calculate it? :)
    // Also, it's redundant to pass "miner cache" through here.  This is a gas-
    // savings opportunity...
// TODO: EndMiner and ShutdownMiner (here) are deprecated and moved to the Rewards contract.

    /**
     * @param  owner        the account that owned the miner at the time of end.
     * @param  minerIndex   the account's index for the miner struct.
     * @param  benevolence  whether this "end" action was for community
     *                      benevolence.
     *
     * @param  principalPayout    The amount of Principal that was returned to
     *                            the owner minus principal penalties.
     * @param  totalMinerRewards  The total amount of rewards--will always be
     *                            the Total PPS multiplied by the Shares.
     * @param  rewardsPayout      The actual amount of rewards paid to the owner
     *                            minus penalties on the rewards.
     * @param  penaltyToMiners    From ending, this amount of penalties was
     *                            redistributed to other Advanced Miners.
     */
    event LegacyEndMiner(address indexed owner, uint256 minerIndex, bool benevolence,
        uint256 principalPayout, uint256 totalMinerRewards,
        uint256 rewardsPayout, uint256 penaltyToMiners);
    // ^-- TODO V2: implemented

    event LegacyShutdownMiner(address indexed minerAddress, uint256 minerIndex,
        address indexed executorRewardAddress, uint256 executorReward,
        uint256 performanceRewards, uint256 redistributedPenalties,
        uint256 toOa, uint256 burnedForever, LibGenius.LegacyMiner miner);

// TODO: rename to RsPremiumClaim
    event LemRewardsClaim(
        address indexed executorRewardAddress,
        address owner,
        uint256 minerIndex,
        uint256 executorReward
    );
// ^-- END deprecated events that will be later removed.

    event MiningShutdown(
        address indexed powner,
        uint24 minerKey,
        address indexed beneficiary,
        // NOTE: this is set to the max value to prevent overflow...
        // since that is technically possible.  If someone ever makes more than
        // this amount of Genius, then they're going to want to look at the
        // transfer event to see the actual amount xD
        uint80 rewards,
        uint64 netGenius
    );

// TODO: consider removing.  This has been changed to a new Event that logs a
// Miner's Active Rewards earnings.
//
//    event MiningReleaseShares(
//        address indexed powner,
//        uint24 minerKey,
//        address indexed beneficiary,
//        uint24 releaseDay,
//        uint16 premiumDays,
//// TODO: consider renaming the 'prize' property to 'premium'.  Then the language
//// used within Genius will be more uniform.
//        uint64 prize
//    );

// TODO: gas optimization
// IF THE GAS COSTS ARE LESS, then pack this into a topic / data format.  For
// example, with 2 slots:
//      address indexed powner,
//      address indexed beneficiary,
//      uint192 data
//      ^-- Only the least significant bits will contain the actual data.

    // Only during Early Rewards Access
    event MiningRewardsAccess(
        address indexed powner,
        uint24 minerKey,
        uint24 collectStart,
        uint16 collectDays,
        uint80 rewards,
// TODO: research and implement --v
        // Will be address(0) if these rewards were from Proof of Benevolence.
        // Not even sure if that's able to happen... :D
        address indexed beneficiary
    );

// TODO: remove this if MiningEnd() event resides within Rewards.
    // This may just live in Miners.sol, as the Mining contract will handle this
    // log.
    // event MiningEnd();

    // Basic Event with "End Miner".  This event will dictate which other events
    // have been logged.
    event MiningEnd(
        address indexed powner,
        uint24 minerKey,
        uint64 genius,
        // Gross rewards was recently proven to be a maximum value of 76 bits.
        // All values referring to "Gross Rewards" should consider that their
        // maximum storage is 80 bits, because max genius + max rewards will be
        // satisfied by a storage size of 80 bits, since their value is a max
        // of < 2^77 bits. log2(bit size for max genius + bit size for max
        // rewards) = 76.00035...
        uint80 grossRewards,
        uint8 shareFlags,
        uint88 shares,
        uint16 promiseDays,
        uint8 state,
        address beneficiary,
        uint24 startDay,
        uint24 endDay
// TODO: leave this here for a long while...we gotta discuss whether or not we
// will log the reserved data.  It will cost 1 extra read (plus maybe 1 CCC) to
// get this value...
//        uint232 reserved
    );

    event MiningEe(
        address indexed powner,
        uint24 minerKey,
        uint16 servedDays,
        uint64 premiumGenius,
        uint80 premiumRewards,
        // The amount of Premium points that were actually applied
        uint32 premiumPoints
    );

    event MiningLe(
        address indexed powner,
        uint24 minerKey,
        uint64 premiumGenius,
        uint80 premiumRewards
    );

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * Memory Data Structures
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * PUBLIC ACCESS STATE DATA
     *
     *
     **************************************************************************/

    // account => subscription expiration time-stamp
    mapping(address => uint256) public subscribers;

    /***************************************************************************
     *
     *
     * INTERNAL ACCESS STATE DATA
     *
     *
     **************************************************************************/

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

// TODO: remove these until you see "END REMOVE".  These are only to help the code "compile" quicker while the v2 upgrade is
// implemented.
    struct ShutdownDataCache {
        uint256 principalToRedistribute;
        uint256 rewardsToRedistribute;
        uint256 txPrincipalRewards;
        uint256 txPerformanceRewards;
    }
// END REMOVE

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev Early Access Subscription: 1 GENFT for 10 days.
     */
// Perhaps this contract (or Miners) should be "subscribable"
// contract Rewards is GenftService
// contract Rewards is GeniusService
    function subscribe(address edition, uint256[] calldata genftIds, uint256[] calldata amounts)
        external nonReentrant
    {
        // STEP 0: if the subscription is not already setup, then set it up
        // starting from the time, now.
        uint256 expiration = subscribers[msg.sender];
        if (expiration < block.timestamp) {
            expiration = block.timestamp;
        }

        // STEP 1: Get the number of 30-day periods the user wishes to subscribe
        uint256 monthsToSub;
        for (uint256 i; i < amounts.length; ) {
            unchecked {
                monthsToSub += amounts[i];
                ++i;
            }
        }

        if (monthsToSub == 0) {
            // sucks to waste gas like that :D
            revert ESubscriptionRequiresGenfts();
        }

        // STEP 2: set the new expiration time :)
        unchecked {
            expiration += monthsToSub * 10 days;
        }

        // FINALLY: accept the payment and set the subscription end time.
// TODO: how about, instead of burning the GENFT, we send it to the Miner's
// contract for burning? :D  And anyone who burns all of the GENFTs gets to keep
// a random GENFT per every 10 GENFTs held by the Rewards contract? ;x
//        TODO: discuss with Johnathan
// GAS OPTIMIZATION IDEAS:
//      - How about the Miners contract handles the subscriptions, and sets the
//          subscriptions value within THIS contract?
//      - And the person who subscribes also burns all of the GENFTs currently
//          held by the Miner's contract?  (only if there are more than 100
//          GENFTs?)
//      - They would be able to burn since the Miners contract has access ;x
//      - And whenever someone does ERA, their GENFT is sent to the Miner's
//          contract?

// TODO: Transfer or Burn the GENFTs!

        subscribers[msg.sender] = expiration;
        emit RewardSubscription(msg.sender, expiration);
    }

// TODO: function for the Miner's beneficiary to call to grab rewards early
// TODO: batch function for Miner's beneficiary to collect
// TODO: give the UI the ability to 'nahhh don't worry about summarizing'
//      -> this advanced option could result in someone LOSING SOME OF THEIR
//          REWARDS.  And this should only happen if they're sure that all
//          necessary summary periods have been calculated.
//      -> an address (and percentage) for a DAPP to collect a fee for people
//          using Genius <3  This should only be allowed for certain places
//          where it makes sense to share revenue.  THE PURPOSE: to give an
//          incentive for developers to make their own interfaces for...
//              -> Genius portfolio (good token UI)
//              -> (Collateral) Auctions
//              -> Vault
//              -> Mining
//              -> Calendar Data and Summarizations
//              -> GIFT token: an app could always email or text a receiver so
//                  they can get great instructions on how to open their GIFT.
//              -> Migration!  This can be huge to help make a community effort
//                  to migrate all GENI into circulation.
//              -> Rewards: a dapp where you can review comprehensive info on
//                  all Miners you have.

    /**
     * @dev Collects the Miner's rewards early.
     * @param owner is address(0) if the owner is the msg.sender.  If the owner
     * is any other value, then the msg.sender is required to be the Miner's
     * Rewards Beneficiary.
     * @param minerKey is the owner's Miner Key (identifier)
     * @param genftId is the Current Edition GENFT to burn
     * @param mintNft is the option to Mint a GENFT, should any periods become
     * summarized by the Calendar.
     */
    function earlyRewardsAccess(
        address owner,
        uint256 minerKey,
        uint256 genftId,
        uint256 mintNft
    ) external {
// TODO: implementation
// If the Miner has hit the forced shutdown date, do now allow them to scrape rewards!
// (A forced shutdown must be performed!)

// TODO: security
// {nonReentrant} is not used because the ONLY external accounts that are being
// called are Genius contracts, and there is no possibility of the native token
// being sent to a contract.
        // STEP 0: load the miner.  This will be supplied by the Miners contract
        // and will have this data at the minimum:
        //      - Miner.promiseDays (zero if this miner does not exist)
        //      - Miner.eraStart
        //      - Miner.startDay
        //      - Miner.state.2 (Exodus)
        //      - Miner.share.88 (Policy)
        //      - Miner.share.87 (Credit)
        //      - Miner.share.amount
        //      - Miner.state.7 (Auction)
        //
        // Contract state data necessary:
        //      - Calendar# Last Calculated Genius Day
        MinerEraResults memory miner
            = _v2miners.eraData(msg.sender, owner, minerKey);

        // STEP 1: is the miner eligible to have its rewards collected early?
        // All of the following must be true:
        //
        //      - Share Policy is "Advanced" (value: true)
        //      - Shares were not purchased with Genius Credit
        //      - Miner exists :)  Note that it is not possible for the policy
        //          to be Advanced (1) if the Miner does not exist in storage.
        //      - MINER IS NOT EXODUS!!!
        //      - NOT IN AUCTION.  When a miner is in auction, we disable the ability
        //          to scrape so that the bidding users can know exactly what they are
        //          bidding on :)
        if (miner.data.share & MINER_SHARE_POLICY == 0 ||
            miner.data.share & MINER_SHARE_CREDIT != 0 ||
            miner.data.state & MINER_STATE_EXODUS != 0 ||
            miner.data.state & MINER_STATE_AUCTION != 0)
        {
            revert EIneligibleMiner();
        }
// TODO: discuss
// If it is "guaranteed" that no Miner data will ever change, should we be
// allowed to grab rewards early?
// ^-- copied from LibGenius.sol

        //      - At least 1 day has been served since the Start Day or the last
        //          day that rewards were collected.
        //      - All Rewards Receivable have not already been received
        //      - Shares > 0.  If there are no shares, then there will definitely be
        //          no rewards to scrape.
        //
        // Note that `eraStart` will be equal to `startDay` + `promiseDays` once
        // the owner has exhausted the collection of the Miner's rewards.  This
        // value is set because it is impossible to collect rewards for the day
        // that the Miner intends to cease operations.
        unchecked {
// TODO: do we need to use the parenthesis with the tertiary operator here?
//            if (_max(miner.startDay, miner.eraStart) >= currentGeniusDay() ||
            if (
                (miner.data.eraStart == 0
                    ? miner.data.startDay
// TODO: this may be wrong: the day to START earning rewards must have passed,
// and therefore, we should check "> currentGeniusDay()" and not ">=", right?
                    : miner.data.eraStart) >= currentGeniusDay()
                || miner.data.eraStart == miner.data.startDay + miner.data.promiseDays
// TODO: check if there are any shares for the Miner <3
// OR (gas optimization) when doing the calculation, multiply by share amount FIRST ...
// ...this should tell the solidity compiler to just assume the multiplication is 0.
// Right?  Don't assume... this may not be the case...!
                || miner.data.share & MINER_SHARE_MASK_AMOUNT == 0
            ) {
                revert ENoRewards();
            }
        }

// TODO: update the specifications!
// The new specs are that an ERA Miner's owner DOES NOT NEED A GENFT SUB! :)
// They simply just have to pay a GENFT for each time that they want to do this.
//
// NOTE: this is subject to change.  Wait until approval before implementing.
        //      - The User has a GENFT Subscription

        // STEP 2: accept "payment" (GENFT burn)
        // NOTE: The GENFT may just be sent to the Miner's contract, as noted in
        // the comment (above) in {subscribe}.
// TODO: gas optimization
// Remove all instances of {burnGenft} and, instead, require that the UI passes
// the latest edition contract address.  Call burnGenft directly from there.
        _v2nftController.burnGenft(msg.sender, genftId);
// TODO: CCC policy
// If `mintNft` is True and the Calendar contract is forced to summarizes days
// for the end user, then maybe we can avoid another CCC with an Editions contract
// function "burnAndMint"? ;x
//
// TODO: research
// Make sure the calendar is only summarizing the necessary periods for the ERA
// mining!  It won't be necessary to summarize everything available... will it?
// Idea: the end user could specify any number of days to collect the mining for,
// such as the "last day".  This way, we do not have to calculate the last day
// to collect when the end user specifies so.

// TODO: unit test
// Ensure that there is no way to double-collect any rewards :)  Explore the
// boundaries of the Miner's `eraStart`, `startDay`, Last Day Served, End Day,
// etc.
        // STEP 3: calculate all rewards (and how they will be distributed) that
        // have been earned thus-far -- this will also calculate any available
        // Summary Periods!
        RewardsDist memory dist;
        unchecked {
            dist = _v2calendar.eraMiningRewards(
// TODO: the 'beneficiary' may be an account other than the owner/caller.  So
// to avoid ambiguity, call this 'activeRewardBeneficiary' or something that is
// known to not be set to the (Interest) Rewards Beneficiary.
                msg.sender,
                // The day to start collecting rewards
                miner.data.eraStart == 0
                    ? miner.data.startDay
                    : miner.data.eraStart,
// TODO: is it safe to always assume that the last Day served is ....?
// TODO: verify calculation below...
                // The final day where rewards are collected
// WAIT!!!  This will always be startDay + promiseDays - 1 ...
// BUT WAIT!!!  If a day has not been summarized, then no rewards will be
// collected... so therefore, let's make sure there are days to collect :)
// BUT WAIT AGAIN!!!  The function ensures that all periods are scraped to avoid any issues...
// ok that's good... then we don't have to worry about rewards being missed!
// TODO: ^-- make sure all reward collection is correct <3
                miner.data.startDay + miner.data.promiseDays - 1,
// TODO: consider renaming _max to max, _min to min, _ceiling to ceil(ing), etc.
// These are not 'internal' functions, but on a global level.
//                _max(
//                    miner.data.startDay + miner.data.promiseDays - 1,
//// TODO: but what if eraStart is startDay + promiseDays?
//// Start Day + Promise Days - 1 MUST BE THE VERY LAST DAY TO SERVE
//// NOTE: this condition is prevented by revert ENoRewards(); (above)
//                    miner.data.eraStart == 0
//                        ? miner.data.startDay
//                        : miner.data.eraStart
//                ),
                mintNft
            );
        }
        // Other important (sneaky) items...
        //          - ...and untilCollectDay = min(Start Day + Promise Days, lastCalculatedGeniusDay)
        //          - ...and eraStart < untilCollectDay

// TODO: remove this -- we don't need a premium.  But maybe... maybe the number of GENFTs
// required is the premium...?
        // STEP X: figure out the premium -- the premium multiplier is important
        // here!
// TODO: CCC policy
// If we need the premium, then return the premium with _v2calendar's {eraMiningRewards}

        // STEP 4: pay out the Genius token rewards!
// TODO: CCC policy
// May want to have the Miners call return the Miner *and* perform necessary functionality :)
        _v2genius.eraPayout(miner.beneficiary, dist);

        // FINALLY: emit the log
        unchecked {
            emit MiningRewardsAccess(
                owner,
                uint24(minerKey),
// TODO: gas optimization
// Is it better to just save these values?  Or re-run the operations to calculate?
                // Collection Start
                miner.data.eraStart == 0
                    ? miner.data.startDay
                    : miner.data.eraStart,
                uint16(_max(
                    miner.data.startDay + miner.data.promiseDays - 1,
                    miner.data.eraStart == 0
                        ? miner.data.startDay
                        : miner.data.eraStart
                    )
                    - miner.data.eraStart == 0
                        ? miner.data.startDay
                        : miner.data.eraStart
                ),
                uint80(dist.reward),
                miner.beneficiary == address(0) ? owner : miner.beneficiary
            );
        }
    }

    /**
     * @dev Ends Mining
     */
// TODO: pack parameters?
    function endMining(uint256 minerKey, bool benevolence, bool mintNft)
        external nonReentrant
    {
// TODO: test: can Basic Miners even end after serving 1 day?
// Can they end on the same day they started?  (Probably not)  what happens?

// TODO: PREMIUM -- WHEN ENDING EARLY, ALSO MULTIPLY BY WEIGHT???
// May as well.  That will "kick it up another notch" depending on what kind
// of Miner is ending.  Since we are already grabbing the value of the Miner
// itself, let's multiply the fee by '1' or the weight...whichever number is
// greater :)  Thoughts?

// TODO: this does not appear to be updating the new Share Rate :|  need to
// implement that!

        /**
         * @dev SECTION: EM_05
         *
         * During execution of the Miners contract, this is the best time to
         * release the shares, if they were not already released, because the
         * Miners contract is responsible for Genius Share accounting.
         */

        // PART 1: normal Mining data and logs
        // Reverts if this is an invalid miner or the miner has not started
        LibGenius.MinerEndResults memory miner
            = _v2miners.endMiningData(msg.sender, minerKey);
        uint256 cgd = currentGeniusDay();

        // PART 2: determine the Miner's ending status.  There are multiple
        // modes to end a miner.  All end types:
        //
        //      - EEM
        //      - EEM Benevolence
        //      - NEM (and Released)
        //      - Credit NEM (includes Released)
        //      - NEM Benevolence (includes Released)
        //      - Credit NEM Benevolence (includes Released)
        //      - LEM
        //      - LEM (Released)
        //      - LEM Benevolence
        //      - LEM Benevolence (Released)
        //      - Credit LEM
        //      - Credit LEM (Released)
        //      - Credit LEM Benevolence
        //      - Credit LEM Benevolence (Released)

        //
        // Get Calendar information
        // Suggestion:
        // v2calendar.endMining( pass info that is needed )
        //      --> need to know if EEM (servedDays < promise days)
        //      --> need to know if LEM (startDay + promiseDays + 6 < cgd)
        //      --> lastDayServed
        //      --> rewardShares (this function needs to decrement the shares...)
        //              also needs to 'setShareRate', which needs the neemPayout
        //              --> aka: genius + rewards - (cgd < startDay + promiseDays ? eemPenalty : 0);
        //      --> increaseRevenue(redistribution penalties);
        // return:
        //      --> Total Miner PPS
        //      --> Can the 'calendar' also return the penalties (based on the Miner PPS?)
        //              IT SHOULD ... because Calendar can simply call pure functions within LibGenius
        //              that calculate the penalties and shiz :D

        /**
         * SECTION: EM_02, EM_03, and EM_04
         *
         * NOTE: These sections are done first so that the Calendar can supply
         * the current Premium Points without there having to be another cross-
         * contract call.
         *
         * Calculate the performance for prior Genius periods to determine all
         * Miners' rewards.  Also, calculate how much of a premium the Miner is
         * giving up to end outside of its commitments, if applicable.
         *
         * The Genius Calendar is responsible for all of these calculations.
         */
        LibGenius.RewardSummary memory rs = _v2calendar.endMining(
            PackedCalendarEndMining({
                msgSender: msg.sender,
// TODO: gas optimization:
// Since `miner` is already accepted and contains the `lastDayServed` in this
// context, does it matter on gas to remove this parameter?
                lastDayServed: miner.lastDayServed,// uint24(miner.startDay + miner.servedDays - 1),
                cgd: uint24(cgd),
                mintNft: mintNft,
                unused: 0
            }),
            miner
        );

        /**
         * @dev SECTION: EM_01
         * Determine Miner End Requirements.  This will revert if there's an
         * issue.
         */
// TODO: JOHNATHAN: the UI should definitely check the view checkMinerForEnd() before allowing the
// end user to end their miner...or else the end user could waste a LOT of gas just to find out that
// the contract does not yet permit them to end their miner!
        _checkMinerForEnd(miner, cgd, rs.premiumPoints);

        // At this point, it is known that we are definitely ending the miner,
        // and that there is no turning back.
//        event MiningEnd(
//            address indexed powner,
//            uint24 minerKey,
//            uint64 genius,
//// TODO: ask Johnathan if this is OK...value of grossrewards COULD be >72 bits =X
//            uint72 grossRewards,
//            uint8 shareFlags,
//            uint88 rewardShares,
//            uint16 promiseDays,
//            uint8 state,
//            address beneficiary,
//            uint24 startDay,
//            uint24 endDay,
//            uint232 reserved
//        );

//        emit MiningEnd(
//            msg.sender,
//            uint24(minerKey),
//            uint64(miner.genius),
//            _logCapGrossRewards(rs.rewards),
//            // share flags go here,
//            _logPackShareFlags(miner),
//            miner.shares,
//            miner.promiseDays,
//            // state flags go here,
//// 1 (bit 0) - Rewards were collected early (ERA Mining)
//// 3 (bit 2) - Approved contracts had automated access to the Miner's Reserved Data
//// 4 (bit 3) - The Miner Ended Late
//// 5 (bit 4) - The miner ended benevolently
//// 8 (bit 7) - the miner was guaranteed to end no earlier than its start day.  And no xfrs :)
//            _logPackStateFlags(miner),
//            beneficiary,
//            uint24(miner.startDay),
//            uint24(cgd),
//            0
//        );

// TODO: this may need to just go into the 'check end miner' function
        // STEP 1: determine if the miner is even eligible to end.  If it is,
        // then we will call the appropriate function for ending the miner.
        // Examples of miners that may not end:
        //
        //      - Miner has not started, yet (currentGeniusDay() < Start Day)
        //      - Exodus (state.2)
        //      - Auction (state.7)
        //
        // Miners that may not end early:
        //      - Credit (share.87)
        //      - ERA (state.1)
        //      - Guaranteed (state.8)
        //      - Basic (share.88) and the Genius Day is within the Blackout Period
        //      - Advanced (share.88) and the Genius Day is within the Blackout Period
        //
        // Miners that may not end late:
        //      - ERA where currentGeniusDay() > Start Day + Promise Days + 15
        //      - Basic (share.88) where currentGeniusDay() > Forced Shutdown Day
        //      - Advanced (share.88) where currentGeniusDay() > Forced Shutdown Day

        /**
         * @dev EM_06 A and B
         *
         * The Miner is definitely ending!  It is now time to give the owner
         * their allocated Miner's Genius and Genius Rewards earned during the
         * days served.
         */

        // First, we will emit the base MinerEnd log.  All subsequent logs will
        // be determined by the ending status.

// TODO: if we run into stack too deep issues, call this as a function!
        // We will create a new scope so that the variables defined here will
        // only be temporary.
// TODO: this math should be unchecked....right?
        {
            // PART A: construct the share flags for logging purposes

// TODO: make sure none of these calculates are redundant :)
            // STEP 1: copy the share flags to another variable.  Force bits 0
            // and 1 to be off by bitwise AND 248 (1111 1000).
            uint8 shareLogFlags = uint8(
                (miner.data.share & MINER_SHARE_MASK_FLAGS) >> 80
            ) & 248;
// TODO: ^-- have 248 be in hexidecimal format *and* as a constant in LibGenius.
// With it being inside of LibGenius, this can later be translated to a useful
// javascript library for developers.

            // STEP 2: bits 0, 1, and 2 are off.  If the Miner ended early, bit
            // 2 will be true.
            if (miner.servedDays < miner.data.promiseDays) {
                shareLogFlags |= MINER_SHARE_LOG_EEM;
            }

            // STEP 3: for what was once the Share "Released" flag when in
            // storage will now, in the event log state, become a flag to let
            // us know if the LEM Reward was Claimed.

            // So if RS Premium was *not* granted and the bit in the share
            // storage flag was set, then we need to set that share log flag to
            // false.
            if (miner.data.state & MINER_STATE_RSPREMIUM == 0) {
                if (shareLogFlags & MINER_SHARE_LOG_RSPREMIUM != 0) {
                    // zero the bit to flag that no RS Premium was granted
                    shareLogFlags ^= MINER_SHARE_LOG_RSPREMIUM;
                }
            }
            // Else we do not need to do anything!  If LEM was Claimed, then the
            // Release Shares flag will be true and will remain true in the log.
// TODO: ^-- need test case!

            // PART B: construct the state flags for logging purposes

            // STEP 1: copy the flags to another variable
            uint8 stateLogFlags = miner.data.state;

            // STEP 2: If the Miner was *not* late and the bit in the state
            // storage flag was set, then we need to set that log flag to false.
// TODO: uncheck this math!
            if (cgd < miner.data.startDay + miner.data.promiseDays + 7) {
// TODO: gas optimization
// Many times we do if (condition) { flags ^= FLAG } to remove a bit.  Is it
// better on gas to just do &= ~FLAG ?
                if (stateLogFlags & MINER_STATE_LOG_LEM != 0) {
                    // zero the bit since miner did not end late
                    stateLogFlags ^= MINER_STATE_LOG_LEM;
                }
            }

            // Else the miner was late
            else {
// TODO: inspect whether this is redundant; this logic may be able to be simplified
// to save gas.
                stateLogFlags |= MINER_STATE_LOG_LEM;
            }

            // STEP 3: Log if the Miner End mode is benevolence

            // So if the Miner's end mode was *not* benevolence and the bit in
            // the state storage flag was set, then we need to set that log flag
            // to false.
            if (benevolence) {
                if (stateLogFlags & MINER_STATE_LOG_BENEVOLENCE != 0) {
                    // zero the bit since miner did not end with benevolence
                    stateLogFlags ^= MINER_STATE_LOG_BENEVOLENCE;
                }
            }

            // Else the miner ended with benevolence
            else {
// TODO: inspect whether this is redundant; this logic may be able to be simplified
// to save gas.
                stateLogFlags |= MINER_STATE_LOG_BENEVOLENCE;
            }

            // PART C: Emit the Mining End log
            emit MiningEnd(
                msg.sender,
                uint24(minerKey),
                miner.data.genius,
// TODO: implement the rewards amount.  This could possibly be embedded into the
// MinerEndResults (miner) from _v2calendar.
                rs.rewards,
                shareLogFlags,
                miner.data.share & MINER_SHARE_MASK_AMOUNT,
                miner.data.promiseDays,
                stateLogFlags,
                miner.beneficiary,
                miner.data.startDay,
                uint24(cgd)
            );

            // If the Miner was EARLY or LATE, we will emit another event later
            // during the payout.  This is done to prevent calculating another
            // redundant logical check as to whether the miner was EEM or LEM.
// TODO: if stack too deep, consider emitting EEM and LEM events now.
// TODO: make sure all math that doesn't need to be checked is 'unchecked'
        } // end of blank scope (new stack)

        /**
         * @dev EM_06 A or B -- Handle Payouts depending on whether the miner is
         * a Credit Miner or not.
         */

        // If this is NOT a Credit Miner
        if (miner.data.share & MINER_SHARE_CREDIT == 0) {
            // EM_06A: Manage Payouts (non-Credit Mining)

// TODO: ERA Mining LATE ENDING must be handled differently

// TODO: is there a better way to short-circuit the logic to benefit Mining
// Owners who end on time?  For example...
//
// If (miner.servedDays == miner.data.promiseDays)
//      Miner ended on time or late.
//      if (cgd < miner.data.startDay + miner.data.promiseDays + 7)
//          Miner ended on time
//      Else:
//          Miner ended late
// Else:
//      Miner ended early
//
// ^-- this seems to yield the same logical paths required before knowing that
//     a Miner ended on-time :(

            // Payout will depend on whether the Genius Miner ended early (EEM),
            // late (LEM), or on-time (NEM).

            // If the ending mode is EEM
            if (miner.servedDays < miner.data.promiseDays) {
                emit MiningEe(
                    msg.sender,
                    uint24(minerKey),
                    miner.servedDays,
                    rs.premiumGenius,
                    rs.premiumRewards,
                    rs.premiumPoints
                );

                // Early w/ Penalty
// TODO: pack these parameters -- can we use call data???  Try it!  BIG GAS SAVINGS TIP!
// Calldata should be used with CCC's, always, unless the destination contract will change
// the values of what was passed.  If the parameter values may be changed, such as with
// ....not sure the function... hmm, can LibGenius's {endMinerPremium} pure function accept
// a memory pointer and modify that data directly?  RewardSummary can be one of the
// parameters...

// TODO: gas optimization: is it better on gas to set endMinerPremium to a variable before
// passing it to the function?  I believe it is...
                _v2genius.eePayout(msg.sender, benevolence ? 1 : 0, miner, rs);
            }

// TODO: readability:
// If we use a pure function to determine whether or not the miner is late, will
// that cost more transactional gas?  Or is it the same?  If it's the same, we
// may as well make pure functions...

            // Else if the ending mode is NEM
            else if (cgd < miner.data.startDay + miner.data.promiseDays + 7) {
// TODO: ^-- verify math
// TODO: if this math is right, consider changing the Calendar to also use this
// same "order" of checking early/nem/late -- for code consistency, readability,
// and review-ability!!
                // On-Time (within the Grace Period)
//                _nemPayout(miner);
                _v2genius.nePayout(
                    msg.sender,
                    benevolence ? 1 : 0,
                    rs.rewards,
                    miner
                );
            }

            // Else: the ending mode is LEM
            else {
                emit MiningLe(
                    msg.sender,
                    uint24(minerKey),
                    rs.premiumGenius,
                    rs.premiumRewards
                );

                // Late w/ Penalty
                _v2genius.lePayout(msg.sender, benevolence ? 1 : 0, miner, rs);
            }
        }

        // Else this is a Credit Miner
        else {
            // EM_06B: Manage Payouts (Credit Mining)
            // Payout will depend on whether the Credit Miner ended on-time
            // (NEM) or late (LEM).

            // If the Miner ended on time (within the grace period)
            if (cgd < miner.data.startDay + miner.data.promiseDays + 7) {
                // On-Time (within the Grace Period)
                _v2genius.neCreditPayout(
                    msg.sender,
                    benevolence ? 1 : 0,
                    rs.rewards,
                    miner
                );
            }
            else {
                // Late w/ Penalty
// TODO: wouldn't the function be the same?  (nemPaytout instead a new
// nemCreditPayout function?)
                _v2genius.leCreditPayout(
                    msg.sender,
                    benevolence ? 1 : 0,
                    miner,
                    rs
                );
            }
        }
    }

    /**
     * @dev Returns the Miner's Gross Rewards, but capped at the maximum value of uint72
     */
// TODO: How about just increase the log storage size? o.O
    function _logCapGrossRewards(uint256 rewards) internal pure returns(uint72 capped) {
        capped = rewards > type(uint72).max
            ? uint72(type(uint72).max)
            : uint72(rewards);
// TODO: don't cap this logged value.  Instead, just increase the variable's size!
    }

//    /**
//     * @dev Packs the Miner's Share Flags into 8-bits
//     */
//    function _logPackShareFlags(LibGenius.MinerEnd calldata miner) internal pure returns(uint8 packed) {
////        packed =
//    }

//    /**
//     * @dev LEGACY IMPLEMENTATION - handle miner end functionalities
//     * @param  minerIndex   index of the miner
//     * @param  benevolence  is the miner benevolenced?
//     * @param  mintNft      end user opt-in to spend gas and possibly get an NFT
//     */
//    function legacyEndMiner(
//        uint256 minerIndex,
//        bool benevolence,
//        bool mintNft
//    ) external nonReentrant {
//        // TODO V2: when *ANY* miner ends, make sure the Gross principal and
//        // gross rewards are used to figure out the new Share rate :)
//        //      -> NOTE: I'm pretty sure this is already happening...
//
//        // TODO V2: unfortunately, it is possible for an end-user to receive
//        // 0 ERC-20 tokens.  This is a problem on gas :(  and therefore, there
//        // should be a logical check for moments where the 'already paid' debt
//        // is 100%.  When the Genius debt is completely paid off for all
//        // Collateral Miners, then no extra transfer of 0 tokens shall happen.
//        // Reference: https://snowtrace.io/tx/0x4e55d9992ebde659c66d35a23f95db35aaa11ee2e856f6a1e492fd91201bf260
//        LibGenius.LegacyMiner memory miner = _v2miners.minerStore(msg.sender, minerIndex);
//
//        unchecked {
//            uint256 cgd = currentGeniusDay();
//
//            // Promise End Day = miner.startDay + miner.promiseDays
//            // Served Days = MIN(Current Genius Day, Promise End Day) - miner.startDay
//            // NOTE: if the miner index is invalid, then the "servedDays" value will
//            // result in 0.
//            uint256 servedDays = (
//                cgd < (miner.startDay + miner.promiseDays)
//                    ? cgd
//                    : (miner.startDay + miner.promiseDays)
//            ) - miner.startDay;
//
//            // Start EM_01
//// TODO: this was removed so that the code compiles :)
////            v2miners.checkMinerForEnd(
////                miner,
////                msg.sender,
////                minerIndex,
////                cgd,
////                servedDays
////            );
//
//            // Start Phase EM_02 Summarize Served Days
//            //uint256 lastDayServed = miner.startDay + servedDays - 1;
//            uint256 lastSummarizedDay = _v2calendar.geniusDay() - 1;
//
//            // if the miner is ending early OR the miner is ending beyond the grace period...
//            if (servedDays < miner.promiseDays || miner.startDay + miner.promiseDays + 7 <= cgd) {
//                //v2calendar.localSummarizeGeniusDay(currentGeniusDay() - lastDayServed, msg.sender);
//                //v2calendar.localSummarizeGeniusDay(currentGeniusDay() - (miner.startDay + servedDays - 1), msg.sender);
//
//// TODO V2: we seriously need to calculate if this is even necessary... hopefully we can!
//// Idea: all of these "days" could be loaded from the contract once, then the logic done here =X
//
//// NOTE: deprecated.  this only exists here for reference purposes.
////                _v2calendar.localSummarizeGeniusDay(0, msg.sender, mintNft);
////                _v2calendar.local10daySummary(0, msg.sender, mintNft);
////                _v2calendar.local100daySummary(0, msg.sender, mintNft);
////                _v2calendar.local1000daySummary(0, msg.sender, mintNft);
//            }
//            else {
//                // NOTE: when the miner ends "on-time", we won't catch-up and
//                // summarize every single day, 10-day, 100-day, and 1,000-day
//                // period summary.  Instead, since the owner of the miner was a
//                // "good end user" and did the "good thing" by ending on-time, we
//                // will only summarize the days and periods that enclose the days
//                // served.
//                //
//                // Therefore, we must do this before we calculate the Total PPS and
//                // rewards:
//                //
//                // 1) summarize all single-day summaries: only summarize the served
//                //    days that have not yet been summarized.
//                //if (lastDayServed > lastSummarizedDay) {
//
//                // Over flow is not possible because Start Day cannot be < 1
//// TODO V2: this is an edge-case bug for Basic Miners that ended on the day they started.
//                uint256 lastDayServed = miner.startDay + servedDays - 1;
//                if (lastDayServed > lastSummarizedDay) {
//                    //v2calendar.localSummarizeGeniusDay(lastDayServed - lastSummarizedDay, msg.sender);
//// TODO V2: we can specify 0 as the first parameter to calculate this, right?
//// or will that cost more gas to re-do the calculations (and fetch the data) on the local summarize function?
//                    _v2calendar.localSummarizeGeniusDay(
//                        lastDayServed - lastSummarizedDay,
//                        msg.sender,
//                        mintNft
//                    );
//                }
//
//// TODO V2: conditionally call these summarizing functions if possible :(
//// For example, if we do the divide thing for the first parameter, doesn't this mean
//// (when the value is zero) that we do not need to do these calculations and we can
//// just ignore doing the function call to the calendar?
////
//// Also, the above condition can be used here since the miner wasn't late or ending
//// early.
//
//                // 2) Summarize all full 10-day periods within the SERVED DAYS.
//                //    Therefore, if the miner served all days (including) 100-415
//                //    and we realize that the only 10-day summaries that exist are
//                //    for all days prior to 390, then we must create the 10-day
//                //    summary for 390-399 (index 39) and 400-409 (index 40).
//                //    Summary 410-419 (index 41) WILL NOT BE CREATED because the
//                //    miner did not serve the entire period of days 410-419; that
//                //    miner only served days 410-415.  We also won't summarize the
//                //    index 41 to save the end user gas :)  And because the end user
//                //    does not need index 41 to calculate their Total PPS.
//                    // Dai Proving the calculation of index and full period
//                    // Summaring example and index and period change
//                    // startDay = 0, servedDays = 10, lastDayServed = 9 =>
//                    //      10summary index 0, period 1
//                    //      100summary index 0, period 1
//                    //      1000summary index 0, period 1
//                    // startDay = 0, servedDays = 100, lastDayServed = 99 =>
//                    //      10summary index 9, period 10
//                    //      100summary index 9, period 0
//                    //      1000summary index 9, period 0
//                    // ... ...
//                    // start day = 100, servedDays = 316 lastDayServed = startDay + servedDays - 1 = 415 =>
//                    //      10summary index 41, period 42
//                    //      100summary index 4, period 5
//                    //      1000summary index 0, period 0
//                    // Generalizing....
//                    // maxXIndex = (miner.startDay +servedDays - 1) / X-days;
//                    // maxXPeriod = max10Index + 1 = (miner.startDay +servedDays - 1) / X-days + 1;
//                    // actualXPeriod = maxXPeriod - 1 = (miner.startDay +servedDays - 1) / X-days + 1 - 1 = (miner.startDay +servedDays - 1) / X-days
//
//// TODO V2:
//// Should we add 1 to these values to prevent all from being summarized? :)
//                    _v2calendar.local10daySummary(lastDayServed / 10, msg.sender, mintNft);
//
//                // 3) Just like with the 10-day periods, we must summarize all
//                //    100-day periods that the miner needs to calculate the Total
//                //    PPS / rewards, properly.
//                    _v2calendar.local100daySummary(lastDayServed / 100, msg.sender, mintNft);
//
//                // 4) And then, finally, we must make sure that all 1,000-day
//                //    periods within the SERVED DAYS are summarized.
//                    _v2calendar.local1000daySummary(lastDayServed / 1000, msg.sender, mintNft);
//            }
//
//// TODO: gas optimization: in other situations, gas costs were less by setting
//// the packed variable to memory *OUTSIDE* of the function call.
//            uint256 totalPps = _v2calendar.totalPps(LibGenius.PackedTotalPps({
//                startDay: uint64(miner.startDay),
//                lastDayServed: uint64(miner.startDay + servedDays - 1),
//                policy: miner.policy ? 1 : 0
//            }));
//
//// NOTE: overflow is not possible: (2^96-1) * (2^88-1) < 2^256-1
//// Even if the Total Miner PPS has an extra 9 digits of precision, which would make
//// the PPS value a precision of 10^18 *instead* of it currently sharing the same
//// precision as GENIUS_PRECISION (10^9), this would still not overflow.  Here's why:
////
//// Max Genitos in existence (including Genius Credit) in 1,000 years:
////      9,951,229,067,047,590,000,000,000 (83.041 bits)
//
//// Realistically, if only 2 Genius Shares existed, then this means the maximum PPS
//// will be...
////      Max Genitos / 2 = ~4,975,... (82.041 bits)
////
//// Now scale that number up 10^9 for more precision:
////      4.9756145335e33 -- (111.938 bits)
////
//// Round this bit size to 112 bits (a valid solidity uint type)
////
//// And then do the math to ensure it is less than 2^256 - 1 !
////
////      rewards = (2^96 - 1) * (2^112 - 1) ... = ~2^208
//// TODO:
//            uint256 rewards = miner.shares * totalPps / SHARE_PRECISION;
//
///*******************************************************************************
// *
// *
// * TODO: PROGRESS
// *
// *
// ******************************************************************************/
//
//// TODO: the _endMinerDeep was removed; however, the variables remained.  This
//// is a WIP to update to the new Genius v2 standards.
//            // End Phase EM_02
////            (
//                uint256 netPrincipalPayout;
//                uint256 netRewardsPayout;
//                uint256 penaltyToMiners;
////            )
////            = _endMinerDeep(msg.sender, minerIndex, rewards, benevolence, mintNft);
////            (
////                uint256 netPrincipalPayout,
////                uint256 netRewardsPayout,
////                uint256 penaltyToMiners
////            )
////            = _endMinerDeep(msg.sender, minerIndex, rewards, benevolence, mintNft);
//
///*******************************************************************************
// *
// *
// * TODO: PROGRESS
// * ...resume here after implementing.
// *
// *
// ******************************************************************************/
//
////            LibGenius.LegacyMiner memory miner2 = miner;
//            // TODO V2: we should not emit the entire miner2 information...it is
//            // just not all necessary.  ALSO: there's a problem!  The miner.end
//            // timestamp that gets emitted is 0 for basic miners :(  And it is
//            // possibly always 0...
//            //
//            // Re-work the End Miner struct!
//// TODO: removed this...because this functionality is being re-implemented ;x
////            emit EndMiner(msg.sender, minerIndex, benevolence,
////                netPrincipalPayout, rewards, netRewardsPayout, penaltyToMiners);
//        }
//    }

    /**
     * @notice Releases the Miner's Shares from the performance pool
     */
    function releaseShares(LibGenius.PackedRewardsReleaseShares calldata packed)
        external nonReentrant
    {
// TODO: does this really need to be nonReentrant?  Probably.
//      -> YES!  We should use a Mutex

// TODO: implement -- bug -- research
// TODO: IF THIS IS A CREDIT MINER, the Vault will still need to "settle" the Credit.
// However, this may not be possible since the GENI being used to settled the Credit
// is is coming from the Miner's Genius (Credit).  Therefore, let's do a "partial clear"
// of the Genius Credit when the Rewards contract's Release Shares function is called.

// TODO: unit test: --^
// What happens if the miner is out of range?  (like minerKey = 2^64)
// Should revert, right?

        // STEP 1: inspect that this Miner is eligible to have its shares
        // released.  This call will revert if the Active Key isn't active or if
        // the Miner is an ERA Miner.
// TODO: we also need to get the credit information :|
// TODO: consider making a function specifically for releaseShares, because:
//      1. We do not yet know if any other functions will need to grab an `activeGetMiner`
//          (but we can make a function modifier to determine that the miner is active!)
//      2. The function specifically to Release Shares can automatically change the necessary
//          Miner information and save--which includes the Auction information.  Therefore,
//          there will only be 1 CCC.
//
// HOWEVER,
//      1. We must be mindful of the Miners' contract size.

// TODO: Miner contract needs to set the day that the RS Premium was collected.
// Consider renaming to "release shares".
        LibGenius.MinerStorage memory miner = _v2miners.releaseSharesData(packed);
//            LibGenius.PackedRewardsReleaseShares({
//
//            })
//        );

//                owner: packed.owner,
//                minerKey: packed.minerKey,
//                activeOwner: msg.sender,
//                activeKey: packed.activeKey
//            }));
//            = _v2miners.activeGetMiner(PackedMinersActiveGetMiner({
//                owner: packed.owner,
//                minerKey: packed.minerKey,
//                activeOwner: msg.sender,
//                activeKey: packed.activeKey
//            }));

// TODO: we can just change the Premium amount since this entire function is a
// compatible way to Release Shares for ERA miners.
//
//        // STEP 2: ensure that we are allowed to Release Shares on this Miner
//        if (miner.eraStart != 0) {
//            // ERA Miners are not allowed :(
//            revert DevMustUseEraReleaseShares();
//        }

        // This will revert if the shares cannot be released
        _canReleaseShares(miner);

/*******************************************************************************
*
* These procedures will be moved to the Miners contract.
*
*******************************************************************************/
//
//        // We made it this far, so we may release the shares!
//        miner.share |= MINER_SHARE_RELEASED;

//// TODO: per the TODO comment above, move this to the Miners contract (if possible)
//        // STEP 2: if the Miner is currently in an auction, Release Shares is
//        // permitted to cancel that Auction if there are no bids.
//        if (miner.state & MINER_STATE_AUCTION != 0) {
//            bool auctionCanceled;
//
//            // Check if the Auction information is valid -- alert the Dev!
//            if (packed.auctionType == AuctionType.None ||
//                packed.auctionIndex == 0)
//            {
//                revert DevMustGiveAuctionSpecs();
//            }
//
//            // STEP 4: attempt to cancel the Genius auction
//            if (packed.auctionType == AuctionType.Genius) {
//                auctionCanceled = _v2auction.cancel(
//                    packed.auctionIndex, packed.owner, packed.minerKey);
//            }
//            // Else the Auction Type must be Collateral
//            else {
//                auctionCanceled = _v2collateralAuction.cancel(
//                    packed.auctionIndex, packed.owner, packed.minerKey);
//            }
//
//            // If the auction was successfully canceled, then remove the flag on
//            // behalf of the Miners contract.
//            //
//// TODO: implement
//            // NOTE: the Miners contract originally has the responsibility to do
//            // this with {auctionCancel}.  That may be able to be simplified with
//            // implementing the Miner data functionality for Release Shares.
//            // Consider function name: Miners#releaseSharesData()
//            if (auctionCanceled) {
//                miner.state ^= MINER_STATE_AUCTION;
//            }
//        }

/*******************************************************************************
*
* END OF PROCEDURAL CODE TO MOVE --^
*
*******************************************************************************/

        // STEP 3: calculate the Release Shares Premium
        uint256 premium;
// TODO: check calculation of whether the miner started being late ;x
// TODO: unit test: calculate that when 'release shares' is called on the first non-grace period day,
// even if it is just 1 second into that non-grace period, that the premium is 1 day's worth of RS
// Premium.

        unchecked {
            if (currentGeniusDay() > miner.startDay + miner.promiseDays + 6) {
                if (miner.eraStart == 0) {
                    premium = rsPremium(PackedLemClaimAmount({
                        genius: miner.genius,
                        startDay: miner.startDay,
                        promiseDays: miner.promiseDays,
                        policy: miner.share & MINER_SHARE_POLICY != 0,
                        rsPremiumDay: uint24(currentGeniusDay()),
                        reserved: 0
                    }));
                }

                // Else this is an ERA Miner, and the premium is more straight-
                // forward and unforgiving!
                else {
                    // Overflow not possible: (2^64-1) * (10^28) --> 157 bits
                    premium = miner.genius * PHI_NPOW_4 / PHI_PRECISION;

// TODO: research
// The Forced Shutdown functions must be aware that the minimum premium is 1.
// Therefore, if the Miner's Genius (total) is 1, then the function will have to
// watch out for for overflow / accounting discrepancies!
                    // Ensure that the premium is at least 1 Genito
                    if (premium == 0) {
                        premium = 1;
                    }
                }
            }
            // Else: no RS Premium was awarded, and therefore we do not need to save
            // other Mining flags and reserved data.
        } // end unchecked

        // STEP 4: if there is a Release Shares Premium (RS Premium), then grant
        // it to the message caller as Active Rewards! :)
        if (premium != 0) {
// TODO: remove
// This was moved to the Miners functionality
//            miner.state |= MINER_STATE_RSPREMIUM;

            // STEP 5: Genius supply accounting states that the Miner's remaining
            // Genius must be temporarily exiled.  Here are the necessary accounting
            // operations to make:
            //
            //  - unlock(msg.sender, rs premium)
            //  - lockExiled(genius - rs premium)
            //
            // IF THIS IS A CREDIT MINER, the rs premium is not 'unlocked', but
            // instead it is burned via {burnMining}, and that GENI burned is then
            // used to Settle Genius Credit on behalf of the msg sender.
            //
            // NOTE: if all Genius Credit was settled for the Miner's collateral,
            // the RS Premium will yield no collateral as a reward for the message
            // caller :( !  Oh well, those are the rules!  Pay attention!
// TODO: here, `premium` will be the net premium that was actually paid.  If
// this is a Credit Miner, then it's possible that the end user only gets a
// portion of the Genius as Collateral.
            // `premium` will now take on the role of being the actual *net*
            // premium that is logged and actually transferred to the account
            // that calls this function.
            premium = _v2genius.releaseSharesAccounting(
                packed.owner, packed.minerKey, miner.genius,
                msg.sender, premium,
                // Overflow is not possible: {_canReleaseShares} ensures that
                // the Miner's `startDay` is less than the current day.
                currentGeniusDay() - miner.startDay,
                miner.share & MINER_SHARE_CREDIT != 0
            );
// TODO: implement: ^-- RS Premium (for Credit Miners) must settle any credit
// available.  If there's no credit available to be settled, then the message
// caller gets no reward...sadly ;(  They'll get a GENFT instead ;)  If they
// opted for it.

            // NOTE: if the net `premium` will be 0 at this point, then the
            // end user will receive a Genius NFT.

            // STEP 6A: Mint a Genius NFT
            //
            // It is possible that a whale is calling {releaseShares} because
            // the Miner's shares are diluting the whale's earnings too much.
            // Since these whales, or anyone else, may not care to pay the gas
            // to mint a Genius NFT, the code will respect the `packed.mintNft`
            // parameter.
            if (premium == 0 && packed.mintNft != 0) {
                // Set to PHI_PRECISION so that there is a 100% chance of
                // minting a Genius NFT.  Note that if the Miner's collateral is
                // GENI itself, then the premium was set by the Vault to 0.
                _v2nftController.mintNft(msg.sender, PackedMintNft({
// TODO: consider < 100% chance.  People will game anything that is 100% !
                    chances: uint96(PHI_PRECISION),
                    mode: 0,
                    weight: 0,
                    salt: 1,
                    unused: 0
                }));
            }
            // Else if the caller wishes to take a chance to mint a Genius NFT
            else if (packed.mintNft != 0) {
                _v2nftController.mintNft(msg.sender, PackedMintNft({
// TODO: encode to the actual chances to mint an NFT for Release Shares.
// For example, I believe the weight on the chances should be relative to the
// amount of Shares released!
                    chances: uint96(PHI_NPOW_3),
                    mode: 0,
                    weight: 0,
                    salt: 1,
                    unused: 0
                }));
            }
        }

        // Else we still need to move the entire Miner's Genius from the Mining
        // supply to the Exiled supply.
        else {
            _v2genius.miningToExiled(miner.genius);

            // STEP 6B: Mint a Genius NFT
            if (packed.mintNft != 0) {
                _v2nftController.mintNft(msg.sender, PackedMintNft({
// TODO: encode to the actual chances to mint an NFT for Release Shares.
// For example, I believe the weight on the chances should be relative to the
// amount of Shares released!
                    chances: uint96(PHI_NPOW_3),
                    mode: 0,
                    weight: 0,
                    salt: 1,
                    unused: 0
                }));
            }
        }

/*******************************************************************************
*
* These procedures will be moved to the Miners contract.
*
*******************************************************************************/

//        // STEP 7: handle shares accounting and saving the Miner data
//// TODO: combine this into a different function (noted above)...contract size may
//// even be lesser.  We must be mindful of the contract size!
//        _v2miners.releaseShares(packed.owner, packed.minerKey, miner);

/*******************************************************************************
*
* END OF PROCEDURAL CODE TO MOVE --^
*
*******************************************************************************/

        // FINALLY: emit the log
        emit LibGenius.MiningActiveReward(
            msg.sender,
            uint24(packed.activeKey),
            uint96(premium),
            ActiveRewards.ReleaseShares
        );
    }

// TODO: pack these parameters
    function canReleaseShares(address owner, uint256 key)
        external view returns(bool)
    {
        LibGenius.MinerStorage memory miner
            = _v2miners.minerStorage(owner, key);
        return _canReleaseShares(miner);
    }

    function canForceShutdown(address owner, uint256 key)
        external view returns (bool)
    {
        LibGenius.MinerStorage memory miner
            = _v2miners.minerStorage(owner, key);
        return _canForceShutdown(owner, miner);
    }

    /**
     * @dev This looks over all of the conditions to determine whether or not a
     * Miner has shares that can be released.  In other words, this Miner can
     * have its shares removed from the Miner Share accounting.
     */
    function _canReleaseShares(LibGenius.MinerStorage memory miner)
        internal view returns(bool)
    {
// TODO: gas optimization: does using a named variable help save gas in this
// context?
        // STEP 1: we may not release shares if the miner does not exist or if
        // the shares have already been released.
        if (miner.promiseDays == 0 ||
            miner.share & MINER_SHARE_RELEASED != 0
        ) {
// TODO: consider renaming to EMinerHasNoShares -- better communicates the 'check' we are doing :)
            revert EMinerNotActive();
        }

        // STEP 2: we may not release shares if the Miner has not yet served all
        // of its days.
        if (currentGeniusDay() < miner.startDay + miner.promiseDays) {
            revert ENotAllDaysServed();
        }

        return true;
    }

    function _canForceShutdown(address owner, LibGenius.MinerStorage memory miner)
        internal view returns (bool)
    {
        // The Miner must exist
        if (miner.promiseDays == 0) {
            revert EInvalidGeniusMiner();
        }

        // Today must be the day that a Forced Shutdown can be executed.  Note:
        // For the first day, only the owner can perform a Forced Shutdown.
        // This is a game theory "forgiving" approach.

        // STEP 1: calculated the Forced Shutdown Day
        uint256 fsd;
        unchecked {
            fsd = miner.startDay + miner.promiseDays;
// TODO: gas optimization
// Is it more optimal to do != 0 ?  or bitwise operation with miner.state?  Probably the former!
            if (miner.eraStart != 0) {
                fsd += 15;
            }
            else if (miner.share & MINER_SHARE_POLICY != 0) {
                fsd += 274;
            }
            else {
                fsd += 439;
            }
        }

        uint256 cgd = currentGeniusDay();
        if (cgd > fsd) {
            // Only the owner of the Miner can force the shutdown on the first
            // day that Forced Shutdown comes.  Afterwards, any account can call
            // to force the shutdown.
            if (msg.sender == owner) {
                return true;
            }
            else {
                unchecked {
                    if (cgd > fsd + 1) {
                        return true;
                    }
                }
            }
        }

        return false;
    }

    /**
     * @notice Forces the Shutdown of a Genius Miner
     */
    function forceShutdown(address _owner, uint256 _key, bool _mintNft)
        external
    {
        // STEP 1: retrieve Miner's information relevant to a Forced Shutdown.
        LibGenius.MinerStorage memory miner;
        uint256 rsFee;
        uint256 rewards;

// TODO: do not receive the Current Share Rate -- the Mining contract's CCC function
// itself should use this variable to set the new share rate (if necessary).

// TODO: maybe move this to later in the function so that the rewards amount can be
// passed... AND the function can figure out if the rate needs to be updated!
        (miner, rsFee, rewards)
            = _v2miners.forceShutdownData(_owner, _key, _mintNft);

        // STEP 2: has the time come for this Miner to be allowed to be Forced
        // to shutdown?  Note that FOR THE FIRST DAY OF SHUTDOWN, only the owner
        // is allowed to force shutdown their own miner.  On the next day,
        // anyone else is permitted to shut down the miner.
        if (!_canForceShutdown(_owner, miner)) {
            revert ECannotForceShutdown();
        }

        // STEP 3: calculate the Forced Shutdown (FS) Premium
        uint256 netGenius;
        uint256 netPayout;
        uint256 maxFsPremium;

        // The Miner's Genius amount will now become the Miner's NET Genius.
        // Overflow is not possible, as rsFee is calculated as a percentage
        // of the Miner's Genius *and* it takes priority
        unchecked {
            // Overflow not possible: rsFee is unable to be larger than the
            // Miner's Genius.
// TODO: ^-- ...right??
            netGenius = miner.genius - rsFee;
            netPayout = netGenius + rewards;
// TODO: consider changing this to ~14.5% because REMEMBER, the plan is for the
// entire payout to become liquid!
            maxFsPremium = netPayout * PHI_NPOW_3 / PHI_PRECISION;
        }
// TODO: ^-- turning the Genius into.

        // STEP 4: calculate how much of the FS Premium comes from the Miner's
        // Genius and the Miner's Rewards.
        uint256 geniusPremium;
        uint256 rewardsPremium;
        if (miner.share & MINER_SHARE_CREDIT == 0) {
            // NO!  This is not a Credit Miner, and the calculations will be
            // relatively simple :)
            rewardsPremium = zeroFloorSub(maxFsPremium, netGenius);
            geniusPremium = _min(maxFsPremium, netGenius);
        }

        // Yes, it is a Credit Miner :(
        else {
// TODO: but wait, why are we settling the Genius?  There are no Genius tokens coming from
// anywhere to settle...!  I think the "Clear" needs to happen first...
// ...and THEN the 'settle' amount can happen.  Or the settle amount happens last.
            // PART A: settle the remaining Genius
            // PART B: clear the Credit
// TODO: why not just Clear the credit?
            _v2vault.settleClear(Packed_Vault_SettleClear({
                owner: _owner,
                minerKey: uint32(_key),
// TODO: shouldn't this be the NET GENIUS???  Because if there was a RS Premium,
// then the Miner has less Genius, right?
                netGenius: uint64(netGenius),
                startDay: miner.startDay
// TODO: when people want to mint an NFT, I think it is better that we have a
// policy where:
//      -> 1. The end user receives all "guaranteed" GENFTs (from summarizing)
//      -> 2. Besides the guaranteed mint, there is only 1 chance calculation to
//              mint.  Therefore, we do not need to pass around these "mint NFT"
//              options from function to function.
//                mintNft: 0
                // mintNft: _mintNft ? 1 : 0
            }));

            // PART C: this info can now be used to calculate the premium to
            // remove from the Miner's Genius and Rewards.

//            rewardsPremium
        }

        // STEP 5: if the Shares were released already, .....

//        // STEP 3: If there are rewards to pay out, then calculate the Miner's
//        // gross rewards.
//        //  - The start day is either miner.startDay or miner.eraStart :)
//        //  - The last day served is either miner.startDay+miner.promiseDays-1
//        //      or miner.eraStart.
//        //  - If miner.eraStart is equal to startDay+promiseDays, then the
//        //      rewards for all days served have already been collected.
//        uint256 rewards;
//
//        // If there are rewards to pay out, then calculate the Mining rewards
//        // Pseudo-code:
//        //  if (
//        //      Miner Has Shares AND
//        //      (Not Era Mining OR Haven't Scraped Last Day)
//        //  )...
//        if (
//            miner.share & MINER_SHARE_MASK_AMOUNT != 0 &&
//            (miner.eraStart == 0 ||
//                miner.eraStart < miner.startDay + miner.promiseDays)
//        ) {
//            unchecked {
//                rewards = (miner.share & MINER_SHARE_MASK_AMOUNT)
//                    * _v2calendar.forceShutdown(
//                        msg.sender,
//                        miner.eraStart == 0 ? miner.startDay : miner.eraStart,
//                        miner.startDay + miner.promiseDays - 1,
//                        miner.share & MINER_SHARE_POLICY,
//                        _mintNft
//                    );
//            }
//        }
//
//        // Else there are no rewards to pay out -- enforce that the end user
//        // summarizes all available periods.
//        else {
//            _v2calendar.summarizeAllPeriods(msg.sender, _mintNft);
//        }

        // STEP 3: calculate distributions
// TODO:
//        miner.genius -= rsFee;
    }

    /**
     * @notice Forces the Shutdown of a Non-Credit Miner
     */
    function _forceShutdownGenius(LibGenius.MinerStorage memory miner) internal {
    }

    /**
     * @notice Forces the Shutdown of a Credit Miner
     * @dev Must use a mutex to prevent other contracts from re-entrancy or
     * malicious contracts that receive ETH.
     */
    function _forceShutdownCredit(LibGenius.MinerStorage memory miner)
        internal nonReentrant
    {
// TODO: will the nonReentrant mutex still be effective for an internal function?
    }

    /**
     * @dev PUBLIC FACING, executes releaseShares core functionality (releases shares from pool)
     * @param  owner    owner of the miner that has the shares to be released.
     * @param  minerId  the INDEX of the owner's miner
     * @param  mintNft  end user opt-in to spend gas and possibly get an NFT
     */
// TODO V2: require user burns a GENFT to get the LEM Reward? =X
// if no GENFT, how about just set the LEM Day so the principal is burned or
// the collateral remains in the CV?  If this happens, there will be no chance
// to mint a GENFT.

// TODO: NOTE THAT THIS MINER MAY NOT EVEN HAVE SHARES!!!
//
// Now that shares are allowed to be 0.  "Release Shares" should recognize that
// the number of shares is zero -- and thus, the user would be preventing all
// Adv Miners from receiving "extra revenue".  In fact, Release Shares does this:
// it takes revenue from Adv Miners :(  Soooo, maybe Release Shares fee formula
// should be changed?  NO: too much research on the current formula, and most
// designers are not available.  Instead, oh well I guess this is acceptable.
//
// So shares will NOT be released (since there are zero), sooooo Release Shares
// truly shouldn't even be called -- the Miner is not affecting Advanced Miners'
// revenue.
//
// any other error message... like, "EZeroShareMiningIneligible()"?  however,
// shouldn't the end user still get a piece of that principal?!?!
//
// Likewise: Principal may also be allowed to be 0...research the consequences!
//
// ^-- TODO: consider the complications that Shutdown Miner will have with this
//     v2 update of features and data.

//    function legacyReleaseShares(address owner, uint256 minerId, bool mintNft) external nonReentrant {
//        /*
//            Inspect the lucid chart spec carefully, and be sure to update the flow and implementation of the RED TEXT AREAS.
//            https://lucid.app/lucidchart/f1a1439e-e956-4a2c-be2f-e5dba66cc6a5/edit?view_items=0ccNMa7ilC91&invitationId=inv_5b23c2b2-e19b-434c-b6a4-9fcc5f90496c#
//
//            For accounting references, check out the "Release Shares Burning Principal" sub-sheet.
//            https://docs.google.com/spreadsheets/d/16JXDzM2PwEOQD-324uwTPVYQbhWbUWnavtKcusaWjzs/edit?usp=sharing
//         */
//        // Require: Miner Ended is False
//        LibGenius.LegacyMiner memory miner = _v2miners.minerStore(owner, minerId);
//        unchecked {
//    // NOTE: combining the 3 requires below saves 0.078 KB.
//    //        require(miner.ended == 0, "f");
//
//            // Require: Miner LEM Claim Day == 0
//    //        require(miner.rsPremiumDay == 0, "L");
//
//            uint256 promiseEndDay = miner.startDay + miner.promiseDays;
//            uint256 cgd = currentGeniusDay();
//
//            // Require: CGD >= Promise End Day
//    //        require(cgd >= promiseEndDay, "E");
//            if (miner.auctioned && miner.nonTransferable) {
//                revert ErrorCannotReleaseAuctionedShares();
//            }
//            if (
//                miner.ended > 0 ||
//                miner.rsPremiumDay > 0 ||
//                cgd < promiseEndDay ||
//                miner.promiseDays == 0
//            ) {
//                revert ErrorCannotReleaseShares();
//            }
//
//            // Set the Miner LEM Claim Day to CGD
//            _v2miners.setMinerStoreLemClaimDay(owner, minerId, cgd);
//
//            // Calculate Daily Late Fee
//            uint256 ceil;
//            if (miner.policy) {
//                // Need to consider PHI precision
//                ceil = _ceiling(miner.genius * PHI_POW_2 / 700, PHI_PRECISION) / PHI_PRECISION;
//            } else {
//                // Need to consider PHI precision
//                ceil = _ceiling(miner.genius * PHI / 700, PHI_PRECISION) / PHI_PRECISION;
//            }
//
//            // Calculate the LEM Release Reward
//
//            // lemReleaseReward = MIN(principal, lateDayCount * dailyLateFee)
//            // NOTE: dailyLateFee = MIN(principal, CEILING(calculation here))
//            uint256 lemReleaseReward = _min(miner.genius, (cgd > promiseEndDay + 7 ? cgd - promiseEndDay - 7 : 0)
//                * _min(miner.genius, ceil));
//
//            // Check if the miner is under auction and the auction has zero bids.
//            if (miner.auctioned) {
//                if (_v2auction.verifyAuctionNoBid(owner, minerId)) {
//                    _v2auction.cancelAuction(owner, minerId);
//                }
//            }
//
//            // Enforce that at least the first day of the miner was summarized.
//            // This prevents a possible underflow when removing the shares from the
//            // calendar's share pool.
//            uint256 gDay = _v2calendar.geniusDay();
//            if (gDay < miner.startDay + 1) {
//                _v2calendar.localSummarizeGeniusDay(miner.startDay + 1 - gDay, msg.sender, mintNft);
//            }
//
//            if (miner.policy) {
//// TODO: locked -> ?
//// TODO: need to reimplement advLockedSupply
////                advLockedSupply -= miner.genius;
//                _v2calendar.decAdvShares(miner.shares);
//            } else {
//// TODO: locked -> ?
//// TODO: need to reimplement basicLockedSupply
////                basicLockedSupply -= miner.genius;
//                _v2calendar.decBasicShares(miner.shares);
//            }
//
//            uint256 minerSettlementAmount;
//            if (miner.creditIssueRate > 0) {
//                if (lemReleaseReward > 0) {
//                    address colToken = _v2vault.getMinerColAddress(owner, minerId);
//                    minerSettlementAmount =
//                        _v2vault.settleGeniusDebt(msg.sender, colToken, lemReleaseReward, cgd - miner.startDay, false);
//                    // NOTE: the full reward may not be available -- the amount
//                    // of reward available ALSO depends on how much Credit can
//                    // be settled.
//                    lemReleaseReward = _min(minerSettlementAmount, lemReleaseReward);
//                }
//// TODO:
//// OK so if this is a credit miner, the principal is moved:
//// locked -> NO WHERE.  This makes sense, but, does it just become "unaccounted" for?
////
//// ...better at least make sure the following does NOT happen for a Credit Miner (which has no more shares).
////      1. 'burned supply' (based on miner's genius amount) does not change!!!
////      2. 'adv locked supply' does not change!!!
////      ++ OK CHECKED!  Looks good...works good...no bugs :)
////
//// ...non-credit miners BETTER:
////      1. 'adv locked supply' does not change!!!
////      1. 'burned supply' decreases :)  to get that principal out of there...
////
//// Consequences:
//// =============
////      --> Shouldn't the Genius Credit now become Genius ?  No, because then the user gets their collateral even
////          thought they have not ended their miner >.<
////
//// Think about this -- this was originally written for the non-credit miners, but then I realized that this was wrong
//// for credit miners, but  maybe it is correct for regular miners?  This is what is to be thought about:
////
//// Therefore, as each new Genius day moves forward, the inflated supply moves higher than expected =X
//// This should not happen... even though it's good because the inflated supply increases the Exiled amount...
//// (and thus allowing more GENI Credit to be issued, but also giving the Miners more PPS than expected!!!)
//
//            }
//            else {
//
//// TODO:
//// OK so if THIS IS NOT A CREDIT MINER, the principal is moved:
//// locked ->
////      -> unminted + (Genius - LEM Release Reward)
////      -> total + (LEM Release Reward)
////
//// Consequences:
//// =============
//// None.  The inflation supply continues as normal :D
//                _v2calendar.increaseBurnedSupply(miner.genius > lemReleaseReward ? miner.genius - lemReleaseReward : 0);
//                if (lemReleaseReward > 0) {
//// TODO: need to re-implement _mint to ERC1618
////                    _mint(msg.sender, lemReleaseReward);
//                }
//            }
//
//// TODO: need to update all _probability and _random functions (if any) to fetch the miner weight and
//// pass that as a parameter to _probability.
//            if (mintNft) {
//                _v2nftController.mintNft(msg.sender, PackedMintNft({
//                    chances: uint96(PHI_NPOW_3),
//                    mode: 0,
//                    weight: 0,
//                    salt: 1,
//                    unused: 0
//                }));
//            }
//
//            // By checking the event param, we can have people know that if there is no debt to settle, they actually get no reward.
//            emit LemRewardsClaim(msg.sender, owner, minerId, lemReleaseReward);
//        }
//    }

//    /**
//     * @dev PUBLIC FACING, executes shutdownMiner core functionality
//     * @param owner owner of the miner
//     * @param minerId ID(index) of the miner
//     */
//// TODO V2: require that a GENFT is burned?  Will have to remove mintNft param.
//    function legacyShutdownMiner(address owner, uint256 minerId, bool mintNft)
//        external nonReentrant
//    {
//        LibGenius.LegacyMiner memory miner = _v2miners.minerStore(owner, minerId);
//        unchecked {
//            // First Late Day = Start Day + Promise Days + 7
//            uint256 forcedShutdownDay = miner.policy ?
//                miner.startDay + miner.promiseDays + 275 :
//                miner.startDay + miner.promiseDays + 440;
//
//            if (
//                currentGeniusDay() < forcedShutdownDay ||
//                miner.ended > 0 ||
//                miner.auctioned ||
//                // TODO V2: Remember, this is how we tell whether or not the miner existed
//                // But then again, so what if we allow them to shutdown a non-existent miner?
//                // They won't receive any principal or anything...
//                miner.promiseDays == 0
//            ) {
//                revert CannotShutdown();
//            }
//
//            ShutdownDataCache memory shutdownData =
//                _shutdownMiner(miner, owner, minerId, mintNft);
//
//            if (mintNft) {
//                _v2nftController.mintNft(msg.sender, PackedMintNft({
//                    chances: uint96(PHI_NPOW_3),
//                    mode: 0,
//                    weight: 0,
//                    salt: 1,
//                    unused: 0
//                }));
//            }
//
//            _mintTokenToOa(owner, minerId, shutdownData.principalToRedistribute,
//                shutdownData.rewardsToRedistribute, shutdownData.txPrincipalRewards,
//                shutdownData.txPerformanceRewards, miner);
//        }
//    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

//    /**
//     * @dev INTERNAL, calculates new share rate based on eem payout
//     */
//// TODO: it appears that ending (or forcing the shutdown of) a miner does not
//// update the share rate!  Implement this!
//    function _newShareRate(LibGenius.LegacyMiner memory miner, uint256 neemPayout)
//        internal pure returns(uint256 newShareRate)
//    {
//        unchecked {
//        newShareRate = (neemPayout * PHI_PRECISION +
//            _min(
//                neemPayout * PHI_POW_PHI,
//                (neemPayout *
//                    _min(
//                        4444 * PHI_PRECISION,
//                        _ceiling(
//                            miner.promiseDays *
//                                (PHI_PRECISION + PHI_NPOW_3),
//                            PHI_PRECISION
//                        ) - PHI_PRECISION
//                    )) /
//                    1456
//            ) +
//            neemPayout * _min(neemPayout * PHI_PRECISION, PHI * 10**17) / 10**18) /
//            miner.shares /
//            PHI_PRECISION;
//// TODO: shouldn't this be where we check to make sure that the new Share Rate
//// is not larger than the maximum share rate?
//        return newShareRate;
//        }
//    }

// TODO: deprecate this function
//    /**
//     * @dev manage share rate calculations for end miner functionality
//     */
//    function _manageSystemShares(
//        LibGenius.LegacyMiner memory miner,
//// TODO V2: no need for this parameter since this is now stored in currentGeniusDay() :)
//        uint256 cgd,
//        uint256 eemPenalty,
//// TODO: remove. unused.
////        uint256 lemPenalty,
//        uint256 rewards
//    ) internal {
//        if (miner.rsPremiumDay == 0) {
//            if (!miner.policy) {
//                _v2calendar.decBasicShares(miner.shares);
//            } else {
//                _v2calendar.decAdvShares(miner.shares);
//            }
//        }
//        unchecked {
//            uint256 neemPayout = miner.genius + rewards -
//                (cgd < miner.startDay + miner.promiseDays ? eemPenalty : 0);
//    //        uint256 neemPayout = _neemPayout(
//    //            miner.genius,
//    //            rewards,
//    //            cgd,
//    //            miner.startDay + miner.promiseDays,
//    //            eemPenalty
//    //        ); // NEEMP - Non-Early End Mining Payout
//
//            if (neemPayout >= miner.genius) {
//                // calculate new Share Rate
//                _v2calendar.setShareRate(_newShareRate(miner, neemPayout));
//            }
//        }
//    }

// TODO: deprecate this function
//    /**
//     * @dev send collateral miner payouts for ended miners
//     */
//    function _manageCollateralMinerPayouts(
//        address owner,
//        uint256 netPrincipalPayout,
//        uint256 netRewardsPayout,
//        bool benevolence
//    ) internal {
//        if (!benevolence) {
//            // if net genius payout > 0:
//            //      mint ( genius + rewards )
//            if (netPrincipalPayout > 0) {
//                // TODO V2:
//                // Here, no "settlement fee" is being applied to the GENI
//                // principal that is paid out to the owner of the miner.  They
//                // will also pay the fee according to the tokenomics improvement
//                // proposals.  Therefore, only mint 1 - fee of the net principal
//                // payout.  For simplicity, will the GENI fee always be the min
//                // fee?  (Was: PHI^1.275.  Now: PHI^2)  Or will the end user
//                // ultimately pay extra gas to do the proper settlement fee
//                // considering the number of days they held the Genius Credit?
//                //
//                // IMPORTANT: only apply the fee to the NET PRINCIPAL PAYOUT.
//                // The rewards will be un-taxed :D  That is the other discount
//                // benefit to Genius Credit.  In exchange for Collateral and
//                // allowing Unsettled Debt to be greater than the Liquid supply,
//                // the owner benefits with a potential discount and un-taxed
//                // rewards.
//                //
//                // NOTE: for all GENI that is redeemed--used for settling debt
//                // and receiving collateral from the Collateral Vault--both the
//                // redeemer and the Collateral Depositor pay a fee to the Genius
//                // economy for the benefit of having Genius Credit.
//                unchecked {
//// TODO V2:  POSSIBLE BUG??
//// WAIT!  If lem != 0, we need to decrease the Exiled supply, right?
//
//
//
//// TODO: Accounting: unminted -> total  (for rewards)
//// Since this is a Credit Miner, we _mint to the TOTAL supply.
//// Accounting: NULL -> Total Supply (if LEM Claim Day > 0)
//// If LEM Claim Day == 0, then what ended up happening is:
////      Locked -= Miner.Genius
////      Total += Net Principal Payout (+ Net Rewards)
//
//// TODO: need to re-implement _mint to ERC1618
////                    _mint(owner, netPrincipalPayout + netRewardsPayout);
//
//// TODO: ^-- yea but what if netRewardsPayout > 0 and netPrincipalPayout == 0?
//// Does the netRewardsPayout never get paid?
//                    //_admit(owner, netPrincipalPayout + netRewardsPayout);
//                }
//            }
//
//            // if net rewards payout > 0:
//            //      decrease burned supply ( net rewards payout )
//            if (netRewardsPayout > 0) {
//                // TODO V2: move 'burned supply' decrease / increase
//                // to the contract that manages ending a miner?
//                // remember, we want that function to cost as little
//                // as possible..
//// TODO: Accounting: unminted -> total
//                _v2calendar.decreaseBurnedSupply(netRewardsPayout);
//            }
//        }
//    }

// TODO: deprecate
//    /**
//     * @dev send miner payouts foe ended miners
//     */
//    function _manageMinerPayouts(
//        LibGenius.LegacyMiner memory miner,
//        address owner,
//        uint256 eemPrincipalFee,
//        uint256 lemPrincipalFee,
//        uint256 eemRewardFee,
//        uint256 lemRewardFee,
//        uint256 rewards,
//        bool benevolence
//    ) internal returns (uint256 netPrincipalPayout, uint256 netRewardsPayout) {
//        unchecked {
//// TODO V2: we only need to check this information if the miner ended early or late...right?
//// Correct, this only needs to be re-calculated if the miner is late.  Currently, _manageMinerPayouts
//// is being called simply because it's not a Credit Miner.
//
//// TODO: this was commented out because _v2premium is deprecated.  Make sure
//// this functionality is upgraded/included in final implementations!!!
//            uint256 principalPenalties;// TODO: = _max(eemPrincipalFee, lemPrincipalFee + _v2premium.calcLemClaimed(miner));
//            uint256 rewardPenalties = _max(eemRewardFee, lemRewardFee);
//            netPrincipalPayout = miner.genius > principalPenalties ? miner.genius - principalPenalties : 0;
//            netRewardsPayout = rewards > rewardPenalties ? rewards - rewardPenalties : 0;
//
//            if (miner.rsPremiumDay == 0) {
//                // NOTE: the Release Shares function is responsible for moving the
//                // entire principal out of the Locked Supply--because that principal
//                // is no-longer "locked".  However, when LEM Claim Day is not set,
//                // then the Release Shares function was not called, and the miner's
//                // principal must be completely removed from the locked supply.
//
//                if (miner.policy) {
//                    // NOTE: the Principal Penalties will STILL be removed from
//                    // the locked supply.  In other words, the entire principal
//                    // must be removed.  The Lucid Chart specs were wrong;
//                    // remove the entire supply.
//// TODO: locked -> ?
//// TODO: need to reimplement advLockedSupply
////                    advLockedSupply -= miner.genius;
//                } else {
//                    // NOTE: the entire principal should be removed from any of
//                    // the Locked supplies because the principal is no-longer
//                    // "locked".  Of course, any principal that does not get
//                    // "minted" to the EOA or OA will need to be added to the
//                    // Burned Supply.
//// TODO: locked -> ?
//// TODO: need to reimplement basicLockedSupply
////                    basicLockedSupply -= miner.genius;
//                }
//
//                if (netRewardsPayout > 0 && !benevolence) {
//                    _v2calendar.decreaseBurnedSupply(netRewardsPayout);
//                }
//
//                // NOTE: if this is Benevolence, then is the entire principal must
//                // be moved over to the Burned Supply.
//                if (benevolence) {
//// TODO: ? -> unminted
//                    _v2calendar.increaseBurnedSupply(miner.genius);
//                }
//                else {
//                    // But when the miner was not ended benevolently, then we will
//                    // increase the burned supply by only the principal penalties,
//                    // which *will not* include the LEM Claim Reward.  That reward
//                    // will not be included in the 'principalPenalties' calculation
//                    // because the rsPremiumDay property is 0 :)
//// TODO: ? -> unminted
//                    _v2calendar.increaseBurnedSupply(principalPenalties);
//                }
//            } else {
//                // WARNING: in this scope, the shares were released by the Release
//                // Shares function, and therefore, all principal (minus the LEM
//                // Claim Reward) was already moved over to the Burned Supply.
//
//                // THEREFORE: we will not increase the Burned Supply here.  We will
//                // only decrease the burned supply by the amount of principal and
//                // rewards that get removed from the Burned Supply.
//
//                // NOTE: When a non-collateral miner ends, if the shares were
//                // released, like in this conditional scope, then the entire
//                // principal was already unlocked and moved over to the burned
//                // supply.  Therefore, we need to remove any principal (and rewards)
//                // that will be minted out of the Burned Supply.
//                _v2calendar.decreaseBurnedSupply(netPrincipalPayout + netRewardsPayout);
//// TODO: ? -> total
//            }
//
//            // NOTE: all "penalized principal" must move over to the Burned Supply,
//            // except for the LEM Claim Reward, because that was given to the EOA
//            // that called the Release Shares function.  Furthermore, the payout
//            // accounting is handled automatically by _mint -- Total Supply will be
//            // increased, and the amount increased was already removed, or not added
//            // to, the Burned Supply in the scope, above.
//
//            if (!benevolence && netPrincipalPayout + netRewardsPayout > 0) {
//// TODO: need to re-implement _mint to ERC1618
////                _mint(owner, netPrincipalPayout + netRewardsPayout);
//// TODO: ? -> total
//            }
//        }
//    }

// TODO V2: deprecated!
//    /**
//     * @dev extended logic for endMiner() function
//     * @param  owner  the owner of the miner -- it is the responsibility of the
//     *                external functions that call this function to provide end
//     *                user security.  Only the msg sender can end a miner.
//     * @param  minerIndex   miner index
//     * @param  rewards      all performance rewards earned during this miner's
//     *                      serving period.
//     * @param  benevolence  is this miner ending for the sake of benevolence?
//     *                      then anything minted will be burned.
//     * @param  mintNft      end user opt-in to spend gas and possibly get an NFT
//     */
//    function _endMinerDeep(address owner, uint256 minerIndex, uint256 rewards, bool benevolence, bool mintNft) internal
//        returns (
//            uint256 netPrincipalPayout, uint256 netRewardsPayout, uint256 penaltyToMiners
//        ) {
//
//// TODO V2: hmmm, the miner was already loaded from storage previously.  We may not
//// need to load this again.  For example, would it cost less to pass the miner as a
//// callback or memory parameter?
//        LibGenius.LegacyMiner memory miner = _v2miners.minerStore(owner, minerIndex);
//        unchecked {
//            uint256 cgd = currentGeniusDay();
//            uint256 servedDays = (
//                cgd < (miner.startDay + miner.promiseDays)
//                    ? cgd
//                    : (miner.startDay + miner.promiseDays)
//                ) - miner.startDay;
//
//            // EM_03
//            // TODO V2: we only need to call this if servedDays != promiseDays, right?
////            PenaltyData memory ptData = v2premium.endMinerPenalties(miner, servedDays, cgd, rewards);
//// TODO: this was commented out because _v2premium is deprecated.  Make sure
//// this functionality is upgraded/included in final implementations!!!
//            IPremiumPublic.PenaltyDataCache memory ptData;// TODO: = _v2premium.endMinerPenalties(miner, servedDays, cgd, rewards);
//
//            // EM_04
//            if (servedDays < miner.promiseDays) {
//                // @dev miner is ending early.
//                penaltyToMiners = _redistribution(miner, rewards, ptData.eemPrincipalFee, ptData.eemRewardFee);
//
//                if (mintNft) {
//                    if (benevolence) {
//                        _v2nftController.mintNft(owner, PackedMintNft({
//                            chances: uint96(PHI_PRECISION),
//                            mode: MODE_GENIUS,
//                            weight: uint88(miner.genius),
//                            salt: 1,
//                            unused: 0
//                        }));
//                    }
//                    else {
//                        _v2nftController.mintNft(owner, PackedMintNft({
//                            chances: uint96(miner.policy ? PHI_DIV_10 : PHI_DIV_100),
//                            mode: MODE_GENIUS,
//                            weight: uint88(miner.genius),
//                            salt: 1,
//                            unused: 0
//                        }));
//                    }
//                }
//            }
//            else {
//                if (cgd > miner.startDay + miner.promiseDays + 7) {
//                    // @dev miner ended late and will serve late penalties.
//                    penaltyToMiners = _redistribution(miner, rewards, ptData.lemPrincipalFee, ptData.lemRewardFee);
//
//                    if (mintNft) {
//                        if (benevolence) {
//                            _v2nftController.mintNft(owner, PackedMintNft({
//                                chances: uint96(PHI_DIV_10),
//                                mode: MODE_GENIUS,
//                                weight: uint88(miner.genius),
//                                salt: 11,
//                                unused: 0
//                            }));
//                        }
//                        else {
//                            _v2nftController.mintNft(owner, PackedMintNft({
//                                chances: uint96(miner.policy ? PHI_DIV_10 : PHI_DIV_100),
//                                mode: MODE_GENIUS,
//                                weight: uint88(miner.genius),
//                                salt: 11,
//                                unused: 0
//                            }));
//                        }
//                    }
//                }
//                else {
//                    // @dev miner ended on time, as promised by the EOA.
//
//                    // if the EOA opted-in to mint an NFT...
//                    if (mintNft) {
//                        // NOTE: MODE_GENIUS is used to save the end user on gas
//                        // since they have been a good actor, ending on time :)
//                        // They'll only have to pay for the gas later... Instead
//                        // of right now ;)
//
//                        // if this miner had 90 or more promise days...
//                        if (benevolence) {
//                            // if this condition is met, then this is a miner
//                            // that was Proof Of Benevolence'd.
//                            _v2nftController.mintNft(owner, PackedMintNft({
//                                chances: uint96(PHI_PRECISION),
//                                mode: MODE_GENIUS,
//                                weight: uint88(miner.genius),
//                                salt: 4,
//                                unused: 0
//                            }));
//                        }
//                        else if (miner.promiseDays > 89) {
//                            _v2nftController.mintNft(owner, PackedMintNft({
//                                chances: uint96(PHI_PRECISION),
//                                mode: MODE_GENIUS,
//                                weight: uint88(miner.genius),
//                                salt: 1,
//                                unused: 0
//                            }));
//
//                            // NOTE: if someone created a BASIC miner w/ 89 Promise
//                            // Days on Day 0, then they get a free day and free NFT
//                            // ...lucky!! :D
//                        }
//                        else {
//                            // Promise days will be < 90, and therefore this must be a
//                            // Basic Miner.
//                            _v2nftController.mintNft(owner, PackedMintNft({
//                                chances: uint96(PHI_DIV_100),
//                                mode: MODE_GENIUS,
//                                weight: uint88(miner.genius),
//                                salt: 1,
//                                unused: 0
//                            }));
//                        }
//                    }
//                }
//            }
//
//            // EM_05 Manage System Shares
//            _manageSystemShares(
//                miner,
//                cgd,
//                ptData.eemPenalty,
////                ptData.lemPenalty,
//                rewards
//            );
//
//// TODO: or creditIssueRate == 0 ...
//            if (miner.creditIssueRate > 0) {
//                // EM_06B Manage Collateral Payouts
//// TODO: note that when we are BENEVOLENCING, the Net Genius Credit (GENI that gets minted due to
//// the Credit already being settled), MUST go to the Exiled supply.  More pumpz :)
//// Right?  Think abt it =X
//                (netPrincipalPayout, netRewardsPayout) = _manageCollateralPayouts(
//                    miner, owner, minerIndex, rewards,
//                    ptData.lemPrincipalFee, ptData.lemRewardFee, benevolence);
//            } else {
//                // EM_06A Manage Payouts
//                // uint256 principalPenalties = _max(eemPrincipalFee, lemPrincipalFee + lemClaimed);
//                // address localOwner = owner;
//                uint256 _rewards = rewards;
//                bool _benev = benevolence;
//                (netPrincipalPayout, netRewardsPayout) = _manageMinerPayouts(
//                    miner,
//                    owner,
//                    ptData.eemPrincipalFee,
//                    ptData.lemPrincipalFee,
//                    ptData.eemRewardFee,
//                    ptData.lemRewardFee,
//                    _rewards,
//                    _benev
//                );
//            }
//        }
//    }

// TODO: deprecate this function
//    function _manageCollateralPayouts(
//        LibGenius.LegacyMiner memory _miner,
//        address _owner,
//        uint256 _minerIndex,
//        uint256 _rewards,
//        uint256 _principalPenalties,
//        uint256 _rewardPenalties,
//        bool _benevolence
//    ) internal returns (uint256 netPrincipalPayout, uint256 netRewardsPayout) {
//
//        unchecked {
//            uint256 rewardPenalties = _min(_rewards, _principalPenalties + _rewardPenalties);
//            uint256 cgd = currentGeniusDay();
//
//            // EM_06B
//            if (_miner.rsPremiumDay == 0) {
//// TODO: locked -> ?
//// TODO: need to reimplement advLockedSupply
////                advLockedSupply -= _miner.genius;
//            }
//
//            /*
//                LibGenius.LegacyMiner calldata miner,
//                address minerOwner,
//                uint256 minerIndex,
//                address beneficiary,
//                uint256 cgd,
//                bool benevolent
//            */
//            address owner = _owner;
//
//// TODO: to minimize cross-contract calls, consider simplifying the Miner struct to be
//// prepared ("simplified") for the CV contract to receive.
//            uint256 minerSettlementAmount = _v2vault.clearGeniusDebt(
//                _miner, owner, _minerIndex, owner,
//                cgd, _benevolence);
//    //        netPrincipalPayout = availablePrincipal > minerSettlementAmount ? availablePrincipal - minerSettlementAmount : 0;
//
//// TODO V2: the receiver of the Genius ("principal") must also pay a premium for
//// the Genius that they will receive.  This premium is...
////
//// Premium = PHI^2 / 100 for the first 360 days.
////      And then an additional PHI^2 / 100 for every 180 days afterwards
////      ...but no more than 27 periods of 180 days!!!
////
//// Or...
////
//// uint256 premium = currentGeniusDay() - param.startDay < 360
////      ? PHI_POW_2_DIV_100
////      : PHI_POW_2
////          * _min((currentGeniusDay() - param.startDay) / 180, 27)
////          / 100;
//            netPrincipalPayout = _miner.genius > minerSettlementAmount ?
//                _miner.genius - minerSettlementAmount : 0;
//
//            // TODO V2:
//            // if the net principal payout is > 0, then let's subtract the
//            // settlement fee.  Look at v2cv.clearGeniusDebt on
//            // how to calculate the settlement fee,  The settlement fee will be
//            // moved from the "locked supply" to the burned supply.  However,
//            // RESEARCH THIS: if shares were already released, then we will do
//            // no operations so that the settlement fee is kept in the Burned
//            // Supply, right?
//
//            // NOTE: _rewardPenalties is what was passed as a parameter, it is NOT
//            // the recalculated local variable.  Use the local variable that was a
//            // recalculation of the Reward Penalties.
//            netRewardsPayout = _rewards - rewardPenalties;
//            _manageCollateralMinerPayouts(owner, netPrincipalPayout, netRewardsPayout, _benevolence);
//        }
//    }

    /**
     * @dev calculates late end mining penalties
     */
    function _penaltiesLem(
        uint256 geniusDay,
        uint256 promiseEndDay,
        uint256 principal,
        uint256 penalties,
        bool policy
    ) internal pure returns (uint256) {
        unchecked {
            uint256 lateDays = geniusDay - promiseEndDay - 7;
            uint256 min;

            if (!policy) {
                uint256 ceil = (principal * PHI * 100) / (7 * PHI_PRECISION);
                ceil =
                    ((ceil + GENIUS_PRECISION) - GENIUS_PRECISION) *
                    GENIUS_PRECISION;
                min = ceil > principal ? principal : ceil;
            } else {
                uint256 ceil = (principal * PHI_POW_2 * 100) / (7 * PHI_PRECISION);
                ceil =
                    ((ceil + GENIUS_PRECISION) - GENIUS_PRECISION) *
                    GENIUS_PRECISION;
                min = ceil > principal ? principal : ceil;
            }
            return (penalties / 1000) - (lateDays * min);
        }
    }

//    function _shutdownMiner(
//        LibGenius.LegacyMiner memory miner,
//        address owner,
//        uint256 minerId,
//// TODO: remove. unused
////        uint256 forcedShutdownDay,
//        bool mintNft
//    ) private returns (ShutdownDataCache memory shutdownData) {
//        // Set Miner "ended" to the current time
//// TODO: CCC will call {rewards_shutdownMiner}
//// ...or should it be the main external function's name?  for example,
//// {rewardsShutdownMiner}
//        _v2miners.setMinerEnded(owner, minerId, block.timestamp);
//        miner.ended = block.timestamp;
//// TODO: this was commented out because _v2premium is deprecated.  Make sure
//// this functionality is upgraded/included in final implementations!!!
////        _v2premium.decMinerPopulation(miner.genius);
//        uint256 lemClaimed;// TODO: = _v2premium.calcLemClaimed(miner);
//
//        // Before we calculate the rewards, we need to be sure that all
//        // SERVED DAYS are Summarized.
//        //
//        // Then we must make sure all 10-day periods within the SERVED DAYS
//        // are also summarized.
//        //
//        // Then we must make sure all 100-day periods within the SERVED DAYS
//        // are summarized.
//        //
//        // And then, finally, we must make sure that all 1,000-day periods
//        // within the SERVED DAYS are summarized.
//
//// TODO V2: BUG FIX!!
//// This 'summarizeServedDays' function does not summarize the single days! :O
//
//// TODO: must use the summarizeServedPeriods function, instead
////        _v2calendar.summarizeServedDays(msg.sender, miner.startDay,
////            miner.promiseDays, mintNft);
//
//        unchecked {
//            uint256 netPrincipal = miner.genius > lemClaimed ? miner.genius - lemClaimed : 0;
//            uint256 rewards = miner.shares *
//                _v2calendar.totalPps(LibGenius.PackedTotalPps({
//                    startDay: uint64(miner.startDay),
//                    lastDayServed: uint64(miner.startDay + miner.promiseDays - 1),
//                    policy: miner.policy ? 1 : 0
//                }))
//                / SHARE_PRECISION;
//            uint256 netPayout = netPrincipal + rewards;
//
//            // Start Phase EM_04
//            _manageShutdownMinerShares(miner, rewards);
//            // End Phase EM_04
//
//            uint256 maxTxRewards = netPayout * PHI_NPOW_3 / PHI_PRECISION;
//            shutdownData.txPrincipalRewards = _min(netPrincipal, maxTxRewards);
//
//            if (miner.creditIssueRate > 0) {
//                /*
//                    LibGenius.LegacyMiner calldata miner,
//                    address minerOwner,
//                    uint256 minerIndex,
//                    address beneficiary,
//                    uint256 cgd,
//                    bool benevolent
//                */
//
//                LibGenius.LegacyMiner memory miner2  = miner;
//                bool mintNft2 = mintNft;
//                address owner2 = owner;
//                uint256 minerId2 = minerId;
//
//                uint256 txSettledRewards = _v2vault.settleGeniusDebt(
//                    msg.sender,
//                    _v2vault.getMinerColAddress(owner2, minerId2),
//                    shutdownData.txPrincipalRewards,
//                    currentGeniusDay() - miner2.startDay,
//                    mintNft2
//                );
//
//                // TODO V2: inspect this.  Will any Genius Debt be cleared?  And
//                // if so, who receives that?  I see that it is done benevolently
//                // and keeps the collateral tokens within the contract...
//                //
//                // ah yes, benevolent=true
//                uint256 minerDebtCleared = _v2vault.clearGeniusDebt(
//                    miner2, owner2, minerId2, address(0),
//                    currentGeniusDay(), true);
//
//                shutdownData.txPerformanceRewards = maxTxRewards > txSettledRewards ? maxTxRewards - txSettledRewards : 0;
//                shutdownData.txPrincipalRewards -= txSettledRewards;
//                // shutdownData.principalToRedistribute = netPrincipal - txSettledRewards - minerDebtCleared -
//                // (shutdownData.txPrincipalRewards - txSettledRewards)
//                // = netPrincipal - minerDebtCleared - shutdownData.txPrincipalRewards
//                // it might be underflow
//                uint256 totalSub = txSettledRewards + minerDebtCleared + shutdownData.txPrincipalRewards;
//                if (netPrincipal > totalSub) {
//                    shutdownData.principalToRedistribute = netPrincipal - totalSub;
//                    _v2calendar.increaseBurnedSupply(shutdownData.principalToRedistribute);
//                } else {
//                    shutdownData.principalToRedistribute = 0;
//                }
//                shutdownData.rewardsToRedistribute = rewards > shutdownData.txPerformanceRewards ? rewards - shutdownData.txPerformanceRewards : 0;
//
//                if (miner2.rsPremiumDay == 0) {
//                    if (miner2.policy) {
//// TODO: locked -> ?
//// TODO: need to reimplement advLockedSupply
////                        advLockedSupply -= miner2.genius;
//                    } else {
//// TODO: locked -> ?
//// TODO: need to reimplement basicLockedSupply
////                        basicLockedSupply -= miner2.genius;
//                    }
//                }
//            } else { // Debt Issue Rate == 0
//                shutdownData.txPerformanceRewards = maxTxRewards > netPrincipal ? maxTxRewards - netPrincipal : 0;
//                shutdownData.principalToRedistribute = netPrincipal > shutdownData.txPrincipalRewards ? netPrincipal - shutdownData.txPrincipalRewards : 0;
//                shutdownData.rewardsToRedistribute = rewards > shutdownData.txPerformanceRewards ? rewards - shutdownData.txPerformanceRewards : 0;
//
//                if (miner.rsPremiumDay == 0)  {
//                    _v2calendar.increaseBurnedSupply(miner.genius);
//                    if (miner.policy) {
//// TODO: locked -> ?
//// TODO: need to reimplement advLockedSupply
////                        advLockedSupply -= miner.genius;
//                    } else {
//// TODO: locked -> ?
//// TODO: need to reimplement basicLockedSupply
////                        basicLockedSupply -= miner.genius;
//                    }
//                }
//            }
//        }
//
//    }

//    function _mintTokenToOa(
//        address owner,
//        uint256 minerId,
//        uint256 principalToRedistribute,
//        uint256 rewardsToRedistribute,
//        uint256 txPrincipalRewards,
//        uint256 txPerformanceRewards,
//        LibGenius.LegacyMiner memory miner
//    ) private {
//        unchecked {
//            uint256 totalPenalties = principalToRedistribute + rewardsToRedistribute;
//            uint256 redistributedPenalties = totalPenalties * PHI_PRECISION / PHI;
//            _v2calendar.increaseRevenue(redistributedPenalties);
//            uint256 toOa = totalPenalties - redistributedPenalties - (totalPenalties * PHI_NPOW_3 / PHI_PRECISION);
//            uint256 resurrection = toOa + txPrincipalRewards + txPerformanceRewards;
//
//            if (resurrection > 0) {
//                _v2calendar.decreaseBurnedSupply(resurrection);
//            }
//
//            if (toOa > 0) {
//// TODO: need to re-implement _mint to ERC1618
////                _mint(treasury, toOa);
//            }
//
//            // we will not check if txPerf + txPrinc is > 0 because if this is the
//            // case, then the miner was likely a stale, "dust" miner with not much
//            // principal and likely zero earnings.
//// TODO: need to re-implement _mint to ERC1618
////            _mint(msg.sender, txPerformanceRewards + txPrincipalRewards);
//
//            emit LegacyShutdownMiner(owner, minerId, msg.sender,
//                txPrincipalRewards, txPerformanceRewards,
//                redistributedPenalties, toOa, (totalPenalties * PHI_NPOW_3 / PHI_PRECISION),
//                miner
//            );
//        }
//    }

//    /**
//     * @dev INTERNAL, helper function used in shutdownMiner()
//     */
//    function _manageShutdownMinerShares(
//// TODO: remove.  `forcedShutdownDay` wasn't used... wtf -.-
////        LibGenius.LegacyMiner memory miner, uint256 forcedShutdownDay, uint256 rewards
//        LibGenius.LegacyMiner memory miner, uint256 rewards
//    ) internal {
//        if (miner.rsPremiumDay == 0) {
//            if (!miner.policy) {
//                _v2calendar.decBasicShares(miner.shares);
//            } else {
//                _v2calendar.decAdvShares(miner.shares);
//            }
//        }
//        unchecked {
//            _v2calendar.setShareRate(_newShareRate(miner, miner.genius + rewards));
//        }
//    }

    /**
     * @dev only called by the End Miner functionality; this redistributes
     * fees incurred for ending the miner.
     * @param rewards the performance earnings of the miner.
     * @param principalPenalties penalties applied to the principal.
     * @param rewardPenalties penalties applied to the rewards.
     * @return redistributedPenalties the amount of penalties that will be
     * redistributed to Advanced Miners that are currently active.
     */
    function _redistribution(
        LibGenius.LegacyMiner memory miner,
        uint256 rewards,
        uint256 principalPenalties,
        uint256 rewardPenalties
    ) internal returns (uint256 redistributedPenalties) {
        unchecked {
            uint256 totalPenalties;
            if (miner.creditIssueRate > 0) {
                totalPenalties = _min(rewards, principalPenalties + rewardPenalties);
                rewardPenalties = totalPenalties;
                principalPenalties = 0;
            } else {
                if (miner.rsPremiumDay == 0) {
//                    if (miner.policy) {
//// TODO: locked -> unminted
//                        advLockedSupply -= principalPenalties;
//                    } else {
//// TODO: locked -> unminted
//                        basicLockedSupply -= principalPenalties;
//                    }
//                    v2calendar.increaseBurnedSupply(principalPenalties);

                    // locked -> unminted
// TODO: does this need to emit a log?  Or log 'SupplyUnlocked' instead?
// TODO: need accounting access in Genius...how can we do this to satisfy cross-contract efficiencies?
//                    _lockExile(principalPenalties);
                }

                totalPenalties = principalPenalties + rewardPenalties;
            }

            redistributedPenalties = totalPenalties * PHI_PRECISION / PHI;
            _v2calendar.increaseRevenue(redistributedPenalties);
            uint256 oaReceivingAmount = totalPenalties - redistributedPenalties
                - totalPenalties * PHI_NPOW_3 / PHI_PRECISION;

// TODO: unminted -> total
//            _mint(treasury, oaReceivingAmount);
//            _v2calendar.decreaseBurnedSupply(oaReceivingAmount);
// TODO: need accounting access in Genius...how can we do this to satisfy cross-contract efficiencies?
//            _admit(treasury, oaReceivingAmount);
        }
    }

    /**
     * @dev Quick way for the UI to determine if the Miner's owner can end their
     * Mining and collect (any of) the rewards.
     */
// TODO: consider renaming this to something that means, "Rewards can be collected"
    function checkMinerForEnd(
        address owner,
        uint256 minerKey
    ) external view returns(bool) {
        return _checkMinerForEnd(
            _v2miners.minerEndResults(owner, minerKey),
            currentGeniusDay(),
            _v2calendar.premiumLevel()
        );
    }

    /** This function checks all miner config requirements, enforces calendar rules, and basic miner blackout days */
    /**
     * @dev Checks whether the miner can end right now.
     */
    function _checkMinerForEnd(
        LibGenius.MinerEndResults memory miner,
        uint256 cgd,
        // The premium's level (Calendar) at this point in time
        uint256 premiumNow
    ) public view returns(bool) {
        // The most reliable way to tell whether or not a miner exists within
        // storage is to check if the Promise Days value is 0.  Checking whether
        // Genius is 0 or Shares is 0 is not reliable because it may be possible
        // to create a Miner with 0 Genius or 0 Shares, but not both set to 0.
        // Therefore, checking the Promise Days is the most reliable way.
        if (miner.data.promiseDays == 0) {
            revert EInvalidGeniusMiner();
        }

        // NOTE: this check is redundant because obtaining MinerEndResults can only be
        // done with the Miners contract, and this contract reverts if no days have been
        // served.
        // if (miner.servedDays == 0) {
        //     // it's also possible that this was an invalid miner index with
        //     // startDay = 0 and promiseDays = 0.
        //     revert ENoDaysServed();
        // }

        if (miner.data.state & MINER_STATE_AUCTION != 0) {
// TODO:
// This Error name is ambiguous.  In this situation, the Miner is currently IN
// THE AUCTION POOL and must be removed before it ends.
            revert EAlreadyAuctioned();
        }
        if (miner.data.state & MINER_STATE_EXODUS != 0) {
            revert EAlreadyExodused();
        }

//        unchecked {
//            uint256 forcedEndDay = miner.data.startDay + miner.data.promiseDays;
//// TODO: gas optimization
//// Is it better on gas to do the bitwise check?  Or just check if `eraStart` is
//// non-zero? :)
////            if (miner.data.state & MINER_STATE_ERA != 0) {
//            if (miner.data.eraStart != 0) {
//// TODO: specs
//// Note that the final verdict is 15 days for ERA Mining
//                forcedEndDay += 15;
//            }
//
//            // Advanced Miner
//            else if (miner.data.share & MINER_SHARE_POLICY != 0) {
//                forcedEndDay += 274;
//            }
//
//            // Basic Miner
//            else {
//                forcedEndDay += 439;
//            }

// TODO: gas optimization
// Perhaps it was better on gas to just write out this functionality? :)
        if (
            cgd >
            forcedEndDay(
                miner.data.startDay,
                miner.data.eraStart,
                miner.data.promiseDays,
                uint8((miner.data.share & MINER_SHARE_MASK_FLAGS) >> 80)
            )
        ) {
            revert EShutdownRequired();
        }
//        }

        // ERA Mining and Guaranteed Mining must serve all days!
// TODO: gas optimization
// Use the line that consumes less gas
//        if (miner.data.state & MINER_STATE_ERA != 0 ||
        if (miner.data.eraStart != 0 ||
            miner.data.state & MINER_STATE_GUARANTEED != 0
        ) {
            if (miner.servedDays != miner.data.promiseDays) {
                revert ENotAllDaysServed();
            }
        }

        // If this is NOT a Credit Miner, enforce the Advanced and Basic Miner
        // blackout periods -- periods of time where the owner may not end their
        // Miner.
        if (miner.data.share & MINER_SHARE_CREDIT == 0) {
            // This is a Basic Miner
            if (miner.data.share & MINER_SHARE_POLICY == 0) {
// TODO V2: we only need to check that the basic miner is ending early, right??

// The chances of the premium being 0 are very, very small.  Therefore, let's
// assume the UI called this function without fetching that value, and we will
// fetch that value for the UI.

// TODO: remove
// Code not necessary because the `premiumNow` value is always set to the
// current premium value, right?
//                if (premiumNow == 0) {
//// TODO: isn't there a new way to get this value now? :D
//                    premiumNow = _v2calendar.premiumLevel();
//                }

// Strict calculation
//     phi_0_1 is 1/10 of the PHI_PRECISION (PHI_PRECISION_DIV_10)
//
// uint256 min = _min(
//     PHI_NPOW_2 / PHI_PRECISION,
//     phi_0_1 * PHI_NPOW_3_5 * penaltyMultiplier / (PHI_PRECISION * PHI_PRECISION * PREMIUM_PRECISION)
// );
// uint256 blackoutPeriod = _max(phi_0_1 / PHI_PRECISION, min);
// TODO: research and find what values will overflow this.
// Then we figure out if that's even possible...  (use google docs spreadsheet)
                unchecked {
// TODO: need comment proving/illustrating that overflow is not possible
                uint256 blackoutPeriod = _max(
                    PHI_PRECISION_DIV_10,
                    _min(
                        PHI_NPOW_2 * PHI_PRECISION * PREMIUM_PRECISION,
                        PHI_PRECISION_DIV_10
                            * PHI_NPOW_3_5
                            * multiplier(premiumNow, miner.data.premiumStart, false)
                    ) / (PHI_PRECISION * PREMIUM_PRECISION)
                );

                uint256 blackoutDays = miner.data.promiseDays * blackoutPeriod
                    / PHI_PRECISION;

                if (blackoutDays > 0) {
                    --blackoutDays;
                }

                if (miner.servedDays != miner.data.promiseDays && (
                    blackoutDays > miner.servedDays ||
                    miner.servedDays + blackoutDays >= miner.data.promiseDays
                )) {
                    revert EBlackoutDays();
                }

// TODO: these numbers look beyond the "forced mining" time...so audit this functionality
// with the Lucid Charts and implement the correct numbers.
                if (cgd > miner.data.startDay + miner.data.promiseDays + 6 + 443) {
// TODO: shouldn't this never trigger...? because of the forced shutdown thing?
                    revert EShutdownRequired();
                }
                } // end unchecked
            }

            // Else this is an Advanced Miner!
            // Advanced miners are allowed to end early; however, if the Miner
            // does now serve all of their days, they must have served at least
            // 180 days in order to end early!
            else {
// TODO: discuss
// The logic for the latter condition seems difficult to read.  Therefore, the
// logic was changed to what I believe will also cost less gas.
                if (miner.servedDays != miner.data.promiseDays && miner.servedDays < 180) {
                    revert EBlackoutDays();
                }
//                if (miner.servedDays < miner.data.promiseDays && miner.servedDays < 180) {
//                    revert EBlackoutDays();
//                }

                unchecked {
// TODO: shouldn't this never trigger...? because of the forced shutdown thing?
                    if (cgd > (miner.data.startDay + miner.data.promiseDays + 6 + 268)) {
                        revert EShutdownRequired();
                    }
                }
            }

        }

        // Else this is a Credit Miner
        else {
            // NOTE: if this is a credit miner, then the miner's policy is true.
            if (miner.servedDays != miner.data.promiseDays) {
                revert ENotAllDaysServed();
            }
        }

// TODO: maybe miner population could be stored in the Miners
// contract =X  if we gone save some gas with the other functions...
// probably not since Penalty Contract really needs a reliable version of this value :D
//        v2premium.decMinerPopulation(miner.genius);
//        }

        return true;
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
}
