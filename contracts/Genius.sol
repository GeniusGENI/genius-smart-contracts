// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./Utilities.sol";

contract Genius is ERC20, Utilities {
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
        return GENIUS_DECIMALS;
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
    function setStabilityPoolAddress(address _stabilityPool) external {
        require(msg.sender == oaGrantor, "Unauthorized");
        stabilityPoolAddress = _stabilityPool;
        stabilityPoolContract = IStabilityPool(stabilityPoolAddress);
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

    function setCalendarContract(address _calendar) external {
        require(msg.sender == oaGrantor, "Unauthorized");
        calendarAddress = _calendar;
        calendar = IGeniusCalendar(_calendar);
    }

    function handleNewAuction(address owner, uint256 minerIndex) external {
        minerStore[owner][minerIndex].auctioned = true;
    }

    function handleAuctionOutBid(address owner, uint256 amount) external {
        require(msg.sender == auctionAddress, "Unauthorized");
        _mint(owner, amount);
    }

    function handleAuctionPoolRemoval(address owner, uint256 minerIndex)
        external
    {
        require(msg.sender == auctionAddress, "Unauthorized");

        minerStore[owner][minerIndex].auctioned = false;
    }

    function handleMinerOwnershipTransfer(
        address prevOwner,
        uint256 minerIndex,
        address newOwner,
        uint256 sellerAmount,
        uint256 oaAmount,
        uint256 burnAmount
    ) external {
        require(msg.sender == auctionAddress, "Unauthorized");
        Miner memory miner = minerStore[prevOwner][minerIndex];
        miner.auctioned = false;
        // push miner before transfer update to new user
        minerStore[newOwner].push(miner);
        // flag miner in older user store as transferred
        minerStore[prevOwner][minerIndex].transferred = true;
        oaMintableBalanace += oaAmount;
        calendar.increaseBurnedSupply(burnAmount - sellerAmount);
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
            return (block.timestamp - LAUNCH_TIMESTAMP) / 1 minutes;
        } else {
            return (block.timestamp - LAUNCH_TIMESTAMP) / 1 days;
        }
    }

    function _reservedSupply() public view returns (uint256) {
        return totalSupply() + calendar.getBurnedSupply();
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
        calendar.decreaseBurnedSupply(amount - earnedPenalties - amountToBurn);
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
            emit Claim(destination, amount);
            return;
        }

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
            !claimed[destination] &&
            MerkleProof.verify(merkleProof, MERKLE_ROOT, node);
    }

    // TODO rename treasury address
    function burn(address owner, uint256 amount) external {
        require(
            msg.sender == stabilityPoolAddress ||
                msg.sender == address(this) ||
                msg.sender == auctionAddress,
            "Unauthorized"
        );
        _burn(owner, amount);
        calendar.decreaseBurnedSupply(amount);
    }

    //TODO FIX usage of miner ID
    function proofOfBenevolence(uint256 tokenAmount, uint256 minerId) public {
        if (tokenAmount > 0) {
            require(
                balanceOf(msg.sender) >= tokenAmount,
                "e:insufficientbalance"
            );
            _burn(msg.sender, tokenAmount);
            calendar.increaseBurnedSupply(tokenAmount);
        } else {
            endMiner(msg.sender, minerId, true);
        }
    }

    /** This funciton checks all miner config requirements, enforces calendar rules, and baisc miner blackout days */
    function _checkEndMinerRequirements(
        address owner,
        uint256 minerIndex,
        uint256 currentDay,
        uint256 servedDays
    ) internal {
        Miner memory miner = minerStore[owner][minerIndex];

        require(owner == msg.sender, "Unauthorized");
        require(servedDays > 0, "Served Days");
        require(!miner.auctioned, "Aution Activated");
        require(!miner.exodus, "Exodus Miner");
        require(!miner.ended, "Miner Ended");

        if (miner.debtIssueRate > 0) {
            /** This is a debt miner */
            require(servedDays == miner.promiseDays, "Served Days Debt");
        } else {
            if (miner.debtIssueRate > 0 || miner.policy)
                require(
                    currentDay < miner.startDay + miner.promiseDays + 275,
                    "Promise Days Debt"
                );

            uint256 penaltyMultiplier = _penaltyMultiplier(miner.penaltyDelta);

            if (!miner.policy) {
                /** This is a basic miner */
                uint256 phi_0_1 = PHI_PRECISION / 10;
                uint256 min = _min(
                    PHI_NPOW_2,
                    (phi_0_1 * penaltyMultiplier) / PHI_POW_35
                );
                uint256 blackOutPeriod = _max(phi_0_1, min);
                uint256 underflowTh = (miner.promiseDays * blackOutPeriod) /
                    PHI_PRECISION;
                uint256 blackOutDays = _max(
                    0,
                    underflowTh >= 1 ? underflowTh - 1 : 0
                );

                require(
                    servedDays == miner.promiseDays ||
                        (blackOutDays <= servedDays &&
                            servedDays + blackOutDays < miner.promiseDays),
                    "Blackout"
                );
                require(
                    currentDay < miner.startDay + miner.promiseDays + 7 + 443,
                    "Shutdown Miner"
                );
            } else {
                /** This is an advanced miner */
                if (servedDays < miner.promiseDays)
                    require(servedDays >= 180, "Served Days Debt");
                require(
                    currentDay < (miner.startDay + miner.promiseDays + 7 + 268),
                    "Ending miner Expired"
                );
            }
        }
        minerStore[owner][minerIndex].ended = true;
    }

    function _endMinerPenalties(
        address owner,
        uint256 minerIndex,
        uint256 servedDays,
        uint256 currentGeniusDay,
        uint256 rewardShares
    )
        internal
        returns (
            uint256,
            uint256,
            uint256,
            uint256,
            uint256,
            uint256
        )
    {
        uint256 eemRewardFees;
        uint256 eemPrincipalFee;
        uint256 eemPenalty;
        uint256 lemRewardFee;
        uint256 lemPrincipleFee;
        uint256 lemPenalty;

        Miner memory miner = minerStore[owner][minerIndex];

        if (servedDays < miner.promiseDays) {
            _increasePenaltyCounter(miner.principal);

            if (miner.policy) {
                ////
                uint256 penaltyMultiplier = _penaltyMultiplier(
                    miner.penaltyDelta
                );
                uint256 tmp = (penaltyMultiplier *
                    miner.promiseDays *
                    PHI_NPOW_1 *
                    rewardShares) /
                    servedDays /
                    PHI_PRECISION;
                eemPenalty = _min(miner.principal + rewardShares, tmp);
                eemPrincipalFee = _min(miner.principal, eemPenalty);
                eemRewardFees = _max(
                    0,
                    _min(
                        rewardShares,
                        eemPenalty > miner.principal
                            ? eemPenalty - miner.principal
                            : 0
                    )
                );
            } else {
                eemRewardFees = _min(
                    rewardShares,
                    (miner.promiseDays *
                        PHI_NPOW_1 *
                        servedDays *
                        rewardShares) / PHI_PRECISION
                );
                // EEMRewardFees = EEM Penalty
                eemPrincipalFee = 0;
            }
        } else {
            uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
            uint256 lateDayCount = currentGeniusDay > firstLateDay
                ? currentGeniusDay - firstLateDay
                : 0;
            uint256 lemDailyFee;
            if (lateDayCount > 0) {
                uint256 phi = miner.policy ? PHI_POW_2 : PHI;
                uint256 ceil = ((miner.principal + rewardShares) * phi) /
                    PHI_PRECISION /
                    7 /
                    100;
                lemDailyFee = _min(
                    miner.principal + rewardShares,
                    _ceiling(ceil, 1)
                );

                uint256 lemClaimed;
                if (miner.lemClaimDay > 0) {
                    uint256 phi_coeff = miner.policy ? PHI_POW_2 : PHI;
                    uint256 lemClaimDailyFee = _min(
                        miner.principal,
                        _ceiling(
                            (miner.principal * phi_coeff) /
                                7 /
                                100 /
                                PHI_PRECISION,
                            1
                        )
                    );
                    lemClaimed = _max(
                        0,
                        _min(
                            miner.principal,
                            (
                                miner.lemClaimDay > firstLateDay
                                    ? (miner.lemClaimDay - firstLateDay)
                                    : 0
                            ) * lemClaimDailyFee
                        )
                    );
                } else {
                    lemClaimed = 0;
                }
                uint256 tmp = _min(
                    miner.principal + rewardShares,
                    lateDayCount * lemDailyFee
                );
                lemPenalty = _max(0, tmp > lemClaimed ? tmp - lemClaimed : 0);
                lemPrincipleFee = _min(
                    miner.principal,
                    lemClaimed + lemPenalty
                );
                lemRewardFee = _max(
                    0,
                    _min(
                        rewardShares,
                        lemClaimed + lemPenalty > miner.principal
                            ? lemClaimed + lemPenalty - miner.principal
                            : 0
                    )
                );
            }
        }
        // penalty redistribution here

        return (
            eemRewardFees,
            eemPrincipalFee,
            eemPenalty,
            lemRewardFee,
            lemPrincipleFee,
            lemPenalty
        );
    }

    function _NEEMPayout(
        uint256 principal,
        uint256 rewards,
        uint256 curGenDay,
        uint256 promiseEndDay,
        uint256 EEMPenalty
    ) internal view returns (uint256) {
        uint256 t = principal + rewards;
        uint256 d = curGenDay < promiseEndDay ? EEMPenalty : 0;
        return t > d ? t - d : 0;
    }

    function _manageEndMinerShares(
        Miner memory miner,
        uint256 currentGeniusDay,
        uint256 eemPenalty,
        uint256 lemPenalty,
        uint256 rewardShares
    ) internal {
        if (miner.lemClaimDay == 0) {
            if (!miner.policy) {
                calendar.decBasicShares(miner.rewardShares);
            } else {
                calendar.decAdvShares(miner.rewardShares);
            }
        }

        uint256 NEEMPayout = _NEEMPayout(
            miner.principal,
            rewardShares,
            currentGeniusDay,
            miner.startDay + miner.promiseDays,
            eemPenalty
        ); // NEEMP - Non-Early End Mining Payout

        if (NEEMPayout >= miner.principal) {
            // new payout calculation
            uint256 payout = _max(
                0,
                miner.principal + rewardShares + _max(eemPenalty, lemPenalty)
            );
            // calculate new Share Rate
            uint256 newShareRate = (NEEMPayout +
                _min(
                    NEEMPayout * PHI_POW_2,
                    (NEEMPayout *
                        _min(
                            4444,
                            _ceiling(
                                miner.promiseDays *
                                    (PHI_PRECISION + PHI_NPOW_3),
                                PHI_PRECISION
                            ) - PHI_PRECISION
                        )) /
                        1456 /
                        PHI_PRECISION
                ) +
                ((NEEMPayout * _min(NEEMPayout, (PHI / 10) * (10**18))) / (10**18))) /
                miner.rewardShares;
            calendar.setShareRate(newShareRate);
        }
    }

    // TODO implement
    function _manageCollateralMinerPayouts(
        address owner,
        uint256 availablePrinciple,
        uint256 minerIndex
    ) internal returns (uint256 minerSettlementAmount) {
        minerSettlementAmount = stabilityPoolContract.clearGeniusDebt(
            stabilityPoolContract.getCollateralMiner(owner, minerIndex),
            owner,
            minerIndex
        );
    }

    // TODO implement
    function _manageMinerPayouts(
        uint256 EEMPrincipalFee,
        uint256 LEMPrincipalFee,
        uint256 EEMRewardFee,
        uint256 LEMRewardFee,
        uint256 principal,
        uint256 rewards
    ) internal {
        require(principal >= _max(EEMPrincipalFee, LEMPrincipalFee));
        uint256 newPrincipalPayout = principal - _max(EEMPrincipalFee, LEMPrincipalFee);
        uint256 newRewardsPayout = rewards - _max(EEMRewardFee, LEMRewardFee);
        

    }

    function endMiner(
        address owner,
        uint256 minerIndex,
        bool benevolence
    ) public {
        Miner storage miner = minerStore[owner][minerIndex];

        uint256 currentGeniusDay = _currentGeniusDay();
        uint256 servedDays = (
            currentGeniusDay < (miner.startDay + miner.promiseDays)
                ? currentGeniusDay
                : (miner.startDay + miner.promiseDays)
        ) - miner.startDay;

        _checkEndMinerRequirements(
            owner,
            minerIndex,
            currentGeniusDay,
            servedDays
        );

        // Start Phase EM_02 Summarize Served Days
        uint256 lastServedDay = miner.startDay + servedDays - 1;
        uint256 lastSummarizedDay = calendar.getGeniusDay();

        if (lastServedDay > lastSummarizedDay) {
            uint256 daysNeeded = lastServedDay - lastSummarizedDay + 1;
            calendar.localSummarizeGeniusDay(daysNeeded, msg.sender);
        }

        if (servedDays < miner.promiseDays) {
            uint256 extraSumDays = _currentGeniusDay() - lastServedDay;
            calendar.localSummarizeGeniusDay(extraSumDays, msg.sender);
            calendar.local10daySummary(1, msg.sender);
            calendar.local100daySummary(1, msg.sender);
            calendar.local1000daySummary(1, msg.sender);
        }

        uint256 minerPps = calendar.minerTotalPps(
            miner.startDay,
            miner.startDay + servedDays - 1,
            miner.policy
        );

        uint256 rewardShares = minerPps * miner.rewardShares;

        // End Phase EM_02

        // Start Phase EM_03

        (
            uint256 EEMRewardFee,
            uint256 EEMPrincipalFee,
            uint256 EEMPenalty,
            uint256 LEMRewardFee,
            uint256 LEMPrincipleFee,
            uint256 LEMPenalty
        ) = _endMinerPenalties(
                owner,
                minerIndex,
                servedDays,
                currentGeniusDay,
                rewardShares
            );

        // Start Phase EM_04

        _manageEndMinerShares(
            miner,
            currentGeniusDay,
            EEMPenalty,
            LEMPenalty,
            rewardShares
        );

        if (miner.debtIssueRate > 0) {
            // Go to EM_05B Manage Collateral Payouts
            _manageCollateralMinerPayouts(
                owner,
                miner.principal - LEMPrincipleFee,
                minerIndex
            );
        } else {
            // Go to EM_05A Manage Payouts
            _manageMinerPayouts(
                EEMPrincipalFee,
                LEMPrincipalFee,
                EEMRewardFee,
                LEMRewardFee,
                miner.principal,
                miner.rewardShares
            );
        }
    }

    /*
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

        IGeniusCalendar.GeniusDaySummaryStore memory summary = calendar
            .getDaySummary(currentGeniusDay);

        if (summary.newInflation == 0) {
            calendar.localSummarizeGeniusDay(0, msg.sender);
        }

        if (
            miner.policy && daysServed < miner.promiseDays && daysServed < 180
        ) {
            revert("Advanced: Too few days");
        }

        if (miner.auctioned) {
            IGeniusAuction.Auction memory auction = auctionHouse
                .getGeniusAuctionState(owner, minerIndex);
            if (auction.highestBid > 0) {
                revert("Auctioned");
            } else {
                auctionHouse.cancelAuction(owner, minerIndex);
            }
        }

        uint256 minerPps = calendar.minerTotalPps(
            miner.startDay,
            miner.startDay + daysServed - 1,
            miner.policy
        );
        uint256 rewardShares = minerPps * miner.rewardShares;

        uint256 penaltyMultiplier = _penaltyMultiplier(miner.penaltyDelta);

        uint256 penalties;

        if (daysServed < miner.promiseDays) {
            if (!miner.policy) {
                // basic
                /**
                    @notice return is in genitos (10^9)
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

                penalties = _calculateBasicPenalties(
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
            _increasePenaltyCounter(miner.principal);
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
            if (miner.policy) calendar.decAdvShares(rewardShares);
            else calendar.decBasicShares(rewardShares);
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
        uint256 payoutPenalties = _penaltyRedistribution(penalties / 1000);
        minerPopulation[getMinerOrder(miner.principal)]--;

        if (payoutPenalties > miner.principal) {
            // update shares
            _updateShareRate(payoutPenalties, miner.promiseDays);
        }
    }
    */

    /**
     * based on reservedSupply.
     */
    function getMinerOrder(uint256 _genitoPrincipal)
        public
        view
        returns (uint256 order)
    {
        bool flag;
        uint256 maxOrder = _getMaxOrder();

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

    // TODO: check
    function _updateShareRate(uint256 payout, uint256 promiseDays)
        internal
        returns (uint256 shareRate)
    {
        // 10**18
        uint256 innerMin = (PHI * 1000000000000000000) / (10 * PHI_PRECISION);
        innerMin = payout > innerMin ? innerMin : payout;

        // 10**18
        innerMin = (payout * innerMin) / 1000000000000000000;

        uint256 ciel = (promiseDays *
            (PHI_PRECISION + PHI_NPOW_3) -
            PHI_PRECISION) / (1456);

        ciel = ((ciel + PHI_PRECISION) - PHI_PRECISION) * PHI_PRECISION;

        uint256 res = (ciel / PHI_PRECISION) + innerMin;

        res = res > 4444 ? 4444 : res;

        // 10**9
        res = payout * res;

        uint256 outterMin = (payout * PHI_POW_PHI) / PHI_PRECISION;

        outterMin = res > outterMin ? outterMin : res;

        uint256 newShareRate = payout + outterMin;

        // TODO: calculate 2^72 and just put that here.  It'd be quicker to
        // shift the bit 72 times to the left instead of this =X
        if (newShareRate > (2**72) - 1) {
            calendar.setShareRate((2**72) - 1);
        } else if (newShareRate > shareRate) {
            calendar.setShareRate(newShareRate);
        }
    }

    /** @notice PHI PRECISION return value */
    function _penaltyMultiplier(uint256 minerPenaltyDelta)
        public
        view
        returns (uint256)
    {
        uint256 multiplier = penaltyCounter > minerPenaltyDelta
            ? ((penaltyCounter - minerPenaltyDelta) * PHI_NPOW_5) /
                PENALTY_COUNTER_PRECISION +
                PHI_PRECISION
            : 0;
        return multiplier;
    }

    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }

    function _max(uint256 a, uint256 b) internal pure returns (uint256) {
        return a >= b ? a : b;
    }

    /**
     * @dev round up or ceil a number with the precision specified.
     * @param a number to be rounded up or ceiled
     * @param m precision (10^x, where x >= 0) of ceiling the number
     * @return ceiled value
     */
    function _ceiling(uint256 a, uint256 m) internal pure returns (uint256) {
        //return ((a + m - 1) / m) * m;
        return (a / m + (a % m == 0 ? 0 : 1)) * m;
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
            ciel =
                ((ciel + GENIUS_PRECISION) - GENIUS_PRECISION) *
                GENIUS_PRECISION;
            minerLateFee = principal > ciel ? ciel : principal;
        } else {
            uint256 ciel = ((principal * PHI_POW_2 * 100) /
                (7 * PHI_PRECISION));
            ciel =
                ((ciel + GENIUS_PRECISION) - GENIUS_PRECISION) *
                GENIUS_PRECISION;
            minerLateFee = principal > ciel ? ciel : principal;
        }

        int256 max = int256((currentDay - promiseEndDay - 7));

        uint256 m = max > 0 ? uint256(max) * minerLateFee : 0;

        return principal > m ? m * 1000 : principal * 1000;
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
            ciel =
                ((ciel + GENIUS_PRECISION) - GENIUS_PRECISION) *
                GENIUS_PRECISION;
            min = ciel > principal ? principal : ciel;
        } else {
            uint256 ciel = (principal * PHI_POW_2 * 100) / (7 * PHI_PRECISION);
            ciel =
                ((ciel + GENIUS_PRECISION) - GENIUS_PRECISION) *
                GENIUS_PRECISION;
            min = ciel > principal ? principal : ciel;
        }
        return (penalties / 1000) - (lateDays * min);
    }

    function proofOfExodus() public {
        uint256 balance = balanceOf(msg.sender);
        if (balance > 0) {
            _burn(msg.sender, balance);
            calendar.increaseBurnedSupply(balance);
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
        // @notice genitoPrincipal, promiseDayBonus, genitoSizebonus, AND shareRate are all in genitos precision WHILE share precision is 12.
        rewardShares =
            ((_genitoPrincipal +
                _promiseDayBonus(_genitoPrincipal, _promiseDays) +
                _genitoSizeBonus(_genitoPrincipal)) * SHARE_PRECISION) /
            (calendar.getShareRate());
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
     * @param _miningPolicy 0 = basic, 1 = advanced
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

        calendar.localSummarizeGeniusDay(0, msg.sender);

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
            startDay: start == 1 ? 0 : start,
            shareRate: calendar.getShareRate(),
            penaltyDelta: penaltyCounter,
            rewardShares: rewardShares,
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: false,
            transferred: false
        });

        minerStore[msg.sender].push(miner);

        if (_miningPolicy) {
            calendar.incAdvSharesNext(rewardShares);
        } else {
            calendar.incBasicSharesNext(rewardShares);
        }

        minerPopulation[getMinerOrder(_geniPrincipal)]++;

        _burn(msg.sender, _geniPrincipal);

        calendar.increaseBurnedSupply(_geniPrincipal);

        emit NewGeniusMiner(msg.sender, miner);
    }

    function _geniusBonusMultiplier(uint256 periodStart)
        internal
        pure
        returns (uint256 multiplier)
    {
        uint256 p = (periodStart) * 10 <= 290 ? (periodStart) * 10 : 290;

        // this should work as the 29.5 x 10 = 295 cancels out (?)
        multiplier =
            ((10000 * GENIUS_PRECISION) * (295 - p)) /
            (295 * GENIUS_PRECISION);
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
            mintedGenius = legacyGenius / LGENI_GENI_DIFF_PRECISION;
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
            (LGENI_GENI_DIFF_PRECISION * 10);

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

        calendar.localSummarizeGeniusDay(0, msg.sender);

        uint256 geniusDay = _currentGeniusDay();

        uint256 geniusPrincipal = _legacyGeni / LGENI_GENI_DIFF_PRECISION;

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
            startDay: start == 1 ? 0 : start,
            shareRate: calendar.getShareRate(),
            penaltyDelta: penaltyCounter,
            rewardShares: rewardShares,
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: false,
            transferred: false
        });

        minerStore[msg.sender].push(miner);

        minerPopulation[getMinerOrder(geniusTotal)]++;

        calendar.incAdvSharesNext(rewardShares);

        legacyGeni.transferFrom(msg.sender, address(0), _legacyGeni);

        calendar.increaseBurnedSupply(geniusTotal);

        emit NewGeniusMiner(msg.sender, miner);
    }

    function mintDebtMiner(
        address owner,
        uint256 principal,
        uint256 promiseDays,
        uint256 issueRate,
        address collateralToken
    ) external {
        require(msg.sender == stabilityPoolAddress, "Unauthorized");
        require(promiseDays >= 90, "Promise Days");

        calendar.localSummarizeGeniusDay(0, owner);

        uint256 geniusDay = _currentGeniusDay();

        uint256 rewardShares = _calculateRewardShares(principal, promiseDays);

        uint256 start = geniusDay + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: principal,
            promiseDays: start == 1 ? promiseDays + 1 : promiseDays,
            startDay: start == 1 ? 0 : start,
            shareRate: calendar.getShareRate(),
            penaltyDelta: penaltyCounter,
            rewardShares: rewardShares,
            debtIssueRate: issueRate,
            auctioned: false,
            exodus: false,
            ended: false,
            transferred: false
        });

        minerStore[owner].push(miner);

        minerPopulation[getMinerOrder(principal)]++;

        calendar.incAdvSharesNext(rewardShares);

        calendar.increaseBurnedSupply(principal);

        stabilityPoolContract.newCollateralMiner(
            owner,
            collateralToken,
            minerStore[owner].length - 1
        );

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

        //checking if/policy is true == advanced, if false then basic
        if (!miner.policy) {
            calendar.decBasicShares(miner.rewardShares);
        } else {
            calendar.decAdvShares(miner.rewardShares);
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

        calendar.localSummarizeGeniusDay(0, msg.sender);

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
    function shutdownMiner(address minerAddress, uint256 minerId) public {
        uint256 localCurrentGeniusDay = _currentGeniusDay();
        Miner memory miner = minerStore[minerAddress][minerId];
        uint256 promiseEndDay = miner.startDay + miner.promiseDays;

        require(
            (miner.policy && localCurrentGeniusDay >= promiseEndDay + 275) ||
                (!miner.policy && localCurrentGeniusDay >= promiseEndDay + 440),
            "e:shutdownMiner:notenoughdays"
        );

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

        if (miner.lemClaimDay > 0) {
            uint256 lemRewardsClaimed;

            if (miner.lemClaimDay > promiseEndDay + 7) {
                //TODO this should be promiseEndDay + 7
                lemRewardsClaimed =
                    (miner.lemClaimDay - (promiseEndDay + 7)) *
                    minerDailyLateFee;
            }

            uint256 minerPps = calendar.minerTotalPps(
                miner.startDay,
                promiseEndDay - 1,
                miner.policy
            );

            uint256 remainingLateFees = miner.principal +
                (minerPps * miner.rewardShares) -
                lemRewardsClaimed;
            uint256 executorRewards = (remainingLateFees * PHI_NPOW_3) /
                PHI_PRECISION;

            ERC20(address(this)).transfer(msg.sender, executorRewards);

            _penaltyRedistribution(remainingLateFees - executorRewards);

            minerStore[minerAddress][minerId].ended = true;
            minerPopulation[getMinerOrder(miner.principal)]--;

            emit ShutdownExecutorReward(minerId, msg.sender, executorRewards);
        } else {
            if (!miner.policy) {
                calendar.decBasicShares(miner.rewardShares);
            } else {
                calendar.decAdvShares(miner.rewardShares);
            }
            minerStore[minerAddress][minerId].ended = true;
        }
    }

    /** @notice PUBLIC
        @return currentDay human readable
        @return lastSummarizedDay
     */
    function geniusDaysSnapshot() external view returns (uint256, uint256) {
        return (_currentGeniusDay() + 1, calendar.getGeniusDay() - 1);
    }

    /** @notice PUBLIC
        @return totalSupply
        @return burnedSupply
     */
    function supplySnapshot() external view returns (uint256, uint256) {
        return (totalSupply(), calendar.getBurnedSupply());
    }

    function removeMinerFromAuctionPool(address minerAddress, uint256 minerId)
        public
    {}

    function transferToTest(address _to, uint256 _amount) public {
        ERC20(address(this)).transfer(_to, _amount);
    }

    /** @notice DESTROY FOR PRODUCTION */
    // TODO DESTROY FOR PRODUCTION
    function switchRoot() external {
        MERKLE_ROOT = MERKLE_TEST_ROOT;
    }

    /*****************************************
     * Functions for Penalty Counter Delta
     ****************************************/

    function _increasePenaltyCounter(uint256 _genitoPrincipal) internal {
        uint256 percentile = getPercentile(_genitoPrincipal);
        penaltyCounter += _calcPenaltyCounter(percentile);
    }

    function getPercentile(uint256 _genitoPrincipal)
        public
        view
        returns (uint256)
    {
        uint256 maxOrder = _getMaxOrder();
        uint256 order = getMinerOrder(_genitoPrincipal);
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
    }

    function _calcPenaltyCounter(uint256 per) internal pure returns (uint256) {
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
        uint256 ret = y1 + ((y2 - y1) / (x2 - x1)) * (per - x1);
        return ret;
    }

    function mintSummaryReward(address _to, uint256 _amount) external {
        require(msg.sender == calendarAddress, "UNAUTHORIZED");
        _mint(_to, _amount);
    }

    function resetDailyPenalties() external {
        require(msg.sender == calendarAddress, "UNAUTHORIZED");
        dailyPenalties = 0;
    }

    function decreasePenaltyCounter() external {
        require(msg.sender == calendarAddress, "UNAUTHORIZED");
        penaltyCounter = (penaltyCounter * PHI_NPOW_1) / PHI_PRECISION;
    }
}
