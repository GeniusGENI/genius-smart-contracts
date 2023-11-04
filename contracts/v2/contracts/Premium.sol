// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;
import "./GeniusCore.sol";

/*******************************************************************************
 *
 * Genius Contract Name Here
 *
 * Explanation of the purpose of this contract.
 *
 ******************************************************************************/

// TODO V2: IMPORTANT!!!!!!
// Since the global PENALTY COUNTER decays, it's best to make miners on day 89, 179, etc.
// So people can take advantage of this.  HOWEVER, if we implement an "adjusted Miner
// Penalty Delta" that also decays on the days that the global level decays, then we
// can get a better representation of how many miners have ended early since a single
// miner's start.
//
// Therefore, this may be a useful thing to do... but also, it may be a way to entice
// more of the population to create miners at the END of a quarter and at the beginning
// of a quarter.  Right? o.O
//
// Other suggestion, if a Miner's Premium Points goes over the maximum, revert.  The
// miner (and all miners) will not be allowed to end early.  Instead, they should consider
// auctioning the miner -- or especially doing a Collateral Auction ;D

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

// TODO: this is moving to calendar :(
interface IPremiumV1 {
    function counter() external view returns(uint256);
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

uint256 constant MAX_PREMIUM_LEVEL = type(uint32).max;

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract Premium is GeniusCore {
    constructor() {
//        v1genius = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN);

        // Migrate state data from V1 "Premium"
    }
//    IGeniusV1 public immutable v1genius;
//    IPreimumV1 internal immutable v1premium;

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

// TODO V2: resize these bad boys to save any pip of gas we can easily save
    event PenaltyCounterIncrease(uint256 level);
    event PenaltyCounterDecrease(uint256 level);

    /***************************************************************************
     *
     *
     * Storage Data Structures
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

// TODO V2:
// Consider calculating a "share weight" -- this will be significantly more
// valuable for the DAO to calculate someone's weight based on "how long" they
// have committed to be in the Genius ecosystem.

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

    // the actual Penalty Counter itself!
// TODO: this is being moved to the Calendar.
// OH SHEIT, this is being moved to the Calendar? :(
    uint256 public level;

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

// TODO V2: since we know the maximum OOM for principal is 18, should we have
// an array of 19 values instead?  (Because then this would be a fixed length
// array).
//
// https://medium.com/coinmonks/gas-optimization-in-solidity-part-i-variables-9d5775e43dde
//
// For example:
// uint256[18] public minerPopulation;  // wait, will this store indexes 0-18 ?
// This will be useful if you're able to splice the array elements and only load a maximum of 3 slots at a time,
// versus potentially loading >3 slots.
//
// Since Miners must be created with at least 1 genito, then in 1,000 years, if everyone
// had a miner of 1 genito, then the "1 genito" population would be held within 83 bits.
// If the miner was 10 genitos, then the population would be within 79 bits,
//
//      ->                 1 genito  = within 83 bits       -> 80 bits if population evenly distributed between 6 OOMs
//      ->                10 genitos = within 79 bits       -> 77
//      ->               100 genitos = within 76 bits       -> 74
//      ->             1,000 genitos = within 73            ->
//      ->            10,000 genitos = 70                   -> 67
//      ->           100,000 genitos = 66                   ->
//      ->         1,000,000 genitos = 63                   -> 60
//      ->        10,000,000 genitos = 60                   ->
//      ->       100,000,000 genitos = 56                   -> 54
//      ->     1,000,000,000 genitos = 53                   ->
//      ->                   10 GENI = 50                   -> 46
//      ->                  100 GENI = 47                   ->
//      ->                1,000 GENI = 43                   -> 41
//      ->               10,000 GENI = 40                   ->
//      ->              100,000 GENI = 37                   -> 33
//      ->            1,000,000 GENI = 33                   ->
//      ->           10,000,000 GENI = 30                   -> 27
//      ->          100,000,000 GENI = 27                   ->
//      ->        1,000,000,000 GENI = 23                   -> 20
//                              sum: 1009
    mapping(uint256 => uint256) public minerPopulation;
    mapping(uint256 => uint256) public sharePopulation;

// TODO: to prevent us from having to read ALL OF THE MAPPINGS to get the total miner population, let's save
// that value in storage :)  IMPLEMENT THIS!!!  (it needs to be set, added to, subtracted from, etc.)
//    uint256 totalPopulation;

// ^-- TODO V2: we need the miner population by principal *AND* the miner population by shares.
// ^-- TODO V2: also, consider packing those population variables... may as well read both at the same time.
//      But, do we really need a separate total population level?  The total population of miners will be
// the same regardless of whether it's accounted for by shares or principal.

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

    /**
     * @dev only callable by calendar, see Calendar::_summarizeGeniusDay()
     */
    function decreaseCounter() external {
        if (msg.sender != GENIUS_CONTRACT_CALENDAR) revert EUnauthorized();
        if (level > 0) {
            unchecked {
                level = (level * PHI_NPOW_1) / PHI_PRECISION;
            }
            emit PenaltyCounterDecrease(level);
        }
    }

// TODO V2: for the UI, consider renaming 'minerWeight' to just 'weight' and
// 'minerPercentile' to just 'percentile'.
//
//  -> NOTE: this will be too much extra work for RRC >.<
//
// Then we will use these function names for the Shares:
//      - weightByShares
//      - percentileByShares

    /**
     * @dev EXTERNAL VIEW, see _getCounterDelta()
     */
    function minerWeight(uint256 _principal) external view returns (uint256) {
        return _getCounterDelta(_principal);
// TODO V2: replace _getCounterDelta with _calcPenaltyCounter
// 1. _getCounterDelta is an ambiguous term and is misleading.
// 2. _getCounterDelta simply calls _calcPenaltyCounter -- unnecessary gas!
//        return _getCounterDelta(_principal);
    }

    /**
     * @dev EXTERNAL VIEW, see _calcWeightByShares()
     */
    function shareWeight(uint256 _shares) external returns (uint256) { // TODO: view
        return _calcWeightByShares(_shares);
    }

    /**
     * @dev EXTERNAL VIEW, see _percentile()
     */
    function minerPercentile(uint256 _principal) external view returns (uint256) {
        return _percentile(_principal);
    }

    /**
     * @dev EXTERNAL VIEW, see _sharePercentile()
     */
    function sharePercentile(uint256 _shares) external view returns (uint256) {
        return _sharePercentile(_shares);
    }

    /**
     * @dev PUBLIC VIEW, see _getCounterDelta()
     */
    function getCounterDelta(uint256 _genitoPrincipal) external view returns(uint256) {
        // TODO V2: the 'get level delta' function has GOT to be cleaned up!
        // it just simply calls other internal functions... does it need to call
        // so many?  Something seems too redundant and also a waste of gas...
        return _getCounterDelta(_genitoPrincipal);
    }

    /**
     * @dev only callable by auction, see _increasePenaltyCounter()
     */
    function increasePenaltyCounter(uint256 _genitoPrincipal) external {
        if (msg.sender != GENIUS_CONTRACT_AUCTIONS) revert EUnauthorized();
        _increasePenaltyCounter(_genitoPrincipal);
    }

    /**
     * @dev PUBLIC VIEW, return current population count for a order of magnitude
     */
    function getMinerPopulation(uint256 _order) external view returns (uint256) {
        return minerPopulation[_order];
    }

    /**
     * @dev only callable by miners, increase miner population store
     */
// TODO V2: whenever the Miner Population is increased or decreased, we will now
// accept both the amount of Genitos (principal) and Shares of the Miner.
    function incMinerPopulation(uint256 _genitos) external {
// TODO V2: update interfaces for every contract that calls these functions.
//    function incMinerPopulation(uint256 _genitos, _shares) external {
        if (msg.sender != GENIUS_CONTRACT_MINERS) revert EUnauthorized();
        minerPopulation[_getMinerOrder(_genitos)]++;
// TODO V2: add this
//        sharePopulation[_getShareOrder(_shares)]++;
    }

    /**
     * @dev only callable by genius, decrease miner population store
     */
// TODO V2: whenever the Miner Population is increased or decreased, we will now
// accept both the amount of Genitos (principal) and Shares of the Miner.
    function decMinerPopulation(uint256 _genitos) external {
// TODO V2: update interfaces for every contract that calls these functions.
//    function decMinerPopulation(uint256 _genitos, _shares) external {
        if (msg.sender != GENIUS_CONTRACT_TOKEN && msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }
        minerPopulation[_getMinerOrder(_genitos)]--;
// TODO V2: add this
//        sharePopulation[_getShareOrder(_shares)]--;
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /**
     * @dev PUBLIC VIEW, get the percentile of specified genito principal amount
     */
    function _percentile(uint256 _genius) public view returns(uint256 percentile) {
        // TODO: find the smallest percentile value :D

        unchecked {
            uint256 maxOrder = getMaxOrder();
            uint256 order = _getMinerOrder(_genius);
            uint256 minerOrder;
            uint256 minerOrder2;
            minerOrder = order > 0 ? order - 1 : 0;
            if (10**order == _genius) {
                minerOrder2 = minerOrder;
            } else {
                minerOrder2 = minerOrder + 1;
            }
            uint256 underOrders;
            uint256 underOrders2;
            uint256 totalOrders;

            for (uint256 i = 0; i <= minerOrder; i++) {
                underOrders += minerPopulation[i];
            }
            underOrders2 = (minerOrder2 == minerOrder)
                ? underOrders
                : underOrders + minerPopulation[minerOrder2];

// TODO V2:
// wouldn't it be better on gas to just store the entire miner population?
// This is better than reading sooooo many arrays every time... right?
            for (uint256 j = 0; j <= maxOrder; j++) {
                totalOrders += minerPopulation[j];
            }

            if (totalOrders == 0) return 0;

            uint256 x = _genius;
            uint256 x1 = 10**minerOrder2;
            uint256 x2 = 10**(minerOrder2 + 1);
            uint256 y1 = totalOrders > 0 ? underOrders : 0;
            uint256 y2 = totalOrders > 0 ? underOrders2 : 0;

            percentile = minerOrder < minerOrder2
                ? (PERCENTILE_PRECISION *
                    (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))) / totalOrders
                : (PERCENTILE_PRECISION * y1) / totalOrders;
        } // end unchecked
    }

    /**
     * @dev PUBLIC VIEW, get the maximum possible order of magnitude based on reserved supply
     */
// TODO V2: WAIT!  why is this based on the reserved supply??? shouldn't it be based on:
// -> The Miner's Genius ?
// -> The Miner's Shares ?
    function getMaxOrder() public view returns (uint256 maxOrder) {
        bool flag;
        uint256 _reserveSupply = IGeniusPublic(GENIUS_CONTRACT_TOKEN).reserveSupply();
        // TODO V2:
        // Will it cost less in gas to simply grab the LOG of reserve supply?
        //
        // OH!  We know the maximum miner Genius is 4.444 Billion, so therefore
        // The max OOM will be for the number 4.444 * 10^18
        for (uint256 i = 0; !flag;) {
            if (_reserveSupply / (10**i) < 10) {
                flag = true;
                maxOrder = i;
            }

// TODO V2: implement unchecked for the whole function, because even doing other
// calculations will be beneficial for us to do them in the unchecked fashion :D
            unchecked { i++; }
        }
    }

// TODO V2: getMaxOrder implementation for Shares
// -- only implement this if we will actually use it.
// -- Ask Johnathan: do we use getMaxOrder (above) in the UI?
// -- Research Code: do we use getMaxOrder (above) outside of this contract?
// If we do not use the above function, DO NOT implement it for Shares and
// remove the function above.

    /**
     * @notice minerPenaltyDelta must be passed in as 12 decimal precision
     * Penalty Multiplier = MAX(0, Penalty Counter - Penalty Delta) * φ^-5 + 1
     */

    /*
     * @notice Calculates the Multiplier for a miner.
     *         MAX(0, Penalty Counter - Penalty Delta) * φ^-5 + 1
     *
     * @param minerPenaltyDelta, this is the penaltyDelta property from the
     *        miner struct that the Multiplier is being calculated for.
     * @param policy  true if this is an advanced miner; false if basic.
     *
     * @return PREMIUM_PRECISION value
    */
    function multiplier(uint256 minerPenaltyDelta, bool policy)
        public view returns (uint256)
    {
        if (level > minerPenaltyDelta) {    // underflow check :)
            unchecked {
// TODO: move the `level` to the Calendar.  It makes sense for it to live there :)
                return (level - minerPenaltyDelta) * PHI_NPOW_5
                    / (policy ? PHI * 10 : PHI_PRECISION)
                    + PREMIUM_PRECISION;
            }
        }
        return PREMIUM_PRECISION;
    }

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev INTERNAL VIEW, see _sharePercentile()
     */
    function _sharePercentile(uint256 _shares) internal view returns (uint256) {
//        console.log("inside (internal) SHARE PERCENTILE");
        unchecked {
            // STEP 1: get the max OOM (Order of Magnitude) of all of the Genius
            // Shares in the contract.
// TODO: use named return
            uint256 _maxOrder = MINER_MAX_SHARES_OOM;
//            {
//                // Instead of grabbing the total shares to get the percentile, let's
//                // pre-calculate the max number of shares that can be in the entire
//                // economy :)
////                _totalShares = ICalendarPublic(GENIUS_CONTRACT_CALENDAR).basicShares() +
////                    ICalendarPublic(GENIUS_CONTRACT_CALENDAR).advShares();
//                for (uint256 i = 0; true; ) {
//                    if (MAX_GENIUS_SHARES / (10**i) < 10) {
//                        _maxOrder = i;
//                        break;
//                    }
//                    i++;
//                }
//            }

            // STEP 2: get the OOM of this amount of _shares
            // TODO: implement like done below... in fact, just call the function?
            uint256 _order;// = _getMinerOrder(_principal);
            {

                // STEP 1: get the maximum order -- "mo"
                for (uint256 i = 0; i <= _maxOrder; ) {
                    if (_shares / (10**i) < 10) {
                        _order = i;
                        break;
                    }
                    i++;
                }
            }

            // STEP 3:
            uint256 shareOrder;
            uint256 shareOrder2;
            shareOrder = _order > 0 ? _order - 1 : 0;
            if (10**_order == _shares) {
                shareOrder2 = shareOrder;
            } else {
                shareOrder2 = shareOrder + 1;
            }

            uint256 underOrders;
            uint256 underOrders2;
            uint256 totalOrders;
            //console.log("calculating the total Orders. OOM.");
            for (uint256 i = 0; i <= shareOrder; i++) {
                underOrders += sharePopulation[i];
            }
            underOrders2 = (shareOrder2 == shareOrder)
                ? underOrders
                : underOrders + sharePopulation[shareOrder2];
            for (uint256 j = 0; j <= _maxOrder; j++) {
                totalOrders += sharePopulation[j];
            }
            if (totalOrders == 0) return 0;

            //console.log("calculating the x/y coordinates of our line.");
            uint256 x = _shares;
            uint256 x1 = 10**shareOrder2;
            uint256 x2 = 10**(shareOrder2 + 1);
            uint256 y1 = totalOrders > 0 ? underOrders : 0;
            uint256 y2 = totalOrders > 0 ? underOrders2 : 0;

// TODO V2: no need to store this variable, just return it!
            //console.log("going to return the percentile");
            return shareOrder < shareOrder2
                ? (PERCENTILE_PRECISION *
                    (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))) / totalOrders
                : (PERCENTILE_PRECISION * y1) / totalOrders;
//            return percentile;
        } // end unchecked
    }

    /**
     * @dev INTERNAL VIEW, see _calcPenaltyCounter()
     */
    function _getCounterDelta(uint256 _genitoPrincipal) internal view returns(uint256) {
        return _calcPenaltyCounter(_percentile(_genitoPrincipal));
//        return _calcPenaltyCounter(getPercentile(_genitoPrincipal));
    }

    /**
     * @dev INTERNAL PURE, calculate penalty level value based on percentage passed in
     * @param   per  percentile to calculate penalty level for.
     * @return  ret is a PREMIUM_PRECISION number
     */
    function _calcPenaltyCounter(uint256 per) internal pure returns (uint256 ret) {
        unchecked {
            uint256 x1 = per * 5 / 5;
            uint256 x2 = x1 + 5;
            uint256 y1;
            uint256 y2;
// TODO: optimization discovered! x1 and x2 are calculable based on the value of 'per' :)
// for example...
// x1 = per / 5 * 5 // divide by 5 to "floor" it between a number divisible by 5 (or 0) and up.
// x2 = x1 + 5

// TODO: optimization discovered!
// y1 and y2 are currently 10^12 precision.  They need to be moved to the new
// precision of 4 :|  So at the end, convert it to a precision of 4 :)

            if (0 <= per && per < 5) {
//                x1 = 0;
//                x2 = 5;
                y1 = 158436219;
                y2 = 911051194;
            } else if (5 <= per && per < 10) {
//                x1 = 5;
//                x2 = 10;
                y1 = 911051194;
                y2 = 5220125694;
            } else if (10 <= per && per < 15) {
//                x1 = 10;
//                x2 = 15;
                y1 = 5220125694;
                y2 = 29312230751;
            } else if (15 <= per && per < 20) {
//                x1 = 15;
//                x2 = 20;
                y1 = 29312230751;
                y2 = 148047198032;
            } else if (20 <= per && per < 25) {
//                x1 = 20;
//                x2 = 25;
                y1 = 148047198032;
                y2 = 500000000000;
            } else if (25 <= per && per < 30) {
//                x1 = 25;
//                x2 = 30;
                y1 = 500000000000;
                y2 = 851952801968;
            } else if (30 <= per && per < 35) {
//                x1 = 30;
//                x2 = 35;
                y1 = 851952801968;
                y2 = 970687769249;
            } else if (35 <= per && per < 40) {
//                x1 = 35;
//                x2 = 40;
                y1 = 970687769249;
                y2 = 994779874306;
            } else if (40 <= per && per < 45) {
//                x1 = 40;
//                x2 = 45;
                y1 = 994779874306;
                y2 = 999088948806;
            } else if (45 <= per && per < 50) {
//                x1 = 45;
//                x2 = 50;
                y1 = 999088948806;
                y2 = 1000000000000;
            } else if (50 <= per && per < 55) {
//                x1 = 50;
//                x2 = 55;
                y1 = 1000000000000;
                y2 = 1358357398351;
            } else if (55 <= per && per < 60) {
//                x1 = 55;
//                x2 = 60;
                y1 = 1358357398351;
                y2 = 1635148952387;
            } else if (60 <= per && per < 65) {
//                x1 = 60;
//                x2 = 65;
                y1 = 1635148952387;
                y2 = 1809301070202;
            } else if (65 <= per && per < 70) {
//                x1 = 65;
//                x2 = 70;
                y1 = 1809301070202;
                y2 = 1905148253645;
            } else if (70 <= per && per < 75) {
//                x1 = 70;
//                x2 = 75;
                y1 = 1905148253645;
                y2 = 1954045260180;
            } else if (75 <= per && per < 80) {
//                x1 = 75;
//                x2 = 80;
                y1 = 1954045260180;
                y2 = 1978026114739;
            } else if (80 <= per && per < 85) {
//                x1 = 80;
//                x2 = 85;
                y1 = 1978026114739;
                y2 = 1989559748613;
            } else if (85 <= per && per < 90) {
//                x1 = 85;
//                x2 = 90;
                y1 = 1989559748613;
                y2 = 1995054753687;
            } else if (90 <= per && per < 95) {
//                x1 = 90;
//                x2 = 95;
                y1 = 1995054753687;
                y2 = 1997660979470;
//            } else if (95 <= per && per <= 100) {
            }
            else {
//                x1 = 95;
//                x2 = 100;
                y1 = 1997660979470;
                y2 = 1998894442726;
            }

// TODO V2:
// We can just save gas and do return (calculation) ... right?
            ret = y1 + (y2 - y1) * (per - x1) / (x2 - x1);
// TODO: DISCOVERY!  convert the above from 12 precision to 4 precision.
        }
    }


// TODO V2: implemented this for shares :)
    /**
     * @dev INTERNAL VIEW, get the order of magnitude for miner amount of shares
     * @param _shares the shares to find the order of magnitude for
     * @return the order of magnitude
     */
    function _getShareOrder(uint256 _shares)
        private
        view
        returns (uint256)
    {
// TODO V2: consider implementing the _getMinerOrder this way, too :)
        unchecked {
            uint256 i;
            while (true) {
                if (_shares / (10**i) < 10) {
                    // we found this amount of shares' OOM :)
                    return i;
                }
                i++;
            }
        } // end unchecked
    }

    /**
     * @dev INTERNAL, increase penalty level store by value returned by _calcPenaltyCounter()
     */
    function _increasePenaltyCounter(uint256 _genitoPrincipal) internal {
        if (level == MAX_PREMIUM_LEVEL) {
            return;
        }
        unchecked {
            // TODO V2: why not just use the internal function that this internal function
            // calls? o.O
            level += _calcPenaltyCounter(_genitoPrincipal);
        }
        if (level > MAX_PREMIUM_LEVEL) {
            level = MAX_PREMIUM_LEVEL;
        }
        emit PenaltyCounterIncrease(level);
    }

// TODO V2: deprecate this internal call
// Genius v1 uses this (Stability Pool)
//    /**
//     * @dev INTERNAL VIEW, see _calcPenaltyCounter()
//     */
//    function _getCounterDelta(uint256 _genitoPrincipal) internal view returns(uint256) {
//        return _calcPenaltyCounter(getPercentile(_genitoPrincipal));
//    }

    /**
     * @dev  INTERNAL, calculates penalty level (weight) based on Miner Principal.
     * @param  _principal  the principal amount used to create the miner
     * @return  PENALTY_COUNTER_PRECISION number
     */
    function _calcPenaltyCounterByPrincipal(
        uint256 _principal
    ) internal returns (uint256) { // TODO view
        //console.log("inside the _calcPenaltyCounterByPrincipal function, gunna call _calcPenaltyCounter");
        return _calcPenaltyCounter(_percentile(_principal));
    }

    /**
     * @dev  INTERNAL, calculates weight based on the Miner's Shares.
     * @param  _shares  the amount of shares held by the Miner.
     * @return  PENALTY_COUNTER_PRECISION number
     */
    function _calcWeightByShares(uint256 _shares) internal returns (uint256) {
        //console.log("inside _calcWeightByShares");
        return _calcPenaltyCounter(_sharePercentile(_shares));
    }

    /**
     * @dev INTERNAL VIEW, get the order of magnitude for miner principal amount
     * @param _genitoPrincipal the principal to calculate order of magnitude for
     */
    function _getMinerOrder(uint256 _genitoPrincipal)
        internal
        view
        returns (uint256 order)
    {
        bool flag;
        uint256 maxOrder = getMaxOrder();

        // TODO V2: the maximum OOM for a miner is 18 .. so this can be i < 19.
        for (uint256 i = 0; i <= maxOrder && !flag;) {
            if (_genitoPrincipal / (10**i) < 10) {
                flag = true;
                order = i;
            }

// TODO V2: implement unchecked for the whole function, because even doing other
// calculations will be beneficial for us to do them in the unchecked fashion :D
            unchecked { i++; }
        }
    }

    /**
     * @dev INTERNAL VIEW, helper function for endMinerPenalties().  This only
     *      determines the EEM penalties for advanced miners :)
     */
//    function _eemPenalty(
//        IMiner.MinerCache memory miner,
//        uint256 rewards,
//        uint256 servedDays
//    ) internal view returns(uint256 eemPenalty) {
//        unchecked {
//            //EEM Penalty = MIN(Principal + Rewards, Penalty Multiplier * Promise Days / φ / Served Days * Rewards)
//            return _min(
//                miner.principal + rewards,
//                multiplier(miner.penaltyDelta, true) * miner.promiseDays *
//                    PHI_NPOW_1 * rewards / servedDays
//                    / PHI_PRECISION / PREMIUM_PRECISION
//            );
//        }
//    }

    /**
     * @dev INTERNAL VIEW, helper function for endMinerPenalties()
     */
//    function _lemDailyFee(
//        IMiner.MinerCache memory miner,
//        uint256 rewards
//// TODO: the lemDailyFee here is not used -.-
//    ) internal pure returns(uint256 lemDailyFee) {
//        unchecked {
//            return _min(
//                miner.principal + rewards,
//                _ceiling(
//                    (miner.principal + rewards) * (miner.policy ? PHI_POW_2 : PHI) / 7 / 100,
//                    PHI_PRECISION
//                ) / PHI_PRECISION
//            );
//        }
//    }
//
//    /**
//     * @dev INTERNAL VIEW, helper function for endMinerPenalties()
//     */
//    function calcLemClaimed(IMiner.MinerCache memory miner) external
//        pure returns(uint256 lemClaimed) {
//        return _lemClaimed(miner);
//    }

//    function _lemClaimed(IMiner.MinerCache memory miner) internal
//        pure returns(uint256 lemClaimed) {
//        unchecked {
//            uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
//            uint256 phiPolicy = miner.policy ? PHI_POW_2 : PHI;
//// TODO: why not do....
//// if (miner.lemClaimDay == 0) return 0;
//// return [calculation here]
//            if (miner.lemClaimDay > 0) {
//                uint256 lemClaimDailyFee = _min(
//                    miner.principal,
//                    _ceiling(
//                        miner.principal * phiPolicy / 7 / 100,
//                        PHI_PRECISION
//                    ) / PHI_PRECISION
//                );
//                lemClaimed = _min(
//                        miner.principal,
//                        (miner.lemClaimDay >= firstLateDay ? miner.lemClaimDay - firstLateDay : 0) * lemClaimDailyFee
//                    );
//            } else {
//                lemClaimed = 0;
//            }
//            return lemClaimed;
//        }
//    }

//    /**
//     * @dev INTERNAL VIEW, helper function for endMinerPenalties()
//     */
//    function _lemPenalty(IMiner.MinerCache memory miner, uint256 rewards, uint256 lateDayCount,
//        uint256 lemDailyFee, uint256 lemClaimed ) internal pure returns(uint256 lemPenalty) {
//        unchecked {
//// TODO: it is not possible for the lemClaimAmount to be greater than lateDayCount * lemDaily Fee...
//// however, it may be possible for lemClaimAmount to be greater than the Miner Genius + Rewards ONLY IF
//// the Rewards are 0 lol :)
////
//// However, the lemClaimAmount calculation enforces LEM Claim Amount = _min(miner.genius, ::calculation::),
//// and therefore, it is impossible for the LEM Claim Amount to be greater than lateDayCount * lemDailyFee
//// and impossible for the LEM Claim Amount to be greater than Miner Genius + Rewards.
//            return
//                _min(
//                    miner.principal + rewards,
//                    lateDayCount * lemDailyFee
//                ) > lemClaimed ? _min(
//                    miner.principal + rewards,
//                    lateDayCount * lemDailyFee
//                ) - lemClaimed : 0;
//        }
//    }

//    /**
//     * @dev INTERNAL VIEW, helper function for endMinerPenalties()
//     */
//    function _lemRewardFee(IMiner.MinerCache memory miner, uint256 rewards, uint256 lemPenalty,
//        uint256 lemClaimed) internal pure returns(uint256 lemRewardFee) {
//        unchecked {
//            return _min(
//                    rewards,
//                    lemClaimed + lemPenalty > miner.principal ? lemClaimed + lemPenalty - miner.principal : 0
//                );
//        }
//    }
}
