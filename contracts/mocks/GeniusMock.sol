pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "../Utilities.sol";

contract GeniusMock is ERC20, ERC20Burnable, Utilities {
    using SafeERC20 for ERC20;
    using SafeERC20 for IERC20;

    constructor(
        address _originAddressPrivileged,
        address _originAddress,
        address _legacyGeni,
        address _alice,
        uint256 launchDay
    ) ERC20("Genius", "GENI") {
        legacyGeni = ERC20(_legacyGeni);
        originAddressPrivileged = (_originAddressPrivileged);
        originAddress = (_originAddress);
        // premint for the claims
        _mint(address(this), 240000000000000000000);
        /**
         * @notice MOCK
         */
        _mint(_alice, 100000000000000);
        _totalSupply += 240000000000000000000;
        LAUNCH_TIMESTAMP = launchDay;
    }

    function changeOa(address _originAddress) public {
        originAddress = _originAddress;
    }

    // Change Oa Account / Grants OA_ROLE to run changeOa function
    function changeOaAccount(address _originAddressPrivileged) public {
        originAddressPrivileged = _originAddressPrivileged;
    }

    // Transfer Auction /  Start the transfer auction
    function beginTransferAuction(
        uint128 _minerId,
        uint40 _minerPrinciples,
        uint40 _rewards,
        uint40 _startingBid,
        uint40 _startTime
    ) public {
        require(underAuction, "Transfer Auction is not active");
        uint40 SPNR = _minerPrinciples + _rewards;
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
     * @dev helper for the current day number since launch time
     * @return Current day number (zero-based)
     */
    function currentDay() external view returns (uint256) {
        return _currentGeniusDay();
    }

    function _currentGeniusDay() internal view returns (uint256) {
        return (block.timestamp - LAUNCH_TIMESTAMP) / 1 days;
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
            MerkleProof.verify(merkleProof, MERKLE_TEST_ROOT, node);
    }

    // TODO reservedSupply should be a utility function that always returns a calculated value (this is in the tech spec)
    function reservedSupply() internal returns (uint256 supply) {
        supply = 0;
    }

    /**
     * @dev Summarize any prior individual day that has not already been summarized.
     * @return currentGeniusDay current Genius Day
     */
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
            // if(dailyPenalties != 0) {
            //   dailyPenalties = 0;
            // }
            _geniusDay = currentGeniusDay;
            return currentGeniusDay;
        } else {
            return currentGeniusDay;
        }
    }

    /**
     * @dev Summarize any prior individual day that has not already been summarized.
     * @return currentGeniusDay current Genius Day
     */
    function _summarizeDay() internal returns (uint256 currentGeniusDay) {
        currentGeniusDay = 0; // placeholder
    }

    /**
     * @return rewardShares (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / SHARE_RATE
     */
    function _calculateRewardShares(
        uint256 _geniPrinciple,
        uint256 _promiseDays
    ) public view returns (uint256 rewardShares) {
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
        public
        view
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
        public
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

        uint256 start = _currentGeniusDay() + 1;

        uint256 rewardShares = _calculateRewardShares(
            _geniPrinciple,
            _promiseDays
        );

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

    /**
        @notice this is an internal helper function to update the current mint summary
    function _updateCurrentMintSummary() internal {
        /**
            @dev I don't think the divisor below is necessary here. More on this later.
            Genius Minted = Legacy Genius / 10^9 * Mint Summary Period's Bonus Multiplier
            Set:
            Actual Burned += Legacy Genius
        if (mintStore[mintStore.length - 1].periodEnd != 0) {
            /**
                @dev nextMultiplier => FLOOR(1000 / (29.5 / (29.5 - MIN(FLOOR((Period End) / 4, 1) * 4, 29))), 0.1)
                @dev bonusLostForever => (Bonus Multiplier - Next Multiplier) * (Max Burnable - Actual Burned) / 10^9
                @dev Create a new Mint Summary data structure and add it to the Mint Store.
                @dev Set the new Mint Summary as the current-selected Mint Summary.
            return;
        }
    }
    */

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

    function mintGeniusMiner(uint256 _legacyGeni, uint256 _promiseDays) public {
        require(_promiseDays >= 90, "Not enough promise days");
        require(_legacyGeni > 0, "Not enough legacy Genius");
        /**
            effects:
                * The Burned Supply is increased by the Legacy Tokens to Burn amount multiplied by the Mint Bonus Multiplier.
                * The Miner Data Structure is appended to the Miner Store list.
         */
        _summarizeGeniusDay();
        //_updateCurrentMintSummary();

        uint256 geniusPrinciple = _legacyGeni / GENIUS_PRECISION;

        uint256 rewardShares = _calculateRewardShares(
            geniusPrinciple,
            _promiseDays
        );

        uint256 start = _currentGeniusDay() + 1;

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

        legacyGeni.transferFrom(msg.sender, dead, _legacyGeni);

        _burnedSupply += geniusPrinciple;

        emit NewGeniusMiner(msg.sender, geniusPrinciple);
    }
}
