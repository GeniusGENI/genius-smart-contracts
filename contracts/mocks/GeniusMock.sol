pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/Strings.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";

contract GeniusMock is ERC20, ERC20Burnable {
    using SafeERC20 for ERC20;
    using Strings for uint256;
    // Origin Address Wallet
    address originAccountPrivileged;
    address originAccount;
    // claim root
    bytes32 public immutable MERKLE_ROOT =
        0x95d98fab589ca5f481ae3b4ec76d983a8f881d919fbab6983ca5d74fa90d5dc0;
    // store of which addresses have claimed
    mapping(address => bool) public claimed;
    // GENIUS decimals
    uint256 public immutable DECIMALS = 9;
    // launch day timestamp
    // TODO: LAUNCH TIMESTAMP HAS TO BE UDPATED FOR MAINNET DEPLOYMENT
    uint256 public immutable LAUNCH_TIMESTAMP = 1656233899;
    // legacy genius token
    ERC20 legacyGeni;
    // current genius day
    uint256 public GENIUS_DAY;
    uint256 public BURNED_SUPPLY;
    uint256 public SIMPLE_SHARES;
    uint256 public RESERVED_SUPPLY = 240000000000;
    uint256 public SIMPLE_SHARES_NEXT;
    uint256 public ADV_SHARES;
    uint256 public ADV_SHARES_NEXT;
    uint256 public PENALTY_COUNTER;

    uint256 internal DAILY_PENALTIES;

    // TODO: would the share rate, as it increments, ever need more precision?
    uint256 internal SHARE_RATE_PRECISION = 100;
    uint256 internal SHARE_RATE = 261803;

    uint256 internal GENIUS_PRECISION = 1000000000;

    // PHI
    uint256 internal PHI = 1618033988749895000000;
    // PHI^-1 = 0.61803398874989484820458683436563811772030917980576
    uint256 internal PHI_NPOW_1 = 618033988749894900000;
    // PHI^-2 = 0.38196601125010515179541316563436188227969082019424
    uint256 internal PHI_NPOW_2 = 381966011250105150000;
    // PHI^-3 = 0.23606797749978969640917366873127623544061835961153
    uint256 internal PHI_NPOW_3 = 236067977499789700000;
    // PHI^-3.5 = 0.18558516575586807029616916594610619486184991016702
    uint256 internal PHI_NPOW_35 = 185585165755868060000;
    // PHI^-4 = 0.14589803375031545538623949690308564683907246058271
    uint256 internal PHI_NPOW_4 = 145898033750315460000;
    // PHI^-5 = 0.090169943749474241022934171828190588601545899028814
    uint256 internal PHI_NPOW_5 = 90169943749474240000;
    // PHI^2 = 2.6180339887498948482045868343656381177203091798058
    uint256 internal PHI_POW_2 = 2618033988749895000000;
    // (PHI^-2)^(PHI^2) = 0.080487142517897946254532029503920678775067116764515
    uint256 internal PHI_SUB_2_POW_PHI_SUB_2 = 80487142517897940000;
    // PHI^PHI = 2.1784575679375991473725457028712458518070433016933
    uint256 internal PHI_POW_PHI = 2178457567937599000000;
    // PHI*(10^-1) = 0.16180339887498948482045868343656381177203091798058
    uint256 internal PHI_ORDER_NPOW_1 = 161803398874989480000;
    // PHI*(10^8) = 161803398.87498948482045868343656381177203091798058
    uint256 internal PHI_ORDER_POW_8 = 161803398874989480000000000000;
    // 11525 / 99999 / 1000 = 0.00011525115251152511525115251152511525115251152511525
    uint256 internal GENIUS_RATIO = 115251152511525120;

    /**
     * @notice all of the above constants (PHI & GENIUS_RATIO) have 21 decimals of precision
     */
    uint256 internal PHI_PRECISION = 1000000000000000000000;

    uint256 public TOTAL_SUPPLY;

    struct NewAuction {
        uint128 minerId;
        uint40 startingBid;
        uint40 SPNR;
        uint40 highestBid;
        address highestBidder;
        uint40 timeStart;
        uint40 timeEnd;
        uint40 bids;
    }

    mapping(address => NewAuction[]) auctionStore;

    bool public underAuction;
    bool public transferAuctionStatus;

    mapping(address => uint256) public pendingReturns;
    uint256 public totalReturns;

    uint256 public sharesTotalNext = 1000000000000000000000;
    uint256 public sharesTotal = 1000000000000000000000;
    uint256 public advancedSharesNext = 1000000000000000000000;
    uint256 public advancedShares = 1000000000000000000000;
    uint256 public advancedPrincipalNext = 1000000000000000000000;
    uint256 public advancedPrincipal = 1000000000000000000000;
    uint256 public simpleSharesNext = 1000000000000000000000;
    uint256 public simpleShares = 1000000000000000000000;
    uint256 public simplePrincipalNext = 1000000000000000000000;
    uint256 public simplePrincipal = 1000000000000000000000;
    uint256 public currentNumberMinerID = 0;
    // Miner Storage
    mapping(address => Miner[]) public minerStore;
    // Miner Data Struct
    struct Miner {
        uint256 minerID;
        uint256 principal;
        uint256 promiseDays;
        uint256 promiseEndDay;
        uint256 rewardShares;
        // uint256 shareRate;
        uint256 startDay;
        uint256 lemRewardsClaimed;
        uint256 lemClaimDay;
        uint256 forceShutdownDay;
        uint256 minerEndDay;
        //for Policy below, true == advanced, false (default) == simple
        bool policy;
        bool underAuction;
    }
    //Auction struct
    struct Auction {
        uint256 minerID;
        uint256 bids;
    }

    struct Mint {
        uint256 periodStart;
        uint256 periodEnd;
        uint256 maxBurnableLegacy;
        uint256 bonusMultiplier;
        uint256 actualBurned;
        uint256 bonusLostForever;
    }
    /**
        Mint Struct
        @notice This will eventually be a list of 9 Mint Summary data structures.
     */
    Mint[] public mintStore;

    struct GeniusDaySummaryStore {
        uint256 newInflation;
        uint256 redistribution;
        uint256 simpleShares;
        uint256 advShares;
    }
    mapping(uint256 => GeniusDaySummaryStore) public geniusDaySummaryStore;

    event Claim(address indexed claimant, uint256 amount);
    event ClaimPost720(
        address indexed benefactor,
        address indexed claimant,
        uint256 amount
    );
    // could emit a lot more here, depends on what the people want.
    event NewGeniusMiner(address indexed owner, uint256 principal);
    event lemRewardsClaimEvent(
        address executorRewardAddress,
        uint256 executorReward
    );
    event shutdownExecutorReward(
        uint256 minerReleased,
        address executorRewardAddress,
        uint256 executorReward
    );
    event Bid(
        address indexed bidder,
        address indexed prevBidder,
        uint256 value,
        uint256 returnValue,
        uint256 addedValue,
        uint256 auction
    );

    constructor(
        address _originAccountPrivileged,
        address _originAccount,
        address _legacyGeni,
        address _alice
    ) ERC20("Genius", "GENI") {
        legacyGeni = ERC20(_legacyGeni);
        originAccountPrivileged = (_originAccountPrivileged);
        originAccount = (_originAccount);
        // premint for the claims
        _mint(address(this), 240000000000000000000);
        /**
         * @notice MOCK
         */
        _mint(_alice, 100000000000);
        TOTAL_SUPPLY += 240000000000000000000;
    }

    function changeOa(address _originAccount) public {
        originAccount = _originAccount;
    }

    // Change Oa Account / Grants OA_ROLE to run changeOa function
    function changeOaAccount(address _originAccountPrivileged) public {
        originAccountPrivileged = _originAccountPrivileged;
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
        return originAccountPrivileged;
    }

    function activeOaAccount() public view returns (address) {
        return originAccount;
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
            MerkleProof.verify(merkleProof, MERKLE_ROOT, node);
    }

    /**
     * @dev Summarize any prior individual day that has not already been summarized.
     * @return currentGeniusDay current Genius Day
     */
    function _summarizeGeniusDay() public returns (uint256 currentGeniusDay) {
        // THIS SHOULD BE INTERNAL, PUBLIC FOR TESTING
        uint256 currentGeniusDay = _currentGeniusDay();
        uint256 geniusDay = GENIUS_DAY; // we keep track of this to save gas
        if (currentGeniusDay > geniusDay) {
            uint256 daysAhead = currentGeniusDay - geniusDay;
            for (uint256 i = 1; i <= daysAhead; i++) {
                uint256 newInflation = (RESERVED_SUPPLY * 11525) / 99999 / 1000;
                BURNED_SUPPLY += newInflation;
                GeniusDaySummaryStore
                    memory geniusDaySummary = GeniusDaySummaryStore({
                        newInflation: newInflation,
                        redistribution: DAILY_PENALTIES,
                        simpleShares: SIMPLE_SHARES,
                        advShares: ADV_SHARES
                    });
                geniusDaySummaryStore[geniusDay] = geniusDaySummary;
                DAILY_PENALTIES = 0; // NEED TO DECIDE IF WE DO THIS HERE OR AT OUTSIDE OF LOOP
                if (i % 90 == 0) {
                    PENALTY_COUNTER /= PHI;
                }
                _mint(msg.sender, 10000 * 10**DECIMALS);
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
            if (ADV_SHARES_NEXT != 0) {
                ADV_SHARES += ADV_SHARES_NEXT;
                ADV_SHARES_NEXT = 0;
            }
            if (SIMPLE_SHARES_NEXT != 0) {
                SIMPLE_SHARES += SIMPLE_SHARES_NEXT;
                SIMPLE_SHARES_NEXT = 0;
            }
            // if(DAILY_PENALTIES != 0) {
            //   DAILY_PENALTIES = 0;
            // }
            GENIUS_DAY = currentGeniusDay;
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
                _geniusSizeBonus(_geniPrinciple)) * SHARE_RATE_PRECISION) /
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

        currentNumberMinerID += 1;

        Miner memory miner = Miner({
            minerID: currentNumberMinerID,
            lemClaimDay: 0,
            policy: _miningPolicy,
            principal: _geniPrinciple,
            promiseDays: _promiseDays,
            startDay: start,
            promiseEndDay: start + _promiseDays,
            forceShutdownDay: 0,
            minerEndDay: 0, // This updates when the miner shutdown function is called.
            lemRewardsClaimed: 0,
            rewardShares: rewardShares,
            underAuction: false
        });

        minerStore[msg.sender].push(miner);

        ERC20Burnable(address(this)).burnFrom(msg.sender, _geniPrinciple);

        TOTAL_SUPPLY -= _geniPrinciple;
        BURNED_SUPPLY += _geniPrinciple;

        emit NewGeniusMiner(msg.sender, _geniPrinciple);
    }

    /**
        @notice this is an internal helper function to update the current mint summary
    */
    function _updateCurrentMintSummary() internal {
        /**
            @dev I don't think the divisor below is necessary here. More on this later.
            Genius Minted = Legacy Genius / 10^9 * Mint Summary Period's Bonus Multiplier
            Set:
            Actual Burned += Legacy Genius
         */
        if (mintStore[mintStore.length - 1].periodEnd != 0) {
            /**
                @dev nextMultiplier => FLOOR(1000 / (29.5 / (29.5 - MIN(FLOOR((Period End) / 4, 1) * 4, 29))), 0.1)
                @dev bonusLostForever => (Bonus Multiplier - Next Multiplier) * (Max Burnable - Actual Burned) / 10^9
                @dev Create a new Mint Summary data structure and add it to the Mint Store.
                @dev Set the new Mint Summary as the current-selected Mint Summary.
             */
            return;
        }
    }

    function mintGeniusMiner(uint256 _legacyGeni, uint256 _promiseDays) public {
        require(_promiseDays >= 90, "Not enough promise days");
        require(
            legacyGeni.balanceOf(msg.sender) >= _legacyGeni,
            "Not enough legacy Genius"
        );
        /**
            effects:
                * The Burned Supply is increased by the Legacy Tokens to Burn amount multiplied by the Mint Bonus Multiplier.
                * The Miner Data Structure is appended to the Miner Store list.
         */
        _summarizeGeniusDay();
        _updateCurrentMintSummary();

        legacyGeni.safeTransferFrom(msg.sender, address(0), _legacyGeni);

        uint256 geniusPrinciple = _legacyGeni / GENIUS_PRECISION;

        // TODO: Figure out decimals with legacyGeni
        uint256 rewardShares = _calculateRewardShares(
            geniusPrinciple,
            _promiseDays
        );

        uint256 start = _currentGeniusDay() + 1;

        Miner memory miner = Miner({
            minerID: currentNumberMinerID,
            lemClaimDay: 0,
            policy: true, // this function ONLY allows advanced mining
            principal: geniusPrinciple,
            promiseDays: _promiseDays,
            startDay: start,
            promiseEndDay: start + _promiseDays,
            forceShutdownDay: 0,
            minerEndDay: 0, // This updates when the miner shutdown function is called.
            lemRewardsClaimed: 0,
            rewardShares: rewardShares,
            underAuction: false
        });

        minerStore[msg.sender].push(miner);
    }
}
