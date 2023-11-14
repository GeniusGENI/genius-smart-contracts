// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;
import "./GeniusLib.sol";

// TODO: consider the weight *only* being done by the Miner's SHARES ...since
// *time* is a valuable weighted resource for Miners.  However, do note that for
// certain functions, such as Settle Genius Credit, it is not possible to factor
// in the amount of time for the weight of the amount of Genius, alone.
//
// For example, to determine the weight by a Genius amount that is not related
// to a Miner's commitment period of Promise Days, such as when Settling Genius
// Credit and determining the "weight" of that credit, we can convert the amount
// of Genius to Shares by using a standard function -- such as the function:
//
// {_calculateEffectiveGenius}
//
// This is a pure function that is currently declared in the Miners contract,
// yet it could be declared in the public Genius Library file, instead.
//
// NOTE: the Miners contract has the {proofOfBenevolence} function that also
// uses the Genius amount, without a known amount of Shares or Promise Days, to
// calculate the weight.  It is acceptable to modify the Miner amount by the
// current share rate.
//
// Over time, using this conversion will guarantee that the weight of the amount
// of Genius is *large*.  However, the Settle Genius Credit function only uses
// the weight to determine the likelihood of minting a Genius NFT, which does
// not directly affect or alter Genius's tokenomics.  Therefore, artificially
// modifying the Genius amount to become an artificial Genius Share amount is
// acceptable.

/*******************************************************************************
 *
 * Miner Weight
 *
 * All data and calculations necessary for managing and calculating the Mining
 * population's weight.  Weight can be calculated by the number of Shares and/or
 * the amount of Genius held by the miner.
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

error EInvalidGeniusShares();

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

//uint256 constant MINER_MAX_GENIUS_OOM = 18;
uint256 constant MINER_MAX_SHARES_OOM = 24;

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract WeightedByShares {
    constructor() {
       // Migrate Version 1 data (if applicable)
    }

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

    /***************************************************************************
     *
     *
     * Storage Data Structures
     *
     *
     **************************************************************************/

    // OOM = Order of Magnitude.  The OOM data is the same population size for
    // Genius tokens and Shares except for the last data slot.
    struct OomPopulation_00 {
        uint88 _00;
        uint80 _01;
        uint80 _02;
    }

    struct OomPopulation_03 {
        uint80 _03;
        uint72 _04;
        uint72 _05;
    }

    struct OomPopulation_06 {
        uint64 _06;
        uint64 _07;
        uint64 _08;
        uint64 _09;
    }

    struct OomPopulation_10 {
        uint64 _10;
        uint64 _11;
        uint48 _12;
        uint40 _13;
        uint40 _14;
    }

//    // The OOM data is the same population size except for the last data slot
//    struct OomGenius_15 {
//        uint64 _15;
//        uint64 _16;
//        uint64 _17;
//        uint64 _18;
//    }

    struct OomShares_15 {
        uint40 _15;
        uint32 _16;
        uint32 _17;
        uint32 _18;
        uint32 _19;
        uint16 _20;
        uint16 _21;
        uint16 _22;
        uint16 _23;
        uint16 _24;
    }

//    struct GeniusPopulation {
//        // 5 slots -- read the slot by OOM :)
//        OomPopulation_00 _00;
//        OomPopulation_03 _03;
//        OomPopulation_06 _06;
//        OomPopulation_10 _10;
//        // OOM 15 through 18
//        OomGenius_15 _15;
//    }

    struct SharesPopulation {
        OomPopulation_00 _00;
        OomPopulation_03 _03;
        OomPopulation_06 _06;
        OomPopulation_10 _10;
        // OOM 15 through 24
        OomShares_15 _15;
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

// Based on the amount of Genius (+ Genius Credit) that can ever be available,
// the maximum number of miners is 2^83.04 (storage size 88 bits)
//
// If there's another number we can store in here... then that'll be good :)
// how about the LEVEL???
// TODO: find some more shit to stuff into this storage slot.
// making this internal saves only 35 bytes
    uint256 public totalPopulation;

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

    // Population tracking.  We may want to make this INTERNAL so that there is
    // less byte code usage :(

// Making these internal saves 1,374 bytes
//    GeniusPopulation internal geniusPopulation;
    SharesPopulation internal sharesPopulation;

    /***************************************************************************
     *
     * PRIVATE STATE DATA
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

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

// TODO:
// NOTE: adding these public functions adds +1,559 bytes @.@
// However, if we make these views external... we only save 63 bytes :(

//    /**
//     * @dev Gives the Miner's weight by the amount of Genius held by the Miner
//     */
//    function weightByGenius(uint256 g) public returns(uint256 weight) {
//        weight = _weight(_geniusPercentile(g));
//    }

    /**
     * @dev Gives the Miner's weight by the Miner's amount of Genius Shares
     */
//    function weightByShares(uint256 s) public returns(uint256 weight) {
    function shareWeight(uint256 s) public returns(uint256 weight) {
        weight = _weight(_percentile(s));
    }

// TODO: JOHNATHAN: do we want people to have access to their Miner's 'percentile'?
// I think this would be nice; however, this may also expose research that the
// Genius world is not willing to give up at the moment.... perhaps a view for this
// can be "gated" by the time in the future?

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev increases the miner population by 1, as well as increases the OOM
     * ranking numbers for system shares and Genius.
     */
// WOW!!!!! this adds 2,947 bytes to the code @.@
// TODO: To save space, consider moving the Genius NFT Abilities to another contract
    function _incMinerPopulation(uint256 _genius, uint256 _shares) internal {
// TODO: if order was already calculated, can we just calculate it again?  first research:
// does it cost less gas to store the value in memory?  or less gas to do the operations
// again?  The operations are quite expensive!  Research and do the one that costs less
// in gas.
        unchecked {
            // STEP 1: increment the actual population
            ++totalPopulation;

//            // STEP 2: increment the population by the Miner's Genius OOM
//            uint256 order = _getGeniusOrder(_genius);
//            if (order == 18) { ++geniusPopulation._15._18; } else
//            if (order == 17) { ++geniusPopulation._15._17; } else
//            if (order == 16) { ++geniusPopulation._15._16; } else
//            if (order == 15) { ++geniusPopulation._15._15; } else
//            if (order == 14) { ++geniusPopulation._10._14; } else
//            if (order == 13) { ++geniusPopulation._10._13; } else
//            if (order == 12) { ++geniusPopulation._10._12; } else
//            if (order == 11) { ++geniusPopulation._10._11; } else
//            if (order == 10) { ++geniusPopulation._10._10; } else
//            if (order ==  9) { ++geniusPopulation._06._09; } else
//            if (order ==  8) { ++geniusPopulation._06._08; } else
//            if (order ==  7) { ++geniusPopulation._06._07; } else
//            if (order ==  6) { ++geniusPopulation._06._06; } else
//            if (order ==  5) { ++geniusPopulation._03._05; } else
//            if (order ==  4) { ++geniusPopulation._03._04; } else
//            if (order ==  3) { ++geniusPopulation._03._03; } else
//            if (order ==  2) { ++geniusPopulation._00._02; } else
//            if (order ==  1) { ++geniusPopulation._00._01; } else {
//                ++geniusPopulation._00._00;
//            }

            // STEP 2: increment the population by the Miner's Shares OOM
// TODO: implement this as an assembly 'switch' if it's more gas efficient
// ...betcha it will be...
// https://forum.openzeppelin.com/t/switch-the-way-you-use-conditionals/1651
            uint256 order = _findOom(_shares);
            if (order == 24) { ++sharesPopulation._15._24; } else
            if (order == 23) { ++sharesPopulation._15._23; } else
            if (order == 22) { ++sharesPopulation._15._22; } else
            if (order == 21) { ++sharesPopulation._15._21; } else
            if (order == 20) { ++sharesPopulation._15._20; } else
            if (order == 19) { ++sharesPopulation._15._19; } else
            if (order == 18) { ++sharesPopulation._15._18; } else
            if (order == 17) { ++sharesPopulation._15._17; } else
            if (order == 16) { ++sharesPopulation._15._16; } else
            if (order == 15) { ++sharesPopulation._15._15; } else
            if (order == 14) { ++sharesPopulation._10._14; } else
            if (order == 13) { ++sharesPopulation._10._13; } else
            if (order == 12) { ++sharesPopulation._10._12; } else
            if (order == 11) { ++sharesPopulation._10._11; } else
            if (order == 10) { ++sharesPopulation._10._10; } else
            if (order ==  9) { ++sharesPopulation._06._09; } else
            if (order ==  8) { ++sharesPopulation._06._08; } else
            if (order ==  7) { ++sharesPopulation._06._07; } else
            if (order ==  6) { ++sharesPopulation._06._06; } else
            if (order ==  5) { ++sharesPopulation._03._05; } else
            if (order ==  4) { ++sharesPopulation._03._04; } else
            if (order ==  3) { ++sharesPopulation._03._03; } else
            if (order ==  2) { ++sharesPopulation._00._02; } else
            if (order ==  1) { ++sharesPopulation._00._01; } else {
                ++sharesPopulation._00._00;
            }
        } // end unchecked
    }

// WOW!!!!! this adds 2,947 bytes to the code @.@
// TODO: To save space, consider moving the Genius NFT Abilities to another contract
    function _decMinerPopulation(uint256 _genius, uint256 _shares) internal {
        unchecked {
            // STEP 1: decrease the actual population
            --totalPopulation;

//            // STEP 2: decrease the population by the Miner's Genius OOM
//            uint256 order = _getGeniusOrder(_genius);
//            if (order == 18) { --geniusPopulation._15._18; } else
//            if (order == 17) { --geniusPopulation._15._17; } else
//            if (order == 16) { --geniusPopulation._15._16; } else
//            if (order == 15) { --geniusPopulation._15._15; } else
//            if (order == 14) { --geniusPopulation._10._14; } else
//            if (order == 13) { --geniusPopulation._10._13; } else
//            if (order == 12) { --geniusPopulation._10._12; } else
//            if (order == 11) { --geniusPopulation._10._11; } else
//            if (order == 10) { --geniusPopulation._10._10; } else
//            if (order ==  9) { --geniusPopulation._06._09; } else
//            if (order ==  8) { --geniusPopulation._06._08; } else
//            if (order ==  7) { --geniusPopulation._06._07; } else
//            if (order ==  6) { --geniusPopulation._06._06; } else
//            if (order ==  5) { --geniusPopulation._03._05; } else
//            if (order ==  4) { --geniusPopulation._03._04; } else
//            if (order ==  3) { --geniusPopulation._03._03; } else
//            if (order ==  2) { --geniusPopulation._00._02; } else
//            if (order ==  1) { --geniusPopulation._00._01; } else {
//                --geniusPopulation._00._00;
//            }

            // STEP 2: decrease the population by the Miner's Shares OOM
            uint256 order = _findOom(_shares);
            if (order == 24) { --sharesPopulation._15._24; } else
            if (order == 23) { --sharesPopulation._15._23; } else
            if (order == 22) { --sharesPopulation._15._22; } else
            if (order == 21) { --sharesPopulation._15._21; } else
            if (order == 20) { --sharesPopulation._15._20; } else
            if (order == 19) { --sharesPopulation._15._19; } else
            if (order == 18) { --sharesPopulation._15._18; } else
            if (order == 17) { --sharesPopulation._15._17; } else
            if (order == 16) { --sharesPopulation._15._16; } else
            if (order == 15) { --sharesPopulation._15._15; } else
            if (order == 14) { --sharesPopulation._10._14; } else
            if (order == 13) { --sharesPopulation._10._13; } else
            if (order == 12) { --sharesPopulation._10._12; } else
            if (order == 11) { --sharesPopulation._10._11; } else
            if (order == 10) { --sharesPopulation._10._10; } else
            if (order ==  9) { --sharesPopulation._06._09; } else
            if (order ==  8) { --sharesPopulation._06._08; } else
            if (order ==  7) { --sharesPopulation._06._07; } else
            if (order ==  6) { --sharesPopulation._06._06; } else
            if (order ==  5) { --sharesPopulation._03._05; } else
            if (order ==  4) { --sharesPopulation._03._04; } else
            if (order ==  3) { --sharesPopulation._03._03; } else
            if (order ==  2) { --sharesPopulation._00._02; } else
            if (order ==  1) { --sharesPopulation._00._01; } else {
                --sharesPopulation._00._00;
            }
        } // end unchecked
    }

//    function _getGeniusOrder(uint256 _genius)
//        internal view returns(uint256 order)
//    {
//// TODO: probably need to define order as 20 here xD
//        if (_genius > MINER_MAX_GENIUS) {
//            revert EInvalidGeniusMiner();
//        }
//
//        order = _findOom(_genius, MINER_MAX_GENIUS_OOM);
//    }

//    function _getSharesOrder(uint256 _shares)
//        internal view returns(uint256 order)
//    {
//        if (_shares > MINER_MAX_SHARES) {
//            revert EInvalidGeniusShares();
//        }
//
//        order = _findOom(_shares, MINER_MAX_SHARES_OOM);
//    }

// This was the previous implementation that did the job without any issues.
// If we find that these functions are erroneous, then let's just use the
// original implementation.
//
//        uint256 i;
//        order = 28;
//
//        unchecked {
//        do {
//            if (_shares / 10 ** i < 10) {
//                order = i;
//            }
//            else {
//                ++i;
//            }
//        } while (order == 28);
//        } // end unchecked

// Saved 43 bytes of contract size by breaking this code into an internal :)
    function _findOom(uint256 number) internal view returns(uint256 order) {
        // NOTE: number is the amount of Genius Shares
        if (number < MINER_MAX_SHARES) {

// TODO: gas optimization: is it better for the counter to be `order`?
// Or is the current solution better?  I imagine the current solution would only
// be better if there's a higher gas cost to access the return variable `order`.
//
// TODO: OR TO SAVE GAS, is it best for 'maxOrder' to be the counter? xD
// or is it better on gas to start from the lowest OOM?
            uint256 i = MINER_MAX_SHARES_OOM;
            uint256 oom;

            do {
                unchecked {
                    oom = number / 10 ** i;
                }

                // if _genius is 1, and `i` is checking the OOM of its value of 20,
                // then oom will be 0, and we need to continue checking lower OOMs
                // until the calculated OOM is equal to the increment that we are
                // checking.
                if (oom == i) {
                    break;
                }

                unchecked { --i; }

                // NOTE: once `i` reaches 0, we do not need to loop again to
                // calculate the OOM.  At that point, it can only be 0 due to the
                // revert check at the beginning of this function.
            } while (i > 0);

            order = i;
        }
        else {
            order = MINER_MAX_SHARES_OOM;
        } // end if...else (number >= MINER_MAX_SHARES)
    }

//    /**
//     * @dev Determines the Miner's percentile by Genius
//     */
//    function _geniusPercentile(uint256 _genius)
//        internal view returns(uint256 perc)
//    {
//// TODO: make this a public view?
//        perc = _sharesPercentile(_genius);
//    }

    /**
     * @dev Determines the Miner's percentile by Shares
     */
// TODO: the only difference between this and _geniusPercentile is:
//  1. The MINER_MAX_*_OOM constant used
//  2. The "<= OOM population" (population of miners within this OOM and under)
//  3. The "<  OOM population" (population of miners under this OOM)
    function _percentile(uint256 _shares)
        internal view returns(uint256 perc)
    {
// TODO: make this a public view?

        // STEP 0: checks to save us from having to calculate things :)
// totalPopulation will almost always be != 0
// Consider changing the if/else scopes...
        if (totalPopulation == 0) {
            perc = 0;
            return 0;
        }

        // STEP 1: get the maximum OOM for all Genius shares.  Hint: that number
        // is already known :)

        // STEP 2: Get the OOM for this number of `_shares`
        uint256 order = _findOom(_shares);//, MINER_MAX_SHARES_OOM);

        // STEP 3: Calculate percentile!
// Whatever OOM _shares is, get the OOM below it.
        uint256 shareOrder;
// The next "point" in the (x, y) of the _shares OOM must be the next OOM level
        uint256 shareOrder2;
        shareOrder = order > 0 ? order - 1 : 0;
        if (10**order == _shares) {
            shareOrder2 = shareOrder;
        } else {
            shareOrder2 = shareOrder + 1;
        }

// this is the total population of miners UNDER this _share's OOM.
        uint256 underOrders;
// this is the total population of miners UNDER this _share's OOM and including
// this _share's OOM.
        uint256 underOrders2;

        //console.log("calculating the total Orders. OOM.");
// TODO: do this :D
//        for (uint256 i = 0; i <= shareOrder; i++) {
//            underOrders += sharePopulation[i];
//        }
// TODO: ^-- have a 'switch' statement select the storage pointer and return the
// value as uint256 :)  (I think the uint256 cast will not be necessary...)

// DISCOVERY: we do not need to calculate x, x1, or x2 when shareOrder == shareOrder2.
// Therefore, we also do not need to calculate underOrders2.
        if (shareOrder == shareOrder2) {
            // TODO: grab total population from cache?
            perc = underOrders * PERCENTILE_PRECISION / totalPopulation;
            return perc;
        }

// TODO: do this :D
//        underOrders2 = (shareOrder2 == shareOrder)
//            ? underOrders
//            : underOrders + sharePopulation[shareOrder2];

// OBJECTIVE: remove the need to read all of these values from storage.
// MISSION COMPLETE!  The solution was to store the Total Population into the
// contract's state.
//        for (uint256 j = 0; j <= _maxOrder; j++) {
//            totalOrders += sharePopulation[j];
//        }
//        if (totalOrders == 0) return 0;

        //console.log("calculating the x/y coordinates of our line.");
        uint256 x = _shares;
        uint256 x1 = 10**shareOrder2;
        uint256 x2 = 10**(shareOrder2 + 1);

// Using Total Population is no-longer necessary because we know the value is
// greater than 0.  If it were not, then this point in the code would not be
// reached due to the code reverting prior to this code.
//        uint256 y1 = totalOrders > 0 ? underOrders : 0;
//        uint256 y2 = totalOrders > 0 ? underOrders2 : 0;
// Therefore, do we even need the variables y1 and y2?
        uint256 y1 = underOrders;
        uint256 y2 = underOrders2;

// TODO V2: no need to store this variable, just return it!
        //console.log("going to return the percentile");

// This was the original calculation
//        return shareOrder < shareOrder2
//            ? (PERCENTILE_PRECISION *
//                (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))) / totalPopulation
//            : (PERCENTILE_PRECISION * y1) / totalPopulation;

// Formatted better for Order-of-ops
// NOTE: if shareOrder >= shareOrder2, (basically, shareOrder == shareOrder2)
// then we do not need x, x1, or x2.

        return (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))
            * PERCENTILE_PRECISION
            / totalPopulation;
    }

    /**
     * @dev Converts a Genius/Shares percentile into its WEIGHT, based on the
     * Sr. Curve.
     */
// IDEA: have the "calendar" calculate these daily population ranges??? :D  These could
// be the SUMMARIES :D percentages??? :D

    function _weight(uint256 perc) internal pure returns(uint256 weight) {
        uint256 x1;
        uint256 x2;
        uint256 y1;
        uint256 y2;

        // The intention is to do a calculation that is equivalent to the EXCEL
        // (spreadsheet) formula: x1 = FLOOR(perc, 5)
        unchecked {
            // SECURITY ISSUE: `perc` should not be a number > 100 :)
            x1 = perc * 5 / 5;
            x2 = x1 + 5;
        }

// TODO: optimization discovered!
// y1 and y2 are currently 10^12 precision.  They need to be moved to the new
// precision of 4 :|  So at the end, convert it to a precision of 4 :)

        // Below, y1 and y2 are set with a PRECISION of 10**12.  For the return
        // value, these need to be converted to a PRECISION of the value of the
        // PERCENTILE_PRECISION, which has a value that may change at any time
        // before Genius launch.  Therefore, the conversion should be formulaic.

// TODO: use assembly switch :)  if we save gas tho... how much gas will we save???

        if (0 <= perc && perc < 5) {
            y1 = 158436219;
            y2 = 911051194;
        }
        else if (5 <= perc && perc < 10) {
            y1 = 911051194;
            y2 = 5220125694;
        }
        else if (10 <= perc && perc < 15) {
            y1 = 5220125694;
            y2 = 29312230751;
        }
        else if (15 <= perc && perc < 20) {
            y1 = 29312230751;
            y2 = 148047198032;
        }
        else if (20 <= perc && perc < 25) {
            y1 = 148047198032;
            y2 = 500000000000;
        }
        else if (25 <= perc && perc < 30) {
            y1 = 500000000000;
            y2 = 851952801968;
        }
        else if (30 <= perc && perc < 35) {
            y1 = 851952801968;
            y2 = 970687769249;
        }
        else if (35 <= perc && perc < 40) {
            y1 = 970687769249;
            y2 = 994779874306;
        }
        else if (40 <= perc && perc < 45) {
            y1 = 994779874306;
            y2 = 999088948806;
        }
        else if (45 <= perc && perc < 50) {
            y1 = 999088948806;
            y2 = 1000000000000;
        }

        // Weight of >= 1
        else if (50 <= perc && perc < 55) {
            y1 = 1000000000000;
            y2 = 1358357398351;
        }
        else if (55 <= perc && perc < 60) {
            y1 = 1358357398351;
            y2 = 1635148952387;
        }
        else if (60 <= perc && perc < 65) {
            y1 = 1635148952387;
            y2 = 1809301070202;
        }
        else if (65 <= perc && perc < 70) {
            y1 = 1809301070202;
            y2 = 1905148253645;
        }
        else if (70 <= perc && perc < 75) {
            y1 = 1905148253645;
            y2 = 1954045260180;
        }
        else if (75 <= perc && perc < 80) {
            y1 = 1954045260180;
            y2 = 1978026114739;
        }
        else if (80 <= perc && perc < 85) {
            y1 = 1978026114739;
            y2 = 1989559748613;
        }
        else if (85 <= perc && perc < 90) {
            y1 = 1989559748613;
            y2 = 1995054753687;
        }
        else if (90 <= perc && perc < 95) {
            y1 = 1995054753687;
            y2 = 1997660979470;
        }
        else {
            y1 = 1997660979470;
            y2 = 1998894442726;
        }

// TODO V2:
// We can just save gas and do return (calculation) ... right?
// TODO: DISCOVERY!  convert the above from 12 precision to 4 precision.

        // divide by 10**8 (original precision of 12 minus new precision of 4)
        unchecked {
            weight = (y1 + (y2 - y1) * (perc - x1) / (x2 - x1))
                / (10**12 / PREMIUM_PRECISION);
        }
    }


    /***************************************************************************
     *
     * PRIVATE FUNCTIONALITY -- Abstract Contracts ONLY!!!
     *
     **************************************************************************/
}
