// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import "hardhat/console.sol";
interface IGeniusAuction {
    function getGeniusAuctionState(address owner, uint256 minerIndex)
        external
        returns (IAuction.Auction memory);

    function removeAuctionFromPool(address owner, uint256 minerIndex) external;

    function getGeniusAuctionInfo(address auctionAddress, uint256 minerIndex)
        external
        returns (IAuction.Auction memory);

    function verifyAuctionNoBid(address owner, uint256 minerIndex)
        external
        returns (bool);
}

interface IAuction {
    struct Auction {
        bool active;
        address owner;
        uint256 firstBid;
        uint256 highestBid;
        address highestBidder;
        uint256 end;
        uint256 minerIndex;
    }
}

contract Utilities {
    IERC20 legacyGeni;
    /** PHI Constants
     * @notice all of the above constants (PHI & GENIUS_RATIO) have 21 decimals of precision
     */
    /* ~ CONSTANTS ~ */
    // PHI = 1.618033988749894848205
    uint256 internal constant PHI = 1618033988749894848205;
    // PHI^-1 = 0.61803398874989484820458683436563811772030917980576
    uint256 internal constant PHI_NPOW_1 = 618033988749894848204;
    // PHI^-2 = 0.38196601125010515179541316563436188227969082019424
    uint256 internal constant PHI_NPOW_2 = 381966011250105151795;
    // PHI^-3 = 0.23606797749978969640917366873127623544061835961153
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409;
    // PHI^-3.5 = 0.18558516575586807029616916594610619486184991016702
    uint256 internal constant PHI_NPOW_35 = 185585165755868070296;
    // PHI^-4 = 0.14589803375031545538623949690308564683907246058271
    uint256 internal constant PHI_NPOW_4 = 145898033750315455386;
    // PHI^-5 = 0.090169943749474241022934171828190588601545899028814
    uint256 internal constant PHI_NPOW_5 = 90169943749474241022;
    // PHI^2 = 2.6180339887498948482045868343656381177203091798058
    uint256 internal constant PHI_POW_2 = 2618033988749894848204;
    // PHI^3.5 = 5.3883617040570534648963845568983923341930682411958
    uint256 internal constant PHI_POW_35 = 5388361704057053280792;
    // PHI^PHI = 2.1784575679375991473725457028712458518070433016933
    uint256 internal constant PHI_POW_PHI = 2178457567937599147372;
    // PHI*(10^-1) = 0.16180339887498948482045868343656381177203091798058
    uint256 internal constant PHI_ORDER_NPOW_1 = 161803398874989484820;
    // PHI*(10^8) = 161803398.87498948482045868343656381177203091798058
    uint256 internal constant PHI_ORDER_POW_8 = 161803398874989484820458683436;

    // 11525 / 99999 / 1000 = 0.00011525115251152511525115251152511525115251152511525
    uint256 internal constant GENIUS_RATIO = 115251152511525115;

    uint256 internal constant PHI_PRECISION = 1000000000000000000000;

    // TODO: LAUNCH TIMESTAMP HAS TO BE UDPATED FOR MAINNET DEPLOYMENT
    // use: https://www.unixtimestamp.com/
    //
    // TODO make constant for deployment
    // August 3rd 2022 00:00:00 UTC 1659499200

    uint256 public LAUNCH_TIMESTAMP = 1659646140;

    uint256 internal constant INITIAL_SHARE_RATE = 2618033988749;

    // 10 ** 12
    uint256 internal constant PPS_PRECISION = 1000000000000;

    // claims root for airdrop
    /** @notice MAKE CONSTANT FOR PRODUCTION */
    bytes32 public MERKLE_ROOT =
        0xcad71776a60b1a4ca80bfa5452bfc50beeb645b7f64e97f5c464ef45a41d548d;

    // TODO DELETE FOR DEPLOYMENT
    bytes32 public constant MERKLE_TEST_ROOT =
        0x95d98fab589ca5f481ae3b4ec76d983a8f881d919fbab6983ca5d74fa90d5dc0;

    bytes32 constant EYE = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;
    // TODO DELETE FOR DEPLOYMENT
    // This will signal that we are in a special "BETA" mode.
    bool BETA_MODE = false;

    /* ~ Variables ~ */
    uint256 public geniusDay;
    uint256 public last10DayPeriod;
    uint256 public last100DayPeriod;
    uint256 public last1000DayPeriod;

    uint256 public burnedSupply;
    uint256 public simpleShares;
    uint256 public simpleSharesNext = 1111000000000000;

    uint256 public advShares;
    uint256 public advSharesNext = 981790700000000000;

    uint256 public penaltyCounter;
    //this is the array to store miner principals order of magnitudes
    uint256[] public minerOrders;
    // TODO daily penalties are a calculated value depending on the miner.
    uint256 public dailyPenalties;
    uint256 public shareRate = INITIAL_SHARE_RATE;

    address public treasuryAddress;

    address public auctionAddress;
    IGeniusAuction auctionHouse;

    // Origin Address Wallet
    address public oaGrantor;
    address public oaBeneficiary;

    Mint[] public mintStore;

    /** Sacrifice merkle claims tracker */
    mapping(address => bool) public claimed;

    mapping(address => Miner[]) public minerStore;
    mapping(uint256 => GeniusDaySummaryStore) public geniusDaySummaryStore;
    mapping(uint256 => Genius10DaySummaryStore) public genius10DaySummaryStore;
    mapping(uint256 => Genius100DaySummaryStore)
        public genius100DaySummaryStore;
    mapping(uint256 => Genius1000DaySummaryStore)
        public genius1000DaySummaryStore;

    MintSummary public mintSummary =
        MintSummary({
            periodStart: 0,
            periodEnd: 3,
            // 35,000,000 * 10**18
            maxBurnableLegacy: 35000000000000000000000000,
            bonusMultiplier: 10000,
            actualBurned: 0,
            bonusLostForever: 0
        });

    uint256 public oaMintableBalanace;
    uint256 public oaLegacyGeniusMintableBalance;

    /* ~ DATA STRUCTS ~ */
    // TODO daily penalties are a calculated value depending on the miner.
    // TODO miner ID?
    struct Miner {
        uint256 principal; // in genitos (10^9)
        uint256 promiseDays;
        uint256 shareRate;
        uint256 rewardShares;
        uint256 startDay;
        uint256 lemClaimDay;
        uint256 penaltyDelta;
        //for Policy below, true == advanced, false (default) == simple
        bool policy;
        bool auctioned;
        bool exodus;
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

    struct Genius10DaySummaryStore {
        uint256 totalInflation;
        uint256 redistribution;
        uint256 simplePayoutPerShare;
        uint256 advPayoutPerShare;
    }

    struct Genius100DaySummaryStore {
        uint256 simplePayoutPerShare;
        uint256 advPayoutPerShare;
    }

    struct Genius1000DaySummaryStore {
        uint256 simplePayoutPerShare;
        uint256 advPayoutPerShare;
    }

    struct MintSummary {
        uint256 periodStart;
        uint256 periodEnd;
        uint256 maxBurnableLegacy;
        uint256 bonusMultiplier;
        uint256 actualBurned;
        uint256 bonusLostForever;
    }

    /* ~ EVENTS STRUCTS ~ */
    event Claim(address indexed claimant, uint256 amount);
    event ClaimPost720(
        address indexed benefactor,
        address indexed claimant,
        uint256 amount
    );
    // could emit a lot more here, depends on what the people want.
    event NewGeniusMiner(address indexed owner, Miner miner);
    event MintGeniusMiner(address indexed owner, Miner principal);

    event LemRewardsClaimEvent(
        address indexed executorRewardAddress,
        uint256 executorReward
    );
    event ShutdownExecutorReward(
        uint256 minerReleased,
        address indexed executorRewardAddress,
        uint256 executorReward
    );
    event MintSummaryRecord(MintSummary mintSummary, uint256 bonusLostForever);

    event ClaimPacked(uint256 p);
    event ClaimPost720Packed(uint256 p1, uint256 p2);
    /*****************************************************
     * @notice Bit Packing functions per an event
     ****************************************************/

    /**
    * @dev 	Converts address to uint256
    * @param addr address
    * @return uint256 result
    */
    function __addressToUint256(address addr) private pure returns(uint256){
        return uint256(uint160(addr));
    }

    /*
     *---------------------------------
     * Primitive private functions
     * --------------------------------
    */

    /**
    * @dev 	Moves all bits of the first operand parameter to the left by the number of places specified by the second operand paramenter
    * @param v value to shift
    * @param n the number of places to the left
    * @return uint256 result
    */
    function __leftShift(uint256 v, uint256 n) private pure returns(uint256) {
        return v << n;
    }
    /**
    * @dev 	Moves all bits of the first operand parameter to the right by the number of places specified by the second operand paramenter
    * @param v value to shift
    * @param n the number of places to the right
    * @return uint256 result
    */
    function __rightShift(uint256 v, uint256 n) private pure returns(uint256) {
        return v >> n;
    }

    /*
     *---------------------------------
     * Public functions
     * --------------------------------
    */
    // TODO Condiser they can be implemented as internal or private functions

    /**
    * @dev Calculates a return bit-packed value for Claim event parameters - [address, uint256]
    * @param addr address -> 160 bits
    * @param value uint256 -> 72 bits
    * @return uint256 bit-packed
    */
    function packClaim(address addr, uint256 value)
        public
        pure
        returns (uint256)
    {
        uint256 addressUint = __addressToUint256(addr);
        return __leftShift(addressUint, 72) + value;
    }
    /**
    * @dev Reverts uint256 value packed in bits to origin params of the event
    * @param value uint256 value packed in bits
    * @return params of the event
    */
    function revertClaim(uint256 value)
        public
        pure
        returns (address, uint256)
    {
        address addr = address(uint160((value) >> 72));
        uint256 amount = uint256(value & (uint256(EYE) >> (256 - 72)));
        return(addr, amount);
    }
    /**
    * @dev Calculates a return bit-packed value for the event ClaimPost720 parameters - [address, address, uint256]
    * @param benefactor address
    * @param claimant address
    * @param amount uint256
    * @return [uint256, uint256] packed by bits
    */
    function packClaimPost720(address benefactor, address claimant, uint256 amount) public pure returns(uint256, uint256) {
        uint256 addr1 = __addressToUint256(benefactor);
        uint256 addr2 = __addressToUint256(claimant);
        return (addr1, __leftShift(addr2, 72) + amount);
    }
    /**
    * @dev Reverts uint256 value packed in bits to origin params of the event
    * @param v1 uint256 value packed in bits
    * @param v2 uint256 value packed in bits
    * @return params of the event
    */
    function revertClaimPost720(uint256 v1, uint256 v2)
        public
        pure
        returns (address, address, uint256)
    {
        address addr1 = address(uint160(v1));
        address addr2 = address(uint160((v2) >> 72));
        uint256 amount = v2 & (uint256(EYE) >> (256 - 72));
        return(addr1, addr2, amount);
    }
}
