// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./Utilities.sol";

contract Genius is ERC20, Utilities, ReentrancyGuard {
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

    //@TODO UNCOMMENT THIS ONCE CONTRACT SIZE IS ADDRESSED
    // function changeOaBeneficiary(address _oaBeneficiary) external {
    //     require(msg.sender == oaGrantor, "Unathorized");
    //     oaBeneficiary = _oaBeneficiary;

    //     stabilityPoolContract.setOaBeneficiary(_oaBeneficiary);
    // }

    //@TODO UNCOMMENT THIS ONCE CONTRACT SIZE IS ADDRESSED
    // function changeOaGrantor(address oaBeneficiaryPrivileged) external {
    //     require(msg.sender == oaGrantor, "Unathorized");
    //     oaGrantor = oaBeneficiaryPrivileged;

    //     stabilityPoolContract.setOaGrantor(oaBeneficiaryPrivileged);
    // }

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
        _mint(owner, amount * 9999 / 10000);
        calendar.decreaseBurnedSupply(amount * 9999 / 10000);
    }

    function handleAuctionPoolRemoval(address owner, uint256 minerIndex)
        external
    {
        require(msg.sender == auctionAddress, "Unauthorized");

        minerStore[owner][minerIndex].auctioned = false;
    }

    // TODO update collateral miner mapping if this is a debt miner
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

    function reserveSupply() public view returns (uint256) {
        return totalSupply() + calendar.getBurnedSupply() + advLockedSupply + basicLockedSupply;
    }

    function _penaltyRedistribution(bool minerPolicy, uint256 principalPenalties, uint256 rewardPenalties) internal {
        if (minerPolicy) {
            advLockedSupply -= principalPenalties;
        } else {
            basicLockedSupply -= principalPenalties;
        }
        calendar.increaseBurnedSupply(principalPenalties);
        uint totalPenalties = principalPenalties + rewardPenalties;
        uint redistributedPenalties = totalPenalties * PHI_PRECISION / PHI;
        dailyPenalties += redistributedPenalties;
        uint oaReceival = totalPenalties - redistributedPenalties 
            - totalPenalties * PHI_NPOW_3 / PHI_PRECISION;
        _mint(oaBeneficiary, oaReceival);
        calendar.decreaseBurnedSupply(oaReceival);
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

        if (_currentGeniusDay() <= 180 || destination == msg.sender) {
            ERC20(address(this)).transfer(destination, amount);
            emit Claim(destination, amount);
            return;
        }

        // the msg.sender will receive 100 GENI, and the remainder goes to the
        // lazy owner of the claim :)
        ERC20(address(this)).transfer(msg.sender, 100000000000);
        ERC20(address(this)).transfer(destination, amount - 100000000000);

        emit ClaimPost180(msg.sender, destination, amount);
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

    function burn(address owner, uint256 amount) external {
        require(
            msg.sender == stabilityPoolAddress ||
                msg.sender == address(this) ||
                msg.sender == auctionAddress,
            "Unauthorized"
        );
        _burn(owner, amount);
    }

    //@TODO UNCOMMENT THIS ONCE CONTRACT SIZE IS FIXED
    //TODO FIX usage of miner ID
    // function proofOfBenevolence(uint256 tokenAmount, uint256 minerId) public {
    //     if (tokenAmount > 0) {
    //         require(
    //             balanceOf(msg.sender) >= tokenAmount,
    //             "e:insufficientbalance"
    //         );
    //         _burn(msg.sender, tokenAmount);
    //         calendar.increaseBurnedSupply(tokenAmount);
    //     } else {
    //         //endMiner(msg.sender, minerId, true);
    //     }
    // }

    /** This function checks all miner config requirements, enforces calendar rules, and basic miner blackout days */
    function _checkEndMinerRequirements(
        Miner memory miner,
        address owner,
        uint256 minerIndex,
        uint256 currentDay,
        uint256 servedDays
    ) internal {
        require(owner == msg.sender, "u");
        require(servedDays > 0, "Served Days");
        require(!miner.auctioned, "Auction Activated");
        require(!miner.exodus, "Exodus Miner");
        require(!miner.ended, "Miner Ended");
        
        // NOTE: if miner.debtIssueRate > 0, then miner.policy will always be TRUE.
        if (miner.debtIssueRate > 0) {
            /** This is a debt miner */
            require(servedDays == miner.promiseDays, "Served Days Debt");

        } else {
            if (!miner.policy) {
                uint256 penaltyMultiplier = _penaltyMultiplier(miner.penaltyDelta);
                /** This is a basic miner */
                uint256 phi_0_1 = PHI_PRECISION / 10;
                uint256 min = _min(
                    PHI_NPOW_2,
                    phi_0_1 * penaltyMultiplier * PHI_PRECISION / PHI_POW_35 / PENALTY_COUNTER_PRECISION
                );
                uint256 blackoutPeriod = _max(phi_0_1, min);
                uint256 blackoutDays = _max(0, miner.promiseDays * blackoutPeriod / PHI_PRECISION - 1);

                require(
                    servedDays == miner.promiseDays ||
                        (blackoutDays <= servedDays &&
                            servedDays + blackoutDays < miner.promiseDays),
                    "Blackout"
                );
                require(
                    currentDay < miner.startDay + miner.promiseDays + 7 + 443,
                    "Shutdown Miner"
                );
            } else {
                /** This is an advanced miner */
                if (servedDays < miner.promiseDays) {
                    require(servedDays >= 180, "Adv Miner End Early");
                }
                require(
                    currentDay < (miner.startDay + miner.promiseDays + 7 + 268),
                    "Advanced Miner needs to be shutdown"
                );
            }
        }
        minerStore[owner][minerIndex].ended = true;
    }
    function _eemPenalty(Miner memory miner, uint256 rewards, uint256 servedDays) internal view returns(uint256 eemPenalty) {
        return _min(
            miner.principal + rewards,
            _penaltyMultiplier(miner.penaltyDelta) * miner.promiseDays *
                PHI_NPOW_1 * rewards / servedDays
                / PHI_PRECISION / PENALTY_COUNTER_PRECISION
        );
    }
    
    function _lemDailyFee(Miner memory miner, uint256 rewards, uint256 phiPolicy) internal view returns(uint256 lemDailyFee) {
        return _min(
            miner.principal + rewards,
            _ceiling(
                (miner.principal + rewards) * phiPolicy / 7 / 100,
                PHI_PRECISION
            ) / PHI_PRECISION
        );
    }

    function _lemClaimed(Miner memory miner, uint256 firstLateDay, uint256 phiPolicy) internal view returns(uint256 lemClaimed) {
        if (miner.lemClaimDay > 0) {
            uint256 lemClaimDailyFee = _min(
                miner.principal,
                _ceiling(
                    miner.principal * phiPolicy / 7 / 100,
                    PHI_PRECISION
                ) / PHI_PRECISION
            );
            lemClaimed = _max(
                0,
                _min(
                    miner.principal,
                    (miner.lemClaimDay - firstLateDay) * lemClaimDailyFee
                )
            );
        } else {
            lemClaimed = 0;
        }
        return lemClaimed;
    }

    function _lemPenalty(Miner memory miner, uint256 rewards, uint256 lateDayCount, uint256 lemDailyFee, uint256 lemClaimed ) internal view returns(uint256 lemPenalty) {
        return _max(
            0,
            _min(
                miner.principal + rewards,
                lateDayCount * lemDailyFee
            ) - lemClaimed
        );
    }

    function _lemRewardFee(Miner memory miner, uint256 rewards, uint256 lemPenalty, uint256 lemClaimed) internal view returns(uint256 lemRewardFee) {
        return  _max(
            0,
            _min(
                rewards,
                lemClaimed + lemPenalty - miner.principal
            )
        );
    }

    function _endMinerPenalties(
        Miner memory miner,
        uint256 servedDays,
        uint256 currentGeniusDay,
        uint256 rewards
    )
        internal
        returns (
            uint256 eemRewardFee,
            uint256 eemPrincipalFee,
            uint256 eemPenalty,
            uint256 lemRewardFee,
            uint256 lemPrincipalFee,
            uint256 lemPenalty
        )
    {
        if (servedDays < miner.promiseDays) {
            _increasePenaltyCounter(miner.principal);

            if (miner.policy) {
                //EEM Penalty = MIN(Principal + Rewards, Penalty Multiplier * Promise Days / φ / Served Days * Rewards)
                eemPenalty = _eemPenalty(miner, rewards, servedDays);
                eemPrincipalFee = _min(miner.principal, eemPenalty);
                eemRewardFee = _max(
                    0,
                    _min(
                        rewards,
                        eemPenalty - miner.principal
                    )
                );
            } else {
                eemRewardFee = _min(
                    rewards,
                    miner.promiseDays * PHI_NPOW_1 * rewards / servedDays / PHI_PRECISION
                );
                // eemRewardFee = EEM Penalty
                eemPenalty = eemRewardFee;
                eemPrincipalFee = 0;
            }
        } else {
            //Miner served all of their promise days
            uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
            uint256 lateDayCount = currentGeniusDay - firstLateDay;
            if (lateDayCount > 0) {
                uint256 phiPolicy = miner.policy ? PHI_POW_2 : PHI;
                uint256 lemDailyFee = _lemDailyFee(miner, rewards, phiPolicy);
                uint256 lemClaimed = _lemClaimed(miner, firstLateDay, phiPolicy);

                lemPenalty = _lemPenalty(miner, rewards, lateDayCount, lemDailyFee, lemClaimed);
                lemPrincipalFee = _min(miner.principal, lemClaimed + lemPenalty);
                lemRewardFee = _lemRewardFee(miner, rewards, lemPenalty, lemClaimed);
            }
        }

        _penaltyRedistribution(miner.policy, eemPrincipalFee + lemPrincipalFee,
            eemRewardFee + lemRewardFee);

        return (
            eemRewardFee,
            eemPrincipalFee,
            eemPenalty,
            lemRewardFee,
            lemPrincipalFee,
            lemPenalty
        );
    }

    function _neemPayout(
        uint256 principal,
        uint256 rewards,
        uint256 curGenDay,
        uint256 promiseEndDay,
        uint256 eemPenalty
    ) internal view returns (uint256) {
        return principal + rewards - (curGenDay < promiseEndDay ? eemPenalty : 0);
    }

    function _newShareRate(Miner memory miner, uint256 neemPayout) internal view returns(uint256 newShareRate) {
        newShareRate = (neemPayout * PHI_PRECISION +
            _min(
                neemPayout * PHI_POW_PHI,
                (neemPayout *
                    _min(
                        4444 * PHI_PRECISION,
                        _ceiling(
                            miner.promiseDays *
                                (PHI_PRECISION + PHI_NPOW_3),
                            PHI_PRECISION
                        ) - PHI_PRECISION
                    )) /
                    1456
            ) +
            neemPayout * _min(neemPayout * PHI_PRECISION, PHI * 10**17) / 10**18) /
            miner.rewardShares /
            PHI_PRECISION;
        return newShareRate;
    }

    function _manageEndMinerShares(
        Miner memory miner,
        uint256 currentGeniusDay,
        uint256 eemPenalty,
        uint256 lemPenalty,
        uint256 rewards
    ) internal {
        if (miner.lemClaimDay == 0) {
            if (!miner.policy) {
                calendar.decBasicShares(miner.rewardShares);
            } else {
                calendar.decAdvShares(miner.rewardShares);
            }
        }

        uint256 neemPayout = _neemPayout(
            miner.principal,
            rewards,
            currentGeniusDay,
            miner.startDay + miner.promiseDays,
            eemPenalty
        ); // NEEMP - Non-Early End Mining Payout

        if (neemPayout >= miner.principal) {
            // calculate new Share Rate
            uint256 newShareRate = _newShareRate(miner, neemPayout);
            calendar.setShareRate(newShareRate);
        }
    }

    // TODO implement
    function _manageCollateralMinerPayouts(
        address owner,
        uint256 netPrincipalPayout,
        uint256 netRewardsPayout,
        bool benevolence
    ) internal  {
        if (netPrincipalPayout > 0) {
            advLockedSupply -= netPrincipalPayout;
            if (!benevolence) {
                _mint(owner, netPrincipalPayout);
            }
        }
        if (netRewardsPayout > 0) {
            calendar.decreaseBurnedSupply(netRewardsPayout);
            if (!benevolence) {
                _mint(owner, netRewardsPayout);
            }
        }
    }

    function _manageMinerPayouts(
        Miner memory miner,
        address owner,
        uint256 eemPrincipalFee,
        uint256 lemPrincipalFee,
        uint256 eemRewardFee,
        uint256 lemRewardFee,
        uint256 rewards,
        bool benevolence
    ) internal {
        uint256 netPrincipalPayout = miner.principal - _max(eemPrincipalFee, lemPrincipalFee);
        uint256 netRewardsPayout = rewards - _max(eemRewardFee, lemRewardFee);

        if (miner.policy) {
            if (netPrincipalPayout > 0) {
                advLockedSupply -= netPrincipalPayout;
            }
        } else {
            if (netPrincipalPayout > 0) {
                basicLockedSupply -= netPrincipalPayout;
            }
        }

        if (netRewardsPayout > 0) {
            calendar.decreaseBurnedSupply(netRewardsPayout);
        }

        if (!benevolence) {
            _mint(owner, netPrincipalPayout);
            _mint(owner, netRewardsPayout);
        }
    }

    function _endMinerDeep(address owner, uint256 minerIndex, uint256 rewards, bool benevolence) internal {
        Miner memory miner = minerStore[owner][minerIndex];
        uint256 currentGeniusDay = _currentGeniusDay();
        uint256 servedDays = (
            currentGeniusDay < (miner.startDay + miner.promiseDays)
                ? currentGeniusDay
                : (miner.startDay + miner.promiseDays)
            ) - miner.startDay;

        // Start Phase EM_03
        (
            uint256 eemRewardFee,
            uint256 eemPrincipalFee,
            uint256 eemPenalty,
            uint256 lemRewardFee,
            uint256 lemPrincipalFee,
            uint256 lemPenalty
        ) = _endMinerPenalties(
            miner,
            servedDays,
            currentGeniusDay,
            rewards
        );
 
        // Start Phase EM_04
 
        _manageEndMinerShares(
            miner,
            currentGeniusDay,
            eemPenalty,
            lemPenalty,
            rewards
        );        

        if (miner.debtIssueRate > 0) {
            // Go to EM_05B Manage Collateral Payouts
            address localOwner = owner;
            uint256 localRewards = rewards;
            bool localBenevolence = benevolence;
            uint256 localMinerIndex = minerIndex;
            Miner memory localMiner = miner;
            uint256 localCurrentGeniusDay = currentGeniusDay;
 
            uint256 availablePrincipal = localMiner.principal - lemPrincipalFee;
            uint256 minerSettlementAmount = stabilityPoolContract.clearGeniusDebt(localMiner, availablePrincipal, localMinerIndex, localOwner, localCurrentGeniusDay);
            uint256 netPrincipalPayout = availablePrincipal - minerSettlementAmount;
            uint256 netRewardsPayout = localRewards - lemRewardFee;
            _manageCollateralMinerPayouts(localOwner, netPrincipalPayout, netRewardsPayout, localBenevolence);
                
        } else {
            // Go to EM_05A Manage Payouts
            address localOwner = owner;
            uint256 localRewards = rewards;
            bool localBenevolence = benevolence;
            Miner memory localMiner = miner;
 
            _manageMinerPayouts(
                localMiner,
                localOwner,
                eemPrincipalFee,
                lemPrincipalFee,
                eemRewardFee,
                lemRewardFee,
                localRewards,
                localBenevolence
            );
        }
    }

    function endMiner(
        address owner,
        uint256 minerIndex,
        bool benevolence
    ) public {
        Miner memory miner = minerStore[owner][minerIndex];

        uint256 currentGeniusDay = _currentGeniusDay();
        uint256 servedDays = (
            currentGeniusDay < (miner.startDay + miner.promiseDays)
                ? currentGeniusDay
                : (miner.startDay + miner.promiseDays)
        ) - miner.startDay;

        _checkEndMinerRequirements(
            miner,
            owner,
            minerIndex,
            currentGeniusDay,
            servedDays
        );

        // Start Phase EM_02 Summarize Served Days
        //uint256 lastServedDay = miner.startDay + servedDays - 1;
        uint256 lastSummarizedDay = calendar.getGeniusDay() - 1;

        //if (lastServedDay > lastSummarizedDay) {
        if ((miner.startDay + servedDays - 1) > lastSummarizedDay) {
            //calendar.localSummarizeGeniusDay(lastServedDay - lastSummarizedDay, msg.sender);
            calendar.localSummarizeGeniusDay((miner.startDay + servedDays - 1) - lastSummarizedDay, msg.sender);
        }

        if (servedDays < miner.promiseDays) {
            //calendar.localSummarizeGeniusDay(_currentGeniusDay() - lastServedDay, msg.sender);
            calendar.localSummarizeGeniusDay(_currentGeniusDay() - (miner.startDay + servedDays - 1), msg.sender);
            calendar.local10daySummary(1, msg.sender);
            calendar.local100daySummary(1, msg.sender);
            calendar.local1000daySummary(1, msg.sender);
        }

        uint256 rewards = GENIUS_PRECISION * miner.rewardShares *
            //calendar.minerTotalPps(miner.startDay, lastServedDay, miner.policy)
            calendar.minerTotalPps(miner.startDay, (miner.startDay + servedDays - 1), miner.policy)
            / (SHARE_PRECISION * SHARE_PRECISION);

        // End Phase EM_02
         _endMinerDeep(owner, minerIndex, rewards, benevolence);

        emit EndMiner(owner, minerIndex, benevolence);
    }

    /**
     * based on reserveSupply.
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
        uint256 _reserveSupply = reserveSupply();
        for (uint256 i = 0; !flag; i++) {
            if (_reserveSupply / (10**i) < 10) {
                flag = true;
                maxOrder = i;
            }
        }
    }

    function getMinerPopulation(uint256 _order) public view returns (uint256) {
        return minerPopulation[_order];
    }

    /** 
     * @notice minerPenaltyDelta must be passed in as 12 decimal precision
     * Penalty Multiplier = MAX(0, Penalty Counter - Penalty Delta) * φ^-5 + 1 
     */
    /*
      @notice Calculates the penaltyMultiplier for a miner. MAX(0, Penalty Counter - Penalty Delta) * φ^-5 + 1
      @param minerPenaltyDelta - penaltyDelta from the miner that the penaltyMultiplier is being calculated for
      @return PHI PRECISION value
    */
    function _penaltyMultiplier(uint256 minerPenaltyDelta)
        public
        view
        returns (uint256)
    {
        return _max(
            0,
            penaltyCounter - minerPenaltyDelta
        ) * PHI_NPOW_5
            / PHI_PRECISION + PENALTY_COUNTER_PRECISION;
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

    //@TODO UNCOMMENT THIS ONCE CONTRACT SIZE IS FIXED
    // function proofOfExodus() public {
    //     uint256 balance = balanceOf(msg.sender);
    //     if (balance > 0) {
    //         _burn(msg.sender, balance);
    //         calendar.increaseBurnedSupply(balance);
    //     }

    //     for (uint256 i = 0; i < minerStore[msg.sender].length; i++) {
    //         minerStore[msg.sender][i].exodus = true;
    //     }
    // }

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
        // we are upscaling genito principal to compare accurately with the raw PHI number
        // MIN(Genitos, φ/10 * 10^18)
        // genitoSizeBonus = Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18 / PHI_PRECISION (from previous upscaling)
        cappedSizeBonus = _genitoPrincipal * _min(_genitoPrincipal * PHI_PRECISION, PHI * 10**17) / 10**18 / PHI_PRECISION;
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
        require(_geniPrincipal > 0, "T");
        require(_promiseDays <= 4444 && _promiseDays > 0, "d");

        if (_miningPolicy && _promiseDays < 90) revert("F");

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
            promiseDays: start == 1 ? _promiseDays + 1 : _promiseDays,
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
            advLockedSupply += _geniPrincipal;
        } else {
            calendar.incBasicSharesNext(rewardShares);
            basicLockedSupply += _geniPrincipal;
        }

        minerPopulation[getMinerOrder(_geniPrincipal)]++;

        _burn(msg.sender, _geniPrincipal);

        emit NewGeniusMiner(msg.sender, miner);
    }

    function _geniusBonusMultiplier(uint256 _currentDay)
        internal
        pure
        returns (uint256 multiplier)
    {
        uint256 floor = _currentDay / 4;
        multiplier = 10000 * (295 - _min(floor * 4 * 10, 290)) / 295;
    }

    function claimLostMintBonus() external {
        require(msg.sender == oaGrantor, "Unauthorized");
        require(_currentGeniusDay() > 31, "Too Soon");
        _mint(oaBeneficiary, oaLegacyGeniusMintableBalance);
    }

    /**
        @notice this is an internal helper function to update the current mint summary
    */
    function _updateMintSummary(
        uint256 _currentDay,
        uint256 _legacyGenius
    ) public returns (uint256) {
        MintSummary storage summary = mintSummary;

        // check max burnable out of bounds condition
        uint256 legacyGenius = _legacyGenius;
        uint256 mintedGenius = _legacyGenius / LGENI_GENI_DIFF_PRECISION;
        if (_legacyGenius + summary.actualBurned > summary.maxBurnableLegacy) {
            // threshold exceeded, take the difference and set the above values
            legacyGenius =
                _legacyGenius +
                summary.actualBurned -
                summary.maxBurnableLegacy;
            mintedGenius = legacyGenius / LGENI_GENI_DIFF_PRECISION;
        }

        // at this point, the current day falls outside of the current periods range, so the mint summary store must be updated.
        uint256 nextMultiplier = _geniusBonusMultiplier(_currentDay);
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
        @dev creates a new genius miner with legacy tokens
     */
    function mintGeniusMiner(uint256 _legacyGeni, uint256 _promiseDays) public {
        require(_legacyGeni > 0, "T");
        require(_promiseDays <= 4444 && _promiseDays >= 90, "d");

        calendar.localSummarizeGeniusDay(0, msg.sender);

        uint256 geniusDay = _currentGeniusDay();
        uint256 geniusTotal = (
            _updateMintSummary(geniusDay, _legacyGeni)
        ) / 10;
        require(geniusTotal > 0, "T");

        uint256 rewardShares = _calculateRewardShares(
            geniusTotal,
            _promiseDays
        );

        uint256 start = geniusDay + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: geniusTotal,
            promiseDays: start == 1 ? _promiseDays + 1 : _promiseDays,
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
        calendar.incAdvSharesNext(rewardShares);
        advLockedSupply += geniusTotal;
        minerPopulation[getMinerOrder(geniusTotal)]++;

        legacyGeni.transferFrom(msg.sender, address(0), _legacyGeni);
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

        // NOTE: this requirement is performed in the Stability Pool
        //require(principal > 0, "T");

        // NOTE: this requirement is performed in the Stability Pool
        //require(promiseDays <= 4444 && promiseDays >= 90, "d");

        calendar.localSummarizeGeniusDay(0, owner);

        uint256 rewardShares = _calculateRewardShares(principal, promiseDays);

        uint256 start = _currentGeniusDay() + 1;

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
        calendar.incAdvSharesNext(rewardShares);
        advLockedSupply += principal;
        minerPopulation[getMinerOrder(principal)]++;

        emit NewGeniusMiner(msg.sender, miner);
    }

    //  shares function
    function releaseShares(address minerAddress, uint256 minerId) public nonReentrant{
        // Require: Miner Ended is False
        Miner memory miner = minerStore[minerAddress][minerId];
        require(
            !miner.ended,
            "e:releaseShares: Miner Ended should be FALSE"
        );

        // Require: Miner LEM Claim Day == 0
        require(miner.lemClaimDay == 0, "e:releaseShares: Miner LEM Claim Day should be 0");

        uint256 promiseEndDay = miner.startDay + miner.promiseDays;
        uint256 cgd = _currentGeniusDay();

        // Require: CGD >= Promise End Day
        require(cgd >= promiseEndDay, "e:releaseShares: Promise End Day not passed");

        // Set the Miner LEM Claim Day to CGD
        minerStore[minerAddress][minerId].lemClaimDay = cgd;

        //(Simple / Adv) Shares -= Miner Reward Shares
        uint256 dailyLateFee;
        uint256 ceil;
        if (miner.policy) {
            calendar.decAdvShares(miner.rewardShares);
            // Need to consider PHI precision
            ceil = _ceiling(miner.principal * PHI_POW_2 / 7 / 100, PHI_PRECISION) / PHI_PRECISION;
        } else {
            calendar.decBasicShares(miner.rewardShares);
            // Need to consider PHI precision
            ceil = _ceiling(miner.principal * PHI / 7 / 100, PHI_PRECISION) / PHI_PRECISION;
        }

        // Calculate Daily Late Fee
        dailyLateFee = _min(miner.principal, ceil);

        // Calculate the LEM Release Reward
        uint256 firstLateDay = promiseEndDay + 7;
        uint256 lateDayCount = cgd - firstLateDay;
        uint256 lemReleaseReward = _min(miner.principal, _max(0, lateDayCount) * dailyLateFee);

        // Check if the miner is under auction and the auction has zero bids.
        if (miner.auctioned) {
            if (auctionHouse.verifyAuctionNoBid(minerAddress, minerId)) {
                auctionHouse.cancelAuction(minerAddress, minerId);
            }
        }

        if (lemReleaseReward > 0) {
            if (miner.policy) {
                advLockedSupply -= lemReleaseReward;
            } else {
                basicLockedSupply -= lemReleaseReward;
            }

            // Is this a collateral miner?
            if (miner.debtIssueRate > 0) {
                // get the miner's collateral token address
                address colToken = stabilityPoolContract.getMinerColAddress(minerAddress, minerId);
                // settlement principal is equal to lemReleaseReward
                // settlement fee days is equal to lateDayCount
                stabilityPoolContract.settleGeniusDebt(colToken, lemReleaseReward, lateDayCount);
            } else {
                _mint(msg.sender, lemReleaseReward);
            }
            emit LemRewardsClaimEvent(msg.sender, lemReleaseReward);
        }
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
     * @dev compare two numbers and return greater one.
     * @param a number a
     * @param b number b
     * @return greater value
     */
    function _max(uint256 a, uint256 b) internal pure returns (uint256) {
        return a > b ? a : b;
    }

    //Begin shutdownMiner function
    function shutdownMiner(address minerAddress, uint256 minerId) public {
        Miner memory miner = minerStore[minerAddress][minerId];
        // First Late Day = Start Day + Promise Days + 7
        uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
        // Miner Policy true? Forced Shutdown Day = First Late Day + 268 : Forced Shutdown Day = First Late Day + 433
        uint256 forcedShutdownDay = miner.policy ? firstLateDay + 268 : firstLateDay + 433;
        // Require: Current Genius Day >= Forced Shutdown Day
        require(_currentGeniusDay() >= forcedShutdownDay, "not enough days");
        // Require: miner.ended = False
        require(!miner.ended, "miner already ended");
        // Set Miner "ended" to True.
        minerStore[minerAddress][minerId].ended = true;
        uint lemClaimed;
        // LEM Claim Day > 0
        if(miner.lemClaimDay > 0) {
            uint lemClaimDailyFee;
            if(!miner.policy) {
                lemClaimDailyFee = _min(miner.principal, _ceiling(miner.principal * PHI / 7 / 100, PHI_PRECISION) / PHI_PRECISION);
            } else {
                lemClaimDailyFee = _min(miner.principal, _ceiling(miner.principal * PHI_POW_2 / 7 / 100,  PHI_PRECISION) / PHI_PRECISION);
            }
            lemClaimed = _max(0, _min(miner.principal, (miner.lemClaimDay - firstLateDay) * lemClaimDailyFee));
        }

        uint netPrincipal = _max(0, miner.principal - lemClaimed);
        uint rewards = GENIUS_PRECISION * miner.rewardShares *
            calendar.minerTotalPps(miner.startDay, miner.startDay + miner.promiseDays - 1, miner.policy)
            / (SHARE_PRECISION * SHARE_PRECISION);
        uint netPayout = netPrincipal + rewards;

        // Start Phase EM_04
        _manageShutdownMinerShares(miner, forcedShutdownDay, rewards);
        // End Phase EM_04

        uint maxTxRewards = netPayout * PHI_NPOW_3 / PHI_PRECISION;
        uint txPrincipalRewards = _min(netPrincipal, maxTxRewards);

        uint txPerformanceRewards;
        uint principalToRedistribute;
        uint rewardsToRedistribute;

        if(miner.debtIssueRate > 0) {
            address colAddr = stabilityPoolContract.getMinerColAddress(minerAddress, minerId);
            uint256 minerSettlementAmount = stabilityPoolContract.clearGeniusDebt(miner, netPrincipal, minerId, colAddr, _currentGeniusDay());
            uint principalSettled = _min(txPrincipalRewards, minerSettlementAmount);
            // NOTE: the old line might be resulted in underflow error, should compare them
            txPerformanceRewards = _max(0,  maxTxRewards - principalSettled);
            principalToRedistribute = 0;
            // uint rewardsToRedistribute = rewards - txPerformanceRewards; // underflow case
            rewardsToRedistribute = rewards - txPerformanceRewards;

        } else {
            txPerformanceRewards = _max(0, maxTxRewards - netPrincipal); //Removed underflow issue
            principalToRedistribute = _max(0, netPrincipal - txPrincipalRewards);//Removed underflow issue
            rewardsToRedistribute = _max(0, rewards - txPerformanceRewards);//Removed underflow issue
        }

        _penaltyRedistribution(miner.policy, principalToRedistribute, rewardsToRedistribute);

        _mint(msg.sender, txPrincipalRewards);
        _mint(msg.sender, txPerformanceRewards);
    }

    function _manageShutdownMinerShares(
        Miner memory miner, uint256 forcedShutdownDay, uint256 rewards
    ) internal {

        if (miner.lemClaimDay == 0) {
            if (!miner.policy) {
                calendar.decBasicShares(miner.rewardShares);
            } else {
                calendar.decAdvShares(miner.rewardShares);
            }
        }

        uint256 neemPayout = miner.principal + rewards;

        uint256 newShareRate = (neemPayout * PHI_PRECISION +
            _min(
                neemPayout * PHI_POW_PHI,
                (neemPayout *
                    _min(
                        4444 * PHI_PRECISION,
                        _ceiling(
                            miner.promiseDays *
                                (PHI_PRECISION + PHI_NPOW_3),
                            PHI_PRECISION
                        ) - PHI_PRECISION
                    )) /
                    1456
            ) +
            neemPayout * _min(neemPayout * PHI_PRECISION, PHI * 10**17) / 10**18) /
            miner.rewardShares /
            PHI_PRECISION;
        calendar.setShareRate(newShareRate);
    }

    /*****************************************
     * Functions for Penalty Counter Delta
     ****************************************/

    function deltaPenaltyCounter(uint256 _genitoPrincipal) public returns(uint256) {
        return _deltaPenaltyCounter(_genitoPrincipal);
    }

    function increasePenaltyCounter(uint256 _genitoPrincipal) public {
        _increasePenaltyCounter(_genitoPrincipal);
    }

    function _increasePenaltyCounter(uint256 _genitoPrincipal) internal {
        penaltyCounter += _deltaPenaltyCounter(_genitoPrincipal);
    }

    function _deltaPenaltyCounter(uint256 _genitoPrincipal) internal returns(uint256) {
        uint256 percentile = getPercentile(_genitoPrincipal);
        return _calcPenaltyCounter(percentile);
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
