// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.23;
import "./LibGenius.sol";

/*******************************************************************************
 *
 * @title Weighted - an abstract contract that assists in allowing the resulting
 * contract to have its data weighted using the Genius Sr. Curve algorithm.
 *
 * This supports the data to be Weighted by the amount of Genius or the amount
 * of Shares held by a Miner.  This abstract only supports weighing of Genius or
 * Shares--not both!  The implementing contract will have to enforce this
 * properly.
 *
 * Furthermore, this abstract is meant to be super lean so that the resulting
 * contract has better control over its contract's size.
 *
 ******************************************************************************/

/**
 * Wish list:
 *
 * 1. Have each 'slot' not have 0 data in it? =X  how do we do that...?
 *      The idea is so that no one ever pays a fee for updating 0 -> non-0.
 *
 * 2. when the population is 0 (and there is no established 'average'),
 *      just automatically return the weight as 1 ?
 *
 * 3. RENAME "Miner" weight and such to SHARE weight and such.  Then create
 *      function names for Genius weight.  For example, the Vault will use
 *      Genius weight, and Calendar (or Miner) can use Shares for weight.
 */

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

//error EInvalidShareAmount();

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

//enum OomType {
//    Genius,
//    Shares
//}

//uint256 constant MINER_MAX_GENIUS_OOM = 18;
//uint256 constant MINER_MAX_SHARES_OOM = 24;

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

abstract contract WeightedByGenius {
    constructor() {
        // Migrate Version 1 data (if applicable) -- only Migrate it for the
        // contract that needs this information.  I do not believe this will be
        // applicable...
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
     * Storage Data Structures
     *
     *
     **************************************************************************/

    // OOM = Order of Magnitude.  The OOM data is the same population size for
    // Genius tokens and Shares except for the last data slot.
// TODO: probably a better name is PopulationByOom_00, _03, etc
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

    /**
     * @dev OOMs specific to the Genius amount
     */

    struct OomGenius_15 {
        uint64 _15;
        uint64 _16;
        uint64 _17;
        uint64 _18;
    }

    struct GeniusPopulationStorage {
        // Slot 1
        uint88 _00;
        uint80 _01;
        uint80 _02;

        // Slot 2
        uint80 _03;
        uint72 _04;
        uint72 _05;

        // Slot 3
        uint64 _06;
        uint64 _07;
        uint64 _08;
        uint64 _09;

        // Slot 4
        uint64 _10;
        uint64 _11;
        uint48 _12;
        uint40 _13;
        uint40 _14;

        // Slot 5
        uint64 _15;
        uint64 _16;
        uint64 _17;
        uint64 _18;
    }

//    struct GeniusPopulationStorage {
//        OomPopulation_00 _00;
//        OomPopulation_03 _03;
//        OomPopulation_06 _06;
//        OomPopulation_10 _10;
//        // OOM 15 through 18
//        OomGenius_15 _15;
//    }

//    uint256 slot1;      // (88, 80, 80): 0-87, 88-167, 168-247
//    uint256 slot2;      // (80, 72, 72): 0-79, 80-151, 152-223
//    uint256 slot3;      // (64, 64, 64, 64): 0-63, 64-127, 128-191, 192-255
//    uint256 slot4;      // 64, 64, 48, 40, 40: 0-63, 64-127, 128-175, 176-215, 216-255
//    uint256 slot5;      // (64, 64, 64, 64): 0-63, 64-127, 128-191, 192-255

    /**
     * @dev OOM specific to the amount of Shares
     */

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

    struct SharesPopulationStorage {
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
    GeniusPopulationStorage internal _geniusPopulation;
//    SharesPopulationStorage internal _sharesPopulation;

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

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

// TODO: to prevent the contract size from growing too much, let's make this
// internal, and expect the implementing contract make its own view for this
// ...if that information will be publicly available.

    function _geniusWeight(uint256 genius) internal view returns(uint256 w) {
        w = _weight(_percentile(genius));//, OomType.Genius));
    }

//    function _shareWeight(uint256 shares) internal view returns(uint256 w) {
//        w = _weight(_percentile(shares, OomType.Shares));
//    }

// TODO: JOHNATHAN: do we want people to have access to their Miner's 'percentile'?
// I think this would be nice; however, this may also expose research that the
// Genius world is not willing to give up at the moment.... perhaps a view for this
// can be "gated" by the time in the future?

//    /**
//     * @dev Gives the percentile for Miners
//     */
//    function sharePercentile(uint256 s) external returns(uint256 perc) {
//        perc = _percentile(s);
//    }

// WOW!!!!! this adds 2,947 bytes to the code @.@
// TODO: To save space, consider moving the Genius NFT Abilities to another contract
//    function _incMinerPopulation(uint256 _genius, uint256 _shares) internal {

    /**
     * @notice increases the miner population by 1, as well as increases the OOM
     * ranking numbers for the amount of Genius (or Shares) per Miner.
     *
     * @dev WARNING: for the contract that implements this abstract, it should
     * only ever use 1 OomType throughout the entire implementation because only
     * one will be supported.
     *
     * @param _amount of the Miner's Genius or Shares, depending on the
     * `figure` dataset we are working with.
     */
    function _incPopulation(uint256 _amount) internal {//, OomType _figure) internal {
        unchecked {
            // STEP 1: increment the actual population
            ++totalPopulation;
            uint256 order = log10(_amount);

// TODO: implement this as an assembly 'switch' if it's more gas efficient
// ...betcha it will be...
// https://forum.openzeppelin.com/t/switch-the-way-you-use-conditionals/1651

            // STEP 2A: increment the population by the Miner's Genius OOM
//            if (_figure == OomType.Genius) {
            if (_amount > MINER_MAX_GENIUS) {
                revert DevTooMuchGenius();
            }

            if (order == 18) { ++_geniusPopulation._18; } else
            if (order == 17) { ++_geniusPopulation._17; } else
            if (order == 16) { ++_geniusPopulation._16; } else
            if (order == 15) { ++_geniusPopulation._15; } else
            if (order == 14) { ++_geniusPopulation._14; } else
            if (order == 13) { ++_geniusPopulation._13; } else
            if (order == 12) { ++_geniusPopulation._12; } else
            if (order == 11) { ++_geniusPopulation._11; } else
            if (order == 10) { ++_geniusPopulation._10; } else
            if (order ==  9) { ++_geniusPopulation._09; } else
            if (order ==  8) { ++_geniusPopulation._08; } else
            if (order ==  7) { ++_geniusPopulation._07; } else
            if (order ==  6) { ++_geniusPopulation._06; } else
            if (order ==  5) { ++_geniusPopulation._05; } else
            if (order ==  4) { ++_geniusPopulation._04; } else
            if (order ==  3) { ++_geniusPopulation._03; } else
            if (order ==  2) { ++_geniusPopulation._02; } else
            if (order ==  1) { ++_geniusPopulation._01; } else {
                ++_geniusPopulation._00;
            }

//                if (order == 18) { ++_geniusPopulation._15._18; } else
//                if (order == 17) { ++_geniusPopulation._15._17; } else
//                if (order == 16) { ++_geniusPopulation._15._16; } else
//                if (order == 15) { ++_geniusPopulation._15._15; } else
//                if (order == 14) { ++_geniusPopulation._10._14; } else
//                if (order == 13) { ++_geniusPopulation._10._13; } else
//                if (order == 12) { ++_geniusPopulation._10._12; } else
//                if (order == 11) { ++_geniusPopulation._10._11; } else
//                if (order == 10) { ++_geniusPopulation._10._10; } else
//                if (order ==  9) { ++_geniusPopulation._06._09; } else
//                if (order ==  8) { ++_geniusPopulation._06._08; } else
//                if (order ==  7) { ++_geniusPopulation._06._07; } else
//                if (order ==  6) { ++_geniusPopulation._06._06; } else
//                if (order ==  5) { ++_geniusPopulation._03._05; } else
//                if (order ==  4) { ++_geniusPopulation._03._04; } else
//                if (order ==  3) { ++_geniusPopulation._03._03; } else
//                if (order ==  2) { ++_geniusPopulation._00._02; } else
//                if (order ==  1) { ++_geniusPopulation._00._01; } else {
//                    ++_geniusPopulation._00._00;
//                }
//            }

            // STEP 2B: increment the population by the Miner's Shares OOM
//            else {
//                if (_amount > MINER_MAX_SHARES) {
//                    revert DevTooMuchShares();
//                }
//
//                if (order == 24) { ++_sharesPopulation._15._24; } else
//                if (order == 23) { ++_sharesPopulation._15._23; } else
//                if (order == 22) { ++_sharesPopulation._15._22; } else
//                if (order == 21) { ++_sharesPopulation._15._21; } else
//                if (order == 20) { ++_sharesPopulation._15._20; } else
//                if (order == 19) { ++_sharesPopulation._15._19; } else
//                if (order == 18) { ++_sharesPopulation._15._18; } else
//                if (order == 17) { ++_sharesPopulation._15._17; } else
//                if (order == 16) { ++_sharesPopulation._15._16; } else
//                if (order == 15) { ++_sharesPopulation._15._15; } else
//                if (order == 14) { ++_sharesPopulation._10._14; } else
//                if (order == 13) { ++_sharesPopulation._10._13; } else
//                if (order == 12) { ++_sharesPopulation._10._12; } else
//                if (order == 11) { ++_sharesPopulation._10._11; } else
//                if (order == 10) { ++_sharesPopulation._10._10; } else
//                if (order ==  9) { ++_sharesPopulation._06._09; } else
//                if (order ==  8) { ++_sharesPopulation._06._08; } else
//                if (order ==  7) { ++_sharesPopulation._06._07; } else
//                if (order ==  6) { ++_sharesPopulation._06._06; } else
//                if (order ==  5) { ++_sharesPopulation._03._05; } else
//                if (order ==  4) { ++_sharesPopulation._03._04; } else
//                if (order ==  3) { ++_sharesPopulation._03._03; } else
//                if (order ==  2) { ++_sharesPopulation._00._02; } else
//                if (order ==  1) { ++_sharesPopulation._00._01; } else {
//                    // order 0
//                    ++_sharesPopulation._00._00;
//                }
//            }
        } // end unchecked
    }

// WOW!!!!! this adds 2,947 bytes to the code @.@
// TODO: To save space, consider moving the Genius NFT Abilities to another contract
//    function _decMinerPopulation(uint256 _genius, uint256 _shares) internal {

    /**
     * @notice decreases the miner population by 1, as well as decreases the OOM
     * ranking numbers for the amount of Genius (or Shares) per Miner.
     *
     * @dev WARNING: for the contract that implements this abstract, it should
     * only ever use 1 OomType throughout the entire implementation because only
     * one will be supported.
     *
     * @param _amount of the Miner's Genius or Shares, depending on the
     * `figure` dataset we are working with.
     */
    function _decPopulation(uint256 _amount) internal {//, OomType _figure) internal {
        unchecked {
            // STEP 1: decrease the actual population
            --totalPopulation;
            uint256 order = log10(_amount);

            // STEP 2B: decrease the population by the Miner's Genius OOM
//            if (_figure == OomType.Genius) {
            if (_amount > MINER_MAX_GENIUS) {
                revert DevTooMuchGenius();
            }

            if (order == 18) { --_geniusPopulation._18; } else
            if (order == 17) { --_geniusPopulation._17; } else
            if (order == 16) { --_geniusPopulation._16; } else
            if (order == 15) { --_geniusPopulation._15; } else
            if (order == 14) { --_geniusPopulation._14; } else
            if (order == 13) { --_geniusPopulation._13; } else
            if (order == 12) { --_geniusPopulation._12; } else
            if (order == 11) { --_geniusPopulation._11; } else
            if (order == 10) { --_geniusPopulation._10; } else
            if (order ==  9) { --_geniusPopulation._09; } else
            if (order ==  8) { --_geniusPopulation._08; } else
            if (order ==  7) { --_geniusPopulation._07; } else
            if (order ==  6) { --_geniusPopulation._06; } else
            if (order ==  5) { --_geniusPopulation._05; } else
            if (order ==  4) { --_geniusPopulation._04; } else
            if (order ==  3) { --_geniusPopulation._03; } else
            if (order ==  2) { --_geniusPopulation._02; } else
            if (order ==  1) { --_geniusPopulation._01; } else {
                --_geniusPopulation._00;
            }

//                if (order == 18) { --_geniusPopulation._15._18; } else
//                if (order == 17) { --_geniusPopulation._15._17; } else
//                if (order == 16) { --_geniusPopulation._15._16; } else
//                if (order == 15) { --_geniusPopulation._15._15; } else
//                if (order == 14) { --_geniusPopulation._10._14; } else
//                if (order == 13) { --_geniusPopulation._10._13; } else
//                if (order == 12) { --_geniusPopulation._10._12; } else
//                if (order == 11) { --_geniusPopulation._10._11; } else
//                if (order == 10) { --_geniusPopulation._10._10; } else
//                if (order ==  9) { --_geniusPopulation._06._09; } else
//                if (order ==  8) { --_geniusPopulation._06._08; } else
//                if (order ==  7) { --_geniusPopulation._06._07; } else
//                if (order ==  6) { --_geniusPopulation._06._06; } else
//                if (order ==  5) { --_geniusPopulation._03._05; } else
//                if (order ==  4) { --_geniusPopulation._03._04; } else
//                if (order ==  3) { --_geniusPopulation._03._03; } else
//                if (order ==  2) { --_geniusPopulation._00._02; } else
//                if (order ==  1) { --_geniusPopulation._00._01; } else {
//                    --_geniusPopulation._00._00;
//                }
//            }

            // STEP 2B: decrease the population by the Miner's Shares OOM
//            else {
//                if (_amount > MINER_MAX_SHARES) {
//                    revert DevTooMuchShares();
//                }
//
//                if (order == 24) { --_sharesPopulation._15._24; } else
//                if (order == 23) { --_sharesPopulation._15._23; } else
//                if (order == 22) { --_sharesPopulation._15._22; } else
//                if (order == 21) { --_sharesPopulation._15._21; } else
//                if (order == 20) { --_sharesPopulation._15._20; } else
//                if (order == 19) { --_sharesPopulation._15._19; } else
//                if (order == 18) { --_sharesPopulation._15._18; } else
//                if (order == 17) { --_sharesPopulation._15._17; } else
//                if (order == 16) { --_sharesPopulation._15._16; } else
//                if (order == 15) { --_sharesPopulation._15._15; } else
//                if (order == 14) { --_sharesPopulation._10._14; } else
//                if (order == 13) { --_sharesPopulation._10._13; } else
//                if (order == 12) { --_sharesPopulation._10._12; } else
//                if (order == 11) { --_sharesPopulation._10._11; } else
//                if (order == 10) { --_sharesPopulation._10._10; } else
//                if (order ==  9) { --_sharesPopulation._06._09; } else
//                if (order ==  8) { --_sharesPopulation._06._08; } else
//                if (order ==  7) { --_sharesPopulation._06._07; } else
//                if (order ==  6) { --_sharesPopulation._06._06; } else
//                if (order ==  5) { --_sharesPopulation._03._05; } else
//                if (order ==  4) { --_sharesPopulation._03._04; } else
//                if (order ==  3) { --_sharesPopulation._03._03; } else
//                if (order ==  2) { --_sharesPopulation._00._02; } else
//                if (order ==  1) { --_sharesPopulation._00._01; } else {
//                    // order 0
//                    --_sharesPopulation._00._00;
//                }
//            }
        } // end unchecked
    }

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

//    /**
//     * @dev Finds the number (of shares) Order of Magnitude
//     * @param number of shares
//     * @return order of magnitude
//     */
//    function _findOom(uint256 number) internal pure returns(uint256 order) {
//        if (number < MINER_MAX_SHARES) {
//// TODO: gas optimization: is it better for the counter to be `order`?
//// Or is the current solution better?  I imagine the current solution would only
//// be better if there's a higher gas cost to access the return variable `order`.
////
//// TODO: OR TO SAVE GAS, is it best for 'maxOrder' to be the counter? xD
//// or is it better on gas to start from the lowest OOM?
////            uint256 i = MINER_MAX_SHARES_OOM;
////            uint256 oom;
//
//// TODO: gas optimization: if this function can be done in a way that counts
//// down from i = MINER_MAX_SHARES_OOM, AND if that method costs less gas than
//// the current implementation, then update this implementation to be the gas-
//// better version that counts down :)
//            // ^-- do not start at 0 because 0 will never be true?
//
//            uint256 i;
//            unchecked {
//                do {
//                    if (number / 10 ** i < 10) {
//                        order = i;
//                        break;
//                    }
//                    ++i;
//                } while(i <= MINER_MAX_SHARES_OOM);
//            }
//        }
//        else {
//            // It's actually not even possible for the number of Shares to be
//            // equal to the maximum.  The real max is actually lower :)
//            revert EInvalidShareAmount();
//        }
//    }

    /***************************************************************************
     *
     * PRIVATE FUNCTIONALITY -- Abstract Contracts ONLY!!!
     *
     **************************************************************************/

    uint256 constant BITS_40 = 0xffffffffff;
    uint256 constant BITS_48 = 0xffffffffffff;
    uint256 constant BITS_64 = 0xffffffffffffffff;
    uint256 constant BITS_72 = 0xffffffffffffffffff;
    uint256 constant BITS_80 = 0xffffffffffffffffffff;
    uint256 constant BITS_88 = 0xffffffffffffffffffffff;

    /**
     * @dev Retrieve the population of Miners for the Share OOM
     */
    function _oomPopulation(uint256 _oom)//, OomType _figure)
        private view returns(uint256 p)
    {
        // Return the population by OOM for Genius amounts
//        if (_figure == OomType.Genius) {

// NOTE: non-optimized version (uses more byte space and more operations...?)

        assembly {
            switch _oom
            case 18 { p := and(shr(192, sload(add(_geniusPopulation.slot, 4))), BITS_64) }
            case 17 { p := and(shr(128, sload(add(_geniusPopulation.slot, 4))), BITS_64) }
            case 16 { p := and(shr(64, sload(add(_geniusPopulation.slot, 4))), BITS_64) }
            case 15 { p := and(sload(add(_geniusPopulation.slot, 4)), BITS_64) }
            case 14 { p := and(shr(216, sload(add(_geniusPopulation.slot, 3))), BITS_40) }
            case 13 { p := and(shr(176, sload(add(_geniusPopulation.slot, 3))), BITS_40) }
            case 12 { p := and(shr(128, sload(add(_geniusPopulation.slot, 3))), BITS_48) }
            case 11 { p := and(shr(64, sload(add(_geniusPopulation.slot, 3))), BITS_64) }
            case 10 { p := and(sload(add(_geniusPopulation.slot, 3)), BITS_64) }
            case  9 { p := and(shr(192, sload(add(_geniusPopulation.slot, 2))), BITS_64) }
            case  8 { p := and(shr(128, sload(add(_geniusPopulation.slot, 2))), BITS_64) }
            case  7 { p := and(shr(64, sload(add(_geniusPopulation.slot, 2))), BITS_64) }
            case  6 { p := and(sload(add(_geniusPopulation.slot, 2)), BITS_64) }
            case  5 { p := and(shr(152, sload(add(_geniusPopulation.slot, 1))), BITS_72) }
            case  4 { p := and(shr(80, sload(add(_geniusPopulation.slot, 1))), BITS_72) }
            case  3 { p := and(sload(add(_geniusPopulation.slot, 1)), BITS_80) }
            case  2 { p := and(shr(168, sload(_geniusPopulation.slot)), BITS_80) }
            case  1 { p := and(shr(88, sload(_geniusPopulation.slot)), BITS_80) }
            default { p := and(sload(_geniusPopulation.slot), BITS_88) }
        }

// NOTE: non-optimized version (uses more byte space and more operations...?)

//            if (_oom == 18) { pop = _geniusPopulation._18; } else
//            if (_oom == 17) { pop = _geniusPopulation._17; } else
//            if (_oom == 16) { pop = _geniusPopulation._16; } else
//            if (_oom == 15) { pop = _geniusPopulation._15; } else
//            if (_oom == 14) { pop = _geniusPopulation._14; } else
//            if (_oom == 13) { pop = _geniusPopulation._13; } else
//            if (_oom == 12) { pop = _geniusPopulation._12; } else
//            if (_oom == 11) { pop = _geniusPopulation._11; } else
//            if (_oom == 10) { pop = _geniusPopulation._10; } else
//            if (_oom ==  9) { pop = _geniusPopulation._09; } else
//            if (_oom ==  8) { pop = _geniusPopulation._08; } else
//            if (_oom ==  7) { pop = _geniusPopulation._07; } else
//            if (_oom ==  6) { pop = _geniusPopulation._06; } else
//            if (_oom ==  5) { pop = _geniusPopulation._05; } else
//            if (_oom ==  4) { pop = _geniusPopulation._04; } else
//            if (_oom ==  3) { pop = _geniusPopulation._03; } else
//            if (_oom ==  2) { pop = _geniusPopulation._02; } else
//            if (_oom ==  1) { pop = _geniusPopulation._01; } else {
//                // oom 0
//                pop = _geniusPopulation._00;
//            }


//            if (_oom == 18) { pop = _geniusPopulation._15._18; } else
//            if (_oom == 17) { pop = _geniusPopulation._15._17; } else
//            if (_oom == 16) { pop = _geniusPopulation._15._16; } else
//            if (_oom == 15) { pop = _geniusPopulation._15._15; } else
//            if (_oom == 14) { pop = _geniusPopulation._10._14; } else
//            if (_oom == 13) { pop = _geniusPopulation._10._13; } else
//            if (_oom == 12) { pop = _geniusPopulation._10._12; } else
//            if (_oom == 11) { pop = _geniusPopulation._10._11; } else
//            if (_oom == 10) { pop = _geniusPopulation._10._10; } else
//            if (_oom ==  9) { pop = _geniusPopulation._06._09; } else
//            if (_oom ==  8) { pop = _geniusPopulation._06._08; } else
//            if (_oom ==  7) { pop = _geniusPopulation._06._07; } else
//            if (_oom ==  6) { pop = _geniusPopulation._06._06; } else
//            if (_oom ==  5) { pop = _geniusPopulation._03._05; } else
//            if (_oom ==  4) { pop = _geniusPopulation._03._04; } else
//            if (_oom ==  3) { pop = _geniusPopulation._03._03; } else
//            if (_oom ==  2) { pop = _geniusPopulation._00._02; } else
//            if (_oom ==  1) { pop = _geniusPopulation._00._01; } else {
//                // oom 0
//                pop = _geniusPopulation._00._00;
//            }
//        }

        // Else the `_figure` is for Shares, and we will return the population
        // by OOM for the amount of Shares.
//        else {
//            if (_oom == 24) { pop = _sharesPopulation._15._24; } else
//            if (_oom == 23) { pop = _sharesPopulation._15._23; } else
//            if (_oom == 22) { pop = _sharesPopulation._15._22; } else
//            if (_oom == 21) { pop = _sharesPopulation._15._21; } else
//            if (_oom == 20) { pop = _sharesPopulation._15._20; } else
//            if (_oom == 19) { pop = _sharesPopulation._15._19; } else
//            if (_oom == 18) { pop = _sharesPopulation._15._18; } else
//            if (_oom == 17) { pop = _sharesPopulation._15._17; } else
//            if (_oom == 16) { pop = _sharesPopulation._15._16; } else
//            if (_oom == 15) { pop = _sharesPopulation._15._15; } else
//            if (_oom == 14) { pop = _sharesPopulation._10._14; } else
//            if (_oom == 13) { pop = _sharesPopulation._10._13; } else
//            if (_oom == 12) { pop = _sharesPopulation._10._12; } else
//            if (_oom == 11) { pop = _sharesPopulation._10._11; } else
//            if (_oom == 10) { pop = _sharesPopulation._10._10; } else
//            if (_oom ==  9) { pop = _sharesPopulation._06._09; } else
//            if (_oom ==  8) { pop = _sharesPopulation._06._08; } else
//            if (_oom ==  7) { pop = _sharesPopulation._06._07; } else
//            if (_oom ==  6) { pop = _sharesPopulation._06._06; } else
//            if (_oom ==  5) { pop = _sharesPopulation._03._05; } else
//            if (_oom ==  4) { pop = _sharesPopulation._03._04; } else
//            if (_oom ==  3) { pop = _sharesPopulation._03._03; } else
//            if (_oom ==  2) { pop = _sharesPopulation._00._02; } else
//            if (_oom ==  1) { pop = _sharesPopulation._00._01; } else {
//                // oom 0
//                pop = _sharesPopulation._00._00;
//            }
//        }
    }

    /**
     * @dev Determines the Miner's percentile by the `_figure`'s `_amount`.
     * @param _amount is the numerical value of the _figure
     * @return perc is a PERCENTILE_PRECISION scalar.
     */
    function _percentile(uint256 _amount)//, OomType _figure)
        private view returns(uint256 perc)
    {
// TODO: this function can still be simplified to save on gas.
        // Check to save us from having to calculate things unnecessarily :)
        if (totalPopulation != 0) {
            // STEP 1: Get the OOM for the amount
            uint256 order = log10(_amount);//_findOom(_amount);//, MINER_MAX_SHARES_OOM);

// TODO: better commentary for these figures... they're the bottomOrder and the topOrder
            // STEP 2: Calculate percentile!
// Whatever OOM _amount is, get the OOM below it.
            uint256 shareOrder;
// The next "point" in the (x, y) of the _amount OOM must be the next OOM level
            uint256 shareOrder2;
            shareOrder = order > 0 ? order - 1 : 0;

            // is this ever going to be true?
// TODO: is the intention to determine if 10**order is EXACTLY _amount?  Or to
// determine if 10**order <= _amount ?
            if (10 ** order == _amount) {
                shareOrder2 = shareOrder;
            }
            else {
                shareOrder2 = shareOrder + 1;
            }

            // STEP 3: calculate the total population that is UNDER this share
            // amount OOM.

            // This is the total population of miners UNDER this _share's OOM
            uint256 underOrders;
            // This is the total population of miners UNDER this _share's OOM
            // and including this _share's OOM.
            uint256 underOrders2;

//            SharesPopulation storage _sp = _sharesPopulation;
            uint256 i;
            do {
                unchecked {
                    underOrders += _oomPopulation(i);//, _figure);
                    ++i;
                }
            } while(i <= shareOrder);

            unchecked {
                underOrders2 = shareOrder2 == shareOrder
                    ? underOrders
                    : underOrders + _oomPopulation(shareOrder2);//, _figure);

                // NOTE: these will not be declared -- save the memory/gas.
                //uint256 x = _amount;
                //uint256 x1 = 10**shareOrder2;
                //uint256 x2 = 10**(shareOrder2 + 1);
                //uint256 y1 = underOrders;
                //uint256 y2 = underOrders2;

                // STEP 4: calculate the percentile
                if (shareOrder < shareOrder2) {
                    /**
                     * @dev The formula for the percentile...
                     *
                     * perc = (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))
                     *      * PERCENTILE_PRECISION
                     *      / totalPopulation
                     *
                     * Here,    x = _amount (function parameter)
                     *          x1 = 10 ** shareOrder2
                     *          x2 = 10 ** (shareOrder2 + 1)
                     *          y1 = underOrders
                     *          y2 = underOrders2
                     */

                    perc = (underOrders + (
                        (_amount - 10 ** shareOrder2) * (underOrders2 - underOrders)
                        ) / (10 ** (shareOrder2 + 1) - 10 ** shareOrder2)
                    ) * PERCENTILE_PRECISION / totalPopulation;
                }

                // else: shareOrder == shareOrder2
                else {
                    // DISCOVERY: we do not need to calculate x, x1, or x2 when
                    // shareOrder == shareOrder2.  Therefore, we also do not
                    // need to calculate underOrders2.
                    perc = underOrders * PERCENTILE_PRECISION / totalPopulation;
                }
            }
        } // end if totalPopulation != 0

// This was the original calculation
//        return shareOrder < shareOrder2
//            ? (PERCENTILE_PRECISION *
//                (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))) / totalPopulation
//            : (PERCENTILE_PRECISION * y1) / totalPopulation;

// Formatted better for Order-of-ops
// NOTE: if shareOrder >= shareOrder2, (basically, shareOrder == shareOrder2)
// then we do not need x, x1, or x2.

// TODO: is this a percentile precision number... therefore, do we need to update
// the {_weight}'s numbers?

//
//        // Else: total population == 0
//        else {
//            perc = 0;
//        }
    }

    /**
     * @dev Converts a Genius/Shares percentile into its WEIGHT, based on the
     * Sr. Curve.
     *
     * @param _perc is the percent; a number from 0-100.
     */
// IDEA: have the "calendar" calculate these daily population ranges??? :D  These could
// be the SUMMARIES :D percentages??? :D

    function _weight(uint256 _perc) private pure returns(uint256 weight) {
// TODO: should _perc be from 0.00 to 100.00 ? for example, the number can also
// be 50.26
//
// TODO: check the value of `_perc`! it looks like it will use a scalar of 100...
// as in the value will be multiplied by 100.
//        uint256 x1;
//        uint256 x2;
//        uint256 y1;
//        uint256 y2;

        // The intention is to do a calculation that is equivalent to the EXCEL
        // (spreadsheet) formula: x1 = FLOOR(_perc, 5)
//        unchecked {
//            x1 = _perc / 5 * 5;
//            // Do not allow `x1` to go out of bounds (beyond 95)
//            if (x1 > 95) {
//                x1 = 95;
//            }
//            x2 = x1 + 5;
//        }

// TODO: optimization discovered!
// y1 and y2 are currently 10^12 precision.  They need to be moved to the new
// precision of 4 :|  So at the end, convert it to a precision of 4 :)

        // Below, y1 and y2 are set with a PRECISION of 10**12.  For the return
        // value, these need to be converted to a PRECISION of the value of the
        // PERCENTILE_PRECISION, which has a value that may change at any time
        // before Genius launch.  Therefore, the conversion should be formulaic.

// TODO: use assembly switch :)  if we save gas tho... how much gas will we save???

// WAIT, instead of doing 0 <= _perc && _perc < 5, how about encode these to numbers like...
// 0, 1, 2, 3, 4, 5, 6, 7, 8, etc.?

        assembly {
            let x1 := mul(div(_perc, 5), 5)
            if gt(x1, 95) { x1 := 95 }
            let x2 := add(x1, 5)
            let y1 let y2

            switch div(_perc, 5)
            case  0 { y1 :=     158    y2 :=     911 }
            case  1 { y1 :=     911    y2 :=    5220 }
            case  2 { y1 :=    5220    y2 :=   29312 }
            case  3 { y1 :=   29312    y2 :=  148047 }
            case  4 { y1 :=  148047    y2 :=  500000 }
            case  5 { y1 :=  500000    y2 :=  851952 }
            case  6 { y1 :=  851952    y2 :=  970687 }
            case  7 { y1 :=  970687    y2 :=  994779 }
            case  8 { y1 :=  994779    y2 :=  999088 }
            case  9 { y1 :=  999088    y2 := 1000000 }
            case 10 { y1 := 1000000    y2 := 1358357 }
            case 11 { y1 := 1358357    y2 := 1635148 }
            case 12 { y1 := 1635148    y2 := 1809301 }
            case 13 { y1 := 1809301    y2 := 1905148 }
            case 14 { y1 := 1905148    y2 := 1954045 }
            case 15 { y1 := 1954045    y2 := 1978026 }
            case 16 { y1 := 1978026    y2 := 1989559 }
            case 17 { y1 := 1989559    y2 := 1995054 }
            case 18 { y1 := 1995054    y2 := 1997660 }
            default { y1 := 1997660    y2 := 1998894 }

            // Saves 24 bytes of contract space by writing out this big formula
            weight := div(
                add(
                    y1,
                    div(
                        mul(sub(y2, y1), sub(_perc, x1)),
                        sub(x2, x1)
                    )
                ),
                PERCENTILE_PRECISION
            )
        }

//        if (0 <= _perc && _perc < 5) {
//            y1 = 158;//436219;
//            y2 = 911;//051194;
//        }
//        else if (5 <= _perc && _perc < 10) {
//            y1 = 911;//051194;
//            y2 = 5220;//125694;
//        }
//        else if (10 <= _perc && _perc < 15) {
//            y1 = 5220;//125694;
//            y2 = 29312;//230751;
//        }
//        else if (15 <= _perc && _perc < 20) {
//            y1 = 29312;//230751;
//            y2 = 148047;//198032;
//        }
//        else if (20 <= _perc && _perc < 25) {
//            y1 = 148047;//198032;
//            y2 = 500000;//000000;
//        }
//        else if (25 <= _perc && _perc < 30) {
//            y1 = 500000;//000000;
//            y2 = 851952;//801968;
//        }
//        else if (30 <= _perc && _perc < 35) {
//            y1 = 851952;//801968;
//            y2 = 970687;//769249;
//        }
//        else if (35 <= _perc && _perc < 40) {
//            y1 = 970687;//769249;
//            y2 = 994779;//874306;
//        }
//        else if (40 <= _perc && _perc < 45) {
//            y1 = 994779;//874306;
//            y2 = 999088;//948806;
//        }
//        else if (45 <= _perc && _perc < 50) {
//            y1 = 999088;//948806;
//            y2 = 1000000;//000000;
//        }

//        // Weight of >= 1
//        else if (50 <= _perc && _perc < 55) {
//            y1 = 1000000;//000000;
//            y2 = 1358357;//398351;
//        }
//        else if (55 <= _perc && _perc < 60) {
//            y1 = 1358357;//398351;
//            y2 = 1635148;//952387;
//        }
//        else if (60 <= _perc && _perc < 65) {
//            y1 = 1635148;//952387;
//            y2 = 1809301;//070202;
//        }
//        else if (65 <= _perc && _perc < 70) {
//            y1 = 1809301;//070202;
//            y2 = 1905148;//253645;
//        }
//        else if (70 <= _perc && _perc < 75) {
//            y1 = 1905148;//253645;
//            y2 = 1954045;//260180;
//        }
//        else if (75 <= _perc && _perc < 80) {
//            y1 = 1954045;//260180;
//            y2 = 1978026;//114739;
//        }
//        else if (80 <= _perc && _perc < 85) {
//            y1 = 1978026;//114739;
//            y2 = 1989559;//748613;
//        }
//        else if (85 <= _perc && _perc < 90) {
//            y1 = 1989559;//748613;
//            y2 = 1995054;//753687;
//        }
//        else if (90 <= _perc && _perc < 95) {
//            y1 = 1995054;//753687;
//            y2 = 1997660;//979470;
//        }
//        else {
//            y1 = 1997660;//979470;
//            y2 = 1998894;//442726;
//        }

// TODO V2:
// We can just save gas and do return (calculation) ... right?

//        // divide by 10**8, which is the original Premium Precision (GENI v1) of
//        // 12 minus the new GENI v2 precision of 4.
//        unchecked {
//            weight = (y1 + (y2 - y1) * (_perc - x1) / (x2 - x1))
//// NOTE: we will remove 6 digits, instead, so that there's a lil extra pip of
//// precision.  The idea here is for the contract size to be smaller ;x
//                / PERCENTILE_PRECISION;
//// NOTE: when 8 digits are removed from the raw numbers, above, then we do not
//// need to remove the 8 digits later.
////                / (10**12 / PREMIUM_PRECISION);
//        }
    }
}
