// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-IERC20Permit.sol";
import {IERC1618} from "./ERC1618/IERC1618.sol";
import "./AllContracts.sol";

/*******************************************************************************
 *
 *
 * ERROR CODES
 *
 *
 ******************************************************************************/

// General (all contracts)
// This function requires that the caller owns an active Miner
error EActiveMinerRequired();
error EUnauthorized();
error ERequiresGrantor();

error ENullAddress();
error EInvalidGenius();
// This operation can only be done as a GENFT Ability, and therefore, the
// Dapp developer should use the GENFT Ability function instead.
error EGenftAbilityOnly();

// Error codes specific to ERC1618


// (Collateral) Auctions
error EMustBid();
error EMustTxFirstBid();
error EAuctionEnded();
error EMustBidHigher();
error EInvalidAuction();
error EInvalidBid();
error EAuctionInProgress();

// Calendar Calculations
error EMustSummarizeDays();
error ENoWorkAvailable();

// Collateral (Vault) Related
error ECreditTemporarilyPaused(uint256 pausedOn);
error EInvalidCollateral();
error ECollateralExists();
error EInvalidTokenAmount();
// The maximum amount of Credit for the token has been issued
error EMaxTokenCredit();
error ENoCreditIssued();
// The amount of Native Tokens that can be accepted
error EUnableToRefund(uint256 tryThisAmount);
error ENativeTransfer(address to, uint256 amount);
// Error transferring an ERC20 token in/out of the Vault
error ETransfer(address to, uint256 amount);
// When settling Genius Credit
error ENoCreditOutstanding();
// The amount of Genius settled must yield a non-zero premium
error EGeniusSettlementTooSmall();
error ERefundNotExpired();
error EInvalidRefund();
error ECannotRedeemForGenius();

// DEPRECATED: we will allow the owner to be the first bid.  We just won't allow
// people to bid twice in a row... (increases the chances of totalBids overflowing,
// which we are coo wit...)
//error EOwnerCannotBidFirst();

/**
 * @dev GIFT-related
 */

// Not enough GIFT tokens to yield any Genius for the Miner :(  The end user
// will need to get a larger GIFT balance in order to create a Miner from the
// GIFT.
error EGiftNotEnough();

// Auction
// Replaces underlying, commented errors
error EInvalidMinerKey();
error EInvalidMinerForAuction();
error ErrorCannotTransfer();
error ErrorMinerNotActive();
error ErrorBidInvalid();
error ErrorOwnerInvalid();
error ErrorNoAuction();
error ErrorAuctionIdInvalid();
error ErrorOutOfRange();

// Exodus Contract -- for when users exodus from legacy Genius to Genius
error EDeadlineReached();
error EWaitUntilDeadline();

// GIFT Token / Inactive Shares -- contract for minting temporarily-inactive
// Genius Shares.
error EMaxGenius();

// Miners and Rewards Contract -- Note that any errors that begin with the word
// 'Dev' are errors that are caused by the developer's implementation.
error DevTooMuchGenius();
error DevTooMuchShares();
error DevMustBeAdvanced();
error DevMustBeAdvancedCredit();
error DevCannotBeCredit();
error DevMustUseReleaseShares();
error DevMustUseEraReleaseShares();

error EInvalidMinerFlags();
error EInvalidGeniusMiner();
error EInvalidBenevolenceContract();
error ECannotForceShutdown();

// ERA Mining
error EIneligibleMiner();
error EMinerNotEligible();
error EMinerNotPermitted();

// The owner has already collected all of the Miner's available rewards
error ENoRewards();

// The Developer must specify auction information when Releasing Shares on a
// Miner that is currently under auction.
error DevMustGiveAuctionSpecs();
error DevInvalidAuctionSpecs();

// The Miner is not active in any way: it either does not exist in storage, its
// shares were released, it has been exodused, etc.
error EMinerNotActive();
error ENoDaysServed();
error ESubscriptionRequiresGenfts();
// Neither sub account can be the Mining primary owner
error EInvalidTrustee();

error EAlreadyAuctioned();
error EAlreadyExodused();
error ENotAllDaysServed();
error EBlackoutDays();
//error ECannotReleaseShares();
error EShutdownRequired();
error EPromiseDays();                       // The # of promise days is invalid for this type of Mining
error ErrorDaysLate();

// The maximum number of Basic Shares has been reached, and this error reports
// the amount of share capacity remaining.
error EMaxBasicShares();
error EMaxBasicSharesPending();
error EMaxBasicMining();

// Miners + GENFT Abilities
error EAuctionNotAllowed();
error EMinerAlreadyStarted();
error EBasicNotEligible();
error ECancelNotEligible();
error EOwnerExclusiveRequired();
error EMustTotal2();

// NFT Controller and Genius NFT Editions
error DevInvalidMint();
error DappNoIndex();
error EEditionNotFound();
error EOnlyClaimOncePerBlock();
error EClaimDoesNotExist();
error EAlreadyClaimed();
error EClaimNotReady();
error EClaimExpired();
error ENotEnoughWeight();

//error ESaltIsZero();
//error EEditionAddress();
//error EEditionNotFound();
//error EMaxExpelAge();
//error MinerUnacceptedAuctionToken();
//

/*******************************************************************************
 *
 *
 * GENIUS FINANCIAL SMART CONTRACT INTERFACES
 *
 * Only put interfaces here if there's a reason to not show the interface data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

//interface IGeniusTrustAbstract {
//    function requestPermit(LibGenius.MinerOwnerKey calldata param) external;
//}

interface IGenftAbstract {
    // Standard ERC1155 -- Abstract
    function contractURI() external view returns(string memory);
    function baseURI() external view returns(string memory);
    function supportsInterface(bytes4 interfaceId) external view returns(bool);
    function onERC1155Received(address, address, uint256, uint256, bytes memory)
        external returns(bytes4);
    function onERC1155BatchReceived(address, address, uint256[] memory, uint256[] memory,
        bytes memory) external returns(bytes4);

    function tokenToRarity(uint256 genftId) external view returns(uint8);
    function tokenToVariety(uint256 genftId) external view returns(uint8);
    // The number of varieties per rarity class
    function VARIETIES(uint256 index) external view returns(uint256);
    // The contract that handles distributing GENFT Packs for this Edition
    function packAddress() external view returns(address);
}

interface IGenftPublic is IGenftAbstract {

}

interface IGenftPacksPublic {
    struct StandardMintSetting {
        uint128 feeForUltimate;
        uint128 feeForBooster;
    }

    // The number of varieties per rarity class
    function VARIETIES(uint256 index) external view returns(uint256);

    // These are constants...are we able to grab their value? :(
    function ULTIMATE_YIELD() external view returns(uint256);
    function BOOSTER_YIELD() external view returns(uint256);
    function LAUNCH_TIMESTAMP() external view returns(uint256);

    // Use these functions to purchase packs
    function userMintUltimate(address paymentToken, uint256 amount) external payable;
    function userMintUltimatePermit(address paymentToken, uint256 amount,
        uint8 v, bytes32 r, bytes32 s) external payable;


    // Privileged Functions (for Grantor / DAO)
    function mintSettings(address collateral)
        external view returns(IGenftPacksPublic.StandardMintSetting memory);
}

interface IGeniusPublic is IERC1618 {
    function permit(address owner, address spender, uint256 value,
        uint256 deadline, uint8 v, bytes32 r, bytes32 s) external;

    // Genius Implementation

    function grantor() external returns(address);
    function treasury() external returns(address);

    // Used by the Royalty Receiver
    function proofOfBenevolence(uint256 tokenAmount, uint256 flags,
        address callbackContract, bool mintNft) external;


    function oaGrantor() external returns(address);
    function oaBeneficiary() external returns(address);



    function phase3() external view returns(bool);
}


// Genius IQ Feature Token (GIFT)
interface IGiftPublic is IERC20, IERC20Permit {}

interface IAuctionsPublic {
    function cancel(uint256 index, address owner, uint256 minerKey)
        external returns(uint256);

    /**
     * @dev USED BY GENIUS.SOL
     */
    function verifyAuctionNoBid(address owner, uint256 minerIndex) external view returns(bool);
    function cancelAuction(address owner, uint256 minerIndex) external;
}

// DEVELOPER_MODE
interface ICalendarDevelopment {
    function getTempo() external view returns(uint256);
}

interface ICalendarPublic {
    function calculatePps(
        bool policy,
        uint256 dayIndex,
        uint256 minted,
        uint256 revenue,
        uint256 advShares,
        uint256 basicShares
    ) external pure returns(uint128 pps);

    function premiumLevel() external view returns(uint256);

    // The latest Genius Day calculation's starting timestamp
    function newGeniusDayTimestamp() external view returns(uint256 timestamp);

    function geniusDay() external view returns(uint256);
// NOTE: ^-- that may need to be there for backwards compatibility with RRC / Editions v2...
}

interface ICollateralAuctionsPublic {
    function cancel(uint256 index, address owner, uint256 minerKey)
        external returns(uint256);

}

interface IVaultPublic {
    struct MinerCreditStorage {
        address collateral;
        uint96 creditIssueRate;
    }

    struct TotalCreditStorage {
        uint88 issued;
        uint88 settled;
        uint40 autoPause;
        uint40 autoResume;
    }

    function totalCredit()
        external view returns(IVaultPublic.TotalCreditStorage memory);
    function price(address token) external view returns(uint256 value);
    function outstandingCredit() external view returns(uint256 supply);

    function settleGeniusCredit(LibGenius.PackedSettleGeniusCredit calldata p)
        external returns(uint256 effectiveGenius);


    // Required for Royalty Receiver
    function expireOwnRefund() external;
    function claimRefund() external;
    function geniusWeight(uint256 genius) external view returns(uint256 weight);
    function issueGeniusCredit(LibGenius.PackedNewGeniusMiner calldata params)
        payable external;

    // Required for Royalty Receiver
    function getStabilityMetricsForRoyaltyReceiver(uint256 _rSupply, address _token)
    external
    view
    returns (
        uint256 localMaxSystemDebt,
        uint256 rate,
        uint256 totalIssuedGenitos,
        uint256 maxTxDebt
    );


    // Used by Genius
    function totalClearedGenitos() external view returns(uint256);
    function totalIssuedGenitos() external view returns(uint256);
    function totalSettledGenitos() external view returns(uint256);
    // and used by Auctions
    function getMinerColAddress(address owner, uint256 minerIndex) external view returns(address);
    // ^-- end "and used by Auctions"

    function settleGeniusDebt(
        address beneficiary, address colToken, uint256 settleAmount, uint256 settleFeeDays, bool mintNft)
        external returns(uint256);

    function clearGeniusDebt(
        LibGenius.LegacyMiner calldata miner,
        address minerOwner,
        uint256 minerIndex,
        address beneficiary,

        uint256 cgd,
        bool benevolent
    ) external returns (uint256);

    // USED BY MINERS.SOL
    // And Auctions
    function newMinerCollateralToken(address owner, address token, uint256 minerKey) external;
}

// These are the expected implementations of any Genius Trustee contract
interface ITrusteePublic {
    // Automatically accept the trustee assignment on a per ownership level
    function autoAcceptTrust(address owner)
        external returns(uint256 accepted);

    // Automatically accept the trustee assignment on a per Miner level.
    // The Trustee Contract should know to truncate the `key` to 24 bits to
    // prevent any unexpected issues!
    function autoAcceptTrust(address owner, uint256 key)
        external returns(uint256 accepted);

    // Returns True (not zero) if the contract will accept, automatically,
    // the trustee assignment for the owner.  Reasons why the Trust Contract may
    // now automatically accept a trust: the caller is not from Genius AI, the
    // owner must register first with the Trust Contract, and anything else that
    // the developers imagine!
    function willAcceptTrust(address owner) external returns(uint8 answer);
}

// Trust Management functions
interface ITrustManagerPublic {
    function minerOwnership(address owner)
        external view returns(LibGenius.MinerOwnershipStorage memory);

    function minerTrust(address owner, uint256 minerKey)
        external view returns(LibGenius.TrustStorage memory);

    function minerBeneficiary(address owner, uint256 minerKey)
        external view returns(address);

    function setOwnershipTrustee(LibGenius.MinerOwnerKey calldata param)
        external;

    function acceptAssignment(LibGenius.MinerOwnerKey calldata param)
        external;

    function declineAssignment(LibGenius.MinerOwnerKey calldata param)
        external;

    function resign(LibGenius.MinerOwnerKey calldata param) external;

    function replaceTrustee(
        LibGenius.MinerOwnerKey calldata param,
        address newTrustee
    ) external;

    function transferToTrustee(LibGenius.MinerOwnerKey calldata param) external;
}

interface IMinersPublic is ITrustManagerPublic {
    // To get the current share rate, this function is used

    function g_share() external returns(LibGenius.AdvShareStorage memory);


    function shareSummary() external returns(LibGenius.ShareSummary memory);
    function minerEndResults(address owner, uint256 minerKey)
        external view returns(LibGenius.MinerEndResults memory miner);

    function minerStorage(address owner, uint256 key)
        external view returns(LibGenius.MinerStorage memory);

    function newGeniusMiner(
        LibGenius.PackedNewGeniusMiner calldata params,
        LibGenius.PackedNewGeniusMinerMeta calldata meta,
        bytes32 comment
    ) external returns(uint256 minerKey);



    // Used by Genius
// V2: code no-longer necessary
//    function checkMinerForEnd(
//        LibGenius.LegacyMiner memory miner,
//        address owner,
//        uint256 minerIndex,
//        uint256 currentDay,
//        uint256 servedDays
//    ) external;
    function setMinerStoreLemClaimDay(address owner, uint256 minerIndex, uint256 rsPremiumDay) external;
    function setMinerEnded(address owner, uint256 minerIndex, uint256 ended) external;

    // Used by Genius, Auctions
    function minerStore(address owner, uint256 minerIndex) external view
        returns(LibGenius.LegacyMiner memory);

    // Used by Auctions
    function setMinerStoreAuctioned(address owner, uint256 minerIndex, bool auctioned) external;
    function setMinerStoreTransferred(address prevOwner, uint256 minerIndex, bool transferred) external;
    function addMiner(address newOwner, LibGenius.Miner memory miner) external;
    function minerStoreLength(address owner) external view returns (uint256 length);

}


interface IRoyaltyReceiverPublic {
    function subscription(address account) external returns(uint40);
}

interface INftControllerPublic {
    function claimNft(
        LibGenius.PackedClaimNft calldata _params,
        uint256[] calldata _deadClaims
    ) external returns(uint256 genftId);

    function claimNftBatch(
        uint256 _flag,
        uint256[] calldata _indexes,
        uint256[] calldata _deadClaims
    ) external returns(uint256[] memory genftId);
}

interface IRewardsPublic {
    function checkMinerForEnd(address owner, uint256 minerKey)
        external view returns(bool);

    function endMining(uint256 minerKey, bool benevolence, bool mintNft) external;
}

interface IExodusReceiverPublic {}

interface IPobReceiver {
    function pob(uint256 amount, uint256 flags) external returns(bool);
}

/**
 * @dev For Genius NFT Edition Interfaces, see:
 * https://github.com/GeniusGENI/genft-editions
 */

/*******************************************************************************
 *
 *
 * CONSTANTS
 *
 *
 ******************************************************************************/

/**
 * @dev Genius Launch Time
 *
 * Tue Dec 13 2022 20:44:06 GMT+0000
 * Tue Dec 13 2022 13:44:06 GMT-0700 (Mountain Standard Time)
 * Tue Dec 13 2022 14:44:06 PM CST GMT-0600 (Central Standard)
 */

uint256 constant GENIUS_LAUNCH_TIME = 1670964246;
uint256 constant GENIUS_DECIMALS = 9;
// Merkle Root for all sacrifice participants and their claimable amount of GENI
bytes32 constant MERKLE_ROOT = 0xcad71776a60b1a4ca80bfa5452bfc50beeb645b7f64e97f5c464ef45a41d548d;

/**
 * @dev System math number precisions
 */
uint256 constant GENIUS_PRECISION = 10 ** 9;
uint256 constant GIFT_PRECISION = 10 ** 18;
uint256 constant PHI_PRECISION = 10 ** 27;
uint256 constant PHI_PRECISION_100 = PHI_PRECISION * 100;
uint256 constant PHI_PRECISION_DIV_10 = PHI_PRECISION / 10;

uint256 constant SHARE_PRECISION = 10 ** 18;
uint256 constant PREMIUM_PRECISION = 10 ** 6;
uint256 constant PERCENTILE_PRECISION = 100;
uint256 constant GENIUS_SIZE_BONUS_REDUCTION = PHI_PRECISION * 10 ** 18;

// The decimal precision of the Vault's Issue Rate and Redeem Rate

uint256 constant VAULT_PRECISION = 10 ** 18;

// Although Performance Per Share (PPS) is measured in Genius tokens, the PPS
// values must have more precision so that rewards calculations are accurate to
// the nearest Genito.
uint256 constant PPS_EXTRA_PRECISION = 10 ** 4;
uint256 constant PPS_PRECISION = GENIUS_PRECISION * PPS_EXTRA_PRECISION;
uint256 constant PPS_EXTRA_AND_SHARE_PRECISION = PPS_EXTRA_PRECISION * SHARE_PRECISION;

/**
 * @dev PHI ratio numbers
 *
 * Naming guidelines:
 *      - POW means "to the power of"
 *      - NPOW means "to the negative power of"
 */

// NOTE: PHI is defined in all Genius contracts.  If you want to grab this value
// without the added gas expense to call a Genius contract for the value, then
// grab the lowercase "phi" constant.
uint256 constant PHI = 1618033988749894848204586834;
//uint256 constant PHI_10 = phi * 10;
uint256 constant PHI_DIV_10 = PHI / 10;
uint256 constant PHI_DIV_100 = PHI / 100;

// PHI ^ PHI
uint256 constant PHI_POW_PHI = 2178457567937599147372545702;
uint256 constant PHI_POW_2 = 2618033988749894848204586834;
// PHI ^ 1.275 (when converted to a percent, this is ~1.84%)
uint256 constant PHI_POW_1_275 = 1846967448267348537935309369;
uint256 constant PHI_POW_1_275_DIV_100 = PHI_POW_1_275 / 100;
uint256 constant PHI_2_POW_2 = PHI_POW_2 * 2;
// Genius Credit annual (and minimum) premium by PHI_PRECISION
uint256 constant PHI_2_POW_2_DIV_100 = PHI_2_POW_2 / 100;

uint256 constant PHI_NPOW_1 = 618033988749894848204586834;
uint256 constant PHI_NPOW_2 = 381966011250105151795413165;
uint256 constant PHI_NPOW_3 = 236067977499789696409173668;
// PHI ^ -3.5
uint256 constant PHI_NPOW_3_5 = 185585165755868070296169165;
uint256 constant PHI_NPOW_4 = 145898033750315455386239496;
uint256 constant PHI_NPOW_5 = 90169943749474241022934171;
uint256 constant PHI_NPOW_6 = 55728090000841214363305325;
uint256 constant PHI_NPOW_7 = 34441853748633026659628846;

// Extra PHI calculations that go together -- these constants were made to
// avoid calculation gas.
uint256 constant PHI_PRECISION_4444 = PHI_PRECISION * 4444;
uint256 constant PHI_PRECISION_PLUS_PHI_NPOW_3 = PHI_PRECISION + PHI_NPOW_3;
uint256 constant PHI_17_EXTRA_DECIMALS = PHI * 10**17;

uint256 constant AUCTION_MIN_INC_MULTIPLE = PHI_PRECISION + PHI_NPOW_1 / 1000;

/**
 * @dev Constants regarding Miners
 */

// Maximum amount of Credit per token
uint256 constant VAULT_MAX_ISSUED_PER_TOKEN = type(uint80).max;
uint256 constant VAULT_MAX_TOKEN_UNITS = type(uint96).max;
uint256 constant VAULT_MAX_GENIUS_SETTLED = type(uint64).max;

// 4.444 Billion Genius (in Genito units)
uint64 constant MINER_MAX_GENIUS = 4444000000000000000;
// 5.67 million Genius Shares per Genius Miner
uint256 constant MINER_MAX_SHARES = 5670000 * SHARE_PRECISION;

// NOTE: In 1,000 years, the minimum possible share rate will be ~2^58.
uint64 constant MAX_SHARE_RATE = type(uint64).max;

// The maximum possible Share population is 567,800,000 * SHARE_PRECISION,
// a value that is sufficiently held by 89 bits.  Since the Basic Mining Share
// population counter is stored as uint88, the Miners contract will not allow
// more than this number of Basic Mining Shares to enter the ecosystem.
uint256 constant MAX_BASIC_SHARES = type(uint88).max;
uint256 constant MAX_BASIC_SHARES_PENDING = type(uint80).max;
uint256 constant MAX_BASIC_MINING = type(uint88).max;

// Genius IQ Feature Token
// The Minimum GIFT amount of atomic units that will yield 1 Genito.  Review the
// Genius Math Proofs for more information.
uint256 constant MIN_GIFT = 375786;


/**
 * @dev Constants regarding Genius NFTs
 */
// the number of blocks into the future that the user can check to see if they
// won a GENFT.  This value must be at least 2, but it is better for the value
// to be larger to prevent from deterministic chain reorgs...which is only going
// to be possible on significantly smaller chains that will likely not be
// supported by Genius AI NFTs...

// this source file: this constant must be greater than 1. (@dev @notice)
uint256 constant GENFT_READY_BLOCKS = 4;

uint128 constant CLAIM_NFT_NO_REBATE = 0;
uint128 constant CLAIM_NFT_REBATE_ON_FAIL = 1;
uint128 constant CLAIM_NFT_REBATE_ON_SUCCESS = 2;

/**
 * @dev important contract management constants
 */
uint256 constant EXODUS_DEADLINE_DAY = 554;
// replaced with existing variable: MINER_MAX_GENIUS
//    uint256 internal constant MAX_GENITO_PRINCIPAL = 4444000000000000000;



/*******************************************************************************
 *
 *
 * GENIUS CONTRACTS
 *
 *
 ******************************************************************************/


// This is *not* a contract, but a pseudo-EOA for accounting
address constant EXILED_ACCOUNT = 0x11ED000000000000000000000000000000000000;
// Ensure that not even the Exiled Account can transfer tokens using the public
// transfer function ;)  The EVM will not protect this if someone figures out
// the address's private key.


/*******************************************************************************
 *
 *
 * GENIUS MINING
 *
 *
 ******************************************************************************/

/**
 * @dev Miner State Logs - State Flags (8 bits)
 */
uint8 constant MINER_STATE_COMMENT = 2**0;
uint8 constant MINER_STATE_LOCK_RB = 2**1;
// Flag marking to allow access to reserved data
uint8 constant MINER_STATE_EXTRA_DATA = 2**2;
uint8 constant MINER_STATE_RSPREMIUM = 2**3;
uint8 constant MINER_STATE_WAIT_TRUST = 2**4;
// Flag marking to allow Registered User access
uint8 constant MINER_STATE_RUACCESS = 2**5;
uint8 constant MINER_STATE_AUCTION = 2**6;

uint8 constant MINER_STATE_GUARANTEED = 2**7;

uint8 constant COMBO_STATE_WAIT_TRUST_AUCTION_GUARANTEED
    = MINER_STATE_WAIT_TRUST | MINER_STATE_AUCTION | MINER_STATE_GUARANTEED;

/**
 * @dev Miner Storage - Bit Masks to extract values from stored data.
 */
uint88 constant MINER_SHARE_MASK_AMOUNT = 0x7ffffffffffffffffffff;
uint88 constant MINER_SHARE_MASK_FLAGS = 0xf8 << 80;

/**
 * @dev Miner Storage - Share Flags.  Bits 0-82 store the share amount value,
 * and the remainder of the 88 bits (bits 83-87) are the share data flags.
 */

// pip of gas.
uint88 constant MINER_SHARE_BENEFICIARY = 2**83;
uint88 constant MINER_SHARE_COACCESS = 2**84;
// NOTE: this is unused :(  so far...
uint88 constant MINER_SHARE_RELEASED = 2**85;
uint88 constant MINER_SHARE_CREDIT = 2**86;
uint88 constant MINER_SHARE_POLICY = 2**87;
uint256 constant MINER_SHARE_POLICY_BASIC = 0;
uint256 constant MINER_SHARE_POLICY_ADVANCED = 1;

/**
 * @dev Miner Event Logs - State Flags (8 bits) that override the meaning of
 * the MINER_STATE_ data flags.
 */

// This Miner ended late
uint8 constant MINER_STATE_LOG_LEM = 2**3;

// This Miner ended benevolently
uint8 constant MINER_STATE_LOG_BENEVOLENCE = 2**4;

// The remaining flags are Unused, and therefore, they will store historical
// data as to whether the Miner had RU Access.  The Auction flag will always be
// false, and the Guaranteed flag is historical.
//uint8 constant MINER_STATE_LOG_RUACCESS = 2**5;
//uint8 constant MINER_STATE_LOG_AUCTION = 2**6;
//uint8 constant MINER_STATE_LOG_GUARANTEED = 2**7;

/**
 * @dev Miner Event Logs - Share Flags (8 bits) that override the meaning of
 * the MINER_SHARE_ data flags.
 */

// The miner ended early
uint8 constant MINER_SHARE_LOG_EEM = 2**2;
// The rewards were sent to the miner's beneficiary, not the owner
//uint256 constant MINER_SHARE_LOG_BENEFICIARY = 2**3;
//uint256 constant MINER_SHARE_LOG_COACCESS = 2**4;
uint8 constant MINER_SHARE_LOG_RSPREMIUM = 2**5;
//uint256 constant MINER_SHARE_LOG_CREDIT = 2**6;
//uint256 constant MINER_SHARE_LOG_POLICY = 2**7;

// The rewards were collected early (ERA Mining) and have prior logs of the
// total rewards that were previously collected.
//uint8 constant MINER_STATE_LOG_ERA = 2**0;

// Unused.  This could be used to flag another fact about the Miner's end state.
// This can serve as a flag so people can know that this miner was POE'd.
//uint8 constant MINER_STATE_LOG_EXODUS = 2**1;

// Unused.  Serves as a reminder that Genius-approved contracts had automated
// access to the Miner's Reserved Data.
//uint8 constant MINER_STATE_LOG_RESERVED = 2**2;

/**
 * @dev Miner Storage - Share Flags packed into 16 bits.  This bits are used to
 * represent the Miner's Share data when both the State and Share flags are
 * packed into 16 bits (8 bits state flags and + 8 bits share flags).
 *
 * This is only used when calling functions to create a new Genius Miner.
 *
 * When packing State + Share flags into 16 bits, the Share flags will be in the
 * following bit positions: [87-79] --> [15-8]
 */

// Note that these packed parameters are ONLY FOR MINER CREATION.  Parameters
// like PACK16_MINT_NFT (and others) should be turned off or ignored during
// Miner creation so that unexpected Mining flags are not set in the Miner's
// Share flag.
uint16 constant MINER_SHARE_PACK16_MINT_NFT = 2**8;

// When a Mining Trustee contract is assigned as the Trustee, use this flag to
// ask the Trustee contract to automatically accept its assignment.
uint16 constant MINER_SHARE_PACK16_AUTO_TRUST = 2**9;

// Unused, but this can be used as a 3rd parameter :)
// uint256 constant MINER_SHARE_PACK16_RESERVED = 2**10;

uint16 constant MINER_SHARE_PACK16_BENEFICIARY = 2**11;
uint16 constant MINER_SHARE_PACK16_COACCESS = 2**12;
uint16 constant MINER_SHARE_PACK16_RELEASED = 2**13;
uint16 constant MINER_SHARE_PACK16_CREDIT = 2**14;
uint16 constant MINER_SHARE_PACK16_POLICY = 2**15;

// When creating Miners, these flags represent the STORED VALUES THAT ARE
// ALLOWED TO BE INFLUENCED BY THE END USER.  Every other flag is ignored and
// set by the contract's Transfer functionality.  Note that any of the ignored
// flags may still be used to influence the function's flow; however, the
// ignored flags never obey the end user's influence on them when Miner data is
// saved for creating new miners or transferring existing Miners.
//
// Notice that CO Access and Beneficiary are not allowed to be set within the
// flags!  This is because they are set via {newGeniusMiner} parameter by
// specifying their address, instead.
//
// Share:
//      (8) policy: specified by the user
//      (7) credit: only set by the Vault contract
//      (6) shares released: set by contracts upon shares being released
//      (5) co owner: set by this contract if the CO's address is specified
//      (4) beneficiary: set by this contract if the Beneficiary address is set
//      (3) unused: this is only used when logging the miner's end scenario
//      (2) auto trust: only used as a parameter when initiating the trust
//      (1) mint nft: only used as a parameter to attempt NFT minting
//
// State:
//      (8) guaranteed: specified by the user
//      (7) auction: set by the contracts upon the Miner being offered (auction)
//      (6) ru access: specified by the user
//      (5) wait trust: specified by the user
//      (4) rs premium: set by the contracts upon release shares caller
//          receiving a premium.
//      (3) extra data: specified by the user
//      (2) lock rb: specified by the user
//      (1) comment: specified by the user
//
// Share        State
// 10000000     10110111

//uint16 constant MINER_PARAM_ALLOW_CREATE_MASK = 0x80b7;
uint16 constant MINER_SHARE_PARAM_ALLOW_CREATE_MASK = 0x8000;
// NOTE: ^-- this is PACK16, so therefore, shouldn't it be explicit within the
// constant name?
uint8 constant MINER_STATE_PARAM_ALLOW_CREATE_MASK = 0xb7;

/**
 * @dev Miner Transfer that is initiated by the Trustee
 *
 * Upon Miner ownership Transfer, these are the ONLY FLAGS PERMITTED TO BE SET
 * BY THE END USER.  All other flags will be 0'd-out.  There are 2 types of
 * transfers: 1 that is initiated by the Trustee (below), and the other that is
 * initiated after an Auction ends (further below).
 */

// Share:
//      (8) policy: PRESERVED (cannot be set by the user)
//      (7) credit: PRESERVED
//      (6) shares released: PRESERVED
//      (5) co access: permitted to be set by the user
//      (4) beneficiary: if State Flag LOCK_RB is not set, then this flag may be
//          set by the user.
//      (3) unused: PRESERVED
//      (2) unused: PRESERVED -- if this is set, it will be set to communicate
//          that any specified Trust SHOULD ATTEMPT TO AUTO ACCEPT THE TRUSTEE
//          ASSIGNMENT.  Ultimately, this flag is ignored so that the Share data
//          in storage remains preserved and unaltered.
//      (1) unused: PRESERVED
//
// State:
//      (8) guaranteed: PRESERVED, otherwise it's specified by the user
//      (7) auction: set to zero by the contract
//      (6) ru access: specified by the user
//      (5) wait trust: specified by the user
//      (4) rs premium: PRESERVED
//      (3) extra data: PRESERVED
//      (2) lock rb: PRESERVED, otherwise it's specified by the user
//      (1) comment: specified by the user
//
// Share        State
// 00010000     00110001
uint16 constant MINER_TRUSTEE_TRANSFER_ALLOW_MASK = 0x1031;
uint16 constant MINER_TRUSTEE_TRANSFER_AUTO_ACCEPT = 2**8;
uint16 constant MINER_TRUSTEE_TRANSFER_VIA_RU = 2**9;
uint16 constant MINER_TRUSTEE_TRANSFER_VIA_CO = 2**10;

/**
 * @dev Auction Transfer flags that are specified by the user.  This Transfer is
 * is initiated after an Auction ends
 *
 * Upon Miner ownership Transfer, these are the ONLY FLAGS PERMITTED TO BE SET
 * BY THE END USER.  All other flags will be 0'd-out.  There are 2 types of
 * transfers: 1 that is initiated by the Trustee (above), and the other that is
 * initiated after an Auction ends (below).
 */

// Share:
//      (8) policy: PRESERVED (cannot be set by the user)
//      (7) credit: PRESERVED
//      (6) shares released: PRESERVED
//      (5) co access: permitted to be set by the user
//      (4) beneficiary: permitted to be set by the user
//      (3) unused: PRESERVED
//      (2) unused: PRESERVED -- if this is set, it will be set to communicate
//          that any specified Trust SHOULD ATTEMPT TO AUTO ACCEPT THE TRUSTEE
//          ASSIGNMENT.  Ultimately, this flag is ignored so that the Share data
//          in storage remains preserved and unaltered.
//      (1) unused: PRESERVED
//
// State:
//      (8) guaranteed: permitted to be set by the user
//      (7) auction: set to zero by the contract
//      (6) ru access: specified by the user
//      (5) wait trust: specified by the user
//      (4) rs premium: PRESERVED
//      (3) extra data: PRESERVED
//      (2) lock rb: specified by the user
//      (1) comment: specified by the user
//
// Share        State
// 00011000     10110011
uint16 constant MINER_AUCTION_TRANSFER_ALLOW_MASK = 0x18b3;

/**
 * @dev The DEFAULT Auction Transfer flags.  These are the default flags when
 * the winner of the auction is not the one who performs the transfer.
 */

// Share:
//      (8) policy: PRESERVED (cannot be set by the user)
//      (7) credit: PRESERVED
//      (6) shares released: PRESERVED
//      (5) co access: DEFAULT NO
//      (4) beneficiary: DEFAULT NO
//      (3) unused: PRESERVED
//      (2) unused: PRESERVED
//      (1) unused: PRESERVED
//
// State:
//      (8) guaranteed: DEFAULT NO
//      (7) auction: set to zero by the contract
//      (6) ru access: DEFAULT NO
//      (5) wait trust: this is set to whether or not the owner has a trustee
//          setup on an ownership level.
//      (4) rs premium: PRESERVED
//      (3) extra data: PRESERVED
//      (2) lock rb: DEFAULT NO
//      (1) comment: DEFAULT NO
//
// Share        State
// 00000000     00000000

// ^-- No need to set any default flags since WAIT_TRUST will depend on whether
// the user has an account-level trust setup.  Additionally, we can have it also
// depend on if the status for the ownership Trust status is LOCKED, meaning the
// user is possibly already familiar with Genius NFTs and may configure this
// later.
//uint16 constant MINER_AUCTION_TRANSFER_DEFAULTS = ;

/**
 * @dev Miner Account -- Trustee Registration Statuses
 */

uint8 constant MINER_TRUSTEE_OPEN = 0;
// The Miner Account RU is locked and cannot be assigned, accepted, or replaced.
// A basic Genius NFT must be burned to unlock setting the RU.
uint8 constant MINER_TRUSTEE_LOCKED = 1;
// With this status, the account owner can still re-assign the registered user,
// i.e. the "trustee".
uint8 constant MINER_TRUSTEE_ASSIGNED = 2;
// This is the ony status where the trustee can Transfer the Miner.
uint8 constant MINER_TRUSTEE_ACCEPTED = 3;
uint8 constant MINER_TRUSTEE_REPLACED = 4;

uint64 constant TRUST_PARAM_AUTO_ACCEPT = 2 ** 0;
uint64 constant TRUST_PARAM_MINER_BASIS = 2 ** 1;

/**
 * @dev The different types of Active Reward contexts for LibGenius'
 * MiningActiveReward.  The naming convention used is:
 * AR_{Contract}_{Function}
 */

// Auction Transfer is for both Auctions and Collateral Auctions
// NOTE: new rewards may come in the future SOOOOOOOO...we will space these
// values out...maybe :)
enum ActiveRewards {
    ReleaseShares,
    SummaryCalculations
//    Summary1,
//    Summary10,
//    Summary100,
//    Summary1000
}

/*******************************************************************************
 *
 * GENIUS ENUMERATIONS
 *
 ******************************************************************************/

/**
 * @dev Auction Status None means that the Miner is not within any auction,
 * Genius means that the Miner is within a Genius Auction (regular auction), and
 * Collateral means that the Miner is within the Collateral Auction pool.
 */
enum AuctionType { None, Genius, Collateral }

/*******************************************************************************
 *
 *
 * GENIUS LIBRARY IMPLEMENTATION
 *
 *
 ******************************************************************************/

library LibGenius {
    /***************************************************************************
     *
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/

    // Sacrifice Claims -- both of these logs are for participants (and helpers)
    // who claimed their tokens from the sacrifice event.  The `helper` is some-
    // one who paid the gas on behalf of the participant for the participant to
    // receive their tokens.
    event Claim(
        address helper,
        address participant,
        uint256 amount
    );

    // Alternative event.  This is emitted later in Genius's history.
    event ClaimGenius(
        address participant,
        uint64 amount
    );

    event MiningActiveReward(
        address indexed owner,
// Since Collateral from the Royalty Receiver can be a reward, why not
// emit the token as well?
//        address indexed token,
        uint24 minerKey,
        // The Genius equivalent is always given
        uint96 amount,
        ActiveRewards rewardType

        // Context examples:
        // "R:RS" - Rewards#releaseShares
    );

    /***************************************************************************
     *
     * Public Function Parameter Call-data -- Memory Data Structures
     *
     * NOTE: any packed function parameter structures for functions within this
     * Library are declared above the function, itself.  Public structures that
     * Are used within the Genius smart contracts are defined here, below.
     *
     **************************************************************************/

    // This is a common structure where the miner's owner and key are packed
    // together in anticipation of needing a 24 bit key.
    struct MinerOwnerKey {
        address owner;
        uint24 key;
        uint72 reserved;
    }

    struct PackedClaimNft {
        uint128 index;

        // Valid flags:
        //      0 - CLAIM_NFT_NO_REBATE
        //          Do not rebate this claim whether it fails or succeeds to
        //          mint a Genius NFT.
        //      1 - CLAIM_NFT_REBATE_ON_FAIL
        //          Rebate this claim if it fails to mint an NFT.
        //      *** NOTE *** if the claim has expired, this is considered
        //          neither a fail nor a success!
        //      2 - CLAIM_NFT_REBATE_ON_SUCCESS
        //          Rebate this claim if minting an NFT is successful.
        uint128 flag;
    }

    struct PackedAbilityExtendMiner {
        address owner;
        uint24 key;
        uint16 newDays;
    }

    struct PackedAbilitySetTrust {
        // SLOT 1
        address owner;
        // Miner Key
        uint24 key;
        // Flag set to True if we are turning on RU Access
        uint8 ruAccess;
        // Attempt to have the trust auto accept the trustee assignment
        uint64 autoAccept;

        // SLOT 2: set to non-zero address to set the CO Access Trustee
        address trustee;

        // SLOT 3: set to non-zero address to set the Beneficiary
        address beneficiary;
    }

    struct PackedCalendarSummarize {
        // slot 1
        uint8 mintNft;
        address summarizer;
        uint88 miningSupply;

        // slot 2
        // A value of 0 means to summarize all work available!
        uint16 maxWork;
        // whether this is a 1-, 10-, 100-, or 1,000-day summary
        uint16 period;

        uint88 reserveSupply;
        // 136 bits remaining
    }

    struct PackedRewardsReleaseShares {
        address owner;
        uint32 minerKey;
        // This is the Message Sender's active Miner
        uint32 activeKey;
        // Auction Flags - Note that if the Auction ID is greater than uint16,
        // no one will be able to release these shares until the Miner is out of
        // the auction :(
        uint16 auctionIndex;
        // None, Genius, or Collateral
        AuctionType auctionType;
        // Boolean uint: 0 if false
        uint8 mintNft;

        // Slot 2
        address activeOwner;
    }

    struct PackedMinerId {
        address owner;
        uint96 key;
    }

    struct PackedTotalPps {
        uint64 startDay;
        uint64 lastDayServed;
        // The Miner's share policy
        uint128 policy;
    }

    // Used with the Mining contract # New Genius Miner
    struct PackedNewGeniusMiner {
        // Slot 1
        // The `token` can be GENI, LGENI, GIFT, or any collateral token that is
        // accepted into the Collateral Vault.
        address token;
        // The amount of the selected token.  This is hard-capped at uint96.
        uint96 amount;

        // Slot 2
        address beneficiary;

        /**
         * @dev Combination of State and Share flags.  Flags can be:
         *
         * bits[7:0] --> Genius Miner State Flags
         *       0: ERA Mining
         *       1: Exodused Miner
         *       2: Allow Reserved Data Access
         *       3: LEM Reward Claimed
         *       4: Non-Transferable Miner
         *       5: Registered User Access Granted
         *       6: Auction In Progress
         *       7: Guaranteed to Commit
         *
         * bits[15:8] --> Genius Miner Share Flags
         *       8: Reserved -- will be used for Mint NFT flag :)
         *       9: Reserved for the share amount (can be used with parameters!)
         *      10: Reserved for the share amount (can be used with parameters!)
         *      11: Beneficiary for Rewards is another account
         *      12: Co-Access Granted to another account
         *      13: Released Shares
         *      14: (Genius) Credit Mining
         *      15: Policy -- 0 = basic, 1 = advanced
         */
        uint16 flags;
        uint16 promiseDays;
        uint64 unused1;

        // slot 3
        address coAccess;
    }

    struct PackedNewGeniusMinerMeta {
        // NOTE: only the Vault is allowed to set the `owner`
        address owner;
        uint96 credit;
    }

    struct PackedSettleGeniusCredit {
        // slot 1
        address beneficiary;
        // Amount of real GENI tokens used to settle the outstanding Credit.
        // The actual limit for this value fits in a uint64.
        uint96 genius;

        // slot 2
        address token;
        uint16 premiumDays;
        uint8 mintNft;
        uint72 unused;
    }

    /***************************************************************************
     *
     *
     * Data Structures
     *
     *
     **************************************************************************/

    struct LegacyMiner {
        bool policy;
        bool auctioned;
        bool exodus;
        uint256 startDay;
        uint256 promiseDays;
        // The day that a Late End Mining reward was claimed from the Miner's Genius
        uint256 rsPremiumDay;
        uint256 shares;
        uint256 premiumStart;
        // Although this is uint8 within storage, ultimately in memory it is treated
        // as the boolean data type because any flag set renders the Miner unable to
        // be transferred, resulting in a value greater than 0.  Therefore, boolean
        // is used for the data in memory.
        bool nonTransferable;
        uint256 ended;
        // The original amount of Genius used to create the Miner
        uint256 genius;
        uint256 creditIssueRate;
    }

    // A complete representation of the Miner's fundamental data
    struct Miner {
        // 8 bits of encoded data to describe the Miner's most current condition
        MinerState state;
        // The original amount of Genius used to create the Miner
        uint256 genius;
        uint256 promiseDays;
        // 8 bits of encoded data for the Miner's share of the Genius economy
.
        MinerShare share;
        uint256 startDay;
        // The first day that the Miner begins collecting revenue.  This value
        // defaults to the startDay if it is set to zero.
        uint256 eraStart;
        // The market premium for Early End Mining at the time the Miner was created
        uint256 premiumStart;

        // Extra information
        //

        MinerReserved reserved;
        MinerCredit credit;
    }

    // The MinerStorage State data converted to descriptive flags.  This only exists
    // in memory, hence it does not follow the "Storage" convention.  "Cache" isn't
    // used because Genius naming always implies that the structure is to be used in
    // the EVM memory when "Storage" is not specified at the end of the name.
    struct MinerState {
        // ERA = Early Rewards Access
        bool era;
        bool exodus;
        bool allowReserved;
        bool lemClaimed;
        // This is currently unused in storage by the Genius contract ecosystem.
        // This may also be removed from this memory data structure in the future
        // before officially publishing this Genius Library.
        bool nonTransferable;
        // The Account's Registered User (RU) has access to transfer the Miner under
        // its own exclusive control.
        bool ruAccess;
        bool auction;
        // The Miner's user guarantees that the Miner will fulfill serving all of
        // the Genius days that it promised to serve.  Therefore, this flag signals
        // for the Genius contract to lock-in that promise.  Furthermore, any miner
        // that is Guaranteed can also NOT be transferred!  It is non-Transferable.
        bool guaranteed;
    }

    struct MinerShare {
        // The maximum value is 83 bits
        uint256 amount;
        // The rewards are paid to a beneficiary and not the Miner's primary owner.

        bool beneficiary;
        // This Miner has a specified account with "co-ownership" that allows the
        // account to transfer the Miner under its own exclusive control.
        bool coAccess;
        // The Miner's shares are no-longer accounted for by the Genius contracts.
        bool released;
        // The shares were assigned via Genius Credit.
        bool credit;
        // If true, this Miner uses the Advanced Policy.
        bool policy;
    }

    struct MinerReserved {
        // Maximum value is 24 bits
        uint256 rsPremiumDay;
        // 160 bits
        uint256 creation;
        // 72 bits
        uint256 reserved;
    }

    struct MinerCredit {
        // The collateral's token contract address
        address collateral;
        // Maximum value of 96 bits
        uint256 creditIssueRate;
    }

    /**
     * @dev Miner Storage structure
     *
     * @param state is packed bits with the following information:
     *     bits[7:0] --> Genius Miner State Flags
     *            0: ERA Mining: Miner owner and beneficiary are allowed to
     *                  collect Rewards early.
     *            1: Exodus: the Miner has exodused onto another contract.
     *            2: Allow Reserved Data Access: owner permits all contracts
     *                  within the economy to read/write reserved data slots.
     *            3: RS Premium: a Release Shares premium was collected

// Whichever it is, this is a Collateral Auction.  Perhaps there are 3 flagged values that can
// prevent transfers:
//      0,0 = transfer is permitted
//      0,1 = GENI auction in progress
//      1,0 = Vault auction in progress
//      1,1 = Some other type of Auction is in progress.... (Check all Genius Edition NFTs,
//              starting from the latest going back in time to the oldest...)
//
// NOTE: in order for transferring to not be permitted, the RU Access and CO Access accounts
// may not be active.
//
//
//      - Request Withdrawal: the owner of the account requests that the Sub Account withdraws
//          their access entirely.  If this happens, the Miner can be auctioned.
//      - Accept Withdrawal: subaccount accepts the withdrawal, the entry is removed, and the
//          Miner flag is set so there is no RU Access or CO Access :)
//
// NOTE: a function already exists where the sub account can elect another account ;D
//      - However, this should be approved by the main account...shouldn't it?

     *            4: Non-Transferable Miner
     *            5: Registered User Access Granted
     *            6: Auction In Progress
     *            7: Guaranteed to Commit
     *
     * @param genius is the amount of Genius token atomic units reserved by the
     * Genius Miner.
     *
     * @param promiseDays is a number from 1 to 4,445.  The owner may only input
     * a value up to 4,444; however, Miners created on Genius Day 0 receive 1
     * extra mining day.
     *
     * @param share is packed bits with the following information:
     *     bits[82:0]  --> The amount of Genius Shares (atomic units) allocated
     *                     to this Genius Miner.
     *     bits[87:83] --> Genius Miner Share Flags
     *             83: There is a Beneficiary account for the Miner's Rewards.
     *                  This Beneficiary will receive the rewards even if the
     *                  Miner ends benevolently.


     *             84: Co-Access Granted to another account
     *             85: Shares have been released
     *             86: (Genius) Credit Mining
     *             87: Policy -- 0 = Basic, 1 = Advanced
     *
     * @param startDay is the Genius Day when the Miner began mining and earning
     * rewards.
     *
     * @param eraStart is not 0 when the owner opted for Early Rewards Access
     * (ERA).  This is the Genius Day from where to begin calculating the next
     * batch of unclaimed rewards earnings.
     *
     * @param premiumStart is a copy of the Genius Market Premium at the moment
     * that the Miner was created.
     */
//=======
    // This Share structure will always be read, and it specifically holds only
    // information on advanced shares and the actual share rate.
    struct AdvShareStorage {
// So what will the total amount of shares be? :(
// For advanced shares, this will be ~2^86.556
// I propose that we have a max Basic Locked supply!!!
// As for Advanced Shares, we are already at ~2^86.4, which is almost 100% capacity!
// Don't chance it by lowering the storage size for advanced shares...
        uint96 amount;
        uint96 pending;
        // The rate that shares can be acquired in GENI tokens, with Genius
        // decimal precision.  This is the same regardless of the Miner Policy.
        uint64 rate;
    }

    // Since Basic Miners are limited, make them do the extra read!  Fuckers.
    struct BasicShareStorage {
        uint88 amount;

        uint80 pending;

        uint88 mining;
    }

    struct MinerStorage {
        uint8 state;
        uint64 genius;
        uint16 promiseDays;
        uint88 share;
        uint24 startDay;
        uint24 eraStart;
        uint32 premiumStart;
    }
    struct TrustStorage {
        address trustee;
        // The Registered User's status
        uint8 status;
        uint40 replacedOn;
    }

    // When creating miners, you will have to grab the Next Miner Key from here.
    // When ending a miner, you may avoid reading this from storage by looking
    // at the Miner State Flag for `ruAccess`.
    struct MinerOwnershipStorage {
        TrustStorage trust;
//        address trustee;
//        // The Registered User's status
//        uint8 status;
//        uint40 replacedOn;

        uint24 nextMinerKey;
        uint24 minerCount;
    }

//    struct MinerCoAccessStorage {
//        address trustee;
//        // The Registered User's status
//        uint96 status;
//    }

    /**
     * @dev Data structure used between function calls to assist in the End Mining
     * functionality.  This is the Miner's "End Results".
     */
    struct MinerEndResults {
        LibGenius.MinerStorage data;

        // Slot 2
        uint16 servedDays;
        uint24 lastDayServed;
        uint64 rsPremium;
        uint64 currentShareRate;
        uint88 unused1;
        address collateral;
        uint96 creditIssueRate;

        // Slot 4
        address beneficiary;
// we can put the miner key here?  Seems to be a common thing desired...
        uint24 key;
        uint72 unused3;
    }

    struct RewardSummary {
        // The gross rewards earned by the Miner at the time of Ending the Miner
        uint80 rewards;
        uint64 premiumGenius;
        uint80 premiumRewards;
        uint32 premiumPoints;
    }

    /**
     * @dev Information on all Genius share information.  The shares that are
     * not yet earning rewards, but will begin earning rewards on the next
     * Genius Day, are referred to as "Pending".
     */
    struct ShareSummary {
        uint256 advanced;
        uint256 advancedPending;
        uint256 basic;
        uint256 basicPending;
        // To be more clear, this is the Mining Supply dedicated to Basic Mining
        uint256 basicMining;
    }

    // The entirety of Genius Credit accounting.  The `issued` and `settled`
    // values here are the sum of all Collateral Credits.
    struct TotalCredit {
        // Maximum size is 88 bits
        uint256 issued;
        uint256 settled;
        // 40-bit time stamps for when Credit Issuance automatically paused,
        // due to system credit limitations, or automatically resumed.
        uint256 autoPause;
        uint256 autoResume;
    }

    struct CollateralCredit {
        // The amount of Genius credit issued by this collateral token.  Max
        // value size is 83 bits.
        uint256 issued;
        // The amount of Genius credit settled for this collateral token.  The
        // maximum value size is also 83 bits.
        uint256 settled;
        // The flags describe whether the collateral Exists, is Active, etc.
        // The following values for `flags` has the meaning:
        //      1 = Collateral record exists
        //      3 = Collateral is ACTIVE, meaning that the Collateral Vault is
        //          actively accepting deposits of this collateral for Genius
        //          Credit :)
        //
        // NOTE: if the Collateral is active, then Exists will always be true.
        // This is why the value is 3 (1+2) instead of merely 2.
        uint256 flags;
        // The refund amount in Native Tokens.  The maximum value is 128 bits.
        uint256 refunds;
    }

    struct IssueCredit {
        // The latest issue bid rate.  This is stored as the reciprocal.  Max
        // value is 96 bits.
        uint256 rate;
        // A 40-bit time stamp of the last time Genius credit was issued from
        // a deposit of this collateral.
        uint256 when;
        // Reserved for future contracts.  Max value of 120 bits.
        uint256 reserved;
    }

    struct CollateralAuction {
        //current collateral auction owner
        address owner;
        uint256 minerKey;
        uint256 totalBids;
        uint256 end;
        uint256 overage;
        address collateral;
        uint256 highestBid;
        address highestBidder;
    }

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * GRANTOR FUNCTIONALITY
     *
     *
     **************************************************************************/
}

/*******************************************************************************
 *
 *
 * FUNCTIONS -- These are important functions when working with Genius
 * contracts.
 *
 * VIEW FUNCTIONS (first)
 *
 *
 ******************************************************************************/

/**
 * @dev calculates the Current Genius Day
 */
function currentGeniusDay() view returns(uint256) {
    unchecked {
        // DEVELOPMENT_MODE
        uint256 tempo = ICalendarDevelopment(GENIUS_CONTRACT_CALENDAR).getTempo();
        if (tempo > 0) {
            return (block.timestamp - GENIUS_LAUNCH_TIME) / tempo;
        }
        else {
        return (block.timestamp - GENIUS_LAUNCH_TIME) / 1 days;
        }
    }
}

/*******************************************************************************
 *
 *
 * PURE FUNCTIONS
 *
 *
 ******************************************************************************/

/**
 * @dev compare two numbers and return smaller one.
 * @param x number x
 * @param y number y
 * @return z smaller value
 */
function _min(uint256 x, uint256 y) pure returns(uint256 z) {
    assembly {
        z := xor(x, mul(xor(x, y), lt(y, x)))
    }
}

/**
 * @dev compare two numbers and return greater one.
 * @param x number x
 * @param y number y
 * @return z greater value
 */
function _max(uint256 x, uint256 y) pure returns(uint256 z) {
    assembly {
        z := xor(x, mul(xor(x, y), gt(y, x)))
    }
}

/**
 * @dev WAIIITTT what?!  This would be awesome for findOom (WeightedByShares.sol)
 * See that this is actually doing what we want it to do... ;x
 * I see that it rounds up, but ya that might be good (will need to change implementation of the
 * findOom function).
 */

/// @dev Returns the log10 of `x`, rounded up.
/// Returns 0 if `x` is zero.
function log10Up(uint256 x) pure returns (uint256 r) {
    r = log10(x);
    /// @solidity memory-safe-assembly
    assembly {
        r := add(r, lt(exp(10, r), x))
    }
}


/// @dev Returns the log10 of `x`.
/// Returns 0 if `x` is zero.
function log10(uint256 x) pure returns (uint256 r) {
    /// @solidity memory-safe-assembly
    assembly {
        if iszero(lt(x, 100000000000000000000000000000000000000)) {
            x := div(x, 100000000000000000000000000000000000000)
            r := 38
        }
        if iszero(lt(x, 100000000000000000000)) {
            x := div(x, 100000000000000000000)
            r := add(r, 20)
        }
        if iszero(lt(x, 10000000000)) {
            x := div(x, 10000000000)
            r := add(r, 10)
        }
        if iszero(lt(x, 100000)) {
            x := div(x, 100000)
            r := add(r, 5)
        }
        r := add(r, add(gt(x, 9), add(gt(x, 99), add(gt(x, 999), gt(x, 9999)))))
    }
}

/*******************************************************************************
 *
 * << START >>
 *
 * So Lady stuff that we could use because we do these operations all the time.
 *
 ******************************************************************************/

/// @dev Returns `floor(x * y / d)`.
/// Reverts if `x * y` overflows, or `d` is zero.

// THIS APPEARS TO COST MORE GAS THAN SIMPLY DOING "unchecked { value = x * y / d }".
// This definitely saves gas when there's a need to do checked math.
function mulDiv(uint256 x, uint256 y, uint256 d) pure returns (uint256 z) {
    /// @solidity memory-safe-assembly
    assembly {
        // Equivalent to require(d != 0 && (y == 0 || x <= type(uint256).max / y))
        if iszero(mul(d, iszero(mul(y, gt(x, div(not(0), y)))))) {
            mstore(0x00, 0xad251c27) // `MulDivFailed()`.
            revert(0x1c, 0x04)
        }
        z := div(mul(x, y), d)
    }
}

/*******************************************************************************
 *
 * << END >>
 *
 * So Lady stuff that we could use because we do these operations all the time.
 *
 ******************************************************************************/

/// @dev Returns `max(0, x - y)`.
function zeroFloorSub(uint256 x, uint256 y) pure returns (uint256 z) {
    /// @solidity memory-safe-assembly
    assembly {
        z := mul(gt(x, y), sub(x, y))
    }
}
//
// Look here:
// https://github.com/Vectorized/solady/blob/main/src/utils/FixedPointMathLib.sol#L569

/**
 * @dev round up or ceiling a number with the precision specified.
 * @param a number to be rounded up or ceiled
 * @param m precision (10^x, where x >= 0) of ceiling the number
 * @return ceiled value
 */
function _ceiling(uint256 a, uint256 m) pure returns(uint256) {
    unchecked {
        return (a / m + (a % m == 0 ? 0 : 1)) * m;
    }
}

/**
 * @notice MIN(Genitos * φ^φ, Genitos * (Promise Days - 1) / 1456)
 * @return cappedCommitmentBonus is a GENIUS_PRECISION value
 */
function commitmentBonus(uint256 genius, uint256 promiseDays)
    pure returns(uint256 cappedCommitmentBonus)
{
    unchecked {
        cappedCommitmentBonus = _min(
            genius * PHI_POW_PHI / PHI_PRECISION,
            genius * (promiseDays - 1) / 1456
        );
    }
}

/**
 * @notice Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18
 * @return cappedSizeBonus is a GENIUS_PRECISION value
 */
function genitoSizeBonus(uint256 genius)
    pure returns(uint256 cappedSizeBonus)
{
    // we are up-scaling the Genius amount to compare accurately with the raw
    // phi number's precision:
    //      MIN(Genitos, φ/10 * 10^18)
    //      genitoSizeBonus = Genitos
    //          * MIN(Genitos, φ/10 * 10^18)
    //          / 10^18 / PHI_PRECISION (from previous up-scaling)

    // Overflow is not possible.  Max Genius * PHI_PRECISION is...
    //      log2( (2^88-1) * 10^27 ) = ~177.69
    //
    // And PHI * 10**17 is...
    //      log2( phi * 10^27 * 10^17 ) = ~146.86

    // Overflow not possible even with Genius's value being the max value of the
    // variable's size: 2^64-1:
    //
    // (2^64-1) * (2^147-1) --> 211 bits!
    // ^-- genius * ^-- min(A, B) as described below:
    // min(
    //  log2((2^64-1) * 10^27) -- 154 bits ,
    //  log2(10^27*10^17) -- 147 bits)
    // )
    unchecked {
        cappedSizeBonus = genius
            * _min(genius * PHI_PRECISION, PHI_17_EXTRA_DECIMALS)
            / GENIUS_SIZE_BONUS_REDUCTION;
    } // end unchecked
}

/**
 * @dev Calculates the Effective Genius amount for a Genius Miner's Shares
 * @return effective is the Genius amount plus the Genius amounts from the
 * commitment bonus and the Genito size bonus.
 */
function calculateEffectiveGenius(uint256 genius, uint256 promiseDays)
    pure returns (uint256 effective)
{
    // NOTE: this is an old comment:
    // @notice genitoPrincipal, promiseDayBonus, genitoSizebonus, AND shareRate
    // are all in genitos precision WHILE share precision is 12.

    unchecked {
        effective = (genius
            + commitmentBonus(genius, promiseDays)
            + genitoSizeBonus(genius)
        );
    }
}

/**
 * @dev Calculates the End Miner Penalties
 *
 * Before we can know the penalties to apply to the miner that is ending, we
 * first need to know the current Genius day and the miner's total rewards.
 *
 * @param `miner`  The Miner's data relevant to end mining.
 * @param `cgd`  The current Genius Day.
 * @param `grossRewards`  The miner's gross rewards.
 * @return rewardSummary  LibGenius.RewardSummary
 */

struct PackedEndMinerPremium {
    // Current Genius Day
    uint24 cgd;
    // It is not possible for any miner to earn more than 76 bits worth of
    // rewards from the Genius economy, and with Extra Revenue from the GENI
    // supply, it is not possible to earn more than the entirety of Genius
    // minted within 1,000 years -- this amount is < 82 bits.
    uint80 grossRewards;
    // The entire Genius economy's premium level
    uint32 premiumLevel;
    uint112 unused;
}

//function endMinerPenalties(LibGenius.MinerEnd calldata miner, uint256 cgd, uint256 grossRewards)
function endMinerPremium(
    LibGenius.MinerEndResults calldata miner,
    PackedEndMinerPremium memory packed
//    LibGenius.RewardSummary memory rewardSummary
) pure returns(LibGenius.RewardSummary memory rewardSummary) {

    rewardSummary.rewards = packed.grossRewards;
// https://docs.google.com/spreadsheets/d/1Ox_J7el5XjZd4WVbOSBgXxeNjd0eqRcGJo6u5hXco_o/edit?usp=sharing

    // If the miner is ending early...
    if (miner.servedDays < miner.data.promiseDays) {
        if (miner.data.share & MINER_SHARE_POLICY == 0) {
            unchecked {
            // This is a basic miner: they cannot be penalized on their Genius.
            rewardSummary.premiumRewards = uint80(_min(
                packed.grossRewards,
                miner.data.promiseDays * PHI_NPOW_1 * packed.grossRewards
                    / (miner.servedDays * PHI_PRECISION)
            ));

            // Since this is a basic miner, the total premium (rewardSummary
            // premium) will be equal to the rewards Premium.
//            rewardSummary.premium = rewardSummary.rewardsPremium;

            // There will not be a premium applied to the miner's Genius.  And
            // there is no need to set the value since it remains zero :)  The
            // comment remains here for illustrative purposes.  Do not uncomment
            // the code below!  And keep it here! :)
            //rewardSummary.geniusPremium = 0;
            } // end unchecked
        }

        // Else this is an Advanced Miner
        else {
            //  EEM Penalty =
            //      MIN(
            //          Principal + Rewards,
            //          Penalty Multiplier * Promise Days / φ / Served Days * Rewards
            //      )

            unchecked {
//            rewardSummary.premium = _min(
            uint256 premium = _min(
                miner.data.genius + packed.grossRewards,
                multiplier(packed.premiumLevel, miner.data.premiumStart, true)
                    * miner.data.promiseDays * PHI_NPOW_1 * packed.grossRewards
                    / miner.servedDays
                    / PHI_PRECISION
                    / PREMIUM_PRECISION
            );

            rewardSummary.premiumGenius = uint64(_min(miner.data.genius, premium));
            rewardSummary.premiumRewards = uint80(_min(
                packed.grossRewards,
                zeroFloorSub(premium, miner.data.genius)
            ));
            } // end unchecked
        }

        // We are done...so let's exit the function.
        // return variable declared already in memory? =X
        return rewardSummary;
    }

    // Else: the miner is possibly late.  Let's see!
    unchecked {
    // last day count = zeroFloorSub(Current Genius Day, First Late Day)
    uint256 lateDayCount = zeroFloorSub(
        packed.cgd,
        miner.data.startDay + miner.data.promiseDays + 7
    );
//packed.cgd > firstLateDay ? packed.cgd - firstLateDay : 0;

    if (lateDayCount > 0) {
        // Yup!  The miner is late!  Let's calculate the premiums.

        // STEP 1: calculate the LEM daily premium
        uint256 lemDailyFee = _min(
            miner.data.genius + rewardSummary.rewards,
            _ceiling(
                (miner.data.genius + rewardSummary.rewards)
                    * (miner.data.share & MINER_SHARE_POLICY == 0 ? PHI : PHI_POW_2)
                    // Divided by 7, divided by 100
                    / 700,
                PHI_PRECISION
            ) / PHI_PRECISION
        );

        // STEP 2: Get the total premium for ending late
        // NOTE: Overflow is not possible.  See: {rsPremium}.
        uint256 premium = _min(
            miner.data.genius + rewardSummary.rewards,
            lateDayCount * lemDailyFee
        ) - miner.rsPremium;

        if (miner.creditIssueRate == 0) {
            // STEP 3: get the premium on the Miner's Genius
            rewardSummary.premiumGenius = uint64(_min(miner.data.genius, premium));

            // FINALLY (A): Get the premium on the Rewards
            rewardSummary.premiumRewards = uint80(_min(
                rewardSummary.rewards,
                miner.rsPremium + premium > miner.data.genius
                    ? miner.rsPremium + premium - miner.data.genius
                    : 0
            ));
        }
        else {
            // FINALLY (B): if this is a Credit Miner, then the premium can only
            // be applied to the Miner's Rewards.
            // rewardSummary.premiumGenius = 0;
            rewardSummary.premiumRewards = uint80(_min(
                rewardSummary.rewards,
                premium
            ));
        }
    } // end if lateDayCount > 0
    } // end unchecked
}

/**
 * @dev The Effective Premium Start of a miner decays every 90 days that the
 * miner has served.
 * @return emp is the Effective Miner Premium
 */
function effectiveMinerPremium(uint256 premiumStart, uint256 servedDays)
    pure returns(uint256 emp)
{
    // No need to run calculations if the Premium Start is already 0.
    if (premiumStart != 0) {
        emp = premiumStart;
        uint256 i;

        do {
            unchecked {
                emp = emp * PHI_NPOW_1 / PHI_PRECISION;
                ++i;
            }

            // Loop until we decay the `emp` to zero or until we have decayed the
            // `emp` for all of the 90-day periods that it has served.
        } while(i < servedDays / 90 && emp != 0);
    }
}


/**
 * @dev Calculates the Premium Multiplier based on the Premium Delta.
 *
 * Basic Miner version of the formula:
 * MAX(0, Penalty Counter - Penalty Delta) * φ^-5 + 1
 *
 * Advanced Miners have the multiplier grow by ~16.2%
 *
 * @param premiumNow  the current number of premium points
 * @param premiumStart  the premium points that the miner started with
 * @param policy  true if this is an advanced miner; false if basic.
 *
 * @return PREMIUM_PRECISION value
 */
function multiplier(uint256 premiumNow, uint256 premiumStart, bool policy)
    pure returns(uint256)
{
    // Prevent premiumNow - premiumStart overflow
    if (premiumNow > premiumStart) {
        unchecked {
            // Overflow not possible:
            // max value = (2^32-1) * 10^27 --> ~118 bits
            return (premiumNow - premiumStart) * PHI_NPOW_5
                / (policy ? PHI_POW_2 : PHI_PRECISION)
                + PREMIUM_PRECISION;
        }
    }

    return PREMIUM_PRECISION;
}

/**
 * @dev Calculates the Late End Mining prize received by the end user who
 * successfully performs Release Shares on a Miner.
 */

struct PackedLemClaimAmount {
    uint64 genius;
    uint24 startDay;
    uint16 promiseDays;
    bool policy;
    uint24 rsPremiumDay;
    uint120 reserved;
}

/**
 * @notice Calculates the Release Shares Premium for ERA Mining
 * @param genius is the Miner's Genius amount
 * @return premium
 */
function eraRsPremium(uint256 genius) pure returns(uint256 premium) {
    unchecked {
        premium = genius * PHI_NPOW_4 / PHI_PRECISION;
    }

    if (premium == 0) {
        premium = 1;
    }
}

function rsPremium(PackedLemClaimAmount memory miner) pure returns(uint256) {
    if (miner.rsPremiumDay == 0) {
        return 0;
    }

    unchecked {
        uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
        // NOTE: the minimum daily fee is 1 Genito
        uint256 lemClaimDailyFee = _min(
            miner.genius,
            _ceiling(
                miner.genius * (miner.policy ? PHI_POW_2 : PHI) / 700,
//                miner.genius * (miner.policy ? PHI_POW_2 : PHI) / 7 / 100,
                PHI_PRECISION
            ) / PHI_PRECISION
        );

        return _min(
            miner.genius,
            (
                miner.rsPremiumDay >= firstLateDay
                    ? miner.rsPremiumDay - firstLateDay
                    : 0
            ) * lemClaimDailyFee
        );
    }
}

function calculateReserveSupply(IGeniusPublic.SupplyAccounting memory s)
    pure returns(uint88 reserve)
{
    unchecked {
        reserve = uint88(s.normal + s.mining + s.exiled);
    }
}

/**
 * @dev Calculates the `premium` for holding Genius Credit by the number of days
 * that the Genius Credit was held by the Miner.
 * @param creditDays is capped at 4900 days, which is about the maximum time
 * that a Basic Miner can last until it can be Forcibly Shutdown.
 * @return premium in PHI_PRECISION, maximum value is ~71.269%
 */
function creditPremium(uint256 creditDays) pure returns(uint256 premium) {
    unchecked {
        premium = creditDays < 361
            ? PHI_2_POW_2_DIV_100
            // divided by 360 days, divided by 100 (percent) is 36,000
            : PHI_2_POW_2 * _min(4900, creditDays) / 36000;
    }
}

function redeemPremium(uint256 creditDays) pure returns(uint256 premium) {
    unchecked {
        premium = creditDays < 361
            ? PHI_POW_1_275_DIV_100
            // divided by 360 days, divided by 100 (percent) is 36,000
            : PHI_POW_1_275 * _min(4900, creditDays) / 36000;
    }
}

/**
 * @notice Determines if a Genius Miner is actively or will soon be Mining.
 */
function isMining(LibGenius.MinerStorage memory miner) view returns(uint8 act) {
    unchecked {
        // The miner is active if the Current Genius Day is less than the
        // Miner's "end day" (start day + promise days).  Note that if the
        // Miner does not exist, it will not be possible for the CGD to be
        // < the end day.
        if (currentGeniusDay() < miner.startDay + miner.promiseDays) {
            act = 1;
        }
    }
}

/**
 * @notice Returns the last Genius Day when a Miner cannot be forced to be
 * Shutdown.  Therefore, to determine if a Miner can be shutdown, the logic
 * will be: if (Current Genius Day > forcedEndDay()) { // allow shutdown }
 *
 * NOTE: the owner of the Miner is exclusively permitted to shutdown their own
 * Miner for the first day after the Forced Shutdown day.  The Current Genius
 * Day calculation must be used for comparison!
 *
 * After that day, any account is permitted to force the shutdown.
 *
 * @param startDay is the Miner's startDay data
 * @param eraStart is the Miner's eraStart data
 * @param promiseDays is the Miner's promiseDays data
 * @param share is the Miner's share data (flags)
 * @return day is the Genius Day
 */
function forcedEndDay(
    uint256 startDay,
    uint256 eraStart,
    uint256 promiseDays,
    uint8 share
) pure returns (uint256 day) {
    unchecked {
        day = startDay + promiseDays;

        if (eraStart != 0) {
            day += 15;
        }

        // Advanced Miner
        else if (share & MINER_SHARE_POLICY != 0) {
            // 268 + 6
            day += 274;
        }

        // Basic Miner
        else {
            // 433 + 6
            day += 439;
        }
    }
}

/**
 * @dev Calculates the New Share Rate based on the Miner's main parameters.
 * @param commitment period in days
 * @param shares is the AMOUNT of shares allotted to the Miner
 * @param payout is the Normal End Mining (NEM) Payout
 */
function newShareRate(uint256 commitment, uint256 shares, uint256 payout)
    pure returns (uint256 newRate)
{
// NOTE: functions can avoid calling this by checking to see if the current
// share rate has reached the maximum share rate.  However, that may have
// already happened... may never happen... never know...!
    unchecked {
        newRate = (payout * PHI_PRECISION
            + _min(
                payout * PHI_POW_PHI,
                (payout *
                    _min(
//                        4444 * PHI_PRECISION,
                        PHI_PRECISION_4444,
                        _ceiling(
//                            commitment * (PHI_PRECISION + PHI_NPOW_3),
                            commitment * PHI_PRECISION_PLUS_PHI_NPOW_3,
                            PHI_PRECISION
                        )
                        - PHI_PRECISION
                    )
                )
                / 1456
            )
            + payout * _min(payout * PHI_PRECISION, PHI_17_EXTRA_DECIMALS) / 10**18
        )
        / shares
        / PHI_PRECISION;
    }

    if (newRate > MAX_SHARE_RATE) {
        newRate = MAX_SHARE_RATE;
    }
}

/**
 * @dev Unpacks only the "share flags" from the LibGenius.MinerStorage `share`.
 * @param s is the `share` property in LibGenius.MinerStorage
 */
function unpackShareFlags(uint256 s) pure returns(uint8 shareFlags) {
    shareFlags = uint8(s >> 80);
}
