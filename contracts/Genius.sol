pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./Utilities.sol";

contract Genius is ERC20, ERC20Burnable, Utilities {
    using SafeERC20 for ERC20;
<<<<<<< HEAD
    using Strings for uint256;
    // Origin Address Wallet
    address originAccountPrivileged;
    address originAccount;
    // claim root
    bytes32 public immutable MERKLE_ROOT =
        0xcad71776a60b1a4ca80bfa5452bfc50beeb645b7f64e97f5c464ef45a41d548d;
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
    uint256 public _geniusDay;
    uint256 public _burnedSupply;
    uint256 public _simpleShares;
    uint256 public _simpleSharesNext;
    uint256 public _advShares;
    uint256 public _advSharesNext;
    uint256 public PENALTY_COUNTER;
    uint256 internal DAILY_PENALTIES;

    // TODO: would the share rate, as it increments, ever need more precision?
    uint256 internal SHARE_RATE_PRECISION = 100;
    uint256 internal SHARE_RATE = 261803;

    uint256 public immutable GENIUS_PRECISION = 1000000000;

    /** PHI Constants
     * @notice all of the above constants (PHI & GENIUS_RATIO) have 21 decimals of precision
     */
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

    uint256 internal PHI_PRECISION = 1000000000000000000000;

    // TODO: Use the inherited variable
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

    // Pending Auction Returns Storage
    mapping(address => uint256) public pendingReturns;
    uint256 public totalReturns;
    ///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////Start Temp Helper Vars///////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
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
    ///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
    //////////////////////////////////////////////////////////////End Temp Helper Vars///////////////////////////////////////////////////////////////////////
    ///////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
    // Miner Storage
    mapping(address => Miner[]) public minerStore;
    // Miner Data Struct
    struct Miner {
        uint256 principal;  // in genitos (10^9)
        uint256 promiseDays;
        uint256 shareRate;
        uint256 rewardShares;
        uint256 startDay;
        uint256 lemClaimDay;
        //for Policy below, true == advanced, false (default) == simple
        bool policy;
        bool underAuction;
        bool exodus;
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

    struct GeniusDaySummaryStore {
        uint256 newInflation;
        uint256 redistribution;
        uint256 simpleShares;
        uint256 advShares;
    }

    mapping(uint256 => GeniusDaySummaryStore) public geniusDaySummaryStore;

    Mint[] public mintStore;

    event Claim(address indexed claimant, uint256 amount);
    event ClaimPost720(
        address indexed benefactor,
        address indexed claimant,
        uint256 amount
    );
    event Bid(
        address indexed bidder,
        address indexed prevBidder,
        uint256 value,
        uint256 returnValue,
        uint256 addedValue,
        uint256 auction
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
=======
    using SafeERC20 for IERC20;
>>>>>>> fc0bb0446b1aa938bb341a8f9647ba2f5cc7d86e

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

    // TODO reservedSupply should be a utility function that always returns a calculated value (this is in the tech spec)
    function reservedSupply() internal returns (uint256 supply) {
        supply = 0;
    }

    /**
     * @dev Summarize any prior individual day that has not already been summarized.
     * @return currentGeniusDay current Genius Day
     */
    // TODO daily penalties are a calculated value depending on the miner.
    function _summarizeGeniusDay() public returns (uint256 currentGeniusDay) {
        // THIS SHOULD BE INTERNAL, PUBLIC FOR TESTING
        uint256 currentGeniusDay = _currentGeniusDay();
<<<<<<< HEAD
        uint256 geniusDay = _geniusDay; // we keep track of this to save gas
        if (currentGeniusDay > geniusDay) {
            uint256 daysAhead = currentGeniusDay - geniusDay;
            for (uint256 i = 1; i <= daysAhead; i++) {
                uint256 newInflation = (reservedSupply() * 11525) / 99999 / 1000;
                _burnedSupply += newInflation;
                GeniusDaySummaryStore
                    memory geniusDaySummary = GeniusDaySummaryStore({
                        newInflation: newInflation,
                        redistribution: DAILY_PENALTIES,
                        simpleShares: _simpleShares,
                        advShares: _advShares
=======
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
>>>>>>> fc0bb0446b1aa938bb341a8f9647ba2f5cc7d86e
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
<<<<<<< HEAD
            if (_advSharesNext != 0) {
                _advShares += _advSharesNext;
                _advSharesNext = 0;
            }
            if (_simpleSharesNext != 0) {
                _simpleShares += _simpleSharesNext;
                _simpleSharesNext = 0;
=======
            if (advSharesNext != 0) {
                advShares += advSharesNext;
                advSharesNext = 0;
            }
            if (simpleSharesNext != 0) {
                simpleShares += simpleSharesNext;
                simpleSharesNext = 0;
>>>>>>> fc0bb0446b1aa938bb341a8f9647ba2f5cc7d86e
            }
            // if(dailyPenalties != 0) {
            //   dailyPenalties = 0;
            // }
<<<<<<< HEAD
            _geniusDay = currentGeniusDay;
=======
            geniusDay = currentGeniusDay;
>>>>>>> fc0bb0446b1aa938bb341a8f9647ba2f5cc7d86e
            return currentGeniusDay;
        } else {
            return currentGeniusDay;
        }
    }

    /**
     *
     */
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

    /**
     *
     */
     function proofOfExodus() public {
        uint balance = balanceOf(msg.sender);
        require(balance > 0, "user balance is 0");
        transfer(balance, address(0));
        _burnedSupply += balance;

        for(uint i; i < minerStore[msg.sender].length; i++){
            minerStore[msg.sender][i].exodus = true;
        }
     }

    /**
     *
     */
    function hexodus() public {

    }
    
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

        // TODO: geniusDay variable could possibly replace this function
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

<<<<<<< HEAD
        TOTAL_SUPPLY -= _geniPrinciple;
        _burnedSupply += _geniPrinciple;
=======
        // TODO: we cannot update _totalSupply private field
        _totalSupply -= _geniPrinciple;
        burnedSupply += _geniPrinciple;
>>>>>>> fc0bb0446b1aa938bb341a8f9647ba2f5cc7d86e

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
        _updateCurrentMintSummary();

        // Truncate legacy genius (10^18 p) to genius (10^9 p)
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

        // TODO fix, change to hardcoded dead address
        legacyGeni.safeTransferFrom(msg.sender, dead, _legacyGeni);

        // TODO: check if this is correct for this for mint miner func
        burnedSupply += geniusPrinciple;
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
        /* 
            TODO calculate lemRewardsClaimed
            + minerStore[msg.sender][minerID].finalRewards 
            minerStore[msg.sender][minerID].lemRewardsClaimed; */
        executorRewards = remainingLateFees * PHI_NPOW_3;

        //sending reward to executor of the call
        ERC20(address(this)).safeTransfer(msg.sender, executorRewards);
        emit shutdownExecutorReward(minerID, msg.sender, executorRewards);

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
}
