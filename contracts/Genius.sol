// SPDX-License-Identifier: MIT
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./Utilities.sol";

contract Genius is ERC20, ERC20Burnable, Utilities {
    using SafeERC20 for ERC20;
    using SafeERC20 for IERC20;

    constructor(
        address _originAddressPrivileged,
        address _originAddress,
        address _legacyGeni
    ) ERC20("Genius", "GENI") {
        legacyGeni = IERC20(_legacyGeni);
        originAddressPrivileged = _originAddressPrivileged;
        originAddress = (_originAddress);
        // premint for the claims - 240 Billion GENI
        _mint(address(this), 240000000000000000000);
    }

    function changeOa(address _originAddress) external {
        require(msg.sender == originAddressPrivileged, "Unathorized");
        originAddress = _originAddress;
<<<<<<< HEAD
=======
    }

    // Change the Account that is authorized to modify OA information
    function changeOaAccount(address _originAddressPrivaleged) external {
        require(msg.sender == originAddressPrivileged, "Unathorized");
        originAddressPrivileged = _originAddressPrivaleged;
    }

    // Transfer Auction:  Send to Auction Pool
    function sendToAuctionPool(uint128 _minerIndex)
        public
    //        uint40 _minerPrinciples,
    //        uint40 _rewards,
    //        uint40 _startingBid,
    //        uint40 _startTime
    {
        require(underAuction, "Transfer Auction is not active");
        // uint40 SPNR = _minerPrinciples + _rewards;
        // add auction to auctionStore & fill data for auction
        // TODO Add bids field
        //auctionStore.push(NewAuction(_minerId, _startingBid, SPNR, 0, address(0), 0, _startTime + 1 days));
    }

    /* TODO Fix line 229
    function auctionsTotal(address bidder) public view returns (
        uint128[6] memory _minerId,
        uint40[6] memory _startingBid,
        uint40[6] memory _SPNR,
        uint40[6] memory _highestBid,
        address[6] memory _highestBidder,
        uint40[6] memory _timeEnd,
        uint _pendingReturn) {
         _pendingReturn = pendingReturns[bidder];

        uint16 j = 0;
        for (uint16 i = 0; i < auctionStore.length; i++)
        {
            if (isAuctionActive(i))
            {
                _timeEnd[j] = auctionStore[i].timeEnd;
                _highestBid[j] = auctionStore[i].highestBid;
                _highestBidder[j] = auctionStore[i].highestBidder;
                _minerId[j] = auctionStore[i].minerId;
                _startingBid[j] = auctionStore[i].startingBid;
                _SPNR[j] = auctionStore[i].SPNR;

                j++;
                if (j >= 6)
                {
                    break;
                }
            }
        }
>>>>>>> Dev/dev-j
    }
    */

    // Bid Auction
    function bidAuction(
        address owner,
        uint256 _auctionId,
        uint256 useFromPendingReturn
    ) public payable {
        // Previous bidder should be the highest bidder
        uint256 startingBid = auctionStore[owner][_auctionId].startingBid;
        address prevBidder = auctionStore[owner][_auctionId].highestBidder;
        // Return the bid to the bidder
        uint256 returnValue = auctionStore[owner][_auctionId].highestBid;

        require(useFromPendingReturn <= pendingReturns[msg.sender]);
        require(
            auctionStore[owner][_auctionId].timeEnd <= block.timestamp + 1 days,
            "The auction has ended"
        );

        uint256 reserve = useFromPendingReturn;
        pendingReturns[msg.sender] -= reserve;
        totalReturns -= reserve;

        uint256 currentBid = reserve + msg.value;

        require(
            currentBid > auctionStore[owner][_auctionId].highestBid ||
                (currentBid == auctionStore[owner][_auctionId].highestBid &&
                    prevBidder == address(0))
        );
        require(isAuctionActive(owner, _auctionId));

        auctionStore[owner][_auctionId].highestBid = uint40(currentBid);
        auctionStore[owner][_auctionId].highestBidder = msg.sender;

        emit Bid(
            msg.sender,
            prevBidder,
            currentBid,
            currentBid - returnValue,
            _auctionId,
            startingBid
        );

        if (prevBidder != address(0)) {
            return;
        }

<<<<<<< HEAD
    // Change the Account that is authorized to modify OA information
    function changeOaAccount(address _originAddressPrivaleged) external {
        require(msg.sender == originAddressPrivileged, "Unathorized");
        originAddressPrivileged = _originAddressPrivaleged;
    }

    // Transfer Auction:  Send to Auction Pool
    function sendToAuctionPool(uint128 _minerIndex)
        public
    //        uint40 _minerPrinciples,
    //        uint40 _rewards,
    //        uint40 _startingBid,
    //        uint40 _startTime
    {
        require(underAuction, "Transfer Auction is not active");
        // uint40 SPNR = _minerPrinciples + _rewards;
        // add auction to auctionStore & fill data for auction
        // TODO Add bids field
        //auctionStore.push(NewAuction(_minerId, _startingBid, SPNR, 0, address(0), 0, _startTime + 1 days));
    }

    /* TODO Fix line 229
    function auctionsTotal(address bidder) public view returns (
        uint128[6] memory _minerId,
        uint40[6] memory _startingBid,
        uint40[6] memory _SPNR,
        uint40[6] memory _highestBid,
        address[6] memory _highestBidder,
        uint40[6] memory _timeEnd,
        uint _pendingReturn) {
         _pendingReturn = pendingReturns[bidder];
        uint16 j = 0;
        for (uint16 i = 0; i < auctionStore.length; i++)
        {
            if (isAuctionActive(i))
            {
                _timeEnd[j] = auctionStore[i].timeEnd;
                _highestBid[j] = auctionStore[i].highestBid;
                _highestBidder[j] = auctionStore[i].highestBidder;
                _minerId[j] = auctionStore[i].minerId;
                _startingBid[j] = auctionStore[i].startingBid;
                _SPNR[j] = auctionStore[i].SPNR;
                j++;
                if (j >= 6)
                {
                    break;
                }
            }
        }
    }
    */

    // Bid Auction
    function bidAuction(
        address owner,
        uint256 _auctionId,
        uint256 useFromPendingReturn
    ) public payable {
        // Previous bidder should be the highest bidder
        uint256 startingBid = auctionStore[owner][_auctionId].startingBid;
        address prevBidder = auctionStore[owner][_auctionId].highestBidder;
        // Return the bid to the bidder
        uint256 returnValue = auctionStore[owner][_auctionId].highestBid;

        require(useFromPendingReturn <= pendingReturns[msg.sender]);
        require(
            auctionStore[owner][_auctionId].timeEnd <= block.timestamp + 1 days,
            "The auction has ended"
        );

        uint256 reserve = useFromPendingReturn;
        pendingReturns[msg.sender] -= reserve;
        totalReturns -= reserve;

        uint256 currentBid = reserve + msg.value;

        require(
            currentBid > auctionStore[owner][_auctionId].highestBid ||
                (currentBid == auctionStore[owner][_auctionId].highestBid &&
                    prevBidder == address(0))
        );
        require(isAuctionActive(owner, _auctionId));

        auctionStore[owner][_auctionId].highestBid = uint40(currentBid);
        auctionStore[owner][_auctionId].highestBidder = msg.sender;

        emit Bid(
            msg.sender,
            prevBidder,
            currentBid,
            currentBid - returnValue,
            _auctionId,
            startingBid
        );

        if (prevBidder != address(0)) {
            return;
        }

=======
>>>>>>> Dev/dev-j
        pendingReturns[prevBidder] += returnValue;
        totalReturns += returnValue;
    }

    // Returns the Active Oa
    function activeOaAccountPrivileged() public view returns (address) {
        return originAddressPrivileged;
    }

    function activeOaAccount() public view returns (address) {
        return originAddress;
    }

    /**
     * @dev helper for the current day number since launch time
     * @return Current day number (zero-based)
     */
    function currentGeniusDay() external view returns (uint256) {
        return _currentGeniusDay();
    }

    function _currentGeniusDay() internal view returns (uint256) {
        return (block.timestamp - LAUNCH_TIMESTAMP) / 1 days;
    }

    function reservedSupply() internal view returns (uint256) {
        return totalSupply();
    }

    function isAuctionActive(address owner, uint256 _auctionId)
        public
        view
        returns (bool)
    {
        return
            auctionStore[owner][_auctionId].timeStart <= block.timestamp &&
            block.timestamp <= auctionStore[owner][_auctionId].timeEnd;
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
            ERC20(address(this)).safeTransfer(destination, amount);
            emit Claim(destination, amount);
            return;
        }
        // the 720 day mark has passed...
        // we transfer 100 GENI to the caller and the rest to the actual claimant

        ERC20(address(this)).safeTransfer(msg.sender, 100000000000);
        ERC20(address(this)).safeTransfer(destination, amount - 100000000000);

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
                geniusDaySummaryStore[geniusDay] = geniusDaySummary;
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
<<<<<<< HEAD
=======

>>>>>>> Dev/dev-j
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
     * @return rewardShares (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / SHARE_RATE
     */
    function _calculateRewardShares(
        uint256 _geniPrinciple,
        uint256 _promiseDays
    ) internal view returns (uint256 rewardShares) {
        rewardShares =
            ((_geniPrinciple +
                _promiseDayBonus(_geniPrinciple, _promiseDays) +
                _geniusSizeBonus(_geniPrinciple)) * GENIUS_PRECISION) /
            (SHARE_RATE);
    }

    /**
        @notice MIN(GENI * φ^φ, GENI * (Promise Days - 1) / 1456)
     */
    function _promiseDayBonus(uint256 _geniPrinciple, uint256 _promiseDays)
        internal
        pure
        returns (uint256 cappedPromiseDayBonus)
    {
        uint256 genitosPHI = (_geniPrinciple * PHI_POW_PHI) / (PHI_PRECISION);

        uint256 genitosDays = (_geniPrinciple * (_promiseDays - 1)) / (1456);

        cappedPromiseDayBonus = genitosPHI <= genitosDays
            ? genitosPHI
            : genitosDays;
    }

    /**
	    @notice GENI * MIN(GENI, φ/10 * 10^9) / 10^9
     */
    function _geniusSizeBonus(uint256 _geniPrinciple)
        internal
        view
        returns (uint256 cappedSizeBonus)
    {
        uint256 genitosPHI = (
            ((PHI * GENIUS_PRECISION) / (10 * PHI_PRECISION))
        );
        uint256 principal = _geniPrinciple / GENIUS_PRECISION;
        cappedSizeBonus = principal <= genitosPHI ? principal : genitosPHI;
        cappedSizeBonus = (_geniPrinciple * cappedSizeBonus) / GENIUS_PRECISION;
    }

    /**
     * @dev Initiates a new genius miner
     * @param _geniPrinciple amount of GENI allocated to this miner
     * @param _miningPolicy 0 = simple, 1 = advanced
     * @param _promiseDays amount of time pledged to mine
     */
    function newGeniusMiner(
        uint256 _geniPrinciple,
        bool _miningPolicy,
        uint256 _promiseDays
    ) public {
        require(_geniPrinciple > 0, "Not Enough GENI");
        require(_promiseDays <= 4444 && _promiseDays > 0, "Max Promise Days");

        if (_miningPolicy && _promiseDays < 90) revert("Too Few Days");

        // this would be considered genius day 3
        _summarizeGeniusDay();

        uint256 rewardShares = _calculateRewardShares(
            _geniPrinciple,
            _promiseDays
        );

        uint256 start = _currentGeniusDay() + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: _miningPolicy,
            principal: _geniPrinciple,
            promiseDays: _promiseDays,
            startDay: start,
            shareRate: SHARE_RATE, // do we need this?
            rewardShares: rewardShares,
            underAuction: false
        });

        minerStore[msg.sender].push(miner);

        ERC20Burnable(address(this)).burnFrom(msg.sender, _geniPrinciple);

        _totalSupply -= _geniPrinciple;
        _burnedSupply += _geniPrinciple;

        emit NewGeniusMiner(msg.sender, _geniPrinciple);
    }

    function _geniusBonusMultiplier(uint256 periodEnd)
        internal
        pure
        returns (uint256 multiplier)
    {
        /**
            @notice Next Multiplier = FLOOR(1000 / (29.5 / (29.5 - MIN(FLOOR((Period End) / 4, 1) * 4, 29))), 0.1)
            @dev solidity does floor math implicitly, so this should simplify to...
<<<<<<< HEAD

=======
            
>>>>>>> Dev/dev-j
            1000 / (29.5 / (29.5 - MIN((Period End) / 4 * 4, 29))
         */
        uint256 p = periodEnd <= 29 ? periodEnd : 29;

        // this should work as the 29.5 x 10 = 295 cancels out (?)
        multiplier = 10000 / (295 / (295 - p));
    }

    /**
        @notice this is an internal helper function to update the current mint summary
    */
    function _updateMintSummary(
        uint256 _currentDay,
        uint256 _legacyGenius,
        uint256 _mintedGenius
    ) internal returns (uint256) {
        MintSummary storage mintSummary = _mintSummary;

        // check max burnable out of bounds condition
        uint256 legacyGenius = _legacyGenius;
        uint256 mintedGenius = _mintedGenius;
        if (
            _legacyGenius + _mintSummary.actualBurned >
            _mintSummary.maxBurnableLegacy
        ) {
            // threshold exceeded, take the difference and set the above values
            legacyGenius =
                _legacyGenius +
                _mintSummary.actualBurned -
                _mintSummary.maxBurnableLegacy;
            mintedGenius = legacyGenius / GENIUS_PRECISION;
        }

        if (
            (mintSummary.periodStart <= _currentDay &&
                _currentDay <= mintSummary.periodEnd) ||
            mintSummary.periodEnd == 0
        ) {
            // TODO what else should be done here?
            mintSummary.actualBurned += legacyGenius;
            return mintedGenius * mintSummary.bonusMultiplier;
        }

        // after day 33, we are done with the logic below.
        if (_currentDay >= 33) {
            mintSummary.periodEnd = 0;
            mintSummary.bonusMultiplier = 169;
            return 169 * mintedGenius;
        }
        // at this point, the current day falls outside of the current periods range, so the mint summary store must be updated.
        uint256 nextMultiplier = _geniusBonusMultiplier(mintSummary.periodEnd);
        /**
            @notice bonusLostForever = oaMintableBalance for this period
            @dev bonusLostForever = Bonus Multiplier - Next Multiplier) * (Max Burnable - Actual Burned) / 10^9
         */
        uint256 bonusLostForever = mintSummary.bonusMultiplier -
            nextMultiplier *
            (((mintSummary.maxBurnableLegacy - mintSummary.actualBurned) /
                GENIUS_PRECISION) * 10);

        oaLegacyGeniusMintableBalanace += bonusLostForever;

        /**
            @notice emit record of old summary
        */
        emit MintSummaryRecord(mintSummary, bonusLostForever);

        /**
         *@dev construct new summary and set it to the current mint summary and update values
         */
        _mintSummary = MintSummary({
            periodStart: _mintSummary.periodEnd + 1,
            periodEnd: _mintSummary.periodEnd + 4,
            maxBurnableLegacy: _mintSummary.maxBurnableLegacy -
                _mintSummary.actualBurned,
            bonusMultiplier: nextMultiplier,
            actualBurned: legacyGenius,
            bonusLostForever: 0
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
        uint256 geniusPrinciple = _legacyGeni / GENIUS_PRECISION;

        /*
        uint256 geniusTotal = _updateMintSummary(
            geniusDay,
            _legacyGeni,
            geniusPrinciple
        );
        */
        uint256 rewardShares = _calculateRewardShares(
            geniusPrinciple,
            _promiseDays
        );

        uint256 start = geniusDay + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: geniusPrinciple,
            promiseDays: _promiseDays,
            startDay: start,
            shareRate: SHARE_RATE, // do we need this?
            rewardShares: rewardShares,
            underAuction: false
        });

        minerStore[msg.sender].push(miner);

        // TODO fix, change to hardcoded dead address
        legacyGeni.transferFrom(msg.sender, dead, _legacyGeni);

        // TODO: check if this is correct for this for mint miner func
        _burnedSupply += geniusPrinciple;
    }

    //Release shares function
    // TODO cache minerStore[msg.sender][minerID] in memory
    // TODO cache rewardShares in memory
    function releaseShares(uint256 minerID) public {
        //Will not execute if Genius day is before Miner Promise End Day
        uint256 localCurrentGeniusDay = _currentGeniusDay();
        require(
            // TODO: verify this is the promiseEndDay
            minerStore[msg.sender][minerID].startDay +
                minerStore[msg.sender][minerID].promiseDays <=
                localCurrentGeniusDay
        );
        //Will not run if LEM Claim Day is set
        require(minerStore[msg.sender][minerID].lemClaimDay != 0);

        //checking if/policy is true == advanced, if false then simple
        if (!minerStore[msg.sender][minerID].policy) {
            //policy is Simple
            //setting global simple totals
            simplePrincipal -= minerStore[msg.sender][minerID].principal;
            simplePrincipalNext -= minerStore[msg.sender][minerID].principal;
            // TODO we now need to calculate rewardShares here
            //simpleShares -= minerStore[msg.sender][minerID].rewardShares;
            //simpleSharesNext -= minerStore[msg.sender][minerID].rewardShares;
        }

        if (minerStore[msg.sender][minerID].policy) {
            //policy is Advanced
            //setting global advanced totals
            advancedPrincipal -= minerStore[msg.sender][minerID].principal;
            advancedPrincipalNext -= minerStore[msg.sender][minerID].principal;
            // TODO we now need to calculate rewardShares here
            // advancedShares -= minerStore[msg.sender][minerID].rewardShares;
            // advancedSharesNext -= minerStore[msg.sender][minerID].rewardShares;
        }
        // global share totals adjustments
        // TODO we now need to calculate rewardShares here
        // sharesTotal -= minerStore[msg.sender][minerID].rewardShares;
        // sharesTotalNext -= minerStore[msg.sender][minerID].rewardShares;

        //"calculateMinerFinalRewards" is a placeholder function
        //Supposed to be "saved" unsure what is being referenced here
        uint256 minerFinalRewards = calculateMinerFinalRewards(
            msg.sender,
            minerID
        );
        //Caculate Payout
        uint256 payout = minerStore[msg.sender][minerID].principal +
            minerFinalRewards;
        uint256 minerDailyLateFee;

        //Calculating miner daily late fees
        if (!minerStore[msg.sender][minerID].policy) {
            //simple miner
            //minerDailyLateFee = min(payout, ceiling(payout * PHI / 7 / 100, 1));
            minerDailyLateFee = returnSmaller(
                payout,
                ceil((payout * PHI) / 7 / 100, 1)
            );
        }
        if (minerStore[msg.sender][minerID].policy) {
            //advanced miner
            // minerDailyLateFee = min(payout, ceiling(payout * PHI_POW_2 / 7 / 100, 1));
            minerDailyLateFee = returnSmaller(
                payout,
                ceil((payout * PHI_POW_2) / 7 / 100, 1)
            );
        }

        // calculating and setting Miner LEM Rewards Claimed
        /* TODO lemRewardsClaimed needs to be calculated directly
        TODO force shutdown day can also be calculated directly now in the force shutdown function
        minerStore[msg.sender][minerID].lemRewardsClaimed = returnSmaller(
            payout,
            returnBigger(
                0,
                localCurrentGeniusDay -
                    minerStore[msg.sender][minerID].promiseEndDay -
                    6
            ) * minerDailyLateFee
        );
<<<<<<< HEAD
=======


>>>>>>> Dev/dev-j
        //Calculating and setting the Miner Force Shutdown Day
        minerStore[msg.sender][minerID].forceShutdownDay =
            payout /
            minerDailyLateFee +
            1;
        */

        //Setting Miner LEM Claim day to the current genius day
        minerStore[msg.sender][minerID].lemClaimDay = localCurrentGeniusDay;

        //checking if miner is under auction and removing from Auction Pool if zero bids
        if (
            minerStore[msg.sender][minerID].underAuction &&
            auctionStore[msg.sender][minerID].bids == 0
        ) {
            removeMinerFromAuctionPool(msg.sender, minerID);
        }
    }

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

    function penaltyDistribution(uint256 amountToDistribute)
        public
        returns (uint256)
    {
        uint256 earnedPenalties;
        // TODO FIX ERROR : Operator / not compatible with types uint256 and int256
        // earnedPenalties = amountToDistribute/int(10);
        return earnedPenalties;
    }

    //Begin shutdownMiner function
    // TODO cache minerStore[msg.sender][minerID] in memory
    function shutdownMiner(uint256 minerID) public {
        //setting local Genius day
        uint256 localGeniusDay = _currentGeniusDay();
        //Make sure current genius day is greater than forceShutdownDay but also not zero, if zero (default) this first requirement doesn't run
        // TODO calculate forceShutDownDay first based on start day and promiseDays
        /*
        if (minerStore[msg.sender][minerID].forceShutdownDay > 0) {
            require(
                minerStore[msg.sender][minerID].forceShutdownDay >=
                    localGeniusDay
            );
        }
        */
        //Making sure that if the current genius day isn't greater than miner PED + 268 for advanced or miner PED + 433 for simple for function to run
        require(
            (minerStore[msg.sender][minerID].policy &&
                localGeniusDay >=
                minerStore[msg.sender][minerID].startDay +
                    minerStore[msg.sender][minerID].promiseDays +
                    268) ||
                (!minerStore[msg.sender][minerID].policy &&
                    localGeniusDay >=
                    minerStore[msg.sender][minerID].startDay +
                        minerStore[msg.sender][minerID].promiseDays +
                        433)
        );

        //setting up Remaining Late Fees var
        uint256 remainingLateFees;
        //setting up executor rewards
        uint256 executorRewards;

        // TODO: finalRewards does not exist in miner struct
        remainingLateFees = minerStore[msg.sender][minerID].principal;
<<<<<<< HEAD
        /*
            TODO calculate lemRewardsClaimed
            + minerStore[msg.sender][minerID].finalRewards
=======
        /* 
            TODO calculate lemRewardsClaimed
            + minerStore[msg.sender][minerID].finalRewards 
>>>>>>> Dev/dev-j
            minerStore[msg.sender][minerID].lemRewardsClaimed; */
        executorRewards = remainingLateFees * PHI_NPOW_3;

        //sending reward to executor of the call
        ERC20(address(this)).safeTransfer(msg.sender, executorRewards);
        emit ShutdownExecutorReward(minerID, msg.sender, executorRewards);

        //distributing remainder via penalty distribution function placeholder for now
        penaltyDistribution(remainingLateFees - executorRewards);

        // TODO is this necessary?
        //minerStore[msg.sender][minerID].minerEndDay = localGeniusDay;
    }

    function calculateMinerFinalRewards(address minerAddress, uint256 minerID)
        public
        returns (uint256)
    {
        //placeholder calculations until MFR specs are added
        uint256 MFR = minerStore[minerAddress][minerID].principal * 2;
    }

    function removeMinerFromAuctionPool(address minerAddress, uint256 minerID)
        public
    {}
<<<<<<< HEAD
}
=======
}
>>>>>>> Dev/dev-j
