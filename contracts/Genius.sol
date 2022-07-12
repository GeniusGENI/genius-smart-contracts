// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./Utilities.sol";
//import "./Auction.sol";

contract Genius is ERC20, Utilities {
    constructor(
        address originAddressPrivileged,
        address originAddress,
        address _legacyGeni
    ) ERC20("Genius", "GENI") {
        legacyGeni = IERC20(_legacyGeni);
        _originAddressPrivileged = originAddressPrivileged;
        _originAddress = (originAddress);
        // premint for the claims - 240 Billion GENI
        _mint(address(this), 240000000000000000000);
    }

    function changeOa(address originAddress) external {
        require(msg.sender == _originAddressPrivileged, "Unathorized");
        _originAddress = originAddress;
    }

    // Change the Account that is authorized to modify OA information
    function changeOaAccount(address originAddressPrivaleged) external {
        require(msg.sender == _originAddressPrivileged, "Unathorized");
        _originAddressPrivileged = originAddressPrivaleged;
    }

    /**
     * @notice public facing, shielded. Only OA can set the auction.
     * @notice auction house must be set before auction functions are operable
     */
    function setAuctionContract(address _auction) external {
        require(msg.sender == _originAddressPrivileged, "Unauthorized");
        _auctionAddress = _auction;
        _auctionHouse = IGeniusAuction(_auction);
    }

    function handleNewAuction(address owner, uint256 index) external {
        _minerStore[owner][index].auctioned = true;
    }

    function handleAuctionOutBid(address owner, uint256 amount) external {
        require(msg.sender == _auctionAddress, "Unauthorized");
        // previous highest bidder is returned their genitos (burned supply -> total supply)
        _mint(owner, amount);
    }

    function handleMinerOwnershipTransfer(
        address prevOwner,
        uint256 minerIndex,
        address newOwner,
        uint256 sellerAmount,
        uint256 penaltyAmount,
        uint256 oaAmount,
        uint256 burnAmount
    ) external {
        require(msg.sender == _auctionAddress, "Unauthorized");
        // transfer the miner to new owner
        Miner storage miner = _minerStore[prevOwner][minerIndex];
        miner.auctioned = false;
        _minerStore[newOwner].push(miner);
        /**
            @dev notice I am not deleting the miner struct for the previous owner, just zeroing out a specific field such that:
            require(miner.startDay > 0, "Miner inactive");
            See Start Auction function in Auction contract for more details
         */
        miner.startDay = 0; // inactive
        // accounting
        _oaMintableBalanace += oaAmount;
        _penaltyCounter += penaltyAmount;
        _burnedSupply = _burnedSupply + burnAmount - sellerAmount;

        _penaltyCounter += _incPenaltyCounter();

        _mint(prevOwner, sellerAmount);
    }

    /**
     * @dev helper for the current day number since launch time
     * @return Current day number (zero-based)
     */
    function getCurrentGeniusDay() external view returns (uint256) {
        return _currentGeniusDay();
    }

    function _currentGeniusDay() internal view returns (uint256) {
        return (block.timestamp - LAUNCH_TIMESTAMP) / 1 days;
    }

    function _reservedSupply() public view returns (uint256) {
        return totalSupply() + _burnedSupply;
    }

    function _dailyShareRateInc(uint256 geniusDay)
        internal
        pure
        returns (uint256)
    {
        return PHI * (geniusDay / 360 + 1);
    }

    /**
     */
    function _penaltyRedistribution(uint256 amount)
        internal
        returns (uint256 earnedPenalties)
    {
        earnedPenalties = (amount * PHI_PRECISION) / PHI;
        uint256 amountToBurn = (amount * PHI_NPOW_3) / PHI_PRECISION;
        _dailyPenalties += earnedPenalties;
        _mint(_originAddress, amount - earnedPenalties - amountToBurn);
        _burnedSupply -= (amount - earnedPenalties - amountToBurn);
    }

    /**
     * @dev Claims for initial GENI distribution
     * @param destination is the claimant, based on off chain data
     * @param amount claimant's amount of GENI to distribute
     * @param merkleProof array of hashes up the merkleTree
     */
    function claimGenius(
        address destination,
        uint256 amount,
        bytes32[] calldata merkleProof
    ) external {
        require(canClaim(destination, amount, merkleProof), "Invalid Claim");

        _claimed[destination] = true;

        if (_currentGeniusDay() <= 720 || destination == msg.sender) {
            ERC20(address(this)).transfer(destination, amount);
            emit Claim(destination, amount);
            return;
        }
        // the 720 day mark has passed...
        // we transfer 100 GENI to the caller and the rest to the actual claimant

        ERC20(address(this)).transfer(msg.sender, 100000000000);
        ERC20(address(this)).transfer(destination, amount - 100000000000);

        emit ClaimPost720(msg.sender, destination, amount);
    }

    /**
     * @dev helper for validating if an address has GENI to claim
     * @return true if claimant has not already claimed and the data is valid, false otherwise
     */
    function canClaim(
        address destination,
        uint256 amount,
        bytes32[] calldata merkleProof
    ) public view returns (bool) {
        bytes32 node = keccak256(abi.encodePacked(destination, amount));
        return
            !_claimed[destination] &&
            MerkleProof.verify(merkleProof, MERKLE_ROOT, node);
    }

    /**
     * @dev Summarize any prior individual day that has not already been summarized.
     * @return currentGeniusDay current Genius Day
     */
    // TODO daily penalties are a calculated value depending on the miner.
    function _summarizeGeniusDay() public returns (uint256 currentGeniusDay) {
        // THIS SHOULD BE INTERNAL, PUBLIC FOR TESTING
        currentGeniusDay = _currentGeniusDay();
        uint256 geniusDay = _geniusDay; // we keep track of this to save gas
        if (currentGeniusDay > geniusDay) {
            // prime memory variables for iteration
            uint256 daysAhead = currentGeniusDay - geniusDay;
            uint256 burnedSupply = _burnedSupply; // for gas savings
            uint256 shareRateInc; // for gas savings
            uint256 summaryRewardAmount;
            for (uint256 i = 1; i <= daysAhead; i++) {
                if (geniusDay > 0) {
                    if (geniusDay % 1000 == 0) {
                        _summarize10Days(geniusDay);
                        _summarize100Days(geniusDay);
                        _summarize1000Days(geniusDay);
                        summaryRewardAmount = SUMMARY_REWARD * 4;
                    } else if (geniusDay % 100 == 0) {
                        _summarize10Days(geniusDay);
                        _summarize100Days(geniusDay);
                        summaryRewardAmount = SUMMARY_REWARD * 3;
                    } else if (geniusDay % 10 == 0) {
                        _summarize10Days(geniusDay);
                        summaryRewardAmount = SUMMARY_REWARD * 2;
                    } else {
                        summaryRewardAmount = SUMMARY_REWARD;
                    }

                    uint256 newInflation = ((_reservedSupply() * GENIUS_RATIO) /
                        PHI_PRECISION) - summaryRewardAmount;
                    burnedSupply += newInflation;

                    _mint(msg.sender, summaryRewardAmount);

                    GeniusDaySummaryStore
                        memory geniusDaySummary = GeniusDaySummaryStore({
                            newInflation: newInflation,
                            redistribution: _dailyPenalties,
                            simpleShares: _simpleShares,
                            advShares: _advShares
                        });

                    geniusDaySummaryStore[geniusDay] = geniusDaySummary;

                    if (_dailyPenalties != 0) {
                        _dailyPenalties = 0; // NEED TO DECIDE IF WE DO THIS HERE OR AT OUTSIDE OF LOOP
                    }

                    if (i % 90 == 0) {
                        _penaltyCounter =
                            (_penaltyCounter * PHI_NPOW_1) /
                            PHI_PRECISION; // TODO need to confirm this
                    }
                }
                shareRateInc += _dailyShareRateInc(geniusDay);
                summaryRewardAmount = 0;
                geniusDay++; // we increment this instead of global to save gas
            }
            if (_advSharesNext != 0) {
                //TODO We need to know if we do this regardless if currentGeniusDay > _geniusDay or not
                _advShares += _advSharesNext;
                _advSharesNext = 0;
            }
            if (_simpleSharesNext != 0) {
                _simpleShares += _simpleSharesNext;
                _simpleSharesNext = 0;
            }
            shareRate += shareRateInc; // now we store everything
            _burnedSupply = burnedSupply;
            _geniusDay = currentGeniusDay;
            return currentGeniusDay;
        } else {
            if (_advSharesNext != 0) {
                //TODO We need to know if we do this regardless if currentGeniusDay > _geniusDay or not
                _advShares += _advSharesNext;
                _advSharesNext = 0;
            }
            if (_simpleSharesNext != 0) {
                _simpleShares += _simpleSharesNext;
                _simpleSharesNext = 0;
            }
            return currentGeniusDay;
        }
    }

    /**
     *
     */
    function _summarize10Days(uint256 geniusDay) internal {
        uint256 dayCounter = geniusDay - 10;
        // uint256 totalSimplePayout;
        // uint256 totalAdvPayout;
        uint256 totalInflation;
        uint256 totalRedistribution;
        uint256 totalSimplePayPerShare;
        uint256 totalAdvPayPerShare;

        uint256 daySimplePayout;
        uint256 dayAdvPayout;
        uint256 daySimplePayPerShare;
        uint256 dayAdvPayPerShare;

        uint256 geniusPeriod;

        Genius10DaySummaryStore memory store;

        for (uint256 i = 0; i < 10; i++) {
            daySimplePayout = _calcDaySimplePayout(dayCounter);
            dayAdvPayout = _calcDayAdvPayout(dayCounter, daySimplePayout);
            if (daySimplePayout == 0) {
                daySimplePayPerShare = 0;
            } else {
                daySimplePayPerShare =
                    (daySimplePayout * (10**3)) /
                    (geniusDaySummaryStore[dayCounter].simpleShares /
                        GENIUS_PRECISION);
            }
            if (dayAdvPayout == 0) {
                dayAdvPayPerShare = 0;
            } else {
                dayAdvPayPerShare =
                    (dayAdvPayout * (10**3)) /
                    (geniusDaySummaryStore[dayCounter].advShares /
                        GENIUS_PRECISION);
            }

            totalInflation += geniusDaySummaryStore[dayCounter].newInflation;
            totalRedistribution += geniusDaySummaryStore[dayCounter]
                .redistribution;
            totalSimplePayPerShare += daySimplePayPerShare;
            totalAdvPayPerShare += dayAdvPayPerShare;

            daySimplePayPerShare = 0;
            dayAdvPayPerShare = 0;
            dayCounter++;
        }

        geniusPeriod = geniusDay / 10 - 1;
        store.totalInflation = totalInflation;
        store.redistribution = totalRedistribution;
        store.simplePayoutPerShare = totalSimplePayPerShare;
        store.advPayoutPerShare = totalAdvPayPerShare;

        genius10DaySummaryStore[geniusPeriod] = store;
    }

    /**
     *
     */
    function _calcDaySimplePayout(uint256 geniusDay)
        internal
        view
        returns (uint256 daySimplePayout)
    {
        if (geniusDaySummaryStore[geniusDay].simpleShares == 0) {
            daySimplePayout = 0;
        } else {
            uint256 shareMath = (PHI_NPOW_3 *
                geniusDaySummaryStore[geniusDay].simpleShares) /
                geniusDaySummaryStore[geniusDay].advShares;

            uint256 multiplier = PHI_NPOW_3 <= shareMath
                ? PHI_NPOW_3
                : shareMath;

            daySimplePayout =
                (geniusDaySummaryStore[geniusDay].newInflation * multiplier) /
                PHI_PRECISION;
        }
    }

    /**
     *
     */
    function _calcDayAdvPayout(uint256 geniusDay, uint256 simplePayout)
        internal
        view
        returns (uint256 dayAdvPayout)
    {
        if (geniusDaySummaryStore[geniusDay].advShares == 0) {
            dayAdvPayout = 0;
        } else {
            dayAdvPayout =
                geniusDaySummaryStore[geniusDay].newInflation +
                geniusDaySummaryStore[geniusDay].redistribution -
                simplePayout;
        }
    }

    /**
     *
     */
    function _summarize100Days(uint256 geniusDay) internal {
        uint256 period = geniusDay / 100 - 1;
        uint256 summaryPeriod10Days = geniusDay / 10 - 10;
        uint256 totalSimplePayPerShare;
        uint256 totalAdvPayPerShare;
        for (uint256 i = 0; i < 10; i++) {
            totalSimplePayPerShare += genius10DaySummaryStore[
                summaryPeriod10Days
            ].simplePayoutPerShare;
            totalAdvPayPerShare += genius10DaySummaryStore[summaryPeriod10Days]
                .advPayoutPerShare;
            summaryPeriod10Days += 1;
        }
        genius100DaySummaryStore[period]
            .simplePayoutPerShare = totalSimplePayPerShare;
        genius100DaySummaryStore[period]
            .advPayoutPerShare = totalAdvPayPerShare;
    }

    /**
     *
     */
    function _summarize1000Days(uint256 geniusDay) internal {
        uint256 period = geniusDay / 1000 - 1;
        uint256 summaryPeriod100Days = geniusDay / 100 - 10;
        uint256 totalSimplePayPerShare;
        uint256 totalAdvPayPerShare;
        for (uint256 i = 0; i < 10; i++) {
            totalSimplePayPerShare += genius100DaySummaryStore[
                summaryPeriod100Days
            ].simplePayoutPerShare;
            totalAdvPayPerShare += genius100DaySummaryStore[
                summaryPeriod100Days
            ].advPayoutPerShare;
            summaryPeriod100Days += 1;
        }
        genius1000DaySummaryStore[period]
            .simplePayoutPerShare = totalSimplePayPerShare;
        genius1000DaySummaryStore[period]
            .advPayoutPerShare = totalAdvPayPerShare;
    }

    function getDaySummary(uint256 geniusDay)
        public
        view
        returns (GeniusDaySummaryStore memory summary)
    {
        //TODO temporary getter for tests REMOVE THIS
        summary = geniusDaySummaryStore[geniusDay];
    }

    function get10DaySummary(uint256 period)
        public
        view
        returns (Genius10DaySummaryStore memory summary)
    {
        //TODO temporary getter for tests REMOVE THIS
        summary = genius10DaySummaryStore[period];
    }

    function get100DaySummary(uint256 period)
        public
        view
        returns (Genius100DaySummaryStore memory summary)
    {
        //TODO temporary getter remove this
        summary = genius100DaySummaryStore[period];
    }

    function get1000DaySummary(uint256 period)
        public
        view
        returns (Genius1000DaySummaryStore memory summary)
    {
        //TODO temporary getter remove this
        summary = genius1000DaySummaryStore[period];
    }

    //TODO FIX usage of miner ID
    function proofOfBenevolence(uint256 tokenAmount, uint256 minerId) public {
        if (tokenAmount > 0) {
            require(
                balanceOf(msg.sender) >= tokenAmount,
                "e:insufficientbalance"
            );
            _burn(msg.sender, tokenAmount);
            _burnedSupply += tokenAmount;
        } else {
            endMiner(msg.sender, minerId, true);
        }
    }

    function endMiner(
        address owner,
        uint256 minerIndex,
        bool benevolence
    ) public {
        require(owner == msg.sender, "Unauthorized");
        Miner storage miner = _minerStore[owner][minerIndex];

        uint256 promiseEndDay = miner.startDay + miner.promiseDays;

        uint256 currentGeniusDay = _currentGeniusDay();
        require(currentGeniusDay > 0, "Too Soon");

        uint256 daysServed = promiseEndDay - miner.startDay <= currentGeniusDay
            ? promiseEndDay - miner.startDay
            : currentGeniusDay;

        /**
        Note: if a day was just summarized, then we can save on gas by NOT reading the last day/period record
        (if the last day/period is within the miner's Promise Period)
        TODO how do we know if a day was just summarized?
        */
        GeniusDaySummaryStore memory summary = _geniusDaySummaryStore[
            currentGeniusDay
        ];

        if (summary.newInflation == 0) {
            // current day has not been summarized
            _summarizeGeniusDay();
        }

        if (miner.policy && daysServed < 180) {
            revert("Advanced: Too few days");
        }

        if (miner.auctioned) {
            IAuction.Auction memory auction = _auctionHouse
                .getGeniusAuctionState(owner, minerIndex);
            if (auction.highestBid > 0) {
                revert("Auctioned");
            } else {
                // TODO implement & test
                _auctionHouse.removeAuctionFromPool(owner, minerIndex);
            }
        }
        // TODO implement & test
        uint256 minerPPS = _minerTotalPPS(
            miner.startDay,
            daysServed,
            miner.policy
        );

        // TODO Discuss: Miner PPS must have a precision of 12 decimal places.
        uint256 rewardShares = minerPPS * miner.rewardShares;

        uint256 penaltyMultiplier = _penaltyMultiplier(miner.penaltyDelta);

        uint256 penalties;

        if (daysServed < miner.promiseDays) {
            if (!miner.policy) {
                // simple
                /**
                    @notice return is in genitos (10^9)
                 */
                uint256 blackOutPeriod = _blackOutPeriod(penaltyMultiplier);
                uint256 blackOutDays = _blackOutDays(
                    miner.promiseDays,
                    blackOutPeriod
                );

                if (
                    daysServed < blackOutDays ||
                    daysServed >= miner.promiseDays - blackOutDays
                ) {
                    revert("Blackout Days");
                }

                // MIN(Rewards, Promise Days / φ / Days Served * Rewards
                penalties = _calculateSimplePenalties(
                    rewardShares,
                    miner.promiseDays,
                    daysServed
                );
            } else {
                penalties = _calculateAdvancedPenalties(
                    penaltyMultiplier,
                    miner.promiseDays,
                    daysServed,
                    rewardShares
                );
            }

            _penaltyCounter += _incPenaltyCounter();
        } else if (currentGeniusDay >= promiseEndDay + 7) {
            penalties = _lateEndPenalties(
                miner.principal,
                rewardShares,
                miner.policy,
                currentGeniusDay,
                promiseEndDay
            );
        }

        uint256 payout = _endMinerPayout(
            miner.principal,
            rewardShares,
            penalties
        );

        if (payout > 0 && !benevolence) _mint(owner, payout);

        if (miner.lemClaimDay == 0) {
            // TODO discuss: both are affected regardless of mining policy?
            _simpleShares -= rewardShares;
            _advShares -= rewardShares;
        } else {
            penalties = _penaltiesLem(
                currentGeniusDay,
                promiseEndDay,
                miner.principal,
                penalties,
                miner.policy
            );
        }

        uint256 payoutPenalties = _penaltyRedistribution(penalties);

        if (payoutPenalties > miner.principal) {
            // update shares
            _updateShareRate(payoutPenalties, miner.promiseDays);
        }
    }

    function _incPenaltyCounter() internal returns (uint256) {
        return 1;
    }

    function _minerTotalPPS(
        uint256 startDay,
        uint256 daysServed,
        bool policy
    ) internal view returns (uint256) {
        uint256 miningStopped = startDay + daysServed;

        uint256 iDay = startDay >= 1 ? startDay : 0;

        uint256 totalPPS;

        while (iDay < miningStopped) {
            uint256 index;
            // algo
            if (iDay % 1000 == 0 && iDay + 999 < miningStopped) {
                // read 1000 day summary
                index = iDay / 1000;
                Genius1000DaySummaryStore
                    memory summary = genius1000DaySummaryStore[index];
                if (policy) totalPPS += summary.advPayoutPerShare;
                else totalPPS += summary.simplePayoutPerShare;
                iDay += 1000;
            } else if (iDay % 100 == 0 && iDay + 99 < miningStopped) {
                index = iDay / 100;
                Genius100DaySummaryStore
                    memory summary = genius100DaySummaryStore[index];
                if (policy) totalPPS += summary.advPayoutPerShare;
                else totalPPS += summary.simplePayoutPerShare;
                iDay += 100;
            } else if (iDay % 10 == 0) {
                if (iDay + 9 < miningStopped) {
                    index = iDay / 10;
                    Genius10DaySummaryStore
                        memory summary = genius10DaySummaryStore[index];
                    if (policy) totalPPS += summary.advPayoutPerShare;
                    else totalPPS += summary.simplePayoutPerShare;
                    iDay += 100;
                }
            } else {
                GeniusDaySummaryStore memory summary = geniusDaySummaryStore[
                    iDay
                ];
                totalPPS += _extractPPS(iDay, summary, policy);
                iDay += 1;
            }
        }
        /**
         * @notice return must have 12 decimals of precision
         * @notice implicit 10^9 decimals assumed
         */
        return totalPPS * 1000;
    }

    function _extractPPS(
        uint256 iDay,
        GeniusDaySummaryStore memory summary,
        bool policy
    ) internal view returns (uint256) {
        if (!policy && summary.simpleShares == 0) return 0;
        if (policy && summary.advShares == 0) return 0;

        uint256 payout;

        if (!policy) {
            if (summary.advShares == 0) {
                payout = summary.newInflation;
                return payout / summary.simpleShares;
            } else {
                /**
                 * (Day Summary Inflation - Daily Incentive) * MIN(φ^-3, φ^-3 * Day Summary Simple Shares / Day Summary Advanced Shares)
                 */
                uint256 sharesRatio = (PHI_NPOW_3 * summary.simpleShares) /
                    summary.advShares;
                uint256 cap = PHI_NPOW_3 > sharesRatio
                    ? sharesRatio
                    : PHI_NPOW_3;

                uint256 totalSimplePayout = cap * (summary.newInflation);
                return totalSimplePayout / summary.simpleShares;
            }
        }

        // advanced
        uint256 daySimplePayout = _calcDaySimplePayout(iDay);
        uint256 dayAdvPayout = _calcDayAdvPayout(iDay, daySimplePayout);

        uint256 totalAdvPayout = summary.newInflation +
            summary.redistribution -
            daySimplePayout;
        return totalAdvPayout / dayAdvPayout;
    }

    function _endMinerPayout(
        uint256 principal,
        uint256 rewardShares,
        uint256 penalties
    ) internal pure returns (uint256) {
        int256 payout = int256(principal) +
            int256(rewardShares) -
            int256(penalties);

        return payout > 0 ? uint256(payout) : 0;
    }

    /**
        Miner Payout + 
        MIN(
            Miner Payout * φ^φ, 
            Miner Payout * MIN(
                                4444, 
                                CEILING(Miner Promise Days * (1+φ^-3)) - 1) / 1456) + (Miner Payout * MIN(Miner Payout, φ/10 * 10^18) / 10^18))
     */

    function _updateShareRate(uint256 payout, uint256 promiseDays)
        internal
        returns (uint256)
    {
        uint256 innerMin = (PHI * 10**18) / (10 * PHI_PRECISION);
        innerMin = payout > innerMin ? innerMin : payout;

        innerMin = (payout * innerMin) / 10**18;

        uint256 ciel = (promiseDays * (1 + PHI_NPOW_3) - 1) /
            (1456 * PHI_PRECISION);

        ciel = ((ciel + 1) - 1) * 1;

        uint256 res = ciel + innerMin;

        res = res > 4444 ? 4444 : res;

        res = payout * res;

        uint256 outterMin = (payout * PHI_POW_PHI) / PHI_PRECISION;

        outterMin = res > outterMin ? outterMin : res;

        uint256 newShareRate = payout + outterMin;

        if (newShareRate > (2**72) - 1) {
            shareRate = (2**72) - 1;
        } else if (newShareRate > shareRate) {
            shareRate = newShareRate;
        }
    }

    /**
        TODO Discuss miner penalty delta ?
        MAX(0, (global) Penalty Counter -    Miner Penalty Delta) * φ^-5 + 1
    */
    function _penaltyMultiplier(uint256 minerPenaltyDelta)
        internal
        view
        returns (uint256)
    {
        int256 max = ((int256(_penaltyCounter) - int256(minerPenaltyDelta)) *
            int256(PHI_NPOW_5)) /
            int256(PHI_PRECISION) +
            1;

        return max > 0 ? uint256(max) : 0;
    }

    /**
        Blackout Period = MAX(0.1, MIN(φ^-2, 0.1 * Penalty Multiplier / φ^3.5))
        TODO test, inline
        @notice return value is 10^9 base
    */
    function _blackOutPeriod(uint256 penaltyMultilpier)
        internal
        pure
        returns (uint256)
    {
        uint256 min = (penaltyMultilpier * PHI_PRECISION) /
            (100000000 * PHI_NPOW_35);

        min = PHI_NPOW_2 > min ? min : PHI_NPOW_2;

        return 100000000 > min ? 100000000 : min;
    }

    /**
        simple : MIN(Rewards, Promise Days / φ / Days Served * Rewards
        TODO test, inline
        @notice return value is 10^9 base
    */

    function _calculateSimplePenalties(
        uint256 rewards,
        uint256 promiseDays,
        uint256 daysServed
    ) internal pure returns (uint256) {
        uint256 min = (promiseDays * daysServed * rewards * PHI_PRECISION) /
            PHI;

        return rewards > min ? min : rewards;
    }

    /**
        advanced: Penalty Multiplier * Promise Days / φ / Days Served * Rewards
        TODO test, inline
        @notice return value is 10^9 base
    */

    function _calculateAdvancedPenalties(
        uint256 penaltyMultplier,
        uint256 promiseDays,
        uint256 daysServed,
        uint256 rewards
    ) internal pure returns (uint256) {
        return
            (penaltyMultplier *
                promiseDays *
                rewards *
                daysServed *
                PHI_PRECISION) / PHI;
    }

    /**
        TODO test, inline
        payout: miner principal + reward shares
        miner late fee:
            If Miner Policy == Simple: MIN(Payout, CEILING(Payout * φ / 7 / 100, 1))
            If Miner Policy == Advanced: MIN(Payout, CEILING(Payout * φ^2 / 7 / 100, 1))
        penalties: MIN(Payout, MAX(0, Genius Day - End Day - 7) *    Miner Daily Late Fee)
    */

    function _lateEndPenalties(
        uint256 principal,
        uint256 rewardShares,
        bool policy,
        uint256 currentDay,
        uint256 promiseEndDay
    ) internal pure returns (uint256) {
        uint256 minerLateFee;

        if (!policy) {
            // ciel -> ((a + m - 1) / m) * m
            uint256 ciel = ((principal * PHI * 100) / (7 * PHI_PRECISION));
            ciel = ((ciel + 1) - 1) * 1;
            minerLateFee = principal > ciel ? ciel : principal;
        } else {
            uint256 ciel = ((principal * PHI_POW_2 * 100) /
                (7 * PHI_PRECISION));
            ciel = ((ciel + 1) - 1) * 1;
            minerLateFee = principal > ciel ? ciel : principal;
        }

        int256 max = int256((currentDay - promiseEndDay - 7));

        uint256 m = max > 0 ? uint256(max) * minerLateFee : 0;

        return principal > m ? m : principal;
    }

    /**
        TODO test, inline    
        Blackout Days = MAX(0, FLOOR(Promise Days * Blackout Period, 1) - 1)
    */
    function _blackOutDays(uint256 promiseDays, uint256 blackOutPeriod)
        internal
        pure
        returns (uint256)
    {
        int256 max = int256(promiseDays * blackOutPeriod) - 1;

        return max > 0 ? uint256(max) : 0;
    }

    /**
        TODO test, inlines
        late days: Genius Day - Promise End Day - 7
        Penalties = Penalties minus Late Days * ...
        If Miner Policy == Simple: MIN(Miner Principal, CEILING(Miner Principal * φ / 7 / 100, 1))
        If Miner Policy == Advanced: MIN(Miner Principal, CEILING(Miner Principal * φ^2 / 7 / 100, 1))
    */

    function _penaltiesLem(
        uint256 geniusDay,
        uint256 promiseEndDay,
        uint256 principal,
        uint256 penalties,
        bool policy
    ) internal pure returns (uint256) {
        uint256 lateDays = geniusDay - promiseEndDay - 7;
        uint256 min;

        if (!policy) {
            uint256 ciel = (principal * PHI * 100) / (7 * PHI_PRECISION);
            ciel = ((ciel + 1) - 1) * 1;
            min = ciel > principal ? principal : ciel;
        } else {
            uint256 ciel = (principal * PHI_POW_2 * 100) / (7 * PHI_PRECISION);
            ciel = ((ciel + 1) - 1) * 1;
            min = ciel > principal ? principal : ciel;
        }
        return penalties - (lateDays * min);
    }

    function proofOfExodus() public {
        uint256 balance = balanceOf(msg.sender);
        if (balance > 0) {
            _burn(msg.sender, balance);
            _burnedSupply += balance;
        }

        for (uint256 i = 0; i < minerStore[msg.sender].length; i++) {
            minerStore[msg.sender][i].exodus = true;
        }
    }

    /**
     *
     */
    function hexodus() public {}

    /**
     * @return rewardShares (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / shareRate
     */
    function _calculateRewardShares(
        uint256 _geniPrincipal,
        uint256 _promiseDays
    ) internal pure returns (uint256 rewardShares) {
        rewardShares =
            ((_geniPrincipal +
                _promiseDayBonus(_geniPrincipal, _promiseDays) +
                _genitoSizeBonus(_geniPrincipal)) * GENIUS_PRECISION) /
            (SHARE_RATE);
    }

    /**
        @notice MIN(GENI * φ^φ, GENI * (Promise Days - 1) / 1456)
     */
    function _promiseDayBonus(uint256 _geniPrincipal, uint256 _promiseDays)
        internal
        pure
        returns (uint256 cappedPromiseDayBonus)
    {
        uint256 genitosPHI = (_geniPrincipal * PHI_POW_PHI) / (PHI_PRECISION);

        uint256 genitosDays = (_geniPrincipal * (_promiseDays - 1)) / (1456);

        cappedPromiseDayBonus = genitosPHI <= genitosDays
            ? genitosPHI
            : genitosDays;
    }

    /**
        @notice GENI * MIN(GENI, φ/10 * 10^18) / 10^18
     */
    function _genitoSizeBonus(uint256 _genitoPrincipal)
        internal
        pure
        returns (uint256 cappedSizeBonus)
    {
        uint256 phiMath = (PHI / 10) * (10**18);
        uint256 genitosPhi = _genitoPrincipal * PHI_PRECISION;
        cappedSizeBonus = genitosPhi <= phiMath ? genitosPhi : phiMath;
        cappedSizeBonus =
            (_genitoPrincipal * cappedSizeBonus) /
            (10**18) /
            PHI_PRECISION;
    }

    /**
     * @dev Initiates a new genius miner
     * @param _geniPrincipal amount of GENI allocated to this miner
     * @param _miningPolicy 0 = simple, 1 = advanced
     * @param _promiseDays amount of time pledged to mine
     */
    function newGeniusMiner(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays
    ) public {
        require(_geniPrincipal > 0, "Not Enough GENI");
        require(_promiseDays <= 4444 && _promiseDays > 0, "Max Promise Days");

        if (_miningPolicy && _promiseDays < 90) revert("Too Few Days");

        // this would be considered genius day 3
        _summarizeGeniusDay();

        uint256 rewardShares = _calculateRewardShares(
            _geniPrincipal,
            _promiseDays
        );

        uint256 start = _currentGeniusDay() + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: _miningPolicy,
            principal: _geniPrincipal,
            promiseDays: _promiseDays,
            startDay: start,
            shareRate: shareRate, // do we need this?
            penaltyDelta: _penaltyCounter,
            rewardShares: rewardShares,
            auctioned: false,
            exodus: false
        });

        _minerStore[msg.sender].push(miner);

        _burn(msg.sender, _geniPrincipal);

        _burnedSupply += _geniPrincipal;

        emit NewGeniusMiner(msg.sender, _geniPrincipal);
    }

    function _geniusBonusMultiplier(uint256 periodStart)
        public
        pure
        returns (uint256 multiplier)
    {
        /**
            @notice Next Multiplier = FLOOR(1000 / (29.5 / (29.5 - MIN(FLOOR((Period Start - 1) / 4, 1) * 4, 29))), 0.1)
            @dev solidity does floor math implicitly, so this should simplify to...

            1000 / (29.5 / (29.5 - MIN((Period start - 1) / 4 * 4, 29))
         */
        uint256 p = (periodStart - 1) * 10 <= 290
            ? (periodStart - 1) * 10
            : 290;

        // this should work as the 29.5 x 10 = 295 cancels out (?)
        multiplier =
            ((10000 * GENIUS_PRECISION) * (295 - p)) /
            (295 * GENIUS_PRECISION);
    }

    // TODO Accounting?
    function claimLostMintBonus() external {
        require(msg.sender == _originAddressPrivileged, "Unauthorized");
        require(_currentGeniusDay() > 33, "Too Soon");
        _mint(_originAddress, oaLegacyGeniusMintableBalance);
    }

    /**
        @notice this is an internal helper function to update the current mint summary
    */
    function _updateMintSummary(
        uint256 _currentDay,
        uint256 _legacyGenius,
        uint256 _mintedGenius
    ) internal returns (uint256) {
        MintSummary storage summary = mintSummary;

        // check max burnable out of bounds condition
        uint256 legacyGenius = _legacyGenius;
        uint256 mintedGenius = _mintedGenius;
        if (_legacyGenius + summary.actualBurned > summary.maxBurnableLegacy) {
            // threshold exceeded, take the difference and set the above values
            legacyGenius =
                _legacyGenius +
                summary.actualBurned -
                summary.maxBurnableLegacy;
            mintedGenius = legacyGenius / GENIUS_PRECISION;
        }

        if (
            (summary.periodStart <= _currentDay &&
                _currentDay <= summary.periodEnd) || summary.periodEnd == 0
        ) {
            // TODO what else should be done here?
            summary.actualBurned += legacyGenius;
            return mintedGenius * summary.bonusMultiplier;
        }

        // after day 33, we are done with the logic below.
        if (_currentDay >= 33) {
            summary.periodEnd = 0;
            summary.bonusMultiplier = 169;
            return 169 * mintedGenius;
        }
        // at this point, the current day falls outside of the current periods range, so the mint summary store must be updated.
        uint256 nextMultiplier = _geniusBonusMultiplier(
            summary.periodStart + 4
        );
        /**
            @notice bonusLostForever = oaMintableBalance for this period
            @dev bonusLostForever = Bonus Multiplier - Next Multiplier) * (Max Burnable - Actual Burned) / 10^9
         */
        uint256 bonusLostForever = ((summary.bonusMultiplier - nextMultiplier) *
            (summary.maxBurnableLegacy - summary.actualBurned)) /
            (GENIUS_PRECISION * 10);

        oaLegacyGeniusMintableBalance += bonusLostForever;

        /**
            @notice emit record of old summary
        */
        emit MintSummaryRecord(mintSummary, bonusLostForever);

        /**
         *@dev construct new summary and set it to the current mint summary and update values
         */
        mintSummary = MintSummary({
            periodStart: summary.periodEnd + 1,
            periodEnd: summary.periodEnd + 4,
            maxBurnableLegacy: summary.maxBurnableLegacy - summary.actualBurned,
            bonusMultiplier: nextMultiplier,
            actualBurned: legacyGenius,
            bonusLostForever: bonusLostForever
        });

        return mintedGenius * nextMultiplier;
    }

    /**
     * @notice public facing - returns a users miners
     */
    function getGeniusMiners(address owner)
        external
        view
        returns (Miner[] memory)
    {
        return _minerStore[owner];
    }

    /**
     * @notice public facing - returns a miner by index
     */
    function getGeniusMiner(address owner, uint256 index)
        external
        view
        returns (Miner memory)
    {
        return _minerStore[owner][index];
    }

    /**
        @dev creates a new genius miner with legacy tokens
     */
    function mintGeniusMiner(uint256 _legacyGeni, uint256 _promiseDays) public {
        require(_promiseDays >= 90, "Not enough promise days");
        require(_legacyGeni > 0, "Not enough legacy Genius");
        /**
            effects:
                * The Burned Supply is increased by the Legacy Tokens to Burn amount multiplied by the Mint Bonus Multiplier.
                * The Miner Data Structure is appended to the Miner Store list.
         */
        _summarizeGeniusDay();

        uint256 geniusDay = _currentGeniusDay();

        // Truncate legacy genius (10^18 p) to genius (10^9 p)
        uint256 geniusPrincipal = _legacyGeni / GENIUS_PRECISION;

        uint256 geniusTotal = _updateMintSummary(
            geniusDay,
            _legacyGeni,
            geniusPrincipal
        );

        uint256 rewardShares = _calculateRewardShares(
            geniusPrincipal,
            _promiseDays
        );

        uint256 start = geniusDay + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: geniusTotal / 10,
            promiseDays: _promiseDays,
            startDay: start,
            shareRate: shareRate, // do we need this?
            penaltyDelta: _penaltyCounter,
            rewardShares: rewardShares,
            auctioned: false,
            exodus: false
        });

        _minerStore[msg.sender].push(miner);

        legacyGeni.transferFrom(msg.sender, address(0), _legacyGeni);

        // TODO: check if this is correct for this for mint miner func
        _burnedSupply += geniusPrincipal;

        emit NewGeniusMiner(msg.sender, geniusPrincipal);
    }


    //Release shares function
    function releaseShares(address minerAddress, uint256 minerId) public {
        //Will not execute if Genius day is before Miner Promise End Day
        uint256 localCurrentGeniusDay = _currentGeniusDay();
        require(_minerStore[minerAddress][minerId].startDay + _minerStore[minerAddress][minerId].promiseDays <= localCurrentGeniusDay, "Genius Day is before Miner Promise End Day");
        //Will not run if LEM Claim Day is set
        require(_minerStore[minerAddress][minerId].lemClaimDay != 0);

        //checking if/policy is true == advanced, if false then simple
        if (!_minerStore[minerAddress][minerId].policy) {
            //policy is Simple
            //setting global simple totals
            /**
            //Remove Below
            //simplePrincipal -= _minerStore[msg.sender][minerID].principal;
            //simplePrincipalNext -= _minerStore[msg.sender][minerID].principal;
            //simpleSharesNext -= _minerStore[msg.sender][minerID].rewardShares;
            //End Remove
            */
            //Keep Below
            _simpleShares -= _minerStore[minerAddress][minerId].rewardShares;
            //End Keep
        }

        if (_minerStore[minerAddress][minerId].policy) {
            //policy is Advanced
            //setting global advanced totals
            /**
            //Remove Below
            advancedPrincipal -= _minerStore[msg.sender][minerID].principal;
            advancedPrincipalNext -= _minerStore[msg.sender][minerID].principal;
            // TODO we now need to calculate rewardShares here
            // advancedSharesNext -= _minerStore[msg.sender][minerID].rewardShares;
            //End Remove
            */
            //Keep Below
            _advShares -= _minerStore[minerAddress][minerId].rewardShares;
            //End Keep
        }
        // global share totals adjustments
        // TODO we now need to calculate rewardShares here
        // sharesTotal -= _minerStore[msg.sender][minerID].rewardShares;
        // sharesTotalNext -= _minerStore[msg.sender][minerID].rewardShares;

        //"calculateMinerFinalRewards" is a placeholder function
        //Supposed to be "saved" unsure what is being referenced here
        uint256 minerFinalRewards = calculateMinerFinalRewards(
            minerAddress,
            minerId
        );
        //Caculate Payout
        uint256 payout = _minerStore[minerAddress][minerId].principal + minerFinalRewards;
        uint256 minerDailyLateFee;
        uint256 principal = _minerStore[minerAddress][minerId].principal;
        //Calculating miner daily late fees
        if (!_minerStore[minerAddress][minerId].policy) {
            //simple miner
            //minerDailyLateFee = min(payout, ceiling(payout * PHI / 7 / 100, 1));
            uint256 ceil = (((principal * PHI / 7 / 100) + 1 - 1) / 1) * 1;
            uint256 smaller = ceil <= principal ? ceil : principal;
            minerDailyLateFee = smaller;
            //remove if above is okay
            //minerDailyLateFee = returnSmaller(payout, ceil((payout * PHI) / 7 / 100, 1));
        }
        if (_minerStore[minerAddress][minerId].policy) {
            //advanced miner
            // minerDailyLateFee = min(payout, ceiling(payout * PHI_POW_2 / 7 / 100, 1));

            uint256 ceil = (((principal * PHI_POW_2 / 7 / 100) + 1 - 1) / 1) * 1;
            uint256 smaller = ceil <= principal ? ceil : principal;
            //Remove if above is ok
            //minerDailyLateFee = returnSmaller(payout, ceil((payout * PHI_POW_2) / 7 / 100, 1));
            minerDailyLateFee = smaller;
        }

        // calculating and setting Miner LEM Rewards Claimed
        /* TODO lemRewardsClaimed needs to be calculated directly
        TODO force shutdown day can also be calculated directly now in the force shutdown function */
        //Remove next line if below calculations are correct
        //_minerStore[msg.sender][minerID].lemRewardsClaimed = returnSmaller(payout, returnBigger(0, localCurrentGeniusDay - _minerStore[msg.sender][minerID].promiseEndDay - 6) * minerDailyLateFee);

        uint256 lemRewardsClaimed;
        //minerPED is miner Promise End Day
        uint256 minerPED = 0 >= (localCurrentGeniusDay - (_minerStore[minerAddress][minerId].startDay + _minerStore[minerAddress][minerId].promiseDays) - 7) * minerDailyLateFee ? 0 : (localCurrentGeniusDay - (_minerStore[minerAddress][minerId].startDay + _minerStore[minerAddress][minerId].promiseDays) - 7) * minerDailyLateFee;

        //Can remove if above line is okay
        //uint256 minerPED = (_minerStore[minerAddress][minerId].startDay + _minerStore[minerAddress][minerId].promiseDays + 7) * minerDailyLateFee;
        uint256 max1 = 0 >= minerPED ? 0 : principal;
        lemRewardsClaimed =  payout <= max1 ? principal : max1;
        //Calculating and setting the Miner Force Shutdown Day

        //Remove?
        //_minerStore[minerAddress][minerId].forceShutdownDay = payout / minerDailyLateFee + 1;


        //Setting Miner LEM Claim day to the current genius day
        _minerStore[minerAddress][minerId].lemClaimDay = localCurrentGeniusDay;

        /**
        @notice @dev Jose this will not run at the moment, need to get this integrated, the "getGeniusAuction" isn't "defined"
                     Moving on to tests because I can't fix this until you see it
         */
       IAuction.Auction memory localAuction = _auctionHouse.getGeniusAuctionInfo(minerAddress, minerId);

        //checking if miner is under auction and removing from Auction Pool if zero bids
        //removeMinerFromAuctionPool is a dummy function at the moment, what does this actually involve?
        /**
            @dev @notice Commented out 614 because it won't compile if not, can't run tests, same with 607
         */
        if (_minerStore[minerAddress][minerId].auctioned && localAuction.firstBid != 0) {
            removeMinerFromAuctionPool(minerAddress, minerId);
        }
        //Sending executor LEM rewards and emitting lemClaimRewards event
        ERC20(address(this)).transfer(msg.sender, lemRewardsClaimed);
        emit LemRewardsClaimEvent(msg.sender, lemRewardsClaimed);

    }

    // TODO make inline

    // function returnSmaller(uint256 one, uint256 two) public returns (uint256) {
    //     uint256 valueToReturn = one <= two ? one : two;
    //     return valueToReturn;
    // }

    // function returnBigger(uint256 one, uint256 two) public returns (uint256) {
    //     uint256 valueToReturn = one >= two ? one : two;
    //     return valueToReturn;
    // }

    // function ceil(uint256 a, uint256 m) public returns (uint256) {
    //     return ((a + m - 1) / m) * m;
    // }

    // function floor(uint256 a, uint256 m) public returns (uint256) {
    //     return ((a - m + 1) / m) * m;
    // }


    //to need to calculate
    function penaltyDistribution(uint256 amountToDistribute)
        public
        returns (uint256)
    {
        uint256 earnedPenalties;
        return earnedPenalties;
    }


    //Begin shutdownMiner function
    // TODO cache _minerStore[msg.sender][minerID] in memory
    function shutdownMiner(address minerAddress, uint256 minerId) public {
        //Setting local current genius day because I need it to run gating statements
        uint256 localCurrentGeniusDay = _currentGeniusDay();
        //Make sure current genius day is greater than forceShutdownDay but also not zero, if zero (default) this first requirement doesn't run
        //Making sure that if the current genius day isn't greater than miner PED + 268 for advanced or miner PED + 433 for simple for function to run
        require(
            (_minerStore[minerAddress][minerId].policy && localCurrentGeniusDay >= _minerStore[minerAddress][minerId].startDay + _minerStore[minerAddress][minerId].promiseDays + 268) ||
            (!_minerStore[minerAddress][minerId].policy && localCurrentGeniusDay >= _minerStore[minerAddress][minerId].startDay + _minerStore[minerAddress][minerId].promiseDays + 433)
        );

        //setting local variables for use later
        uint256 minerFinalRewards = calculateMinerFinalRewards(
            minerAddress,
            minerId
        );
        //can delete payout if not needed
        //uint256 payout = _minerStore[minerAddress][minerId].principal + minerFinalRewards;
        uint256 minerDailyLateFee;
        //uint256 principal = _minerStore[minerAddress][minerId].principal;

        uint256 smaller;
        uint256 ceil;

        if (!_minerStore[minerAddress][minerId].policy) {
            //simple miner
            //minerDailyLateFee = min(payout, ceiling(payout * PHI / 7 / 100, 1));
            ceil = (((_minerStore[minerAddress][minerId].principal * PHI / 7 / 100) + 1 - 1) / 1) * 1;
            smaller = ceil <= _minerStore[minerAddress][minerId].principal ? ceil : _minerStore[minerAddress][minerId].principal;
            minerDailyLateFee = smaller;
            //remove if above is okay
            //minerDailyLateFee = returnSmaller(payout, ceil((payout * PHI) / 7 / 100, 1));
        }
        if (_minerStore[minerAddress][minerId].policy) {
            //advanced miner
            // minerDailyLateFee = min(payout, ceiling(payout * PHI_POW_2 / 7 / 100, 1));

            ceil = (((_minerStore[minerAddress][minerId].principal * PHI_POW_2 / 7 / 100) + 1 - 1) / 1) * 1;
            smaller = ceil <= _minerStore[minerAddress][minerId].principal ? ceil : _minerStore[minerAddress][minerId].principal;
            //Remove if above is ok
            //minerDailyLateFee = returnSmaller(payout, ceil((payout * PHI_POW_2) / 7 / 100, 1));
            minerDailyLateFee = smaller;
        }

        // calculating and setting Miner LEM Rewards Claimed
        /* TODO lemRewardsClaimed needs to be calculated directly
        TODO force shutdown day can also be calculated directly now in the force shutdown function */
        //Remove next line if below calculations are correct
        //_minerStore[msg.sender][minerID].lemRewardsClaimed = returnSmaller(payout, returnBigger(0, localCurrentGeniusDay - _minerStore[msg.sender][minerID].promiseEndDay - 6) * minerDailyLateFee);

        uint256 lemRewardsClaimed;
        uint256 minerPED = 0 >= (localCurrentGeniusDay - (_minerStore[minerAddress][minerId].startDay + _minerStore[minerAddress][minerId].promiseDays) - 7) * minerDailyLateFee ? 0 : (localCurrentGeniusDay - (_minerStore[minerAddress][minerId].startDay + _minerStore[minerAddress][minerId].promiseDays) - 7) * minerDailyLateFee;
        uint256 max1 = 0 >= minerPED ? 0 : _minerStore[minerAddress][minerId].principal;
        lemRewardsClaimed =  _minerStore[minerAddress][minerId].principal <= max1 ? _minerStore[minerAddress][minerId].principal : max1;


        //setting up Remaining Late Fees var
        uint256 remainingLateFees;
        //setting up executor rewards
        uint256 executorRewards;

        //calculate remaining late fees
        remainingLateFees = _minerStore[minerAddress][minerId].principal + minerFinalRewards - lemRewardsClaimed;

        //Robert please confirm these are still needed (under "Set Globals" in the lucid chart for Shutdown miner)
        if(!_minerStore[minerAddress][minerId].policy){ //simple
            _simpleShares -= _minerStore[minerAddress][minerId].rewardShares;
        }
        if(!_minerStore[minerAddress][minerId].policy){ //advanced
            _advShares -= _minerStore[minerAddress][minerId].rewardShares;
        }
        /**
            @notice minerEndDay no longer exists in struct
            Can be deleted and no replacement implemented if we are no longer using this data point @RobertGenito
            //_minerStore[minerAddress][minerId].minerEndDay = localCurrentGeniusDay;
         */


        //setting executor rewards to remaining late fees
        executorRewards = remainingLateFees * PHI_NPOW_3 / PHI_PRECISION;

        //sending reward to executor of the call and emitting event
        ERC20(address(this)).transfer(msg.sender, executorRewards);
        emit ShutdownExecutorReward(minerId, msg.sender, executorRewards);

        //distributing remainder via penalty distribution function placeholder for now
        penaltyDistribution(remainingLateFees - executorRewards);

    }


    function calculateMinerFinalRewards(address minerAddress, uint256 minerId)
        public 
        view
        returns (uint256 MFR)
    {
        //placeholder calculations until MFR specs are added
        MFR = _minerStore[minerAddress][minerId].principal * 2;
    }


    function removeMinerFromAuctionPool(address minerAddress, uint256 minerId)
        public
    {}
}