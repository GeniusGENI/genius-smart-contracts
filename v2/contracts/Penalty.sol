// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;
import "./GeniusCore.sol";

interface IMiner {
    struct MinerCache {
        bool policy;
        bool auctioned;
        bool exodus;
        uint256 startDay;
        uint256 promiseDays;
        uint256 lemClaimDay;
        uint256 rewardShares;
        uint256 penaltyDelta;
        bool nonTransferable;
        uint256 ended;
        uint256 principal; // in genitos (10^9)
        uint256 debtIssueRate;
    }
}

// TODO V2: IMPORTANT!!!!!!
// Since the global PENALTY COUNTER decays, it's best to make miners on day 89, 179, etc.
// So people can take advantage of this.  HOWEVER, if we implement an "adjusted Miner
// Penalty Delta" that also decays on the days that the global counter decays, then we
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

interface ICalendar {
    function decreaseBurnedSupply(uint256 _amount) external;
    function increaseBurnedSupply(uint256 _amount) external;
}
interface IGenius {
    function reserveSupply() external view returns (uint256);
    function decBasicLockedSupply(uint256 _amount) external;
    function decAdvLockedSupply(uint256 _amount) external;
}


contract PenaltyCounter is GeniusCore {

// TODO V2:
// Consider calculating a "share weight" -- this will be significantly more
// valuable for the DAO to calculate someone's weight based on "how long" they
// have committed to be in the Genius ecosystem.

    // Errors
    error ErrorNullAddress();
    error ErrorUnauthorized();

    struct PenaltyDataCache {
        uint256 eemRewardFee;
        uint256 eemPrincipalFee;
        uint256 eemPenalty;
        uint256 lemRewardFee;
        uint256 lemPrincipalFee;
        uint256 lemPenalty;
    }

    // For further information, these are also defined in Utilities.sol
    uint256 internal constant PHI_NPOW_1 = 618033988749894848204586834;
    uint256 internal constant PHI_POW_2 = 2618033988749894848204586834;
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409173668;
    uint256 internal constant PHI_NPOW_5 = 90169943749474241022934171;
    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;
// TODO V2: changed this size -- will need to convert the actual value from v1 to v2
// suggestion: rename public 'counter' to 'premium'?
    //uint256 internal constant MAX_PENALTY_COUNTER = 2**96 - 1;
    uint256 internal constant MAX_PENALTY_COUNTER = type(uint32).max;//2**32 - 1;

    // the actual Penalty Counter itself!
// TODO: this is being moved to the Calendar.
    uint256 public counter;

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

// TODO: to prevent us from having to read ALL OF THE MAPPINGS to get the total miner population, let's save
// that value in storage :)  IMPLEMENT THIS!!!  (it needs to be set, added to, subtracted from, etc.)
//    uint256 totalPopulation;

// ^-- TODO V2: we need the miner population by principal *AND* the miner population by shares.
// ^-- TODO V2: also, consider packing those population variables... may as well read both at the same time.
//      But, do we really need a separate total population counter?  The total population of miners will be
// the same regardless of whether it's accounted for by shares or principal.

    address public geniusAddress;
    address public calendarAddress;
    address public auctionAddress;
    address public minersAddress;

    // Percentile Precision: 10 ** 2
    uint256 internal constant MINER_PERCENTILE_PRECISION = 100;

    // Penalty Counter Precision: 10 ** 12
// TODO V2: this was changed to 10 ** 4
// suggestion: rename and put into library?
    //uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;
    uint256 internal constant PENALTY_COUNTER_PRECISION = 10_000;

// TODO V2: resize these bad boys to save any pip of gas we can easily save
    event PenaltyCounterIncrease(uint256 counter);
    event PenaltyCounterDecrease(uint256 counter);

    /**
     * @dev compare two numbers and return greater one.
     * @param a number a
     * @param b number b
     * @return greater value
     */
    function _max(uint256 a, uint256 b) internal pure returns (uint256) {
        return a > b ? a : b;
    }

    /**
     * @dev round up or ceil a number with the precision specified.
     * @param a number to be rounded up or ceiled
     * @param m precision (10^x, where x >= 0) of ceiling the number
     * @return ceiled value
     */
    function _ceiling(uint256 a, uint256 m) internal pure returns (uint256) {
        //return ((a + m - 1) / m) * m;
        unchecked {
            return (a / m + (a % m == 0 ? 0 : 1)) * m;
        }
    }

    /**
     * @dev compare two numbers and return smaller one.
     * @param a number a
     * @param b number b
     * @return smaller value
     */
    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }

    /**
     * @param _geniusAddress genius contract address
     * @param _calendarAddress calendar contract address
     * @param _auctionAddress auction contract address
     */
    constructor(
        address _geniusAddress,
        address _calendarAddress,
        address _auctionAddress
    ) {
        if (
            _geniusAddress == address(0) ||
            _calendarAddress == address(0) ||
            _auctionAddress == address(0)
        ) {
            revert ErrorNullAddress();
        }

        geniusAddress = _geniusAddress;
        calendarAddress = _calendarAddress;
        auctionAddress = _auctionAddress;
    }

    function setMinersContract(address _minersAddress) external {
        if (msg.sender != geniusAddress) revert ErrorUnauthorized();
        minersAddress =_minersAddress;
    }

    /**
     * @dev only callable by calendar, see Calendar::_summarizeGeniusDay()
     */
    function decreaseCounter() external {
        if (msg.sender != calendarAddress) revert ErrorUnauthorized();
        if (counter > 0) {
            unchecked {
                counter = (counter * PHI_NPOW_1) / PHI_PRECISION;
            }
            emit PenaltyCounterDecrease(counter);
        }
    }

    /**
     * @dev EXTERNAL VIEW, see _getCounterDelta()
     */
    function minerWeight(uint256 _principal) external view returns (uint256) {
        return _getCounterDelta(_principal);
    }

    /**
     * @dev PUBLIC VIEW, see _getCounterDelta()
     */
    function getCounterDelta(uint256 _genitoPrincipal) external view returns(uint256) {
        // TODO V2: the 'get counter delta' function has GOT to be cleaned up!
        // it just simply calls other internal functions... does it need to call
        // so many?  Something seems too redundant and also a waste of gas...
        return _getCounterDelta(_genitoPrincipal);
    }

    /**
     * @dev only callable by auction, see _increasePenaltyCounter()
     */
    function increasePenaltyCounter(uint256 _genitoPrincipal) external {
        if (msg.sender != auctionAddress) revert ErrorUnauthorized();
        _increasePenaltyCounter(_genitoPrincipal);
    }

    /**
     * @dev INTERNAL, increase penalty counter store by value returned by _getCounterDelta()
     */
    function _increasePenaltyCounter(uint256 _genitoPrincipal) internal {
        if (counter == MAX_PENALTY_COUNTER) {
            return;
        }
        unchecked {
            // TODO V2: why not just use the internal function that this internal function
            // calls? o.O
            counter += _getCounterDelta(_genitoPrincipal);
        }
        if (counter > MAX_PENALTY_COUNTER) {
            counter = MAX_PENALTY_COUNTER;
        }
        emit PenaltyCounterIncrease(counter);
    }

    /**
     * @dev INTERNAL VIEW, see _calcPenaltyCounter()
     */
    function _getCounterDelta(uint256 _genitoPrincipal) internal view returns(uint256) {
        return _calcPenaltyCounter(getPercentile(_genitoPrincipal));
    }

    /**
     * @dev EXTERNAL VIEW, see getPercentile()
     */
    function minerPercentile(uint256 _principal) external view returns (uint256) {
        return getPercentile(_principal);
    }

    /**
     * @dev PUBLIC VIEW, get the percentile of specified genito principal amount
     */
    function getPercentile(uint256 _genitoPrincipal)
        public
        view
        returns (uint256)
    {
        // TODO: find the smallest percentile value :D

        unchecked {
            uint256 maxOrder = getMaxOrder();
            uint256 order = _getMinerOrder(_genitoPrincipal);
            uint256 minerOrder;
            uint256 minerOrder2;
            minerOrder = order > 0 ? order - 1 : 0;
            if (10**order == _genitoPrincipal) {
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

            uint256 x = _genitoPrincipal;
            uint256 x1 = 10**minerOrder2;
            uint256 x2 = 10**(minerOrder2 + 1);
            uint256 y1 = totalOrders > 0 ? underOrders : 0;
            uint256 y2 = totalOrders > 0 ? underOrders2 : 0;

            uint256 percentile = minerOrder < minerOrder2
                ? (MINER_PERCENTILE_PRECISION *
                    (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))) / totalOrders
                : (MINER_PERCENTILE_PRECISION * y1) / totalOrders;

            return percentile;
        } // end unchecked
    }
     
    /**
     * @dev INTERNAL PURE, calculate penalty counter value based on percentage passed in
     * @param   per  percentile to calculate penalty counter for.
     * @return  PENALTY_COUNTER_PRECISION number
     */
    function _calcPenaltyCounter(uint256 per) internal pure returns (uint256) {
        unchecked {
            uint256 x1;
            uint256 x2;
            uint256 y1;
            uint256 y2;
            if (0 <= per && per < 5) {
                x1 = 0;
                x2 = 5;
                y1 = 158436219;
                y2 = 911051194;
            } else if (5 <= per && per < 10) {
                x1 = 5;
                x2 = 10;
                y1 = 911051194;
                y2 = 5220125694;
            } else if (10 <= per && per < 15) {
                x1 = 10;
                x2 = 15;
                y1 = 5220125694;
                y2 = 29312230751;
            } else if (15 <= per && per < 20) {
                x1 = 15;
                x2 = 20;
                y1 = 29312230751;
                y2 = 148047198032;
            } else if (20 <= per && per < 25) {
                x1 = 20;
                x2 = 25;
                y1 = 148047198032;
                y2 = 500000000000;
            } else if (25 <= per && per < 30) {
                x1 = 25;
                x2 = 30;
                y1 = 500000000000;
                y2 = 851952801968;
            } else if (30 <= per && per < 35) {
                x1 = 30;
                x2 = 35;
                y1 = 851952801968;
                y2 = 970687769249;
            } else if (35 <= per && per < 40) {
                x1 = 35;
                x2 = 40;
                y1 = 970687769249;
                y2 = 994779874306;
            } else if (40 <= per && per < 45) {
                x1 = 40;
                x2 = 45;
                y1 = 994779874306;
                y2 = 999088948806;
            } else if (45 <= per && per < 50) {
                x1 = 45;
                x2 = 50;
                y1 = 999088948806;
                y2 = 1000000000000;
            } else if (50 <= per && per < 55) {
                x1 = 50;
                x2 = 55;
                y1 = 1000000000000;
                y2 = 1358357398351;
            } else if (55 <= per && per < 60) {
                x1 = 55;
                x2 = 60;
                y1 = 1358357398351;
                y2 = 1635148952387;
            } else if (60 <= per && per < 65) {
                x1 = 60;
                x2 = 65;
                y1 = 1635148952387;
                y2 = 1809301070202;
            } else if (65 <= per && per < 70) {
                x1 = 65;
                x2 = 70;
                y1 = 1809301070202;
                y2 = 1905148253645;
            } else if (70 <= per && per < 75) {
                x1 = 70;
                x2 = 75;
                y1 = 1905148253645;
                y2 = 1954045260180;
            } else if (75 <= per && per < 80) {
                x1 = 75;
                x2 = 80;
                y1 = 1954045260180;
                y2 = 1978026114739;
            } else if (80 <= per && per < 85) {
                x1 = 80;
                x2 = 85;
                y1 = 1978026114739;
                y2 = 1989559748613;
            } else if (85 <= per && per < 90) {
                x1 = 85;
                x2 = 90;
                y1 = 1989559748613;
                y2 = 1995054753687;
            } else if (90 <= per && per < 95) {
                x1 = 90;
                x2 = 95;
                y1 = 1995054753687;
                y2 = 1997660979470;
            } else if (95 <= per && per <= 100) {
                x1 = 95;
                x2 = 100;
                y1 = 1997660979470;
                y2 = 1998894442726;
            }

            // TODO V2:
            // We can just save gas and do return (calculation) ... right?
            uint256 ret = y1 + (y2 - y1) * (per - x1) / (x2 - x1);
            return ret;
        }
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
            unchecked { i++; }
        }
    }

    /**
     * @dev PUBLIC VIEW, get the maximum possible order of magnitude based on reserved supply
     */
// TODO V2: WAIT!  why is this based on the reserved supply??? shouldn't it be based on:
// -> The Miner's Genius ?
// -> The Miner's Shares ?
    function getMaxOrder() public view returns (uint256 maxOrder) {
        bool flag;
        uint256 _reserveSupply = IGenius(geniusAddress).reserveSupply();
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
            unchecked { i++; }
        }
    }

    /**
     * @dev PUBLIC VIEW, return current population count for a order of magnitude
     */
    function getMinerPopulation(uint256 _order) external view returns (uint256) {
        return minerPopulation[_order];
    }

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
     * @return PENALTY_COUNTER_PRECISION value
    */
    function multiplier(uint256 minerPenaltyDelta, bool policy)
        public view returns (uint256)
    {
        if (counter > minerPenaltyDelta) {    // underflow check :)
            unchecked {
// TODO: move the `counter` to the Calendar.  It makes sense for it to live there :)
                return (counter - minerPenaltyDelta) * PHI_NPOW_5
                    / (policy ? PHI * 10 : PHI_PRECISION)
                    + PENALTY_COUNTER_PRECISION;
            }
        }
        return PENALTY_COUNTER_PRECISION;
    }

    /**
     * @dev only callable by miners, increase miner population store
     */
    function incMinerPopulation(uint256 _genitos) external {
        if (msg.sender != minersAddress) revert ErrorUnauthorized();
        minerPopulation[_getMinerOrder(_genitos)]++;
    }

    /**
     * @dev only callable by genius, decrease miner population store
     */
    function decMinerPopulation(uint256 _genitos) external {
        if (msg.sender != geniusAddress && msg.sender != minersAddress) {
            revert ErrorUnauthorized();
        }
        minerPopulation[_getMinerOrder(_genitos)]--;
    }

    /** Reducing the size of Genius contract */
    /**
     * @dev only callable by genius, returns penalties calculated during Genius::endMiner()
     */
    function endMinerPenalties(
        IMiner.MinerCache calldata miner,
        uint256 servedDays,
        uint256 currentGeniusDay,
        uint256 rewards
    ) external nonReentrant returns (PenaltyDataCache memory ptData) {
        uint256 eemRewardFee;
        uint256 eemPrincipalFee;
        uint256 eemPenalty;
        uint256 lemRewardFee;
        uint256 lemPrincipalFee;
        uint256 lemPenalty;

        if (msg.sender != geniusAddress) revert ErrorUnauthorized();
        if (servedDays < miner.promiseDays) {
// TODO: needs to be done in new END MINER implementation
            _increasePenaltyCounter(miner.principal);
            unchecked {
                if (miner.policy) {
// TODO: progress here...
                    eemPenalty = _eemPenalty(miner, rewards, servedDays);
                    eemPrincipalFee = _min(miner.principal, eemPenalty);
                    eemRewardFee = _min(
                        rewards,
                        eemPenalty > miner.principal ? eemPenalty - miner.principal : 0
                    );
                } else {
                    eemRewardFee = _min(
                        rewards,
                        miner.promiseDays * PHI_NPOW_1 * rewards / (servedDays * PHI_PRECISION)
                    );
                    // eemRewardFee = EEM Penalty
                    eemPenalty = eemRewardFee;
                    eemPrincipalFee = 0;
                }
            }
        } else {
// NOTE: no need to calculate penalties if late day count == 0.
            unchecked {
                // Miner served all of their promise days
                uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
                uint256 lateDayCount = currentGeniusDay > firstLateDay ? currentGeniusDay - firstLateDay : 0;
                if (lateDayCount > 0) {
                    uint256 lemDailyFee = _lemDailyFee(miner, rewards);
                    uint256 lemClaimed = _lemClaimed(miner);

// TODO V2: BUG???
// WAIT!  According to this function, LEM Penalty *DOES NOT* include the LEM Claim Prize for the end user
// releasing the shares.  We must make sure that....
//      A. Accounting: accounting should not deduct the LEM Claim Prize twice (it has done once in the past)
//      B. Event Logging: the user needs to know that the Premium they paid on their Genius is the value of
//          this lemPrincipalFee *plus* the LEM Claim Prize.
//
// ^-- need to research that this is implemented properly.  It probably is.  But triple-check.
                    lemPenalty = _lemPenalty(miner, rewards, lateDayCount, lemDailyFee, lemClaimed);
                    lemPrincipalFee = _min(miner.principal, lemPenalty);
                    lemRewardFee = _lemRewardFee(miner, rewards, lemPenalty, lemClaimed);
                }
            }
        }

        ptData = PenaltyDataCache(
            eemRewardFee,
            eemPrincipalFee,
            eemPenalty,
            lemRewardFee,
            lemPrincipalFee,
            lemPenalty
        );
        return ptData;
    }
    
    /**
     * @dev INTERNAL VIEW, helper function for endMinerPenalties().  This only
     *      determines the EEM penalties for advanced miners :)
     */
    function _eemPenalty(
        IMiner.MinerCache memory miner,
        uint256 rewards,
        uint256 servedDays
    ) internal view returns(uint256 eemPenalty) {
        unchecked {
            //EEM Penalty = MIN(Principal + Rewards, Penalty Multiplier * Promise Days / φ / Served Days * Rewards)
            return _min(
                miner.principal + rewards,
                multiplier(miner.penaltyDelta, true) * miner.promiseDays *
                    PHI_NPOW_1 * rewards / servedDays
                    / PHI_PRECISION / PENALTY_COUNTER_PRECISION
            );
        }
    }

    /**
     * @dev INTERNAL VIEW, helper function for endMinerPenalties()
     */
    function _lemDailyFee(
        IMiner.MinerCache memory miner,
        uint256 rewards
// TODO: the lemDailyFee here is not used -.-
    ) internal pure returns(uint256 lemDailyFee) {
        unchecked {
            return _min(
                miner.principal + rewards,
                _ceiling(
                    (miner.principal + rewards) * (miner.policy ? PHI_POW_2 : PHI) / 7 / 100,
                    PHI_PRECISION
                ) / PHI_PRECISION
            );
        }
    }

    /**
     * @dev INTERNAL VIEW, helper function for endMinerPenalties()
     */
    function calcLemClaimed(IMiner.MinerCache memory miner) external
        pure returns(uint256 lemClaimed) {
        return _lemClaimed(miner);
    }

    function _lemClaimed(IMiner.MinerCache memory miner) internal
        pure returns(uint256 lemClaimed) {
        unchecked {
            uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
            uint256 phiPolicy = miner.policy ? PHI_POW_2 : PHI;
// TODO: why not do....
// if (miner.lemClaimDay == 0) return 0;
// return [calculation here]
            if (miner.lemClaimDay > 0) {
                uint256 lemClaimDailyFee = _min(
                    miner.principal,
                    _ceiling(
                        miner.principal * phiPolicy / 7 / 100,
                        PHI_PRECISION
                    ) / PHI_PRECISION
                );
                lemClaimed = _min(
                        miner.principal,
                        (miner.lemClaimDay >= firstLateDay ? miner.lemClaimDay - firstLateDay : 0) * lemClaimDailyFee
                    );
            } else {
                lemClaimed = 0;
            }
            return lemClaimed;
        }
    }

    /**
     * @dev INTERNAL VIEW, helper function for endMinerPenalties()
     */
    function _lemPenalty(IMiner.MinerCache memory miner, uint256 rewards, uint256 lateDayCount,
        uint256 lemDailyFee, uint256 lemClaimed ) internal pure returns(uint256 lemPenalty) {
        unchecked {
// TODO: it is not possible for the lemClaimAmount to be greater than lateDayCount * lemDaily Fee...
// however, it may be possible for lemClaimAmount to be greater than the Miner Genius + Rewards ONLY IF
// the Rewards are 0 lol :)
//
// However, the lemClaimAmount calculation enforces LEM Claim Amount = _min(miner.genius, ::calculation::),
// and therefore, it is impossible for the LEM Claim Amount to be greater than lateDayCount * lemDailyFee
// and impossible for the LEM Claim Amount to be greater than Miner Genius + Rewards.
            return
                _min(
                    miner.principal + rewards,
                    lateDayCount * lemDailyFee
                ) > lemClaimed ? _min(
                    miner.principal + rewards,
                    lateDayCount * lemDailyFee
                ) - lemClaimed : 0;
        }
    }

    /**
     * @dev INTERNAL VIEW, helper function for endMinerPenalties()
     */
    function _lemRewardFee(IMiner.MinerCache memory miner, uint256 rewards, uint256 lemPenalty,
        uint256 lemClaimed) internal pure returns(uint256 lemRewardFee) {
        unchecked {
            return _min(
                    rewards,
                    lemClaimed + lemPenalty > miner.principal ? lemClaimed + lemPenalty - miner.principal : 0
                );
        }
    }
}
