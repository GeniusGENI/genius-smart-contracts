// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "../Utilities.sol";

contract GeniusMock is ERC20, Utilities {
    constructor(
        address _oaGrantor,
        address _oaBeneficiary,
        address _legacyGeni,
        address _alice,
        uint256 launchDay
    ) ERC20("Genius", "GENI") {
        legacyGeni = ERC20(_legacyGeni);
        oaGrantor = _oaGrantor;
        oaBeneficiary = _oaBeneficiary;
        // premint for the claims
        _mint(address(this), 240000000000000000000);
        _mint(_alice, 100000000000000);
        LAUNCH_TIMESTAMP = launchDay;
    }

    function decimals() public pure override returns (uint8) {
        return 9;
    }

    function changeOa(address _oaBeneficiary) external {
        require(msg.sender == oaGrantor, "Unathorized");
        oaBeneficiary = _oaBeneficiary;
    }

    // Change the Account that is authorized to modify OA information
    function changeOaAccount(address oaBeneficiaryPrivaleged) external {
        require(msg.sender == oaGrantor, "Unathorized");
        oaGrantor = oaBeneficiaryPrivaleged;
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
        require(msg.sender == auctionAddress, "Unauthorized");
        // transfer the miner to new owner
        Miner storage miner = minerStore[prevOwner][minerIndex];
        miner.auctioned = false;
        minerStore[newOwner].push(miner);
        /**
            @dev notice I am not deleting the miner struct for the previous owner, just zeroing out a specific field such that:
            require(miner.startDay > 0, "Miner inactive");
            See Start Auction function in Auction contract for more details
         */
        miner.startDay = 0; // inactive
        // accounting
        oaMintableBalanace += oaAmount;
        penaltyCounter += penaltyAmount;
        burnedSupply = burnedSupply + burnAmount - sellerAmount;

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

    function reservedSupply() internal view returns (uint256) {
        return totalSupply();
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
            !claimed[destination] &&
            MerkleProof.verify(merkleProof, MERKLE_TEST_ROOT, node);
    }

    /**
     * @dev Summarize any prior individual day that has not already been summarized.
     * @return currentGeniusDay current Genius Day
     */
    // TODO daily penalties are a calculated value depending on the miner.
    function _summarizeGeniusDay() public returns (uint256 currentGeniusDay) {
        // THIS SHOULD BE INTERNAL, PUBLIC FOR TESTING
        uint256 currentGeniusDay = _currentGeniusDay();
        uint256 geniusDay = geniusDay; // we keep track of this to save gas
        if (currentGeniusDay > geniusDay) {
            uint256 daysAhead = currentGeniusDay - geniusDay;
            for (uint256 i = 1; i <= daysAhead; i++) {
                uint256 newInflation = (reservedSupply() * 11525) /
                    99999 /
                    1000;
                burnedSupply += newInflation;
                GeniusDaySummaryStore
                    memory geniusDaySummary = GeniusDaySummaryStore({
                        newInflation: newInflation,
                        redistribution: dailyPenalties,
                        simpleShares: simpleShares,
                        advShares: advShares
                    });
                geniusDaySummaryStore[geniusDay] = geniusDaySummary;
                dailyPenalties = 0; // NEED TO DECIDE IF WE DO THIS HERE OR AT OUTSIDE OF LOOP
                if (i % 90 == 0) {
                    penaltyCounter /= PHI;
                }
                _mint(msg.sender, 10000 * GENIUS_PRECISION);
                if (geniusDay % 1000 == 0) {
                    // summarizeThousandDays(geniusDay);
                    // summarizeHundredDays(geniusDay);
                    // summarizeTenDays(geniusDay);
                } else if (geniusDay % 100 == 0) {
                    // summarizeHundredDays(geniusDay);
                    // summarizeTenDays(geniusDay);
                } else if (geniusDay % 10 == 0) {
                    // summarizeTenDays(geniusDay);
                }
                geniusDay++; // we increment this instead of global to save gas
            }
            if (advSharesNext != 0) {
                advShares += advSharesNext;
                advSharesNext = 0;
            }
            if (simpleSharesNext != 0) {
                simpleShares += simpleSharesNext;
                simpleSharesNext = 0;
            }
            // if(dailyPenalties != 0) {
            //   dailyPenalties = 0;
            // }
            geniusDay = currentGeniusDay;
            return currentGeniusDay;
        } else {
            return currentGeniusDay;
        }
    }

    /**
     *
     TODO FIX usage of miner ID
    function proofOfBenevolence(uint tokenAmount, uint minerId) public {
        require(minerId != 0 || tokenAmount != 0, "both minerId and tokenAmount cannot be 0");
        if(minerId > 0) {
            minerStore[msg.sender][minerId].owner = address(0);
            endMiner(minerId); //TODO implement this!
        }
        if(tokenAmount > 0) {
            transfer(address(0), tokenAmount);
        }
    }
     */

    function endMiner() internal view {}

    /**
     *
     function proofOfExodus() public {
        uint balance = balanceOf(msg.sender);
        require(balance > 0, "user balance is 0");
        transfer(balance, address(0));
        burnedSupply += balance;
        for(uint i; i < minerStore[msg.sender].length; i++){
            minerStore[msg.sender][i].exodus = true;
        }
     }
     */

    /**
     * @return rewardShares (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / shareRate
     */
    function _calculateRewardShares(
        uint256 _genitoPrincipal,
        uint256 _promiseDays
    ) public view returns (uint256 rewardShares) {
        uint256 shareRate = shareRate == 0 ? INITIAL_SHARE_RATE : shareRate;
        rewardShares =
            (
                (_genitoPrincipal +
                    _promiseDayBonus(_genitoPrincipal, _promiseDays) +
                    _genitoSizeBonus(_genitoPrincipal))
            ) /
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
        uint256 genitosPhi = (
            ((PHI * 1000000000000000000) / (10 * PHI_PRECISION))
        );
        uint256 principal = _genitoPrincipal / 1000000000000000000;
        cappedSizeBonus = principal <= genitosPhi ? principal : genitosPhi;
        cappedSizeBonus =
            (_genitoPrincipal * cappedSizeBonus) /
            1000000000000000000;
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
            penaltyDelta: penaltyCounter,
            rewardShares: rewardShares,
            auctioned: false,
            exodus: false
        });

        minerStore[msg.sender].push(miner);

        if (_miningPolicy) {
            advSharesNext += rewardShares;
        } else {
            simpleSharesNext += rewardShares;
        }

        _burn(msg.sender, _geniPrincipal);

        burnedSupply += _geniPrincipal;

        emit NewGeniusMiner(msg.sender, miner);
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
            summary.periodStart + 5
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
            shareRate: shareRate,
            penaltyDelta: penaltyCounter,
            rewardShares: rewardShares,
            auctioned: false,
            exodus: false
        });

        minerStore[msg.sender].push(miner);

        if (!legacyGeni.transferFrom(msg.sender, address(0), _legacyGeni))
            revert("LGENI error");

        burnedSupply += geniusPrincipal;

        emit NewGeniusMiner(msg.sender, miner);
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

        uint256 daysServed = promiseEndDay - miner.startDay <= currentGeniusDay
            ? promiseEndDay - miner.startDay
            : currentGeniusDay;

        GeniusDaySummaryStore memory summary = geniusDaySummaryStore[
            currentGeniusDay
        ];

        if (summary.newInflation == 0) {
            _summarizeGeniusDay();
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

            incPenaltyCounter();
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
            if (simpleShares > rewardShares) simpleShares -= rewardShares;
            if (advShares > rewardShares) advShares -= rewardShares;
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

    function incPenaltyCounter() public {
        /*
        require(
            msg.sender == address(this) || msg.sender == auctionAddress,
            "Unauthorized"
        );
        */
        penaltyCounter += 1;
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

    function _updateShareRate(uint256 payout, uint256 promiseDays)
        internal
        pure
        returns (uint256 shareRate)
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

    /** @notice mock function */
    function setPenalty(uint256 _amount) public {
        penaltyCounter = _amount;
    }

    /** @notice mock function */
    function setMinerPenaltyData(
        address _user,
        uint256 _minerIndex,
        uint256 _penalty
    ) external {
        minerStore[_user][_minerIndex].penaltyDelta = _penalty;
    }

    function _penaltyMultiplier(uint256 minerPenaltyDelta)
        public
        view
        returns (uint256)
    {
        int256 max = (((int256(penaltyCounter) - int256(minerPenaltyDelta)) *
            (int256(PHI_NPOW_5 * GENIUS_PRECISION))) / int256(PHI_PRECISION)) +
            int256(GENIUS_PRECISION);

        return max > 0 ? uint256(max) : 0;
    }

    function _blackOutPeriod(uint256 penaltyMultilpier)
        public
        pure
        returns (uint256)
    {
        uint256 min = (penaltyMultilpier * PHI_PRECISION) / (PHI_NPOW_35 * 10);

        uint256 phi = (PHI_NPOW_2 * GENIUS_PRECISION) / PHI_PRECISION;

        min = phi > min ? min : phi;

        return 100000000 > min ? 100000000 : min;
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
        return
            (penaltyMultplier *
                promiseDays *
                rewards *
                daysServed *
                PHI_PRECISION) / PHI;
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

    function _blackOutDays(uint256 promiseDays, uint256 blackOutPeriod)
        internal
        pure
        returns (uint256)
    {
        int256 max = int256(promiseDays * blackOutPeriod) - 1;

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
            ciel = ((ciel + 1) - 1) * 1;
            min = ciel > principal ? principal : ciel;
        } else {
            uint256 ciel = (principal * PHI_POW_2 * 100) / (7 * PHI_PRECISION);
            ciel = ((ciel + 1) - 1) * 1;
            min = ciel > principal ? principal : ciel;
        }
        return penalties - (lateDays * min);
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

    function _penaltyRedistribution(uint256 amount)
        internal
        returns (uint256 earnedPenalties)
    {
        earnedPenalties = (amount * PHI_PRECISION) / PHI;
        uint256 amountToBurn = (amount * PHI_NPOW_3) / PHI_PRECISION;
        dailyPenalties += earnedPenalties;
        _mint(oaBeneficiary, amount - earnedPenalties - amountToBurn);
        burnedSupply -= (amount - earnedPenalties - amountToBurn);
    }
}
