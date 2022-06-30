pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/utils/Strings.sol";

contract Genius is ERC20 {
    using SafeERC20 for ERC20;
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
    uint256 public immutable PHI = 1618033988749894848204;
    uint256 internal PHI_PRECISION = 1000000000000000000000;
    /* uint256 public immutable DAILY_INFLATION = 11525 / 99999 / 1000; */
    // legacy genius token
    ERC20 legacyGeni;
    // current genius day
    uint256 public GENIUS_DAY;
    uint256 public BURNED_SUPPLY;
    uint256 public RESERVED_SUPPLY = 240000000000;
    uint256 public SIMPLE_SHARES;
    uint256 public SIMPLE_SHARES_NEXT;
    uint256 public ADV_SHARES;
    uint256 public ADV_SHARES_NEXT;
    uint256 public PENALTY_COUNTER;

    uint256 internal SHARE_RATE;
    uint256 internal DAILY_PENALTIES;

    // Miner Storage
    mapping(address => Miner[]) public minerStore;
    // Miner Data Struct
    struct Miner {
        uint256 principle;
        uint256 promiseDays;
        uint256 promiseEndDay;
        uint256 rewardShares;
        uint256 shareRate;
        uint256 startDay;
        uint256 lemRewardsClaimed;
        uint256 forceShutdownDay;
        uint256 minerEndDay;
        //for Policy below, 0 == simple, false (default) == simple
        uint256 policy;
        bool underAuction;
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
    // could emit a lot more here, depends on what the people want.
    event NewGeniusMiner(address indexed owner, uint256 principle);

    constructor(
        address _originAccountPrivileged,
        address _originAccount,
        address _legacyGeni
    ) ERC20("Genius", "GENI") {
        legacyGeni = ERC20(_legacyGeni);
        originAccountPrivileged = (_originAccountPrivileged);
        originAccount = (_originAccount);
        // premint for the claims
        _mint(address(this), 240000000000 * 10**decimals());
    }

    function changeOa(address _originAccount) public {
        originAccount = _originAccount;
    }

    // Change Oa Account / Grants OA_ROLE to run changeOa function
    function changeOaAccount(address _originAccountPrivileged) public {
        originAccountPrivileged = _originAccountPrivileged;
    }

    // Returns the Active Oa
    function activeOaAccountPrivileged() public view returns (address) {
        return originAccountPrivileged;
    }

    function activeOaAccount() public view returns (address) {
        return originAccount;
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
        ERC20(address(this)).safeTransfer(destination, amount - (100000000000));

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
    function _summarizeGeniusDay() public returns (uint256 currentGeniusDay) { // THIS SHOULD BE INTERNAL, PUBLIC FOR TESTING
        uint256 currentGeniusDay = _currentGeniusDay();
        uint256 geniusDay = GENIUS_DAY; // we keep track of this to save gas
        if(currentGeniusDay > geniusDay) {
          uint256 daysAhead = currentGeniusDay - geniusDay;
          for(uint i = 1; i <= daysAhead; i++) {
            uint256 newInflation = RESERVED_SUPPLY * 11525 / 99999 / 1000;
            BURNED_SUPPLY += newInflation;
            GeniusDaySummaryStore memory geniusDaySummary = GeniusDaySummaryStore({
              newInflation: newInflation,
              redistribution: DAILY_PENALTIES,
              simpleShares: SIMPLE_SHARES,
              advShares: ADV_SHARES
              });
            geniusDaySummaryStore[geniusDay] = geniusDaySummary;
            DAILY_PENALTIES = 0; // NEED TO DECIDE IF WE DO THIS HERE OR AT OUTSIDE OF LOOP
            if(i % 90 == 0) {
              PENALTY_COUNTER /= PHI;
            }
            _mint(msg.sender, 10000 * 10**DECIMALS);
            if(geniusDay % 1000 == 0) {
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
          if(ADV_SHARES_NEXT != 0) {
            ADV_SHARES += ADV_SHARES_NEXT;
            ADV_SHARES_NEXT = 0;
          }
          if(SIMPLE_SHARES_NEXT != 0) {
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
     * @return rewardShares <define here>
     */
    function _calculateRewardShares(
        uint256 _geniPrinciple,
        uint256 _promiseDays
    )
        internal
        returns (
            uint256 rewardShares,
            uint256 payout,
            uint256 minerDailyLateFee
        )
    {
        /**
            reward shares = (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / SHARE_RATE_NEXT
         */
        rewardShares = 0;
        payout = 0;
    }

    /**
        @notice MIN(GENI * φ^φ, GENI * (Promise Days - 1) / 1456)
     */
    function promiseDayBonus(uint256 _geniPrinciple, uint256 _promiseDays)
        internal
        returns (uint256)
    {}

    /**
        @notice GENI * MIN(GENI, φ/10 * 10^9) / 10^9
     */
    function geniusSizeBonus(uint256 _geniPrinciple)
        internal
        returns (uint256)
    {}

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
        require(
            _geniPrinciple > 0 &&
                _geniPrinciple <= ERC20(address(this)).balanceOf(msg.sender),
            "Not Enough GENI"
        );
        require(_promiseDays <= 4444 && _promiseDays > 0, "Max Promise Days");

        if (_miningPolicy == 1 && _promiseDays < 90) revert("Too Few Days");

        // this would be considered genius day 3
        if (_currentGeniusDay() > GENIUS_DAY + 1) _summarizeGeniusDay();

        (
            uint256 rewardShares,
            uint256 payout,
            uint256 minerDailyLateFee
        ) = _calculateRewardShares(_geniPrinciple, _promiseDays);

        uint256 start = _currentGeniusDay() + 1;
        /**
         * @notice (7 days after the Promised End Day (when late penalties start accruing)) + Payout / Miner Daily Late Fee + 1
         */
        uint256 forceShutDownDay = (start + _promiseDays + 7) +
            ((payout / minerDailyLateFee) + 1);

        Miner memory miner = Miner({
            policy: _miningPolicy,
            principle: _geniPrinciple,
            promiseDays: _promiseDays,
            startDay: start,
            promiseEndDay: start + _promiseDays,
            forceShutdownDay: forceShutDownDay,
            minerEndDay: 0, // TODO: This updates when the miner shutdown function is called.
            lemRewardsClaimed: 0,
            shareRate: SHARE_RATE, // this will be a copy of the day's share rate used during the share rate calculation.
            rewardShares: rewardShares,
            underAuction: false
        });

        minerStore[msg.sender].push(miner);

        ERC20(address(this)).safeTransferFrom(
            msg.sender,
            address(0),
            _geniPrinciple
        );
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
        @dev creates a new genius miner with legacy tokens
     */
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

        // TODO: Figure out decimals with legacyGeni
        (
            uint256 rewardShares,
            uint256 payout,
            uint256 minerDailyLateFee
        ) = _calculateRewardShares(_legacyGeni, _promiseDays);

        uint256 start = _currentGeniusDay() + 1;

        uint256 forceShutDownDay = (start + _promiseDays + 7) +
            ((payout / minerDailyLateFee) + 1);

        Miner memory miner = Miner({
            policy: 1,
            principle: _legacyGeni,
            promiseDays: _promiseDays,
            startDay: start, // may not be correct
            promiseEndDay: start + _promiseDays, // will geniusDay/currentDay account for this being in seconds?
            forceShutdownDay: forceShutDownDay,
            minerEndDay: 0, // TODO: see docs, this may be different
            lemRewardsClaimed: 0,
            shareRate: 0, // TODO: see docs, this may be different
            rewardShares: rewardShares,
            underAuction: false
        });

        minerStore[msg.sender].push(miner);
    }
}
