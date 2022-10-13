// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-ERC20Permit.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "./Utilities.sol";


contract Genius is ERC20, ERC20Permit, Utilities, ReentrancyGuard {
    constructor(
        address _oaGrantor,
        address _oaBeneficiary
    ) ERC20("Genius", "GENI") ERC20Permit("Genius") {
        oaGrantor = _oaGrantor;
        oaBeneficiary = _oaBeneficiary;
        _mint(address(this), 240000000000000000000);
    }

    /**
     * @notice public facing pure, returns decimal precision value of genius
     */
    function decimals() public pure override returns (uint8) {
        return GENIUS_DECIMALS;
    }

    /**
     * @dev only callable by oaGrantor, set oaBeneficiary address
     */
    function changeOaBeneficiary(address _oaBeneficiary) external {
        require(msg.sender == oaGrantor, "u");
        oaBeneficiary = _oaBeneficiary;
        stabilityPoolContract.setOaBeneficiary(_oaBeneficiary);
    }

    /**
     * @dev only callable by oaGrantor, change oaGrantor
     */
    function changeOaGrantor(address oaBeneficiaryPrivileged) external {
        require(msg.sender == oaGrantor, "u");
        oaGrantor = oaBeneficiaryPrivileged;
        stabilityPoolContract.setOaGrantor(oaBeneficiaryPrivileged);
    }

    /**
     * @notice public facing, shielded. Only OA can set the auction.
     * @notice auction house must be set before auction functions are operable
     */
    function setAuctionContract(address _auction) external {
        require(msg.sender == oaGrantor, "u");
        require(auctionAddress == address(0), "u");
        auctionAddress = _auction;
        auctionHouse = IGeniusAuction(_auction);
    }

    /**
     * @dev only callable by oaGrantor, set stability pool address (only callable once)
     */
    function setStabilityPoolAddress(address _stabilityPool) external {
        require(msg.sender == oaGrantor, "u");
        require(stabilityPoolAddress == address(0), "u");
        stabilityPoolAddress = _stabilityPool;
        stabilityPoolContract = IStabilityPool(stabilityPoolAddress);
    }

    /**
     * @dev only callable by oaGrantor, set calendar address and calls setters on calendar and auction (only callable once)
     */
    function setCalendarContract(address _calendar) external {
        require(msg.sender == oaGrantor, "u");
        require(calendarAddress == address(0), "u");
        calendarAddress = _calendar;
        calendar = IGeniusCalendar(_calendar);
        auctionHouse.setCalendarContract(_calendar);
    }

    /**
     * @dev only callable by oaGrantor, set penalty address and calls setters on calendar, stability pool and auction (only callable once)
     */
    function setPenaltyContract(address _pcAddress) external {
        require(msg.sender == oaGrantor, "u");
        require(penaltyAddress == address(0), "u");
        require(calendarAddress != address(0), "1");
        require(stabilityPoolAddress != address(0), "2");
        require(auctionAddress != address(0), "3");
        penaltyContract = IPenaltyCounter(_pcAddress);
        penaltyAddress = _pcAddress;
        calendar.setPenaltyContract(_pcAddress);
        stabilityPoolContract.setPenaltyContract(_pcAddress);
        auctionHouse.setPenaltyAddress(_pcAddress);
    }

    /**
     * @dev only callable by oaGrantor, sets miners address and calls setters on auction, calendar and stability pool (only callable once)
     */
    function setMinersContract(address _minersAddress) external {
        require(msg.sender == oaGrantor, "u");
        require(minersAddress == address(0), "u");
        minersAddress = _minersAddress;
        minersContract = IMiners(_minersAddress);
        auctionHouse.setMinersContract(_minersAddress);
        calendar.setMinersContract(_minersAddress);
        stabilityPoolContract.setMinersContract(_minersAddress);
        penaltyContract.setMinersContract(_minersAddress);
    }

    function setHexodusContract(address _hexodus) external {
        require(msg.sender == oaGrantor, "u");
        hexodusAddress = _hexodus;
        minersContract.setHexodusContract(_hexodus);
    }

    /**
     * @dev only callable by auction, mints bid amount of genius minus an outbid fee back to specified owner
     * @param owner owner of the bid
     * @param amount amount of original bid
     */
    function handleAuctionOutBid(address owner, uint256 amount) external {
        require(msg.sender == auctionAddress, "u");
        _mint(owner, amount * 9999 / 10000);
        calendar.decreaseBurnedSupply(amount * 9999 / 10000);
    }

    /**
     * @dev only callable by auction, handles miner transfer logic after auction is a success
     * @param prevOwner previous owner address
     * @param minerIndex index of the miner to transfer
     * @param newOwner new owner address
     * @param sellerAmount auction sale portion of the original owner
     * @param oaAmount amount to mint to OA
     */
    function handleMinerOwnershipTransfer(
        address prevOwner,
        uint256 minerIndex,
        address newOwner,
        uint256 sellerAmount,
        uint256 oaAmount,
        uint256 toAdvancedMiners
    ) external {
        require(msg.sender == auctionAddress, "u");
        // For the Previous Owner: set transferred to true.
        minersContract.setMinerStoreTransferred(prevOwner, minerIndex, true);

        // For the New Owner: auctioned and transferred are both FALSE
        Miner memory miner = minersContract.minerStore(prevOwner, minerIndex);
        // push miner before transfer update to new user
        miner.auctioned = false;
        miner.transferred = false;
        minersContract.addMiner(newOwner, miner);

        // Handle the transfer of the collateral record (if one exists)
        if (miner.debtIssueRate > 0) {
            stabilityPoolContract.newMinerCollateralToken(
                newOwner,
                stabilityPoolContract.getMinerColAddress(prevOwner, minerIndex),
                minersContract.minerStoreLength(newOwner) - 1
            );
        }

        if (oaAmount > 0) {
            _mint(oaBeneficiary, oaAmount);
        }

        if (sellerAmount > 0) {
            _mint(prevOwner, sellerAmount);
        }

        if (toAdvancedMiners > 0) {
            dailyPenalties += toAdvancedMiners;
        }

        calendar.decreaseBurnedSupply(sellerAmount + oaAmount);
        emit OwnershipTransfer(prevOwner, newOwner);
    }

    /**
     * @dev helper for the current day number since launch time
     * @return Current day number (zero-based)
     */
    function getCurrentGeniusDay() public view returns (uint256) {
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

    /**
     * @dev PUBLIC FACING VIEW, view function that returns the total reserved supply accounting
     */
    function reserveSupply() public view returns (uint256) {
        return totalSupply() + calendar.burnedSupply() + advLockedSupply + basicLockedSupply;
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
    ) external nonReentrant {
        require(canClaim(destination, amount, merkleProof), "I");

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

    /**
     * @dev only callable by stability pool, auction or miners, burns genius 
     */
    function burn(address owner, uint256 amount) public {
        require(
            msg.sender == stabilityPoolAddress ||
            msg.sender == auctionAddress ||
            msg.sender == minersAddress ||
            msg.sender == hexodusAddress,
            "u"
        );
        _burn(owner, amount);
    }

    /** This function checks all miner config requirements, enforces calendar rules, and basic miner blackout days */
    function _checkEndMinerRequirements(
        Miner memory miner,
        address owner,
        uint256 minerIndex,
        uint256 currentDay,
        uint256 servedDays
    ) internal {
        require(servedDays > 0, "D");
        require(!miner.auctioned, "A");
        require(!miner.exodus, "x");
        require(!miner.ended && !miner.transferred, "f");

        // NOTE: if miner.debtIssueRate > 0, then miner.policy will always be TRUE.
        if (miner.debtIssueRate > 0) {
            /** This is a debt miner */
            require(servedDays == miner.promiseDays, "v");

        } else {
            if (!miner.policy) {
                /** This is a basic miner */
                uint256 penaltyMultiplier = penaltyContract.multiplier(miner.penaltyDelta);
                uint256 phi_0_1 = PHI_PRECISION / 10;

                // Strict calculation
                // uint256 min = _min(
                //     PHI_NPOW_2 / PHI_PRECISION,
                //     phi_0_1 * PHI_NPOW_35 * penaltyMultiplier / (PHI_PRECISION * PHI_PRECISION * PENALTY_COUNTER_PRECISION)
                // );
                // uint256 blackoutPeriod = _max(phi_0_1 / PHI_PRECISION, min);
                uint256 min = _min(
                    PHI_NPOW_2 * PHI_PRECISION * PENALTY_COUNTER_PRECISION,
                    phi_0_1 * PHI_NPOW_35 * penaltyMultiplier
                ) / (PHI_PRECISION * PENALTY_COUNTER_PRECISION);
                uint256 blackoutPeriod = _max(phi_0_1, min);
                uint256 blackoutDays = miner.promiseDays * blackoutPeriod / PHI_PRECISION;
                blackoutDays = blackoutDays > 0 ? blackoutDays - 1 : 0;

                require(
                    servedDays == miner.promiseDays ||
                        (blackoutDays <= servedDays &&
                            servedDays + blackoutDays < miner.promiseDays),
                    "B"
                );
                require(
                    currentDay < miner.startDay + miner.promiseDays + 7 + 443,
                    "M"
                );
            } else {
                /** This is an advanced miner */
                if (servedDays < miner.promiseDays) {
                    require(servedDays >= 180, "R");
                }
                require(
                    currentDay < (miner.startDay + miner.promiseDays + 7 + 268),
                    "S"
                );
            }
        }
        minersContract.setMinerEnded(owner, minerIndex, true);
        penaltyContract.decMinerPopulation(miner.principal);
    }

    /**
     * @dev INTERNAL, calculates eem penalties
     */
    function _neemPayout(
        uint256 principal,
        uint256 rewards,
        uint256 curGenDay,
        uint256 promiseEndDay,
        uint256 eemPenalty
    ) internal view returns (uint256) {
        return principal + rewards - (curGenDay < promiseEndDay ? eemPenalty : 0);
    }

    /**
     * @dev INTERNAL, calculates new share rate based on eem payout
     */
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

    /**
     * @dev manage share rate calculations for end miner functionality
     */
    function _manageSystemShares(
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
            calendar.setShareRate(_newShareRate(miner, neemPayout));
        }
    }

    /**
     * @dev send collateral miner payouts for ended miners
     */
    function _manageCollateralMinerPayouts(
        address owner,
        uint256 netPrincipalPayout,
        uint256 netRewardsPayout,
        bool benevolence
    ) internal {
        if(!benevolence) {
            _mint(owner, netPrincipalPayout + netRewardsPayout);
            calendar.decreaseBurnedSupply(netRewardsPayout);
        }
    }

    /**
     * @dev send miner payouts foe ended miners
     */
    function _manageMinerPayouts(
        Miner memory miner,
        address owner,
        uint256 eemPrincipalFee,
        uint256 lemPrincipalFee,
        uint256 eemRewardFee,
        uint256 lemRewardFee,
        uint256 rewards,
        bool benevolence
    ) internal returns (uint256 netPrincipalPayout, uint256 netRewardsPayout) {
        uint256 principalPenalties = _max(eemPrincipalFee, lemPrincipalFee + penaltyContract.calcLemClaimed(miner));
        uint256 rewardPenalties = _max(eemRewardFee, lemRewardFee);
        netPrincipalPayout = miner.principal > principalPenalties ? miner.principal - principalPenalties : 0;
        netRewardsPayout = rewards > rewardPenalties ? rewards - rewardPenalties : 0;
        if(miner.lemClaimDay == 0) {
            if(miner.policy) {
                if (netPrincipalPayout > 0) {
                    advLockedSupply -= netPrincipalPayout;
                }
            } else {
                if (netPrincipalPayout > 0) {
                    basicLockedSupply -= netPrincipalPayout;
                }
            }
            if (netRewardsPayout > 0 && !benevolence) {
                calendar.decreaseBurnedSupply(netRewardsPayout);
            }
        } else {
            calendar.decreaseBurnedSupply(netPrincipalPayout + netRewardsPayout);
        }

        if(!benevolence) {
            _mint(owner, netPrincipalPayout + netRewardsPayout);
        }

    }

    /**
     * @dev extended logic for endMiner() function
     */
    function _endMinerDeep(address owner, uint256 minerIndex, uint256 rewards, bool benevolence) internal
        returns (uint256 netPrincipalPayout, uint256 netRewardsPayout, 
            uint256 totalPenalties, uint256 penaltyToMiners){
        Miner memory miner = minersContract.minerStore(owner, minerIndex);
        uint256 currentGeniusDay = _currentGeniusDay();
        uint256 servedDays = (
            currentGeniusDay < (miner.startDay + miner.promiseDays)
                ? currentGeniusDay
                : (miner.startDay + miner.promiseDays)
            ) - miner.startDay;

        address localOwner = owner;
        uint256 localMinerIndex = minerIndex;
        uint256 localRewards = rewards;
        bool localBenevolence = benevolence;

        // EM_03
        (
            uint256 eemRewardFee,
            uint256 eemPrincipalFee,
            uint256 eemPenalty,
            uint256 lemRewardFee,
            uint256 lemPrincipalFee,
            uint256 lemPenalty
        ) = penaltyContract.endMinerPenalties(miner, servedDays, currentGeniusDay, localRewards);
        // EM_04
        if (servedDays < miner.promiseDays) {
            (uint256 totalPenalties1, 
            uint256 penaltyToMiners1) = _redistribution(miner, localRewards, eemPrincipalFee, eemRewardFee);
        } else {
            if (currentGeniusDay > miner.startDay + miner.promiseDays + 7) {
                (uint256 totalPenalties1, 
                uint256 penaltyToMiners1) = _redistribution(miner, localRewards, lemPrincipalFee, lemRewardFee);
            }
        }

        // EM_05 Manage System Shares
        _manageSystemShares(
            miner,
            currentGeniusDay,
            eemPenalty,
            lemPenalty,
            localRewards
        );
        
        if (miner.debtIssueRate > 0) {
            // EM_06B Manage Collateral Payouts
            (uint256 netPrincipalPayout1, uint256 netRewardsPayout1) = _manageCollateralPayouts(miner, localOwner, localMinerIndex, localRewards,
                lemPrincipalFee, lemRewardFee, localBenevolence);
        } else {
            // EM_06A Manage Payouts
            // uint256 principalPenalties = _max(eemPrincipalFee, lemPrincipalFee + lemClaimed);
            // address localOwner = owner;
            Miner memory localMiner = miner;
            uint256 localRewards2 = localRewards;
            bool localBenevolence2 = localBenevolence;
            address localOwner2 = localOwner;
            uint256 localEEMRewardFee2 = eemRewardFee;
            (uint256 netPrincipalPayout1, uint256 netRewardsPayout1) = _manageMinerPayouts(
                localMiner,
                localOwner2,
                eemPrincipalFee,
                lemPrincipalFee,
                localEEMRewardFee2,
                lemRewardFee,
                localRewards2,
                localBenevolence2
            );
        }

//        uint256 localPenalties = (eemPrincipalFee + lemPrincipalFee) + (eemRewardFee + lemRewardFee);
//        uint256 toAdv = localPenalties * PHI_NPOW_1 / PHI_PRECISION;
//        uint256 burnedForever = localPenalties * PHI_NPOW_3 / PHI_PRECISION;
//        uint256 localMinerIndex = minerIndex;
//        bool localBenevolence = benevolence;
//        uint256 localNetPrincipal = miner.principal - (eemPrincipalFee + lemPrincipalFee);
//        uint256 localNetRewards = rewards - (eemRewardFee + lemRewardFee);
//        emit EndMiner(msg.sender, minerIndex, benevolence);    //,
//            localNetPrincipal, rewards);
        //,
//            localPenalties, toAdv, burnedForever);
//            localNetPrincipal, rewards, localNetRewards,
//            localPenalties, toAdv, burnedForever);
    }

    function _manageCollateralPayouts(Miner memory _miner, address _owner, uint256 _minerIndex, uint256 _rewards,
        uint256 _principalPenalties, uint256 _rewardPenalties, bool _benevolence) internal
        returns (uint256 netPrincipalPayout, uint256 netRewardsPayout) {
        address owner = _owner;
        uint256 rewardPenalties = _min(_rewards, _principalPenalties + _rewardPenalties);
        uint256 currentGeniusDay = _currentGeniusDay();
        uint256 lemClaimed = penaltyContract.calcLemClaimed(_miner);
        
        // EM_06B
        if (_miner.lemClaimDay == 0) {
            advLockedSupply -= _miner.principal;
        }

        uint256 availablePrincipal = _miner.principal > lemClaimed  ? _miner.principal - lemClaimed : 0;
        /*
            Utilities.Miner calldata miner,
            uint256 maxSettlementGenitos,
            address minerOwner,
            uint256 minerIndex,
            address beneficiary,
            uint256 currentGeniusDay,
            bool benevolent
        */
        Miner memory localMiner = _miner;
        uint256 localMinerIndex = _minerIndex;
        bool localBenevolence = _benevolence;
        uint256 minerSettlementAmount = stabilityPoolContract.clearGeniusDebt(localMiner, availablePrincipal, owner,
            localMinerIndex, owner, currentGeniusDay, localBenevolence);
        netPrincipalPayout = availablePrincipal > minerSettlementAmount ? availablePrincipal - minerSettlementAmount : 0;
        netRewardsPayout = _rewards - _rewardPenalties;
        _manageCollateralMinerPayouts(owner, netPrincipalPayout, netRewardsPayout, _benevolence);
    }

    /**
     * @dev handle miner end functionalities
     * @param minerIndex index of the miner
     * @param benevolence is the miner benevolenced?
     */
    function endMiner(
        uint256 minerIndex,
        bool benevolence
    ) external nonReentrant {
        Miner memory miner = minersContract.minerStore(msg.sender, minerIndex);
        uint256 currentGeniusDay = _currentGeniusDay();
        // Promise End Day = miner.startDay + miner.promiseDays
        // Served Days = MIN(Current Genius Day, Promise End Day) - miner.startDay
        uint256 servedDays = (
            currentGeniusDay < (miner.startDay + miner.promiseDays)
                ? currentGeniusDay
                : (miner.startDay + miner.promiseDays)
        ) - miner.startDay;

        // Start EM_01 
        _checkEndMinerRequirements(
            miner,
            msg.sender,
            minerIndex,
            currentGeniusDay,
            servedDays
        );

        // Start Phase EM_02 Summarize Served Days
        //uint256 lastServedDay = miner.startDay + servedDays - 1;
        uint256 lastSummarizedDay = calendar.geniusDay() - 1;

        //if (lastServedDay > lastSummarizedDay) {
        if ((miner.startDay + servedDays - 1) > lastSummarizedDay) {
            //calendar.localSummarizeGeniusDay(lastServedDay - lastSummarizedDay, msg.sender);
            calendar.localSummarizeGeniusDay((miner.startDay + servedDays - 1) - lastSummarizedDay, msg.sender);
        }

        if (servedDays < miner.promiseDays) {
            //calendar.localSummarizeGeniusDay(_currentGeniusDay() - lastServedDay, msg.sender);
            calendar.localSummarizeGeniusDay(_currentGeniusDay() - (miner.startDay + servedDays - 1), msg.sender);

            // TODO: we must calculate how many summaries to do...
            // this version is TOO EXPENSIVE on gas, and it may not be sufficient.
            // TODO: yea, i think we gotta pass 0 here.
            calendar.local10daySummary(0, msg.sender);
            calendar.local100daySummary(0, msg.sender);
            calendar.local1000daySummary(0, msg.sender);
        }

        uint256 totalMinerPps = calendar.minerTotalPps(miner.startDay, (miner.startDay + servedDays - 1), miner.policy);
        uint256 rewards = miner.rewardShares * totalMinerPps / SHARE_PRECISION;

        // End Phase EM_02
        (
            uint256 netPrincipalPayout,
            uint256 netRewardsPayout,
            uint256 totalPenalties,
            uint256 penaltyToMiners
        )
        = _endMinerDeep(msg.sender, minerIndex, rewards, benevolence);

        emit EndMiner(msg.sender, minerIndex, benevolence,
                netPrincipalPayout, totalMinerPps, rewards,
                netRewardsPayout,
                totalPenalties, penaltyToMiners);
    }

    /**
     * @dev calculates late end mining penalties
     */

    // TODO we need to reconfirm this formula for ceil processing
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

    /**
     * @dev mint amount stored in oaMintableBalance to the oaBeneficiary
     */
    function claimLostMintBonus() external nonReentrant {
        require(msg.sender == oaGrantor, "u");
        require(_currentGeniusDay() > 31, "o");
        _mint(oaBeneficiary, oaMintableBalance);
        oaMintableBalance = 0;
    }

    /**
     * @dev only callable by miners, increase oaMintableBalance
     */
    function incOaMintableBalance(uint256 bonusLostForever) public {
        require(msg.sender == minersAddress, "u");
        oaMintableBalance += bonusLostForever;
    }

    /**
     * @dev PUBLIC FACING, executes releaseShares core functionality (releases shares from pool)
     * @param owner owner of the miner
     * @param minerId id of the miner
     */
    function releaseShares(address owner, uint256 minerId) public nonReentrant {
        /*
            Inspect the lucid chart spec carefully, and be sure to update the flow and implementation of the RED TEXT AREAS.
            https://lucid.app/lucidchart/f1a1439e-e956-4a2c-be2f-e5dba66cc6a5/edit?view_items=0ccNMa7ilC91&invitationId=inv_5b23c2b2-e19b-434c-b6a4-9fcc5f90496c#

            For accounting references, check out the "Release Shares Burning Principal" sub-sheet.
            https://docs.google.com/spreadsheets/d/16JXDzM2PwEOQD-324uwTPVYQbhWbUWnavtKcusaWjzs/edit?usp=sharing
         */
        // Require: Miner Ended is False
        Miner memory miner = minersContract.minerStore(owner, minerId);
        require(!miner.ended, "f");

        // Require: Miner LEM Claim Day == 0
        require(miner.lemClaimDay == 0, "L");

        uint256 promiseEndDay = miner.startDay + miner.promiseDays;
        uint256 cgd = _currentGeniusDay();

        // Require: CGD >= Promise End Day
        require(cgd >= promiseEndDay, "E");

        // Set the Miner LEM Claim Day to CGD
        minersContract.setMinerStoreLemClaimDay(owner, minerId, cgd);

        // Calculate Daily Late Fee
        uint256 ceil;
        if (miner.policy) {
            // Need to consider PHI precision
            ceil = _ceiling(miner.principal * PHI_POW_2 / 7 / 100, PHI_PRECISION) / PHI_PRECISION;
        } else {
            // Need to consider PHI precision
            ceil = _ceiling(miner.principal * PHI / 7 / 100, PHI_PRECISION) / PHI_PRECISION;
        }

        // Calculate the LEM Release Reward

        // lemReleaseReward = MIN(principal, lateDayCount * dailyLateFee)
        // NOTE: dailyLateFee = MIN(principal, CEILING(calculation here))
        uint256 lemReleaseReward = _min(miner.principal, (cgd > promiseEndDay + 7 ? cgd - promiseEndDay - 7 : 0)
            * _min(miner.principal, ceil));

        // Check if the miner is under auction and the auction has zero bids.
        if (miner.auctioned) {
            if (auctionHouse.verifyAuctionNoBid(owner, minerId)) {
                auctionHouse.cancelAuction(owner, minerId);
            }
        }

        if (miner.policy) {
            advLockedSupply -= miner.principal;
            calendar.decAdvShares(miner.rewardShares);
        } else {
            basicLockedSupply -= miner.principal;
            calendar.decBasicShares(miner.rewardShares);
        }

        if(miner.debtIssueRate > 0) {
            if (lemReleaseReward > 0) {
                address colToken = stabilityPoolContract.getMinerColAddress(owner, minerId);
                stabilityPoolContract.settleGeniusDebt(msg.sender, colToken, lemReleaseReward, cgd - miner.startDay);
            }
        } else {
            calendar.increaseBurnedSupply(miner.principal > lemReleaseReward ? miner.principal - lemReleaseReward : 0);
            if (lemReleaseReward > 0) {
                _mint(msg.sender, lemReleaseReward);
            }
        }

        // By checking the event param, we can have people know that if there is no debt to settle, they actually get no reward.
        emit LemRewardsClaimEvent(msg.sender, owner, minerId, lemReleaseReward);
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

    /**
     * @dev PUBLIC FACING, executes shutdownMiner core functionality
     * @param owner owner of the miner
     * @param minerId ID(index) of the miner
     */
    function shutdownMiner(address owner, uint256 minerId) external nonReentrant {
        Miner memory miner = minersContract.minerStore(owner, minerId);
        // First Late Day = Start Day + Promise Days + 7
        uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
        // Miner Policy true? Forced Shutdown Day = First Late Day + 268 : Forced Shutdown Day = First Late Day + 433
        uint256 forcedShutdownDay = miner.policy ? firstLateDay + 268 : firstLateDay + 433;
        // Require: Current Genius Day >= Forced Shutdown Day
        require(_currentGeniusDay() >= forcedShutdownDay, "e");
        // Require: miner.ended = False
        require(!miner.ended, "f");
        // Set Miner "ended" to True.
        minersContract.setMinerEnded(owner, minerId, true);
        penaltyContract.decMinerPopulation(miner.principal);
        uint256 lemClaimed = penaltyContract.calcLemClaimed(miner);

        uint256 netPrincipal = miner.principal > lemClaimed ? miner.principal - lemClaimed : 0;
        uint256 rewards = miner.rewardShares *
            calendar.minerTotalPps(miner.startDay, miner.startDay + miner.promiseDays - 1, miner.policy)
            / SHARE_PRECISION;
        uint256 netPayout = netPrincipal + rewards;

        // Start Phase EM_04
        _manageShutdownMinerShares(miner, forcedShutdownDay, rewards);
        // End Phase EM_04

        uint256 maxTxRewards = netPayout * PHI_NPOW_3 / PHI_PRECISION;
        uint256 txPrincipalRewards = _min(netPrincipal, maxTxRewards);

        uint256 txPerformanceRewards;
        uint256 principalToRedistribute;
        uint256 rewardsToRedistribute;

        if(miner.debtIssueRate > 0) {
            address localMinerAddress = owner;
            uint256 localMinerId = minerId;
            address colAddr = stabilityPoolContract.getMinerColAddress(localMinerAddress, localMinerId);

            Miner memory localMiner = miner;
            uint256 minerSettlementAmount = stabilityPoolContract.genitosRequiredToClear(colAddr, txPrincipalRewards);
            /*
                Utilities.Miner calldata miner,
                uint256 maxSettlementGenitos,
                address minerOwner,
                uint256 minerIndex,
                address beneficiary,
                uint256 currentGeniusDay,
                bool benevolent
             */
            uint256 doubleCheck = stabilityPoolContract.clearGeniusDebt(localMiner, minerSettlementAmount, localMinerAddress, 
                localMinerId, colAddr, _currentGeniusDay(), false);
            uint256 principalSettled = _min(txPrincipalRewards, minerSettlementAmount);

            txPerformanceRewards = maxTxRewards > principalSettled ? maxTxRewards - principalSettled : 0;
            txPrincipalRewards = minerSettlementAmount - doubleCheck;
            principalToRedistribute = 0;
            rewardsToRedistribute = rewards > txPerformanceRewards ? rewards - txPerformanceRewards : 0;

            uint256 burnedForever = rewardsToRedistribute * PHI_NPOW_3 / PHI_PRECISION;
            if (localMiner.lemClaimDay > 0) {
                uint256 toAdvMiners = rewardsToRedistribute * PHI_PRECISION / PHI;
                uint256 toOa = rewardsToRedistribute - toAdvMiners - (rewardsToRedistribute * PHI_NPOW_3 / PHI_PRECISION);
                dailyPenalties += toAdvMiners;
                calendar.decreaseBurnedSupply(toOa);
                _mint(oaBeneficiary, toOa);

                uint256 localTpr = txPrincipalRewards;
                uint256 localTxpr = txPerformanceRewards;
                uint256 localToAdv = toAdvMiners;
                uint256 localToOa = toOa;
                emit ShutdownMiner(localMinerAddress, localMinerId, msg.sender, localTpr,
                    localTxpr, localToAdv, localToOa, burnedForever);
                return;
            } else {
                advLockedSupply -= localMiner.principal;
            }

        } else {
            Miner memory localMiner = miner;
            txPerformanceRewards = maxTxRewards > netPrincipal ? maxTxRewards - netPrincipal : 0;
            principalToRedistribute = netPrincipal > txPrincipalRewards ? netPrincipal - txPrincipalRewards : 0;
            rewardsToRedistribute = rewards > txPerformanceRewards ? rewards - txPerformanceRewards : 0;

            if(localMiner.lemClaimDay == 0) {
                calendar.increaseBurnedSupply(localMiner.principal);
                advLockedSupply -= localMiner.principal;
            }
        }

        address localMinerAddress = owner;
        uint256 localMinerId = minerId;
        uint256 totalPenalties = principalToRedistribute + rewardsToRedistribute;
        uint256 redistributedPenalties = totalPenalties * PHI_PRECISION / PHI;
        dailyPenalties += redistributedPenalties;
        uint256 toOa = totalPenalties - redistributedPenalties - (totalPenalties * PHI_NPOW_3 / PHI_PRECISION);
        uint256 resurrection = toOa + txPrincipalRewards + txPerformanceRewards;

        if (resurrection > 0) {
            calendar.decreaseBurnedSupply(resurrection);
        }

        if (toOa > 0) {
            _mint(oaBeneficiary, toOa);
        }

        _mint(msg.sender, txPerformanceRewards + txPrincipalRewards);

        emit ShutdownMiner(localMinerAddress, localMinerId, msg.sender,
            txPrincipalRewards, txPerformanceRewards,
            redistributedPenalties, toOa, (totalPenalties * PHI_NPOW_3 / PHI_PRECISION)
        );
    }

    /**
     * @dev INTERNAL, helper function used in shutdownMiner()
     */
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

        calendar.setShareRate(_newShareRate(miner, miner.principal + rewards));
    }

    /**
     * @dev only callable by calendar, mint summary rewards calculated by summarize functions in calendar
     */
    function mintSummaryReward(address _to, uint256 _amount) external {
        require(msg.sender == calendarAddress, "u");
        _mint(_to, _amount);
        emit MintSummaryReward(_to, _amount);
    }

    /**
     * @dev only callable by calendar, daily penalty accounting for summarize function
     */
    function resetDailyPenalties() external {
        require(msg.sender == calendarAddress, "u");
        dailyPenalties = 0;
    }

    /**
     * @dev only callable by penalty, advLockedSupply accounting
     */
    function decAdvLockedSupply(uint256 _amount) public {
        require(msg.sender == penaltyAddress, "u");
        advLockedSupply -= _amount;
    }

    /**
     * @dev only callable by penalty, basicLockedSupply accounting
     */
    function decBasicLockedSupply(uint256 _amount) public {
        require(msg.sender == penaltyAddress, "u");
        basicLockedSupply -= _amount;
    }

    /**
     * @dev only callable by penalty, advLockedSupply accounting
     */
    function incAdvLockedSupply(uint256 _amount) public {
        require(msg.sender == minersAddress, "u");
        advLockedSupply += _amount;
    }

    /**
     * @dev only callable by penalty, basicLockedSupply accounting
     */
    function incBasicLockedSupply(uint256 _amount) public {
        require(msg.sender == minersAddress, "u");
        basicLockedSupply += _amount;
    }

    function _redistribution(Miner memory miner, uint256 rewards,
        uint256 principalPenalties, uint256 rewardPenalties) internal
        returns (uint256 totalPenalties, uint256 redistributedPenalties) {

        if (miner.debtIssueRate > 0) {
            totalPenalties = _min(rewards, principalPenalties + rewardPenalties);
            rewardPenalties = totalPenalties;
            principalPenalties = 0;
        } else {
            if (miner.lemClaimDay == 0) {
                if (miner.policy) {
                    advLockedSupply -= principalPenalties;
                } else {
                    basicLockedSupply -= principalPenalties;
                }
                calendar.increaseBurnedSupply(principalPenalties);
            }
            totalPenalties = principalPenalties + rewardPenalties;
        }

        redistributedPenalties = totalPenalties * PHI_PRECISION / PHI;
        dailyPenalties += redistributedPenalties;
        uint256 oaReceivingAmount = totalPenalties - redistributedPenalties
            - totalPenalties * PHI_NPOW_3 / PHI_PRECISION;

        _mint(oaBeneficiary, oaReceivingAmount);
        calendar.decreaseBurnedSupply(oaReceivingAmount);
    }

}
