// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
// TODO: remove these -- no need for console output
import "@openzeppelin/contracts/utils/Strings.sol";
import "hardhat/console.sol";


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

interface ICalendar {
// TODO V2: remove these because they're not used
//    function decreaseBurnedSupply(uint256 _amount) external;
//    function increaseBurnedSupply(uint256 _amount) external;
// TODO V2: share stuff
    function basicShares() external view returns (uint256);
    function advShares() external view returns (uint256);
}
interface IGenius {
    function reserveSupply() external view returns (uint256);
    function decBasicLockedSupply(uint256 _amount) external;
    function decAdvLockedSupply(uint256 _amount) external;
}


contract PenaltyCounter is ReentrancyGuard {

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
    uint256 public constant PHI = 1618033988749894848204586834;
    uint256 internal constant PHI_NPOW_1 = 618033988749894848204586834;
    uint256 internal constant PHI_POW_2 = 2618033988749894848204586834;
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409173668;
    uint256 internal constant PHI_NPOW_5 = 90169943749474241022934171;
    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;
    uint256 internal constant MAX_PENALTY_COUNTER = 2**96 - 1;

    // the actual Penalty Counter itself!
    uint256 public counter;
    mapping(uint256 => uint256) public minerPopulation;
    mapping(uint256 => uint256) public sharePopulation;

    address public geniusAddress;
    address public calendarAddress;
    address public auctionAddress;
    address public minersAddress;

    // Percentile Precision: 10 ** 2
// TODO V2: renamed for clarity -- this refers to BOTH the Miner Principal and
// Share precision.
    uint256 internal constant PERCENTILE_PRECISION = 100;

    // Penalty Counter Precision: 10 ** 12
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;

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

// TODO V2: for the UI, consider renaming 'minerWeight' to just 'weight' and
// 'minerPercentile' to just 'percentile'.
//
//  -> NOTE: this will be too much extra work for RRC >.<
//
// Then we will use these function names for the Shares:
//      - weightByShares
//      - percentileByShares

    /**
     * @dev EXTERNAL VIEW, see _calcPenaltyCounter() / ...byPrincipal()
     */
    function minerWeight(uint256 _principal) external returns (uint256) { // TODO: view
        console.log("inside MINER WEIGHT. Principal is:", Strings.toString(_principal / 10**9), "GENI");
// TODO V2: replace _getCounterDelta with _calcPenaltyCounter
// 1. _getCounterDelta is an ambiguous term and is misleading.
// 2. _getCounterDelta simply calls _calcPenaltyCounter -- unnecessary gas!
//        return _getCounterDelta(_principal);
        console.log("calling the _calc Penalty Counter By Principal function");
        return _calcPenaltyCounterByPrincipal(_principal);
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

// TODO V2: UI will remove this call... just use "percentile".
//    /**
//     * @dev PUBLIC VIEW, get the percentile of specified genito principal amount
//     */
//    function getPercentile(uint256 _genitoPrincipal)
//        public
//        view
//        returns (uint256)
//    {
//        return _percentile(_genitoPrincipal);
//    }

    /**
     * @dev EXTERNAL VIEW, see _sharePercentile()
     */
    function _sharePercentile(uint256 _shares) internal view returns (uint256) {
        console.log("inside (internal) SHARE PERCENTILE");
        unchecked {
            // STEP 1: get the max OOM (Order of Magnitude) of all of the Genius
            // Shares in the contract.
            uint256 _totalShares;
            uint256 _maxOrder;// = getMaxOrder();
            {
                _totalShares = ICalendar(calendarAddress).basicShares() +
                    ICalendar(calendarAddress).advShares();
                for (uint256 i = 0; true; ) {
                    if (_totalShares / (10**i) < 10) {
                        _maxOrder = i;
                        break;
                    }
                    i++;
                }
            }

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
            console.log("calculating the total Orders. OOM.");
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

            console.log("calculating the x/y coordinates of our line.");
            uint256 x = _shares;
            uint256 x1 = 10**shareOrder2;
            uint256 x2 = 10**(shareOrder2 + 1);
            uint256 y1 = totalOrders > 0 ? underOrders : 0;
            uint256 y2 = totalOrders > 0 ? underOrders2 : 0;

// TODO V2: no need to store this variable, just return it!
            console.log("going to return the percentile");
            return shareOrder < shareOrder2
                ? (PERCENTILE_PRECISION *
                    (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))) / totalOrders
                : (PERCENTILE_PRECISION * y1) / totalOrders;
//            return percentile;
        } // end unchecked
    }


// TODO V2: implemented an internal way to get the percentile -- refactoring
// code so that it is easier to read and understand.
    /**
     * @dev calculates Miner's percentile by comparing principal to other miners
     * @param _principal the Miner's principal amount
     * @return the percentile; a number from 0.00 to 100.00
     */
    function _percentile(uint256 _principal) internal view returns (uint256) {
        // TODO: should this be pure? maybe not...
        console.log("inside percentile.");
        unchecked {
            uint256 maxOrder = getMaxOrder();
            uint256 order = _getMinerOrder(_principal);
            uint256 minerOrder;
            uint256 minerOrder2;
            minerOrder = order > 0 ? order - 1 : 0;
            if (10**order == _principal) {
                minerOrder2 = minerOrder;
            } else {
                minerOrder2 = minerOrder + 1;
            }
            uint256 underOrders;
            uint256 underOrders2;
            uint256 totalOrders;

            console.log("calculating the total Orders. OOM.");
            for (uint256 i = 0; i <= minerOrder; i++) {
                underOrders += minerPopulation[i];
            }
            underOrders2 = (minerOrder2 == minerOrder)
                ? underOrders
                : underOrders + minerPopulation[minerOrder2];
            for (uint256 j = 0; j <= maxOrder; j++) {
                totalOrders += minerPopulation[j];
            }
            if (totalOrders == 0) return 0;

            console.log("calculating the x/y coordinates of our line.");
            uint256 x = _principal;
            uint256 x1 = 10**minerOrder2;
            uint256 x2 = 10**(minerOrder2 + 1);
            uint256 y1 = totalOrders > 0 ? underOrders : 0;
            uint256 y2 = totalOrders > 0 ? underOrders2 : 0;

// TODO V2: no need to store this variable, just return it!
//            uint256 percentile = minerOrder < minerOrder2
            console.log("going to return the percentile");
            return minerOrder < minerOrder2
                ? (PERCENTILE_PRECISION *
                    (y1 + ((x - x1) * (y2 - y1)) / (x2 - x1))) / totalOrders
                : (PERCENTILE_PRECISION * y1) / totalOrders;
//            return percentile;
        } // end unchecked
    }

// TODO V2: implement 'weightByShares' to calculate the counter weight by shares

// TODO V2: implement 'percentileByShares' to calculate the percentile by shares

// It will be useful for the Genius dev ecosystem to also be able to make
// calculations by the number of Genius Shares.  This may be done for the Genius
// v2 contracts themselves or for future GENFTs / DAOs.

// TODO V2: all UI's need to stop using this view.
// Genius v1 uses this (The Stability Pool) -- but let's stop using this.
//    /**
//     * @dev PUBLIC VIEW, see _calcPenaltyCounter()
//     */
//    function getCounterDelta(uint256 _genitoPrincipal) external view returns(uint256) {
//        // TODO V2: the 'get counter delta' function has GOT to be cleaned up!
//        // it just simply calls other internal functions... does it need to call
//        // so many?  Something seems too redundant and also a waste of gas...
//        return _getCounterDelta(_genitoPrincipal);
//    }

    /**
     * @dev only callable by auction, see _increasePenaltyCounter()
     */
    function increasePenaltyCounter(uint256 _genitoPrincipal) external {
        if (msg.sender != auctionAddress) revert ErrorUnauthorized();
        _increasePenaltyCounter(_genitoPrincipal);
    }

    /**
     * @dev INTERNAL, increase penalty counter store by value returned by _calcPenaltyCounter()
     */
    function _increasePenaltyCounter(uint256 _genitoPrincipal) internal {
        if (counter == MAX_PENALTY_COUNTER) {
            return;
        }
        unchecked {
            counter += _calcPenaltyCounter(_genitoPrincipal);
        }
        if (counter > MAX_PENALTY_COUNTER) {
            counter = MAX_PENALTY_COUNTER;
        }
        emit PenaltyCounterIncrease(counter);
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
     * @dev  INTERNAL, calculates penalty counter (weight) based on Miner Principal.
     * @param  _principal  the principal amount used to create the miner
     * @return  PENALTY_COUNTER_PRECISION number
     */
    function _calcPenaltyCounterByPrincipal(
        uint256 _principal
    ) internal returns (uint256) { // TODO view
        console.log("inside the _calcPenaltyCounterByPrincipal function, gunna call _calcPenaltyCounter");
        return _calcPenaltyCounter(_percentile(_principal));
    }

    /**
     * @dev  INTERNAL, calculates weight based on the Miner's Shares.
     * @param  _shares  the amount of shares held by the Miner.
     * @return  PENALTY_COUNTER_PRECISION number
     */
    function _calcWeightByShares(uint256 _shares) internal returns (uint256) {
        console.log("inside _calcWeightByShares");
        return _calcPenaltyCounter(_sharePercentile(_shares));
    }

    /**
     * @dev INTERNAL PURE, calculate penalty counter value based on percentage passed in
     * @param   per  percentile to calculate penalty counter for.
     * @return  PENALTY_COUNTER_PRECISION number
     */
    function _calcPenaltyCounter(uint256 per) internal returns (uint256) { // TODO pure
        console.log("inside _calcPenaltyCounter");
        unchecked {
            uint256 x1;
            uint256 x2;
            uint256 y1;
            uint256 y2;
            console.log("time to check the 'per':", Strings.toString(per));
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
// TODO V2: that'll be weird if the percentage is unexpectedly greater than 100%
// ...and if that is the case, just return the highest value!
//            } else if (95 <= per && per <= 100) {
            }
            else {
                x1 = 95;
                x2 = 100;
                y1 = 1997660979470;
                y2 = 1998894442726;
            }

            console.log("gunna return shiz -- don't make a variable!");
            // TODO V2:
            // We can just save gas and do return (calculation) ... right?
//            uint256 ret = y1 + (y2 - y1) * (per - x1) / (x2 - x1);
//            return ret;

            // TODO V2: bug fix :)
            // Note: if x1 and x2 are the same, then there's no range.
            return y1 + (y2 - y1) * (per - x1) / (x2 - x1);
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

        for (uint256 i = 0; i <= maxOrder && !flag;) {
            if (_genitoPrincipal / (10**i) < 10) {
                flag = true;
                order = i;
            }
            unchecked { i++; }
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
     * @dev PUBLIC VIEW, get the maximum possible order of magnitude based on reserved supply
     */
    function getMaxOrder() public view returns (uint256 maxOrder) {
        bool flag;
        uint256 _reserveSupply = IGenius(geniusAddress).reserveSupply();
        // TODO V2:
        // Will it cost less in gas to simply grab the LOG of reserve supply?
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
     * @dev PUBLIC VIEW, return current population count for a order of magnitude
     */
    function getMinerPopulation(uint256 _order) external view returns (uint256) {
        return minerPopulation[_order];
    }

    /**
     * @dev PUBLIC VIEW, returns current population for a Share OOM.
     */
    function getSharePopulation(uint256 _order) external view returns (uint256) {
        return sharePopulation[_order];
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
// TODO V2: whenever the Miner Population is increased or decreased, we will now
// accept both the amount of Genitos (principal) and Shares of the Miner.
    function incMinerPopulation(uint256 _genitos) external {
// TODO V2: update interfaces for every contract that calls these functions.
//    function incMinerPopulation(uint256 _genitos, _shares) external {
        if (msg.sender != minersAddress) revert ErrorUnauthorized();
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
        if (msg.sender != geniusAddress && msg.sender != minersAddress) {
            revert ErrorUnauthorized();
        }
        minerPopulation[_getMinerOrder(_genitos)]--;
// TODO V2: add this
//        sharePopulation[_getShareOrder(_shares)]--;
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
            _increasePenaltyCounter(miner.principal);
            unchecked {
                if (miner.policy) {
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
            unchecked {
                // Miner served all of their promise days
                uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
                uint256 lateDayCount = currentGeniusDay > firstLateDay ? currentGeniusDay - firstLateDay : 0;
                if (lateDayCount > 0) {
                    uint256 lemDailyFee = _lemDailyFee(miner, rewards);
                    uint256 lemClaimed = _lemClaimed(miner);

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
     * @dev INTERNAL PURE, helper function for endMinerPenalties()
     */
    function calcLemClaimed(IMiner.MinerCache memory miner)
// TODO V2: cleaned up declaration
        external pure returns(uint256)
    {
        return _lemClaimed(miner);
    }

// TODO V2: changed to PURE
    function _lemClaimed(IMiner.MinerCache memory miner)
        internal pure returns(uint256 lemClaimed)
    {
        unchecked {
            uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
            uint256 phiPolicy = miner.policy ? PHI_POW_2 : PHI;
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
// TODO V2: is this even necessary?
//            return lemClaimed;
        }
    }

    /**
     * @dev INTERNAL PURE, helper function for endMinerPenalties()
     */
    function _lemPenalty(
        IMiner.MinerCache memory miner,
        uint256 rewards,
        uint256 lateDayCount,
        uint256 lemDailyFee,
        uint256 lemClaimed
// TODO V2: cleaned up declaration
    ) internal pure returns(uint256) {
        unchecked {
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
     * @dev INTERNAL PURE, helper function for endMinerPenalties()
     */
// TODO V2: cleaned up the formatting :)
    function _lemRewardFee(
        IMiner.MinerCache memory miner,
        uint256 rewards,
        uint256 lemPenalty,
        uint256 lemClaimed
    ) internal pure returns(uint256 lemRewardFee) {
        unchecked {
        return _min(
            rewards,
            lemClaimed + lemPenalty > miner.principal
                ? lemClaimed + lemPenalty - miner.principal
                : 0
        );
        } // end unchecked
    }

}
