// pragma solidity ^0.8.4;

<<<<<<< HEAD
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
    uint256 public BURNED_SUPPLY;
=======
// import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
// import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
// import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
// import "@openzeppelin/contracts/utils/Strings.sol";
// import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";

// contract GeniusMock is ERC20, ERC20Burnable {
//     using SafeERC20 for ERC20;
//     using Strings for uint256;
//     // Origin Address Wallet
//     address originAccountPrivileged;
//     address originAccount;
//     // claim root
//     bytes32 public immutable MERKLE_ROOT =
//         0x95d98fab589ca5f481ae3b4ec76d983a8f881d919fbab6983ca5d74fa90d5dc0;
//     // store of which addresses have claimed
//     mapping(address => bool) public claimed;
//     // GENIUS decimals
//     uint256 public immutable DECIMALS = 9;
//     // launch day timestamp
//     // TODO: LAUNCH TIMESTAMP HAS TO BE UDPATED FOR MAINNET DEPLOYMENT
//     uint256 public immutable LAUNCH_TIMESTAMP = 1656233899;
//     // legacy genius token
//     ERC20 legacyGeni;
//     // current genius day
//     uint256 public GENIUS_DAY;

//     // TODO: would the share rate, as it increments, ever need more precision?
//     uint256 internal SHARE_RATE_PRECISION = 100;
//     uint256 internal SHARE_RATE = 261803;
>>>>>>> Ben

//     uint256 internal GENIUS_PRECISION = 1000000000;

//     // PHI
//     uint256 internal PHI = 1618033988749895000000;
//     // PHI^-1 = 0.61803398874989484820458683436563811772030917980576
//     uint256 internal PHI_NPOW_1 = 618033988749894900000;
//     // PHI^-2 = 0.38196601125010515179541316563436188227969082019424
//     uint256 internal PHI_NPOW_2 = 381966011250105150000;
//     // PHI^-3 = 0.23606797749978969640917366873127623544061835961153
//     uint256 internal PHI_NPOW_3 = 236067977499789700000;
//     // PHI^-3.5 = 0.18558516575586807029616916594610619486184991016702
//     uint256 internal PHI_NPOW_35 = 185585165755868060000;
//     // PHI^-4 = 0.14589803375031545538623949690308564683907246058271
//     uint256 internal PHI_NPOW_4 = 145898033750315460000;
//     // PHI^-5 = 0.090169943749474241022934171828190588601545899028814
//     uint256 internal PHI_NPOW_5 = 90169943749474240000;
//     // PHI^2 = 2.6180339887498948482045868343656381177203091798058
//     uint256 internal PHI_POW_2 = 2618033988749895000000;
//     // (PHI^-2)^(PHI^2) = 0.080487142517897946254532029503920678775067116764515
//     uint256 internal PHI_SUB_2_POW_PHI_SUB_2 = 80487142517897940000;
//     // PHI^PHI = 2.1784575679375991473725457028712458518070433016933
//     uint256 internal PHI_POW_PHI = 2178457567937599000000;
//     // PHI*(10^-1) = 0.16180339887498948482045868343656381177203091798058
//     uint256 internal PHI_ORDER_NPOW_1 = 161803398874989480000;
//     // PHI*(10^8) = 161803398.87498948482045868343656381177203091798058
//     uint256 internal PHI_ORDER_POW_8 = 161803398874989480000000000000;
//     // 11525 / 99999 / 1000 = 0.00011525115251152511525115251152511525115251152511525
//     uint256 internal GENIUS_RATIO = 115251152511525120;

//     /**
//      * @notice all of the above constants (PHI & GENIUS_RATIO) have 21 decimals of precision
//      */
//     uint256 internal PHI_PRECISION = 1000000000000000000000;

<<<<<<< HEAD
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
=======
//     uint256 public TOTAL_SUPPLY;
//     uint256 public BURNED_SUPPLY;
>>>>>>> Ben

//     // Miner Storage
//     mapping(address => Miner[]) public minerStore;
//     // Miner Data Struct
//     struct Miner {
//         uint256 principle;
//         uint256 promiseDays;
//         uint256 promiseEndDay;
//         uint256 rewardShares;
//         uint256 shareRate;
//         uint256 startDay;
//         uint256 lemRewardsClaimed;
//         uint256 forceShutdownDay;
//         uint256 minerEndDay;
//         //for Policy below, 0 == simple, false (default) == simple
//         uint256 policy;
//         bool underAuction;
//     }

//     struct Mint {
//         uint256 periodStart;
//         uint256 periodEnd;
//         uint256 maxBurnableLegacy;
//         uint256 bonusMultiplier;
//         uint256 actualBurned;
//         uint256 bonusLostForever;
//     }
//     /**
//         Mint Struct
//         @notice This will eventually be a list of 9 Mint Summary data structures.
//      */
//     Mint[] public mintStore;

//     event Claim(address indexed claimant, uint256 amount);
//     event ClaimPost720(
//         address indexed benefactor,
//         address indexed claimant,
//         uint256 amount
//     );
//     // could emit a lot more here, depends on what the people want.
//     event NewGeniusMiner(address indexed owner, uint256 principle);

//     constructor(
//         address _originAccountPrivileged,
//         address _originAccount,
//         address _legacyGeni,
//         address _alice
//     ) ERC20("Genius", "GENI") {
//         legacyGeni = ERC20(_legacyGeni);
//         originAccountPrivileged = (_originAccountPrivileged);
//         originAccount = (_originAccount);
//         // premint for the claims
//         _mint(address(this), 240000000000000000000);
//         /**
//          * @notice MOCK
//          */
//         _mint(_alice, 100000000000);
//         TOTAL_SUPPLY += 240000000000000000000;
//     }

//     function changeOa(address _originAccount) public {
//         originAccount = _originAccount;
//     }

//     // Change Oa Account / Grants OA_ROLE to run changeOa function
//     function changeOaAccount(address _originAccountPrivileged) public {
//         originAccountPrivileged = _originAccountPrivileged;
//     }

//     // Returns the Active Oa
//     function activeOaAccountPrivileged() public view returns (address) {
//         return originAccountPrivileged;
//     }

//     function activeOaAccount() public view returns (address) {
//         return originAccount;
//     }

//     /**
//      * @dev helper for the current day number since launch time
//      * @return Current day number (zero-based)
//      */
//     function currentDay() external view returns (uint256) {
//         return _currentGeniusDay();
//     }

<<<<<<< HEAD
        ERC20(address(this)).safeTransfer(msg.sender, 100000000000);
        ERC20(address(this)).safeTransfer(destination, amount - 100000000000);
=======
//     function _currentGeniusDay() internal view returns (uint256) {
//         return (block.timestamp - LAUNCH_TIMESTAMP) / 1 days;
//     }
>>>>>>> Ben

//     /**
//      * @dev Claims for initial GENI distribution
//      * @param destination is the claimant, based on off chain data
//      * @param amount claimant's amount of GENI to distribute
//      * @param merkleProof array of hashes up the merkleTree
//      */
//     function claimGenius(
//         address destination,
//         uint256 amount,
//         bytes32[] calldata merkleProof
//     ) external {
//         require(canClaim(destination, amount, merkleProof), "Invalid Claim");

//         claimed[destination] = true;

//         if (_currentGeniusDay() <= 720 || destination == msg.sender) {
//             ERC20(address(this)).safeTransfer(destination, amount);
//             emit Claim(destination, amount);
//             return;
//         }
//         // the 720 day mark has passed...
//         // we transfer 100 GENI to the caller and the rest to the actual claimant

<<<<<<< HEAD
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
        public
        view
        returns (uint256 cappedSizeBonus)
    {
        uint256 genitosPHI = (
            ((PHI * GENIUS_PRECISION) / (10 * PHI_PRECISION))
        );

        uint256 principle = _geniPrinciple / GENIUS_PRECISION;

        cappedSizeBonus = principle <= genitosPHI ? principle : genitosPHI;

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
        uint8 _miningPolicy,
        uint256 _promiseDays
    ) public {
        require(_geniPrinciple > 0, "Not Enough GENI");
        require(_promiseDays <= 4444 && _promiseDays > 0, "Max Promise Days");
=======
//         ERC20(address(this)).safeTransfer(msg.sender, 100000000000);
//         ERC20(address(this)).safeTransfer(destination, amount - 100000000000);

//         emit ClaimPost720(msg.sender, destination, amount);
//     }

//     /**
//      * @dev helper for validating if an address has GENI to claim
//      * @return true if claimant has not already claimed and the data is valid, false otherwise
//      */
//     function canClaim(
//         address destination,
//         uint256 amount,
//         bytes32[] calldata merkleProof
//     ) public view returns (bool) {
//         bytes32 node = keccak256(abi.encodePacked(destination, amount));
//         return
//             !claimed[destination] &&
//             MerkleProof.verify(merkleProof, MERKLE_ROOT, node);
//     }

//     /**
//      * @dev Summarize any prior individual day that has not already been summarized.
//      * @return currentGeniusDay current Genius Day
//      */
//     function _summarizeDay() internal returns (uint256 currentGeniusDay) {
//         currentGeniusDay = 0; // placeholder
//     }
>>>>>>> Ben

//     /**
//      * @return rewardShares (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / SHARE_RATE
//      */
//     function _calculateRewardShares(
//         uint256 _geniPrinciple,
//         uint256 _promiseDays
//     ) public view returns (uint256 rewardShares) {
//         rewardShares =
//             ((_geniPrinciple +
//                 _promiseDayBonus(_geniPrinciple, _promiseDays) +
//                 _geniusSizeBonus(_geniPrinciple)) * SHARE_RATE_PRECISION) /
//             (SHARE_RATE);
//     }

<<<<<<< HEAD
        // this would be considered genius day 3
        _summarizeDay();

        uint256 rewardShares = _calculateRewardShares(
            _geniPrinciple,
            _promiseDays
        );

        uint256 start = _currentGeniusDay() + 1;

        Miner memory miner = Miner({
            policy: _miningPolicy,
            principle: _geniPrinciple,
            promiseDays: _promiseDays,
            startDay: start,
            promiseEndDay: start + _promiseDays,
            forceShutdownDay: 0,
            minerEndDay: 0, // This updates when the miner shutdown function is called.
            lemRewardsClaimed: 0,
            shareRate: SHARE_RATE, // this will be a copy of the day's share rate used during the share rate calculation.
            rewardShares: rewardShares,
            underAuction: false
        });
=======
//     /**
//         @notice MIN(GENI * φ^φ, GENI * (Promise Days - 1) / 1456)
//      */
//     function _promiseDayBonus(uint256 _geniPrinciple, uint256 _promiseDays)
//         public
//         view
//         returns (uint256 cappedPromiseDayBonus)
//     {
//         uint256 genitosPHI = (_geniPrinciple * PHI_POW_PHI) / (PHI_PRECISION);

//         uint256 genitosDays = (_geniPrinciple * (_promiseDays - 1)) / (1456);

//         cappedPromiseDayBonus = genitosPHI <= genitosDays
//             ? genitosPHI
//             : genitosDays;
//     }

//     /**
//         @notice GENI * MIN(GENI, φ/10 * 10^9) / 10^9
//      */
//     function _geniusSizeBonus(uint256 _geniPrinciple)
//         public
//         view
//         returns (uint256 cappedSizeBonus)
//     {
//         uint256 genitosPHI = (
//             ((PHI * GENIUS_PRECISION) / (10 * PHI_PRECISION))
//         );
>>>>>>> Ben

//         uint256 principle = _geniPrinciple / GENIUS_PRECISION;

<<<<<<< HEAD
        ERC20Burnable(address(this)).burnFrom(msg.sender, _geniPrinciple);

        TOTAL_SUPPLY -= _geniPrinciple;
        BURNED_SUPPLY += _geniPrinciple;

        emit NewGeniusMiner(msg.sender, _geniPrinciple);
    }
=======
//         cappedSizeBonus = principle <= genitosPHI ? principle : genitosPHI;
>>>>>>> Ben

//         cappedSizeBonus = (_geniPrinciple * cappedSizeBonus) / GENIUS_PRECISION;
//     }

//     /**
//      * @dev Initiates a new genius miner
//      * @param _geniPrinciple amount of GENI allocated to this miner
//      * @param _miningPolicy 0 = simple, 1 = advanced
//      * @param _promiseDays amount of time pledged to mine
//      */
//     function newGeniusMiner(
//         uint256 _geniPrinciple,
//         uint8 _miningPolicy,
//         uint256 _promiseDays
//     ) public {
//         require(_geniPrinciple > 0, "Not Enough GENI");
//         require(_promiseDays <= 4444 && _promiseDays > 0, "Max Promise Days");

//         if (_miningPolicy == 1 && _promiseDays < 90) revert("Too Few Days");

<<<<<<< HEAD
        uint256 geniusPrinciple = _legacyGeni / GENIUS_PRECISION;

        // TODO: Figure out decimals with legacyGeni
        uint256 rewardShares = _calculateRewardShares(
            geniusPrinciple,
            _promiseDays
        );
=======
//         // this would be considered genius day 3
//         _summarizeDay();
>>>>>>> Ben

//         uint256 rewardShares = _calculateRewardShares(
//             _geniPrinciple,
//             _promiseDays
//         );

<<<<<<< HEAD
        Miner memory miner = Miner({
            policy: 1,
            principle: geniusPrinciple,
            promiseDays: _promiseDays,
            startDay: start, // may not be correct
            promiseEndDay: start + _promiseDays, // will geniusDay/currentDay account for this being in seconds?
            forceShutdownDay: 0,
            minerEndDay: 0,
            lemRewardsClaimed: 0,
            shareRate: SHARE_RATE,
            rewardShares: rewardShares,
            underAuction: false
        });
=======
//         uint256 start = _currentGeniusDay() + 1;

//         Miner memory miner = Miner({
//             policy: _miningPolicy,
//             principle: _geniPrinciple,
//             promiseDays: _promiseDays,
//             startDay: start,
//             promiseEndDay: start + _promiseDays,
//             forceShutdownDay: 0,
//             minerEndDay: 0, // This updates when the miner shutdown function is called.
//             lemRewardsClaimed: 0,
//             shareRate: SHARE_RATE, // this will be a copy of the day's share rate used during the share rate calculation.
//             rewardShares: rewardShares,
//             underAuction: false
//         });
>>>>>>> Ben

//         minerStore[msg.sender].push(miner);

//         ERC20Burnable(address(this)).burnFrom(msg.sender, _geniPrinciple);

//         TOTAL_SUPPLY -= _geniPrinciple;
//         BURNED_SUPPLY += _geniPrinciple;

//         emit NewGeniusMiner(msg.sender, _geniPrinciple);
//     }

//     /**
//         @notice this is an internal helper function to update the current mint summary
//     */
//     function _updateCurrentMintSummary() internal {
//         /**
//             @dev I don't think the divisor below is necessary here. More on this later.
//             Genius Minted = Legacy Genius / 10^9 * Mint Summary Period's Bonus Multiplier
//             Set:
//             Actual Burned += Legacy Genius
//          */
//         if (mintStore[mintStore.length - 1].periodEnd != 0) {
//             /**
//                 @dev nextMultiplier => FLOOR(1000 / (29.5 / (29.5 - MIN(FLOOR((Period End) / 4, 1) * 4, 29))), 0.1)
//                 @dev bonusLostForever => (Bonus Multiplier - Next Multiplier) * (Max Burnable - Actual Burned) / 10^9
//                 @dev Create a new Mint Summary data structure and add it to the Mint Store.
//                 @dev Set the new Mint Summary as the current-selected Mint Summary.
//              */
//             return;
//         }
//     }

//     /**
//         @dev creates a new genius miner with legacy tokens
//      */
//     function mintGeniusMiner(uint256 _legacyGeni, uint256 _promiseDays) public {
//         require(_promiseDays >= 90, "Not enough promise days");
//         require(
//             legacyGeni.balanceOf(msg.sender) >= _legacyGeni,
//             "Not enough legacy Genius"
//         );
//         /**
//             effects:
//                 * The Burned Supply is increased by the Legacy Tokens to Burn amount multiplied by the Mint Bonus Multiplier.
//                 * The Miner Data Structure is appended to the Miner Store list.
//          */
//         _summarizeDay();
//         _updateCurrentMintSummary();

//         legacyGeni.safeTransferFrom(msg.sender, address(0), _legacyGeni);

//         uint256 geniusPrinciple = _legacyGeni / GENIUS_PRECISION;

//         // TODO: Figure out decimals with legacyGeni
//         uint256 rewardShares = _calculateRewardShares(
//             geniusPrinciple,
//             _promiseDays
//         );

//         uint256 start = _currentGeniusDay() + 1;

//         Miner memory miner = Miner({
//             policy: 1,
//             principle: geniusPrinciple,
//             promiseDays: _promiseDays,
//             startDay: start, // may not be correct
//             promiseEndDay: start + _promiseDays, // will geniusDay/currentDay account for this being in seconds?
//             forceShutdownDay: 0,
//             minerEndDay: 0,
//             lemRewardsClaimed: 0,
//             shareRate: SHARE_RATE,
//             rewardShares: rewardShares,
//             underAuction: false
//         });

//         minerStore[msg.sender].push(miner);
//     }

//         //Release shares function
//     function releaseShares(address minerID) public {

//         //Will not execute if Genius day is before Miner Promise End Day
//         uint localCurrentGeniusDay = _currentGeniusDay();
//         require(minerStore[minerID].promiseEndDay <= localCurrentGeniusDay);
//         //Will not run if LEM Claim Day is set
//         require(minerStore[minerID].lemClaimDay != 0);

//         //checking if/policy is true == advanced, if false then simple
//         if(!minerStore[minerID].policy){ //policy is Simple
//         //setting global simple totals
//             simplePrincipal -= minerStore[minerID].principal;
//             simplePrincipalNext -= minerStore[minerID].principal;
//             simpleShares -= minerStore[minerID].rewardShares;
//             simpleSharesNext -= minerStore[minerID].rewardShares;
//         }
//         if(minerStore[minerID].policy){ //policy is Advanced
//         //setting global advanced totals
//             advancedPrincipal -= minerStore[minerID].principal;
//             advancedPrincipalNext -= minerStore[minerID].principal;
//             advancedShares -= minerStore[minerID].rewardShares;
//             advancedSharesNext -= minerStore[minerID].rewardShares;
//         }
//         //global share totals adjustments
//         sharesTotal -= minerStore[minerID].rewardShares;
//         sharesTotalNext -= minerStore[minerID].rewardShares;

//         //"calculateMinerFinalRewards" is a placeholder function
//         //Supposed to be "saved" unsure what is being referenced here
//         uint minerFinalRewards = calculateMinerFinalRewards(minerStore[minerID]);
//         //Caculate Payout
//         uint payout = minerStore[minerID].principal + minerFinalRewards;
//         uint minerDailyLateFee;

//         //Calculating miner daily late fees
//         if(!minerStore[minerID].policy){ //simple miner
//         //need to ask about ceiling in solidity, don't think it has it
//             minerDailyLateFee = min(payout, ceiling(payout * PHI / 7 / 100, 1));
//         }
//         if(minerStore[minerID].policy){//advanced miner
//         //need to ask about ceiling in solidity, don't think it has it
//             minerDailyLateFee = min(payout, ceiling(payout * PHI_NPOW_2 / 7 / 100, 1));
//         }

//         //calculating and setting Miner LEM Rewards Claimed
//         minerStore[minerID].lemRewardsClaimed = min(payout, max(0, localCurrentGeniusDay - minerStore[minerID].promiseEndDay - 6) * minerDailyLateFee);

//         //Calculating and setting the Miner Force Shutdown Day
//         minerStore[minerID].forceShutdownDay = payout/minerDailyLateFee + 1;

//         //Setting Miner LEM Claim day to the current genius day
//         minerStore[minerID].lemClaimDay = localCurrentGeniusDay;

//         //checking if miner is under auction and removing from Auction Pool if zero bids
//         if(minerStore[minerID].underAuction && auction.minerStore[minerID].bids == 0){
//             removeMinerFromAuctionPool(minerID);
//         }
//     }

//     function penaltyDistribution(uint256 amountToDistribute) public returns(uint256){
//         uint256 earnedPenalties;
//         earnedPenalties = amountToDistribute/int(10);
//         return earnedPenalties;
//     }

//     //Begin shutdownMiner function
//     function shutdownMiner(address minerID) public {
//         //setting local Genius day
//         uint localGeniusDay = _currentGeniusDay();
//         //Make sure current genius day is greater than forceShutdownDay but also not zero, if zero (default) this first requirement doesn't run
//         if(minerStore[minerID].forceShutdownDay > 0){
//             require(minerStore[minerID].forceShutdownDay >= localGeniusDay);
//         }
//         //Making sure that if the current genius day isn't greater than miner PED + 268 for advanced or miner PED + 433 for simple for function to run
//         require((minerStore[minerID].policy && localGeniusDay >= minerStore[minerID].promiseEndDay + 268) || (!minerStore[minerID].policy && localGeniusDay >= minerStore[minerID].promiseEndDay + 433));

//         //setting up Remaining Late Fees var
//         uint remainingLateFees;
//         //setting up executor rewards
//         uint executorRewards;

//         remainingLateFees = minerStore[minerID].principal + minerStore[minerID].finalRewards - minerStore[minerID].lemRewardsClaimed;
//         executorRewards = remainingLateFees * phi**-3;

//         //sending reward to executor of the call
//         safeTransfer(address(this), msg.sender, executorRewards);
//         emit shutdownExecutorReward(minerID, msg.sender, executorRewards);

//         //distributing remainder via penalty distribution function placeholder for now
//         penaltyDistribution(remainingLateFees - executorRewards);

//         minerStore[minerID].minerEndDay = localGeniusDay;

//     }

//     function removeMinerFromAuctionPool(address minerAddress, uint256 minerID) public {

//     }


// }