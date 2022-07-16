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
        address originAddressPrivileged,
        address originAddress,
        address _legacyGeni,
        address _alice,
        uint256 launchDay
    ) ERC20("Genius", "GENI") {
        legacyGeni = ERC20(_legacyGeni);
        _originAddressPrivileged = (originAddressPrivileged);
        _originAddress = (originAddress);
        // premint for the claims
        _mint(address(this), 240000000000000000000);
        _mint(_alice, 100000000000000);
        LAUNCH_TIMESTAMP = launchDay;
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
        uint256 geniusDay = _geniusDay; // we keep track of this to save gas
        if (currentGeniusDay > geniusDay) {
            uint256 daysAhead = currentGeniusDay - geniusDay;
            for (uint256 i = 1; i <= daysAhead; i++) {
                uint256 newInflation = (reservedSupply() * 11525) /
                    99999 /
                    1000;
                _burnedSupply += newInflation;
                GeniusDaySummaryStore
                    memory geniusDaySummary = GeniusDaySummaryStore({
                        newInflation: newInflation,
                        redistribution: _dailyPenalties,
                        simpleShares: _simpleShares,
                        advShares: _advShares
                    });
                _geniusDaySummaryStore[geniusDay] = geniusDaySummary;
                _dailyPenalties = 0; // NEED TO DECIDE IF WE DO THIS HERE OR AT OUTSIDE OF LOOP
                if (i % 90 == 0) {
                    _penaltyCounter /= PHI;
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
            if (_advSharesNext != 0) {
                _advShares += _advSharesNext;
                _advSharesNext = 0;
            }
            if (_simpleSharesNext != 0) {
                _simpleShares += _simpleSharesNext;
                _simpleSharesNext = 0;
            }
            // if(_dailyPenalties != 0) {
            //   _dailyPenalties = 0;
            // }
            _geniusDay = currentGeniusDay;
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
        _burnedSupply += balance;

        for(uint i; i < minerStore[msg.sender].length; i++){
            minerStore[msg.sender][i].exodus = true;
        }
     }
     */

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
    ) public view returns (uint256 rewardShares) {
        uint256 shareRate = shareRate == 0 ? INITIAL_SHARE_RATE : shareRate;
        rewardShares =
            ((_geniPrincipal +
                _promiseDayBonus(_geniPrincipal, _promiseDays) +
                _geniusSizeBonus(_geniPrincipal)) * GENIUS_PRECISION) /
            (shareRate);
    }

    /**
        @notice MIN(GENI * φ^φ, GENI * (Promise Days - 1) / 1456)
     */
    function _promiseDayBonus(uint256 _geniPrincipal, uint256 _promiseDays)
        public
        view
        returns (uint256 cappedPromiseDayBonus)
    {
        uint256 genitosPHI = (_geniPrincipal * PHI_POW_PHI) / (PHI_PRECISION);

        uint256 genitosDays = (_geniPrincipal * (_promiseDays - 1)) / (1456);

        cappedPromiseDayBonus = genitosPHI <= genitosDays
            ? genitosPHI
            : genitosDays;
    }

    /**
        @notice GENI * MIN(GENI, φ/10 * 10^9) / 10^9
     */
    function _geniusSizeBonus(uint256 _geniPrincipal)
        public
        view
        returns (uint256 cappedSizeBonus)
    {
        uint256 genitosPHI = (
            ((PHI * GENIUS_PRECISION) / (10 * PHI_PRECISION))
        );
        uint256 principal = _geniPrincipal / GENIUS_PRECISION;
        cappedSizeBonus = principal <= genitosPHI ? principal : genitosPHI;
        cappedSizeBonus = (_geniPrincipal * cappedSizeBonus) / GENIUS_PRECISION;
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
    // function mintGeniusMiner(uint256 _legacyGeni, uint256 _promiseDays) public {
    //     require(_promiseDays >= 90, "Not enough promise days");
    //     require(_legacyGeni > 0, "Not enough legacy Genius");
    //     /**
    //         effects:
    //             * The Burned Supply is increased by the Legacy Tokens to Burn amount multiplied by the Mint Bonus Multiplier.
    //             * The Miner Data Structure is appended to the Miner Store list.
    //      */
    //     _summarizeGeniusDay();
    //     uint256 geniusDay = _currentGeniusDay();
    //     // Truncate legacy genius (10^18 p) to genius (10^9 p)
    //     uint256 geniusPrincipal = _legacyGeni / GENIUS_PRECISION;

    //     /*
    //     uint256 geniusTotal = _updateMintSummary(
    //         geniusDay,
    //         _legacyGeni,
    //         geniusPrincipal
    //     );
    //     */
    //     uint256 rewardShares = _calculateRewardShares(
    //         geniusPrincipal,
    //         _promiseDays
    //     );

    //     uint256 start = geniusDay + 1;

    //     Miner memory miner = Miner({
    //         lemClaimDay: 0,
    //         policy: true,
    //         principal: geniusTotal / 10,
    //         promiseDays: _promiseDays,
    //         startDay: start,
    //         shareRate: shareRate,
    //         penaltyDelta: _penaltyCounter,
    //         rewardShares: rewardShares,
    //         auctioned: false,
    //         exodus: false
    //     });

    //     _minerStore[msg.sender].push(miner);

    //     legacyGeni.transferFrom(msg.sender, address(0), _legacyGeni);

    //     _burnedSupply += geniusPrincipal;

    //     emit NewGeniusMiner(msg.sender, geniusPrincipal);
    // }


        //Release shares function
    function releaseShares(address minerAddress, uint256 minerId) public {
        //Will not execute if Genius day is before Miner Promise End Day
        uint256 localCurrentGeniusDay = _currentGeniusDay();
        require(_minerStore[minerAddress][minerId].startDay + _minerStore[minerAddress][minerId].promiseDays <= localCurrentGeniusDay, "Genius day is before Miner Promise End Day");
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

    function returnSmaller(uint256 one, uint256 two) public returns (uint256) {
        uint256 valueToReturn = one <= two ? one : two;
        return valueToReturn;
    }

    function returnBigger(uint256 one, uint256 two) public returns (uint256) {
        uint256 valueToReturn = one >= two ? one : two;
        return valueToReturn;
    }

    function ceil(uint256 a, uint256 m) public returns (uint256) {
        return ((a + m - 1) / m) * m;
    }

    function floor(uint256 a, uint256 m) public returns (uint256) {
        return ((a - m + 1) / m) * m;
    }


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
        executorRewards = remainingLateFees * PHI_NPOW_3;

        //sending reward to executor of the call and emitting event
        ERC20(address(this)).transfer(msg.sender, executorRewards);
        emit ShutdownExecutorReward(minerId, msg.sender, executorRewards);

        //distributing remainder via penalty distribution function placeholder for now
        penaltyDistribution(remainingLateFees - executorRewards);

    }


    function calculateMinerFinalRewards(address minerAddress, uint256 minerId)
        public
        returns (uint256 MFR)
    {
        //placeholder calculations until MFR specs are added
        uint256 MFR = _minerStore[minerAddress][minerId].principal * 2;
    }


    function removeMinerFromAuctionPool(address minerAddress, uint256 minerId)
        public
    {}

}
