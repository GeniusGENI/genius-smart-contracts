// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./Utilities.sol";

import "./libs/QuadMath.sol";

contract Genius is ERC20, Utilities {
    using QuadMath for bytes16;

    constructor(
        address _oaGrantor,
        address _oaBeneficiary,
        address _legacyGeni
    ) ERC20("Genius", "GENI") {
        legacyGeni = IERC20(_legacyGeni);
        oaGrantor = _oaGrantor;
        oaBeneficiary = _oaBeneficiary;
        _mint(address(this), 240000000000000000000);
    }

    function decimals() public pure override returns (uint8) {
        return 9;
    }

    function changeOaBeneficiary(address _oaBeneficiary) external {
        require(msg.sender == oaGrantor, "Unathorized");
        oaBeneficiary = _oaBeneficiary;
    }

    function changeOaGrantor(address oaBeneficiaryPrivaleged) external {
        require(msg.sender == oaGrantor, "Unathorized");
        oaGrantor = oaBeneficiaryPrivaleged;
    }

    /**
     * @notice public facing, shielded. Only OA can set the auction.
     * @notice auction house must be set before auction functions are operable
     */
    function setTreasuryContract(address _treasury) external {
        require(msg.sender == oaGrantor, "Unauthorized");
        treasuryAddress = _treasury;
    }

    /**
     * @notice public facing, shielded. Only OA can set the auction.
     * @notice auction house must be set before auction functions are operable
     */
    function setAuctionContract(address _auction) external {
        require(msg.sender == oaGrantor, "Unauthorized");
        auctionAddress = _auction;
        auctionHouse = IGeniusAuction(_auction);
    }

    function handleNewAuction(address owner, uint256 index) external {
        minerStore[owner][index].auctioned = true;
    }

    function handleAuctionOutBid(address owner, uint256 amount) external {
        require(msg.sender == auctionAddress, "Unauthorized");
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
        require(msg.sender == auctionAddress, "Unauthorized");

        Miner storage miner = minerStore[prevOwner][minerIndex];
        miner.auctioned = false;
        minerStore[newOwner].push(miner);
        miner.startDay = 0;
        oaMintableBalanace += oaAmount;
        penaltyCounter += penaltyAmount;
        burnedSupply = burnedSupply + burnAmount - sellerAmount;

        // incPenaltyCounter(burnAmount); TODO Jose, heads up, transfer of ownership does not change penalty counter, the very first bid on an auction is what changes the counter.

        _mint(prevOwner, sellerAmount);
    }

    /**
     * @dev helper for the current day number since launch time
     * @return Current day number (zero-based)
     */
    function getCurrentGeniusDay() external view returns (uint256) {
        return _currentGeniusDay();
    }

    // TODO REMOVE TEST LOGIC FOR PRODUCTION
    function _currentGeniusDay() internal view returns (uint256) {
        if (BETA_MODE) {
            return (block.timestamp - LAUNCH_TIMESTAMP) / 2 minutes;
        } else {
            return (block.timestamp - LAUNCH_TIMESTAMP) / 1 days;
        }
    }

    function _reservedSupply() public view returns (uint256) {
        return totalSupply() + burnedSupply;
    }

    function _dailyShareRateInc(uint256 geniusDay)
        internal
        pure
        returns (uint256)
    {
        // We divide by 10**12 at the end because PHI is at 21 precision, 21 - 12 = 9 decimals for the share rate.
        return (PHI * (geniusDay / 360 + 1)) / 1000000000000;
    }

    function _penaltyRedistribution(uint256 amount)
        internal
        returns (uint256 earnedPenalties)
    {
        earnedPenalties = (amount * PHI_PRECISION) / PHI;
        dailyPenalties += earnedPenalties;
        uint256 amountToBurn = (amount * PHI_NPOW_3) / PHI_PRECISION;
        dailyPenalties += earnedPenalties;
        uint256 totalAmountSub = earnedPenalties + amountToBurn;
        if (amount > totalAmountSub)
            _mint(oaBeneficiary, amount - totalAmountSub);
        burnedSupply -= (amount - earnedPenalties - amountToBurn);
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

        claimed[destination] = true;

        if (_currentGeniusDay() <= 720 || destination == msg.sender) {
            ERC20(address(this)).transfer(destination, amount);
            uint256 p = packClaim(destination, amount);
            emit ClaimPacked(p);
            //emit Claim(destination, amount);
            return;
        }

        ERC20(address(this)).transfer(msg.sender, 100000000000);
        ERC20(address(this)).transfer(destination, amount - 100000000000);

        (uint256 p1, uint256 p2) = packClaimPost720(
            msg.sender,
            destination,
            amount
        );
        emit ClaimPost720Packed(p1, p2);
        //emit ClaimPost720(msg.sender, destination, amount);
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
            !claimed[destination] &&
            MerkleProof.verify(merkleProof, MERKLE_ROOT, node);
    }

    /**
     * @dev Summarize any prior individual day that has not already been summarized.
     * @return currentGeniusDay current Genius Day
     */
    // TODO daily penalties are a calculated value depending on the miner.
    function _summarizeGeniusDay(uint256 _summarizeLimit)
        internal
        returns (uint256 currentGeniusDay)
    {
        // THIS SHOULD BE INTERNAL, PUBLIC FOR TESTING
        currentGeniusDay = _currentGeniusDay();
        uint256 localGeniusDay = geniusDay; // we keep track of this to save gas

        if (currentGeniusDay > localGeniusDay) {
            uint256 iterCount;
            if (
                _summarizeLimit == 0 ||
                (_summarizeLimit + localGeniusDay) >= currentGeniusDay
            ) {
                iterCount = currentGeniusDay - localGeniusDay;
            } else {
                iterCount = _summarizeLimit;
            }

            uint256 localBurnedSupply = burnedSupply;
            uint256 shareRateInc;
            uint256 summaryReward;

            for (uint256 i = 0; i < iterCount; i++) {
                if (localGeniusDay > 0) {
                    if (advSharesNext != 0) {
                        advShares += advSharesNext;
                        advSharesNext = 0;
                    }
                    if (simpleSharesNext != 0) {
                        simpleShares += simpleSharesNext;
                        simpleSharesNext = 0;
                    }

                    if (localGeniusDay % 1000 == 0) {
                        summaryReward = 40000000000000;
                    } else if (localGeniusDay % 100 == 0) {
                        summaryReward = 30000000000000;
                    } else if (localGeniusDay % 10 == 0) {
                        summaryReward = 20000000000000;
                    } else {
                        summaryReward = 10000000000000;
                    }

                    uint256 newInflation = (((totalSupply() +
                        localBurnedSupply) * GENIUS_RATIO) / PHI_PRECISION) -
                        summaryReward;
                    localBurnedSupply += newInflation;

                    GeniusDaySummaryStore
                        memory geniusDaySummary = GeniusDaySummaryStore({
                            newInflation: newInflation,
                            redistribution: dailyPenalties,
                            simpleShares: simpleShares,
                            advShares: advShares
                        });

                    geniusDaySummaryStore[localGeniusDay] = geniusDaySummary;

                    if (dailyPenalties != 0) {
                        dailyPenalties = 0; // NEED TO DECIDE IF WE DO THIS HERE OR AT OUTSIDE OF LOOP
                    }

                    if (i % 90 == 0) {
                        penaltyCounter =
                            (penaltyCounter * PHI_NPOW_1) /
                            PHI_PRECISION; // TODO need to confirm this
                    }
                }

                _mint(msg.sender, 10000000000000);
                shareRateInc += _dailyShareRateInc(localGeniusDay);
                // summaryRewardAmount = 0;
                localGeniusDay++; // we increment this instead of global to save gas
            }
            _mint(msg.sender, 10000000000000 * iterCount);
            shareRate += shareRateInc; // now we store everything
            burnedSupply = localBurnedSupply;
            geniusDay += iterCount;
            return currentGeniusDay;
        } else {
            return currentGeniusDay;
        }
    }

    function makeGeniusDaySummary(uint256 _summarizeLimit) public {
        _summarizeGeniusDay(_summarizeLimit);
    }

    function makeGenius10DaySummary(uint256 periodsMax) public {
        _summarize10Days(periodsMax);
    }

    function makeGenius100DaySummary(uint256 periodsMax) public {
        _summarize100Days(periodsMax);
    }

    function makeGenius1000DaySummary(uint256 periodsMax) public {
        _summarize1000Days(periodsMax);
    }

    /**
     *
     */
    function _summarize10Days(uint256 periodsMax) internal {
        require(geniusDay > 9, "geniusDay is less than 10");
        uint256 geniusPeriod = geniusDay / 10;

        require(
            geniusPeriod > last10DayPeriod,
            "most recent available period summarized"
        );

        uint256 leftPeriods = geniusPeriod - last10DayPeriod;

        uint256 daySimplePayout;
        uint256 dayAdvPayout;
        uint256 daySimplePayPerShare;
        uint256 dayAdvPayPerShare;

        uint256 totalInflation;
        uint256 totalRedistribution;
        uint256 totalSimplePayPerShare;
        uint256 totalAdvPayPerShare;

        Genius10DaySummaryStore memory store;

        uint256 iterCount = leftPeriods <= periodsMax
            ? leftPeriods
            : periodsMax;

        //uint256 iterCount;

        if (periodsMax == 0 || periodsMax >= leftPeriods) {
            iterCount = leftPeriods;
        } else {
            iterCount = periodsMax;
        }

        uint256 startDay;
        for (
            uint256 i = last10DayPeriod;
            i < last10DayPeriod + iterCount;
            i++
        ) {
            startDay = i * 10;
            for (uint256 j = startDay; j < (startDay + 10); j++) {
                if (startDay > 0) {
                    require(
                        geniusDaySummaryStore[j].newInflation > 0,
                        "previous daily summaries not completed"
                    );
                }
                daySimplePayout = _calcDaySimplePayout(j);
                dayAdvPayout = _calcDayAdvPayout(j, daySimplePayout);
                if (daySimplePayout == 0) {
                    daySimplePayPerShare = 0;
                } else {
                    daySimplePayPerShare =
                        (daySimplePayout * (10**3)) /
                        (geniusDaySummaryStore[j].simpleShares /
                            (1000000000 * (10**3)));
                    (daySimplePayout * (1000)) /
                        (geniusDaySummaryStore[j].simpleShares / 1000000000000);
                }
                if (dayAdvPayout == 0) {
                    dayAdvPayPerShare = 0;
                } else {
                    dayAdvPayPerShare =
                        (dayAdvPayout * (1000)) /
                        (geniusDaySummaryStore[j].advShares / 1000000000000);
                }

                totalInflation += geniusDaySummaryStore[j].newInflation;
                totalRedistribution += geniusDaySummaryStore[j].redistribution;
                totalSimplePayPerShare += daySimplePayPerShare;
                totalAdvPayPerShare += dayAdvPayPerShare;
            }
            store.totalInflation = totalInflation;
            store.redistribution = totalRedistribution;
            store.simplePayoutPerShare = totalSimplePayPerShare;
            store.advPayoutPerShare = totalAdvPayPerShare;

            totalInflation = 0;
            totalRedistribution = 0;
            totalSimplePayPerShare = 0;
            totalAdvPayPerShare = 0;

            genius10DaySummaryStore[i] = store;
        }
        _mint(msg.sender, 10000000000000 * iterCount);
        last10DayPeriod += iterCount;
    }

    /**
     *
     */
    function _calcDaySimplePayout(uint256 geniusDay)
        internal
        view
        returns (uint256 daySimplePayout)
    {
        GeniusDaySummaryStore memory daySummary = geniusDaySummaryStore[
            geniusDay
        ];

        if (daySummary.simpleShares == 0) {
            daySimplePayout = 0;
        } else if (daySummary.advShares == 0) {
            daySimplePayout = daySummary.newInflation;
        } else {
            uint256 shareMath = (PHI_NPOW_3 * daySummary.simpleShares) /
                daySummary.advShares;

            uint256 multiplier = PHI_NPOW_3 <= shareMath
                ? PHI_NPOW_3
                : shareMath;

            daySimplePayout =
                (daySummary.newInflation * multiplier) /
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
    function _summarize100Days(uint256 periodsMax) internal {
        require(geniusDay > 99, "geniusDay is under 100");
        uint256 period = geniusDay / 100;

        require(period > last100DayPeriod, "most recent 100 period summarized");
        uint256 leftPeriods = period - last100DayPeriod;

        uint256 startPeriod;
        uint256 totalSimplePayPerShare;
        uint256 totalAdvPayPerShare;
        uint256 iterCount;

        if (periodsMax == 0 || periodsMax >= leftPeriods) {
            iterCount = leftPeriods;
        } else {
            iterCount = periodsMax;
        }

        require(
            last10DayPeriod >= (last100DayPeriod + iterCount) * 10,
            "previous 10 day summaries not completed"
        );

        for (
            uint256 i = last100DayPeriod;
            i < (last100DayPeriod + iterCount);
            i++
        ) {
            startPeriod = i * 10;
            for (uint256 j = startPeriod; j < (startPeriod + 10); j++) {
                totalSimplePayPerShare += genius10DaySummaryStore[j]
                    .simplePayoutPerShare;
                totalAdvPayPerShare += genius10DaySummaryStore[j]
                    .advPayoutPerShare;
            }
            genius100DaySummaryStore[i]
                .simplePayoutPerShare = totalSimplePayPerShare;
            genius100DaySummaryStore[i].advPayoutPerShare = totalAdvPayPerShare;
            totalSimplePayPerShare = 0;
            totalAdvPayPerShare = 0;
        }
        _mint(msg.sender, 10000000000000 * iterCount);
        last100DayPeriod += iterCount;
    }

    /**
     *
     */
    function _summarize1000Days(uint256 periodsMax) internal {
        require(geniusDay > 999, "geniusDay is under 1000");
        uint256 period = geniusDay / 1000;

        require(
            last1000DayPeriod < period,
            "most recent 1000 period summarized"
        );
        uint256 leftPeriods = period - last1000DayPeriod;

        uint256 startPeriod;
        uint256 totalSimplePayPerShare;
        uint256 totalAdvPayPerShare;
        uint256 iterCount;

        if (periodsMax == 0 || periodsMax >= leftPeriods) {
            iterCount = leftPeriods;
        } else {
            iterCount = periodsMax;
        }

        require(
            last100DayPeriod >= (last1000DayPeriod + iterCount) * 10,
            "previous 100 day summaries not completed"
        );

        for (
            uint256 i = last1000DayPeriod;
            i < (last1000DayPeriod + iterCount);
            i++
        ) {
            startPeriod = i * 10;
            for (uint256 j = startPeriod; j < (startPeriod + 10); j++) {
                totalSimplePayPerShare += genius100DaySummaryStore[j]
                    .simplePayoutPerShare;
                totalAdvPayPerShare += genius100DaySummaryStore[j]
                    .advPayoutPerShare;
            }
            genius1000DaySummaryStore[i]
                .simplePayoutPerShare = totalSimplePayPerShare;
            genius1000DaySummaryStore[i]
                .advPayoutPerShare = totalAdvPayPerShare;
            totalSimplePayPerShare = 0;
            totalAdvPayPerShare = 0;
        }
        _mint(msg.sender, 10000000000000 * iterCount);
        last1000DayPeriod += iterCount;
    }

    function getDaySummary(uint256 localGeniusDay)
        public
        view
        returns (GeniusDaySummaryStore memory summary)
    {
        //TODO temporary getter for tests REMOVE THIS
        summary = geniusDaySummaryStore[localGeniusDay];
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

    function burn(address owner, uint256 amount) external {
        require(msg.sender == treasuryAddress, "Unauthorized");
        _burn(owner, amount);
        burnedSupply -= amount;
    }

    //TODO FIX usage of miner ID
    function proofOfBenevolence(uint256 tokenAmount, uint256 minerId) public {
        if (tokenAmount > 0) {
            require(
                balanceOf(msg.sender) >= tokenAmount,
                "e:insufficientbalance"
            );
            _burn(msg.sender, tokenAmount);
            burnedSupply += tokenAmount;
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

        Miner storage miner = minerStore[owner][minerIndex];

        uint256 promiseEndDay = miner.startDay + miner.promiseDays;

        uint256 currentGeniusDay = _currentGeniusDay();
        require(currentGeniusDay > 0, "Too Soon");

        uint256 daysServed = promiseEndDay;

        daysServed = daysServed < currentGeniusDay
            ? daysServed
            : currentGeniusDay;

        daysServed = daysServed - miner.startDay;

        GeniusDaySummaryStore memory summary = geniusDaySummaryStore[
            currentGeniusDay
        ];

        if (summary.newInflation == 0) {
            _summarizeGeniusDay(0);
        }

        if (miner.policy && daysServed < 180) {
            revert("Advanced: Too few days");
        }

        if (miner.auctioned) {
            IAuction.Auction memory auction = auctionHouse
                .getGeniusAuctionState(owner, minerIndex);
            if (auction.highestBid > 0) {
                revert("Auctioned");
            } else {
                auctionHouse.removeAuctionFromPool(owner, minerIndex);
            }
        }

        uint256 minerPPS = _minerTotalPPS(
            miner.startDay,
            daysServed,
            miner.policy
        );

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

            // TODO: bring it back... penaltyCounter += penaltyCounterDelta(miner.principal);
            penaltyCounter += 1;
        } else if (currentGeniusDay >= promiseEndDay + 7) {
            penalties = _lateEndPenalties(
                miner.principal,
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
            if (miner.policy) advShares -= rewardShares;
            else simpleShares -= rewardShares;
        }
        if (currentGeniusDay >= promiseEndDay + 7) {
            penalties = _penaltiesLem(
                currentGeniusDay,
                promiseEndDay,
                miner.principal,
                penalties,
                miner.policy
            );
        }

        /** @notice penalties is 12 dec throughout this entire function  
            @notice payoutPenalties is in 9 dec
        */
        uint256 payoutPenalties = _penaltyRedistribution(penalties / 1000);
        minerPopulation[getMinerOrder(miner.principal)]--;

        if (payoutPenalties > miner.principal) {
            // update shares
            _updateShareRate(payoutPenalties, miner.promiseDays);
        }
    }

    /**
     *
     */
    function penaltyCounterDelta(uint256 _genitoPrincipal)
        public
        view
        returns (int256 penaltyCounter)
    {
        uint256 minerOrder = getMinerOrder(_genitoPrincipal);
        uint256 underOrders;
        uint256 totalOrders;
        //int percentile;
        for (uint256 i = 0; i <= minerOrder; i++) {
            underOrders += minerPopulation[i];
        }
        for (uint256 j = 0; j < _getMaxOrder(); j++) {
            totalOrders += minerPopulation[j];
        }
        // TODO need to double check why int casting is required
        // percentile = int((underOrders * 1000000000000)) / int(totalOrders);
        // percentile = 1000000000000 - (1000000000000 - percentile);
        //percentile = underOrders * GENIUS_PERCENT_PRECISION / totalOrders;

        //L = 2, x0 = 0.5, k = 15 && L = 1, x0 = 0.25, k = 35
        // if(percentile < GENIUS_PERCENT_PRECISION / 2) {
        //     penaltyCounter = _sCurve(int(percentile), int(1000000000000), int(250000000000), int(35000000000000));
        // } else {
        //     penaltyCounter = _sCurve(int(percentile), int(2000000000000), int(500000000000), int(15000000000000));
        // }

        bytes16 percentile = QuadMath.fromUInt(underOrders).div(
            QuadMath.fromUInt(totalOrders)
        );
        bytes16 c = QuadMath.fromUInt(1).div(QuadMath.fromUInt(2));
        int8 sign = QuadMath.sign(percentile.sub(c));
        bytes16 qm_PenaltyCounter; // it represents 0 ~ 2 in bytes32
        if(sign == -1) {
            qm_PenaltyCounter = _c2(percentile);
        } else {
            qm_PenaltyCounter = _c1(percentile);
        }

        return QuadMath.toInt(qm_PenaltyCounter.mul(QuadMath.fromUInt(GENIUS_PRECISION)));
    }

    function _c1(bytes16 _percentile) internal pure returns (bytes16) {
        // l = 2;
        // x0 = 0.5;
        // k = 15;
        bytes16 qm_l = QuadMath.fromUInt(2);
        bytes16 qm_x0 = QuadMath.fromUInt(1).div(QuadMath.fromUInt(2));
        bytes16 qm_k = QuadMath.fromUInt(15);
        return _s_curve(_percentile, qm_l, qm_x0, qm_k);
    }

    function _c2(bytes16 _percentile) internal pure returns (bytes16) {
        // l = 1;
        // x0 = 0.25;
        // k = 35;
        bytes16 qm_l = QuadMath.fromUInt(1);
        bytes16 qm_x0 = QuadMath.fromUInt(1).div(QuadMath.fromUInt(4));
        bytes16 qm_k = QuadMath.fromUInt(35);
        return _s_curve(_percentile, qm_l, qm_x0, qm_k);
    }

    function _s_curve(
        bytes16 _x,
        bytes16 _l,
        bytes16 _x0,
        bytes16 _k
    ) private pure returns (bytes16) {
        // convert 1 to bytes16
        bytes16 b_one = QuadMath.fromInt(1);
        //calculate  -k*(x - x0)
        bytes16 ex = QuadMath.neg(_k.mul(_x.sub(_x0)));
        return _l.div(b_one.add(QuadMath.exp(ex)));
    }

    function _sCurve(
        int256 percentile,
        int256 curveMaximum,
        int256 midPoint,
        int256 growthRate
    ) public pure returns (int256) {
        return
            curveMaximum /
            (1 + _expEfficient(-growthRate * (percentile - midPoint)));
    }

    /**
     *
     */
    function _expEfficient(int256 num) public pure returns (int256 efficient) {
        efficient =
            10000 +
            num +
            (num**2) /
            20000 +
            (num**3) /
            60000 +
            (num**4) /
            240000 +
            (num**5) /
            1200000 +
            (num**6) /
            7200000 +
            (num**7) /
            50400000 +
            (num**8) /
            403200000;
    }

    /**
     * based on reservedSupply.
     */
    function getMinerOrder(uint256 _genitoPrincipal)
        public
        view
        returns (uint256 order)
    {
        bool flag;
        uint256 maxOrder;
        uint256 reservedSupply = _reservedSupply();
        for (uint256 i = 0; !flag; i++) {
            if (reservedSupply / (10**i) < 10) {
                flag = true;
                maxOrder = i;
            }
        }

        flag = false;
        maxOrder = _getMaxOrder();

        for (uint256 i = 0; i <= maxOrder && !flag; i++) {
            if (_genitoPrincipal / (10**i) < 10) {
                flag = true;
                order = i;
            }
        }
    }

    function _getMaxOrder() internal view returns (uint256 maxOrder) {
        bool flag;
        uint256 reservedSupply = _reservedSupply();
        for (uint256 i = 0; !flag; i++) {
            if (reservedSupply / (10**i) < 10) {
                flag = true;
                maxOrder = i;
            }
        }
    }

    function getMinerPopulation(uint256 _order) public view returns (uint256) {
        return minerPopulation[_order];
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
            /*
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
            */
            GeniusDaySummaryStore memory summary = geniusDaySummaryStore[iDay];
            totalPPS += _extractPPS(iDay, summary, policy);
            iDay += 1;
        }
        return totalPPS * 1000;
    }

    // TODO test math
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

                uint256 totalSimplePayout = (cap * summary.newInflation) /
                    PHI_PRECISION;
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

    /** @notice genius precision */
    function _endMinerPayout(
        uint256 principal,
        uint256 rewardShares,
        uint256 penalties
    ) internal pure returns (uint256) {
        int256 payout = int256(principal * 1000) +
            int256(rewardShares) -
            int256(penalties);

        return payout > 0 ? uint256(payout / 1000) : 0;
    }

    function _updateShareRate(uint256 payout, uint256 promiseDays)
        internal
        pure
        returns (uint256 shareRate)
    {
        // 10**18
        uint256 innerMin = (PHI * 1000000000000000000) / (10 * PHI_PRECISION);
        innerMin = payout > innerMin ? innerMin : payout;

        // 10**18
        innerMin = (payout * innerMin) / 1000000000000000000;

        uint256 ciel = (promiseDays * (1 + PHI_NPOW_3) - 1) /
            (1456 * PHI_PRECISION);

        ciel = ((ciel + 1) - 1) * 1;

        uint256 res = ciel + innerMin;

        res = res > 4444 ? 4444 : res;

        res = payout * res;

        uint256 outterMin = (payout * PHI_POW_PHI) / PHI_PRECISION;

        outterMin = res > outterMin ? outterMin : res;

        uint256 newShareRate = payout + outterMin;

        // TODO: calculate 2^72 and just put that here.  It'd be quicker to
        // shift the bit 72 times to the left instead of this =X
        if (newShareRate > (2**72) - 1) {
            shareRate = (2**72) - 1;
        } else if (newShareRate > shareRate) {
            shareRate = newShareRate;
        }
    }

    /** @notice PHI PRECISION return value */
    function _penaltyMultiplier(uint256 minerPenaltyDelta)
        public
        view
        returns (uint256)
    {
        int256 max = (((int256(penaltyCounter) - int256(minerPenaltyDelta)) *
            (int256(PHI_NPOW_5))) + int256(PHI_PRECISION));

        return max > 0 ? uint256(max) : 0;
    }

    function _blackOutPeriod(uint256 penaltyMultilpier)
        internal
        pure
        returns (uint256)
    {
        uint256 phiDiv10 = PHI_PRECISION / 10;

        uint256 min = (penaltyMultilpier * PHI_PRECISION) / (PHI_POW_35 * 10);

        min = PHI_NPOW_2 > min ? min : PHI_NPOW_2;

        return phiDiv10 > min ? phiDiv10 : min;
    }

    function _calculateSimplePenalties(
        uint256 rewards,
        uint256 promiseDays,
        uint256 daysServed
    ) internal pure returns (uint256) {
        uint256 min = (promiseDays * daysServed * rewards * PHI_PRECISION) /
            PHI;

        return rewards > min ? min : rewards;
    }

    function _calculateAdvancedPenalties(
        uint256 penaltyMultplier,
        uint256 promiseDays,
        uint256 daysServed,
        uint256 rewards
    ) internal pure returns (uint256) {
        return (penaltyMultplier * promiseDays * rewards * daysServed) / PHI;
    }

    function _lateEndPenalties(
        uint256 principal,
        bool policy,
        uint256 currentDay,
        uint256 promiseEndDay
    ) internal pure returns (uint256) {
        uint256 minerLateFee;

        if (!policy) {
            // ciel -> ((a + m - 1) / m) * m
            uint256 ciel = ((principal * PHI * 100) / (7 * PHI_PRECISION));
            ciel = ((ciel + 1000000000) - 1000000000) * 1000000000;
            minerLateFee = principal > ciel ? ciel : principal;
        } else {
            uint256 ciel = ((principal * PHI_POW_2 * 100) /
                (7 * PHI_PRECISION));
            ciel = ((ciel + 1000000000) - 1000000000) * 1000000000;
            minerLateFee = principal > ciel ? ciel : principal;
        }

        int256 max = int256((currentDay - promiseEndDay - 7));

        uint256 m = max > 0 ? uint256(max) * minerLateFee : 0;

        return principal > m ? m * 1000 : principal * 1000;
    }

    function _blackOutDays(uint256 promiseDays, uint256 blackOutPeriod)
        internal
        pure
        returns (uint256)
    {
        int256 max = int256((promiseDays * blackOutPeriod) / PHI_PRECISION) - 1;

        return max > 0 ? uint256(max) : 0;
    }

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
            ciel = ((ciel + 1000000000) - 1000000000) * 1000000000;
            min = ciel > principal ? principal : ciel;
        } else {
            uint256 ciel = (principal * PHI_POW_2 * 100) / (7 * PHI_PRECISION);
            ciel = ((ciel + 1000000000) - 1000000000) * 1000000000;
            min = ciel > principal ? principal : ciel;
        }
        return (penalties / 1000) - (lateDays * min);
    }

    function proofOfExodus() public {
        uint256 balance = balanceOf(msg.sender);
        if (balance > 0) {
            _burn(msg.sender, balance);
            burnedSupply += balance;
        }

        for (uint256 i = 0; i < minerStore[msg.sender].length; i++) {
            minerStore[msg.sender][i].exodus = true;
        }
    }

    /**
     * @return rewardShares (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / shareRate
     */
    function _calculateRewardShares(
        uint256 _genitoPrincipal,
        uint256 _promiseDays
    ) public view returns (uint256 rewardShares) {
        // Note: the "* 1000" is to get 3 more digits of precision for
        // the reward shares;
        rewardShares =
            ((_genitoPrincipal +
                _promiseDayBonus(_genitoPrincipal, _promiseDays) +
                _genitoSizeBonus(_genitoPrincipal)) * 1000000000000) /
            (shareRate);
    }

    /**
        @notice MIN(Genitos * φ^φ, Genitos * (Promise Days - 1) / 1456)
     */
    function _promiseDayBonus(uint256 _genitoPrincipal, uint256 _promiseDays)
        public
        pure
        returns (uint256 cappedPromiseDayBonus)
    {
        uint256 genitosPhi = (_genitoPrincipal * PHI_POW_PHI) / (PHI_PRECISION);

        uint256 genitosDays = (_genitoPrincipal * (_promiseDays - 1)) / (1456);

        cappedPromiseDayBonus = genitosPhi <= genitosDays
            ? genitosPhi
            : genitosDays;
    }

    /** 
        @notice Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18
     */
    function _genitoSizeBonus(uint256 _genitoPrincipal)
        public
        pure
        returns (uint256 cappedSizeBonus)
    {
        // we divide by PHI precision later because if we do it now, solidity turns PHI into 1
        uint256 genitosPhi = ((PHI / 10) * 1000000000000000000);
        // we are upscaling genito principal to compare accurately with the raw PHI number
        // MIN(Genitos, φ/10 * 10^18)
        cappedSizeBonus = (_genitoPrincipal * PHI_PRECISION) <= genitosPhi
            ? (_genitoPrincipal * PHI_PRECISION)
            : genitosPhi;
        // genitoSizeBonus = Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18 / PHI_PRECISION (from previous upscaling)
        cappedSizeBonus =
            (_genitoPrincipal * cappedSizeBonus) /
            1000000000000000000 /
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

        _summarizeGeniusDay(0);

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
            shareRate: shareRate,
            penaltyDelta: penaltyCounter,
            rewardShares: rewardShares,
            auctioned: false,
            exodus: false,
            ended: false
        });

        minerStore[msg.sender].push(miner);

        if (_miningPolicy) {
            advSharesNext += rewardShares;
        } else {
            simpleSharesNext += rewardShares;
        }

        minerPopulation[getMinerOrder(_geniPrincipal)]++;

        _burn(msg.sender, _geniPrincipal);

        burnedSupply += _geniPrincipal;

        emit NewGeniusMiner(msg.sender, miner);
    }

    function _geniusBonusMultiplier(uint256 periodStart)
        internal
        pure
        returns (uint256 multiplier)
    {
        uint256 p = (periodStart) * 10 <= 290 ? (periodStart) * 10 : 290;

        // this should work as the 29.5 x 10 = 295 cancels out (?)
        multiplier = ((10000 * 1000000000) * (295 - p)) / (295 * 1000000000);
    }

    function claimLostMintBonus() external {
        require(msg.sender == oaGrantor, "Unauthorized");
        require(_currentGeniusDay() > 33, "Too Soon");
        _mint(oaBeneficiary, oaLegacyGeniusMintableBalance);
    }

    /**
        @notice this is an internal helper function to update the current mint summary
    */
    function _updateMintSummary(
        uint256 _currentDay,
        uint256 _legacyGenius,
        uint256 _mintedGenius
    ) public returns (uint256) {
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
            mintedGenius = legacyGenius / 1000000000;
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
        if (_currentDay >= 32) {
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
            (1000000000 * 10);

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
        return minerStore[owner];
    }

    /**
     * @notice public facing - returns a miner by index
     */
    function getGeniusMiner(address owner, uint256 index)
        external
        view
        returns (Miner memory)
    {
        return minerStore[owner][index];
    }

    /**
        @dev creates a new genius miner with legacy tokens
     */
    function mintGeniusMiner(uint256 _legacyGeni, uint256 _promiseDays) public {
        require(_promiseDays >= 90, "Not enough promise days");
        require(_legacyGeni > 0, "Not enough legacy Genius");

        _summarizeGeniusDay(0);

        uint256 geniusDay = _currentGeniusDay();

        uint256 geniusPrincipal = _legacyGeni / 1000000000;

        uint256 geniusTotal = (
            _updateMintSummary(geniusDay, _legacyGeni, geniusPrincipal)
        ) / 10;

        uint256 rewardShares = _calculateRewardShares(
            geniusTotal,
            _promiseDays
        );

        uint256 start = geniusDay + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: geniusTotal,
            promiseDays: _promiseDays,
            startDay: start,
            shareRate: shareRate,
            penaltyDelta: penaltyCounter,
            rewardShares: rewardShares,
            auctioned: false,
            exodus: false,
            ended: false
        });

        minerStore[msg.sender].push(miner);

        minerPopulation[getMinerOrder(geniusTotal / 10)]++;

        advSharesNext += rewardShares;

        legacyGeni.transferFrom(msg.sender, address(0), _legacyGeni);

        burnedSupply += geniusPrincipal;

        emit NewGeniusMiner(msg.sender, miner);
    }

    //  shares function
    function releaseShares(address minerAddress, uint256 minerId) public {
        uint256 localCurrentGeniusDay = _currentGeniusDay();
        Miner memory miner = minerStore[minerAddress][minerId];
        uint256 promiseEndDay = miner.startDay + miner.promiseDays;

        require(
            promiseEndDay <= localCurrentGeniusDay,
            "e:releaseShares:notEnoughDays"
        );
        require(miner.lemClaimDay == 0, "e:releaseShares:lemClaimDay");

        //checking if/policy is true == advanced, if false then simple
        if (!miner.policy) {
            simpleShares -= miner.rewardShares;
        } else {
            advShares -= miner.rewardShares;
        }

        uint256 minerDailyLateFee;

        if (!miner.policy) {
            uint256 ceil = (miner.principal * PHI) / 7 / 100;
            uint256 smaller = ceil <= (miner.principal * PHI_PRECISION)
                ? ceil
                : miner.principal * PHI_PRECISION;
            minerDailyLateFee = smaller / PHI_PRECISION;
        } else {
            uint256 ceil = (miner.principal * PHI_POW_2) / 7 / 100;
            uint256 smaller = ceil <= (miner.principal * PHI_PRECISION)
                ? ceil
                : miner.principal * PHI_PRECISION;
            minerDailyLateFee = smaller / PHI_PRECISION;
        }

        uint256 greaterDay = localCurrentGeniusDay >= (promiseEndDay + 7)
            ? localCurrentGeniusDay - (promiseEndDay + 7)
            : 0;
        uint256 lemReleaseReward = miner.principal <=
            (greaterDay * minerDailyLateFee)
            ? miner.principal
            : (greaterDay * minerDailyLateFee);

        _summarizeGeniusDay(0);

        minerStore[minerAddress][minerId].lemClaimDay = localCurrentGeniusDay;

        if (miner.auctioned) {
            if (auctionHouse.verifyAuctionNoBid(msg.sender, minerId)) {
                removeMinerFromAuctionPool(minerAddress, minerId);
            }
        }

        if (lemReleaseReward > 0) {
            ERC20(address(this)).transfer(msg.sender, lemReleaseReward);
            emit LemRewardsClaimEvent(msg.sender, lemReleaseReward);
        }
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

    //Begin shutdownMiner function
    // function shutdownMiner(address minerAddress, uint256 minerId) public {
    //     uint256 localCurrentGeniusDay = _currentGeniusDay();
    //     Miner memory miner = minerStore[minerAddress][minerId];
    //     uint256 promiseEndDay = miner.startDay + miner.promiseDays;

    //     require(
    //         (miner.policy && localCurrentGeniusDay >= promiseEndDay + 275) ||
    //             (!miner.policy && localCurrentGeniusDay >= promiseEndDay + 440),
    //         "e:shutdownMiner:notenoughdays"
    //     );

    //     uint256 minerDailyLateFee;

    //     if (!miner.policy) {
    //         uint256 ceil = (miner.principal * PHI) / 7 / 100;
    //         uint256 smaller = ceil <= (miner.principal * PHI_PRECISION)
    //             ? ceil
    //             : miner.principal * PHI_PRECISION;
    //         minerDailyLateFee = smaller / PHI_PRECISION;
    //     } else {
    //         uint256 ceil = (miner.principal * PHI_POW_2) / 7 / 100;
    //         uint256 smaller = ceil <= (miner.principal * PHI_PRECISION)
    //             ? ceil
    //             : miner.principal * PHI_PRECISION;
    //         minerDailyLateFee = smaller / PHI_PRECISION;
    //     }

    //     if (miner.lemClaimDay > 0) {
    //         uint256 lemRewardsClaimed;

    //         if (miner.lemClaimDay > promiseEndDay + 7) {
    //             //TODO this should be promiseEndDay + 7
    //             lemRewardsClaimed =
    //                 (miner.lemClaimDay - (promiseEndDay + 7)) *
    //                 minerDailyLateFee;
    //         }

    //         uint256 minerPPS = _minerTotalPPS(
    //             miner.startDay,
    //             promiseEndDay - miner.startDay,
    //             miner.policy
    //         );
    //         uint256 remainingLateFees = miner.principal +
    //             (minerPPS * miner.rewardShares) -
    //             lemRewardsClaimed;
    //         uint256 executorRewards = (remainingLateFees * PHI_NPOW_3) /
    //             PHI_PRECISION;

    //         ERC20(address(this)).transfer(msg.sender, executorRewards);

    //         _penaltyRedistribution(remainingLateFees - executorRewards);

    //         minerStore[minerAddress][minerId].ended = true;
    //         minerPopulation[getMinerOrder(miner.principal)]--;

    //         emit ShutdownExecutorReward(minerId, msg.sender, executorRewards);
    //     } else {
    //         if (!miner.policy) {
    //             simpleShares -= miner.rewardShares;
    //         } else {
    //             advShares -= miner.rewardShares;
    //         }
    //         minerStore[minerAddress][minerId].ended = true;
    //     }
    // }

    /** @notice PUBLIC
        @return currentDay human readable
        @return lastSummarizedDay
     */
    function geniusDaysSnapshot() external view returns (uint256, uint256) {
        return (_currentGeniusDay() + 1, geniusDay - 1);
    }

    /** @notice PUBLIC
        @return currentShareRate 
        @return totalBasicShares 
        @return totalBasicSharesNext
        @return totalPremiumShares
        @return totalPremiumSharesNext
        @return totalShares 
        @return totalSharesNext
     */
    function sharesSnapshot()
        external
        view
        returns (
            uint256,
            uint256,
            uint256,
            uint256,
            uint256,
            uint256,
            uint256
        )
    {
        return (
            shareRate,
            simpleShares,
            simpleSharesNext,
            advShares,
            advSharesNext,
            simpleShares + advShares,
            simpleSharesNext + advSharesNext
        );
    }

    /** @notice PUBLIC
        @param startIndex start day for summary data 
        @param endIndex end day for summary data
     */
    function geniusSummarySnapshot(uint256 startIndex, uint256 endIndex)
        external
        view
        returns (GeniusDaySummaryStore[] memory summaries)
    {
        uint256 j = 0;
        for (uint256 i; startIndex <= endIndex; i++) {
            summaries[j] = geniusDaySummaryStore[i];
            j += 1;
        }
    }

    /** @notice PUBLIC
        @return totalSupply
        @return burnedSupply
     */
    function supplySnapshot() external view returns (uint256, uint256) {
        return (totalSupply(), burnedSupply);
    }

    /** @notice PUBLIC
        @param startIndex start day for summary data 
        @param endIndex end day for summary data
     */
    function genius10DaySummarySnapshot(uint256 startIndex, uint256 endIndex)
        external
        view
        returns (Genius10DaySummaryStore[] memory summaries)
    {
        uint256 j = 0;
        for (uint256 i; startIndex <= endIndex; i++) {
            summaries[j] = genius10DaySummaryStore[i];
            j += 1;
        }
    }

    /** @notice PUBLIC
        @param startIndex start day for summary data 
        @param endIndex end day for summary data
     */
    function genius100DaySummarySnapshot(uint256 startIndex, uint256 endIndex)
        external
        view
        returns (Genius100DaySummaryStore[] memory summaries)
    {
        uint256 j = 0;
        for (uint256 i; startIndex <= endIndex; i++) {
            summaries[j] = genius100DaySummaryStore[i];
            j += 1;
        }
    }

    /** @notice PUBLIC
        @param startIndex start day for summary data 
        @param endIndex end day for summary data
     */
    function genius1000DaySummarySnapshot(uint256 startIndex, uint256 endIndex)
        external
        view
        returns (Genius1000DaySummaryStore[] memory summaries)
    {
        uint256 j = 0;
        for (uint256 i; startIndex <= endIndex; i++) {
            summaries[j] = genius1000DaySummaryStore[i];
            j += 1;
        }
    }

    function removeMinerFromAuctionPool(address minerAddress, uint256 minerId)
        public
    {}

    function transferToTest(address _to, uint256 _amount) public {
        ERC20(address(this)).transfer(_to, _amount);
    }

    /** @notice DESTROY FOR PRODUCTION */
    function switchRoot() external {
        MERKLE_ROOT = MERKLE_TEST_ROOT;
    }
}
