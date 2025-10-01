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
// TODO: remove this note before deploy.
// ENullGenius is replaced with this.  Basically, it means that a null address
// was supplied when setting up the Genius contracts.
error ENullAddress();
error EInvalidGenius();
// This operation can only be done as a GENFT Ability, and therefore, the
// Dapp developer should use the GENFT Ability function instead.
error EGenftAbilityOnly();

// Error codes specific to ERC1618

// TODO: how about naming convention is E[Contract][Error] ?
// Where Contract = a short name for the contract and feature, and
// Error = a short phrase for the error?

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

// TODO: give these E(etc,etc) Error names.  (follow convention)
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
// TODO: put these bad boys in ABC order or something?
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
// TODO: this could be used for any Miner that is "ineligible" for the function
error EIneligibleMiner();
// TODO: ^-- rename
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
// TODO: May not be used in Miners/Rewards any more...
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
// TODO: grep to find all 'error Dev' ... they need to be removed before launch!
// ...actually wait, some errors can happen as a result of the UI developer.  Ok,
// UI developer errors will just be pre-pended with "Dapp"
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
//// TODO: from now on, Error names will be appended with the Contract name or
//// simply "E" for a Generic error.
//error MinerUnacceptedAuctionToken();
//
//// TODO: are these used?  check!
//error EConstructorParams();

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

// TODO: upgrade all interfaces to have external/public functions in here for the public to use <3
// TODO: abc-order these babies!

// TODO: all of these GENFT interfaces should be imported from an IGenft.sol file !!!

interface IGenftAbstract {
    // Standard ERC1155 -- Abstract
    function contractURI() external view returns(string memory);
    function baseURI() external view returns(string memory);
    function supportsInterface(bytes4 interfaceId) external view returns(bool);
    function onERC1155Received(address, address, uint256, uint256, bytes memory)
        external returns(bytes4);
    function onERC1155BatchReceived(address, address, uint256[] memory, uint256[] memory,
        bytes memory) external returns(bytes4);
// TODO: Only include all standard functions that will be available for GENFTs...
    function tokenToRarity(uint256 genftId) external view returns(uint8);
    function tokenToVariety(uint256 genftId) external view returns(uint8);
    // The number of varieties per rarity class
    function VARIETIES(uint256 index) external view returns(uint256);
    // The contract that handles distributing GENFT Packs for this Edition
    function packAddress() external view returns(address);
}

interface IGenftPublic is IGenftAbstract {
// TODO: why will we have this here?  it's broken :(
// <answer> it should be here because it can be called by anyone--not just the
// Genius contracts via gated privilege!
//    function claimFreeNft(address recipient, uint256 sacGrantAmount, bytes32[] calldata merkleProof)
//        external returns(uint256);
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
// TODO: if this is using a permit...........does it make any sense to have it payable? o.O
    function userMintUltimatePermit(address paymentToken, uint256 amount,
        uint8 v, bytes32 r, bytes32 s) external payable;

// TODO: maybe add the following...
// userMintUltimateDaiPermit
// unpackUltimate(uint256 amount) external;
// userMintBooster(address, uint256) external payable;
// ^-- Permit
// ^-- DaiPermit
// unpackBooster(uint256 amount) external;

    // Privileged Functions (for Grantor / DAO)
    function mintSettings(address collateral)
        external view returns(IGenftPacksPublic.StandardMintSetting memory);
}

interface IGeniusPublic is IERC1618 {
// TODO: is this still valid and compatible with Johnathan's ERC1618 permit?
// Consider updating this if necessary...
//
// TODO: this needs to be moved to IERC1618
    function permit(address owner, address spender, uint256 value,
        uint256 deadline, uint8 v, bytes32 r, bytes32 s) external;

    // Genius Implementation
// TODO: change bools to uint8 ;x
//    function miningCalculations(uint256 period, uint256 maxWork, bool mintNft) external;
    function grantor() external returns(address);
    function treasury() external returns(address);

    // Used by the Royalty Receiver
    function proofOfBenevolence(uint256 tokenAmount, uint256 flags, 
        address callbackContract, bool mintNft) external;

// TODO: V1 support.  We may need oaGrantor and oaBeneficiary since RRC and NFTs use
// them :|  Remove them if we find a way to NOT use them any more :D
    function oaGrantor() external returns(address);
    function oaBeneficiary() external returns(address);

    // TODO: remove these because they only temporarily help migrate from v1 -> v2
// TODO: UNLESS RRC AND UPGRADES/GENFTS ARE UPGRADED, WE NEED the oaGrantor function, and it is possible that we also
// need the oaBeneficiary function; however, that will need to be researched, first.

    function phase3() external view returns(bool);
}

// TODO: for all Public interfaces, define them in separate files!  Also document the ones that are
// "privileged only" so that people will be aware of that... and aware that they cannot do anything
// to call those functions themselves :D

// Genius IQ Feature Token (GIFT)
interface IGiftPublic is IERC20, IERC20Permit {}
// TODO: JOHNATHAN -- add other functions here that developers will use to do
// the whole permit thing for GIFT / GENI?

interface IAuctionsPublic {
    function cancel(uint256 index, address owner, uint256 minerKey)
        external returns(uint256);

    // TODO: remove these because they only temporarily help migrate from v1 -> v2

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
// TODO: wasn't this moved to Miners?
//    function shareRate() external view returns(uint256);

    // The latest Genius Day calculation's starting timestamp
    function newGeniusDayTimestamp() external view returns(uint256 timestamp);

    // TODO: remove these because they only temporarily help migrate from v1 -> v2

    // TODO: suggest renaming to "last summarized Genius day" or something
    // or "latestGeniusDaySummary", or "latestGeniusSummary", where it's a struct or something.
    // Because remember: all of those globals for the "latest summarized periods" can be packed
    // into a single slot.
    function geniusDay() external view returns(uint256);
// NOTE: ^-- that may need to be there for backwards compatibility with RRC / Editions v2...
}

interface ICollateralAuctionsPublic {
    function cancel(uint256 index, address owner, uint256 minerKey)
        external returns(uint256);

    // TODO: remove these because they only temporarily help migrate from v1 -> v2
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

    // TODO: this will be renamed for the official release
//    function v2minerCreditStorage(address owner, uint256 minerKey) external view
//        returns(IVaultPublic.MinerCreditStorage memory);
//
//    function minerCreditData(address owner, uint256 minerKey) external view
//        returns(LibGenius.MinerCredit memory);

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

    // TODO: this is 'temporary' functionality to allow Genius v1 to migrate to v2
    // TODO: replace this functionality once it is upgraded to v2


    // TODO: remove these because they only temporarily help migrate from v1 -> v2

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
// TODO V2: if we have a beneficiary for the miner ending, should there also be
// a beneficiary for the interest?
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
// TODO: consider renaming to "ShareStorage", and then also have the BasicStorage
    function g_share() external returns(LibGenius.AdvShareStorage memory);

// TODO: consider removing this from Miners entirely!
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

    // TODO: remove these because they only temporarily help migrate from v1 -> v2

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

// TODO:
// OMGGGGGG seeing how inefficient this contract is... MAKES ME want to have it
// updated... xD  Is it possible?
interface IRoyaltyReceiverPublic {
// TODO: can we just specify returns uint256 to have a nice cached value? :D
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
// TODO: consider a better name for UI developers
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
// TODO: remove GIFT_PRECISION if it's not used...
uint256 constant GIFT_PRECISION = 10 ** 18;
uint256 constant PHI_PRECISION = 10 ** 27;
// TODO: find where PHI (or any other constant) is multiplied, and then create
// a new constant that is a multiplied version of it ;D this saves a notable
// amount of gas.
uint256 constant PHI_PRECISION_100 = PHI_PRECISION * 100;
uint256 constant PHI_PRECISION_DIV_10 = PHI_PRECISION / 10;
// TODO: this was 12 before... why 18? (probably simply because it CAN be)
uint256 constant SHARE_PRECISION = 10 ** 18;
uint256 constant PREMIUM_PRECISION = 10 ** 6;
uint256 constant PERCENTILE_PRECISION = 100;
uint256 constant GENIUS_SIZE_BONUS_REDUCTION = PHI_PRECISION * 10 ** 18;

// The decimal precision of the Vault's Issue Rate and Redeem Rate
// TODO: verify that this is also the precision for the Redeem Rate!!!
uint256 constant VAULT_PRECISION = 10 ** 18;

// Although Performance Per Share (PPS) is measured in Genius tokens, the PPS
// values must have more precision so that rewards calculations are accurate to
// the nearest Genito.
// TODO: I believe we are moving to a precision of 10**18 for PPS_PRECISION, so
// therefore, the extra precision will be 9.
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

// Maximum amount of Credit per token per transaction
uint256 constant VAULT_MAX_ISSUED_PER_TOKEN = type(uint80).max;
uint256 constant VAULT_MAX_TOKEN_UNITS = type(uint96).max;
uint256 constant VAULT_MAX_GENIUS_SETTLED = type(uint64).max;

// Inflation adjustment constants
uint256 constant INFLATION_ADJUSTMENT_PERIOD = 1444; // Every 1444 Genius days

// 4.444 Billion Genius (in Genito units)
uint64 constant MINER_MAX_GENIUS = 4444000000000000000;
// 5.67 million Genius Shares per Genius Miner
uint256 constant MINER_MAX_SHARES = 5670000 * SHARE_PRECISION;

// NOTE: In 1,000 years, the minimum possible share rate will be ~2^58.
// TODO: can we please confirm that type(uint64).max is actually 2^64-1 ?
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
// TODO: make functionality that will combine GIFT cards

/**
 * @dev Constants regarding Genius NFTs
 */
// the number of blocks into the future that the user can check to see if they
// won a GENFT.  This value must be at least 2, but it is better for the value
// to be larger to prevent from deterministic chain reorgs...which is only going
// to be possible on significantly smaller chains that will likely not be
// supported by Genius AI NFTs...
//
// TODO: remove this comment line and the next comment line before publishing
// this source file: this constant must be greater than 1. (@dev @notice)
uint256 constant GENFT_READY_BLOCKS = 4;

uint128 constant CLAIM_NFT_NO_REBATE = 0;
uint128 constant CLAIM_NFT_REBATE_ON_FAIL = 1;
uint128 constant CLAIM_NFT_REBATE_ON_SUCCESS = 2;

/**
 * @dev important contract management constants
 */
// TODO: consider putting this into Core.sol -- maybe the public has no
// need for this?
// TODO -- UPDATE/Increase EXODUS_DEADLINE_DAY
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

// TODO: put all Genius ecosystem contract addresses here

// TODO: insert the EIP reference showing that vanity addresses (used for
// contract deployment) cannot be compromised for spending.  For example,
// it is not possible for someone to import the private key of a contract
// and then spend the funds that a contract holds.  The contract's funds can
// only be spent by the operations of the contract's own byte code.

// This is *not* a contract, but a pseudo-EOA for accounting
address constant EXILED_ACCOUNT = 0x11ED000000000000000000000000000000000000;
// TODO: test case:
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

// TODO: go through code and ensure that all usage of these constants does not need uint8()
uint8 constant MINER_STATE_COMMENT = 2**0;
uint8 constant MINER_STATE_LOCK_RB = 2**1;
// Flag marking to allow access to reserved data
uint8 constant MINER_STATE_EXTRA_DATA = 2**2;
uint8 constant MINER_STATE_RSPREMIUM = 2**3;
uint8 constant MINER_STATE_WAIT_TRUST = 2**4;
// Flag marking to allow Registered User access
uint8 constant MINER_STATE_RUACCESS = 2**5;
uint8 constant MINER_STATE_AUCTION = 2**6;
// TODO: discuss
// If it is "guaranteed" that no Miner data will ever change, should we be
// allowed to grab rewards early?
uint8 constant MINER_STATE_GUARANTEED = 2**7;

// TODO: research
// Consider creating these combinations for all other logical scenarios, and
// also Event Log packing...
// Combinations of flags -- this is used to reduce gas when working with many
//
// Consider calling this "COMBO_RUACCESS_OR,etc..." since we are OR-ING.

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

// TODO: to prevent all of the conversions, change these to uint88 if we save a
// pip of gas.
uint88 constant MINER_SHARE_BENEFICIARY = 2**83;
uint88 constant MINER_SHARE_COACCESS = 2**84;
// NOTE: this is unused :(  so far...
uint88 constant MINER_SHARE_RELEASED = 2**85;
uint88 constant MINER_SHARE_CREDIT = 2**86;
uint88 constant MINER_SHARE_POLICY = 2**87;

// TODO: replace in-code values with this.  Makes it MUCH easier to switch over
// the policy types... (the plan is for "advanced" to be the default value of 0)
// TODO: or remove this because it's not used yet :(  could easily be set by
// & MINER_SHARE_POLICY == POLICY_BASIC/ADVANCED; ... if the _BASIC or _ADVANCED
// value is set, it should be valued at 2**(position).
uint256 constant MINER_SHARE_POLICY_BASIC = 0;
uint256 constant MINER_SHARE_POLICY_ADVANCED = 1;

/**
 * @dev Miner Event Logs - State Flags (8 bits) that override the meaning of
 * the MINER_STATE_ data flags.
 */

// TODO: consider putting all of the MINER_STATE_LOG items here.  This way, the
// code will have no discrepancy or ambiguity for the values used when emitting
// the MiningEnd log.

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

// TODO: to prevent all of the conversions, change these to uint16 if we save a
// pip of gas.
// TODO: DO THE SAME FOR ALL OTHER FLAGS / MASKS: if we save gas by casting the
// constants to another value, then change the type of the constant.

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

// TODO: gas optimization
// Will it be more optimal for the end user if we implement this using enum?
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

//uint8 constant AR_AUCTION_TRANSFER = 10;     // TODO: remove this (and others) if there is no reward
//uint8 constant AR_CALENDAR_SUMMARY = 20;
//uint8 constant AR_GENIUS_CLAIM = 30;
//uint8 constant AR_EXODUS_PERFORMANCE = 40;
//uint8 constant AR_EXODUS_UNLOCK_MINER = 50;
//uint8 constant AR_REWARDS_RELEASE_SHARES = 60;
//uint8 constant AR_REWARDS_FORCE_SHUTDOWN = 70;
//uint8 constant AR_ROYAL_DEPLOY_TOKEN = 80;
//uint8 constant AR_ROYAL_END_MINING = 90;
//// TODO: there will be many more...  find them!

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

// TODO: put into public docs
    event MiningActiveReward(
        address indexed owner,
// Since Collateral from the Royalty Receiver can be a reward, why not
// emit the token as well?
//        address indexed token,
        uint24 minerKey,
        // The Genius equivalent is always given
        uint96 amount,
// TODO: how can we store a hash of the type of active reward that was called?
// or can there simply be a bunch of different flags for this? =X  For example,
// there could be uint8 possibilities of Active Rewards ;x
//        bytes4 context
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
// TODO: implement
// Enforce that the genftIds can only be 128 bits.  Sorry "unlimited" peeps!  This supports
// like 1 trillion people on earth having more than a quintillion GENFTs!!! xD
//
// TODO: implement
// Packs and shit (special NFTs with special functionality) will be in the "lower IDs"
// ...then there will be an offset for the randos.
//        uint128 genftId;
        // TODO:
        // Available bits: 56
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

//// TODO: remove this and embed `activeKey` into the packed calendar summarize struct
//    struct PackedActiveMiner {
//        address owner;
//        uint32 minerKey;
//        // This is the Message Sender's active Miner
//        uint32 activeKey;
//        // Boolean uint: 0 if false
//        uint32 mintNft;
//    }

// TODO: rename
// Should also just be Packed Ability?  This is gunna require some minor
// refactoring since things have changed with Summarizing...
    struct PackedCalendarSummarize {
        // slot 1
        uint8 mintNft;
        address summarizer;
// TODO: since only the single-day summary needs the `miningSupply` and the
// `reserveSupply`, let's create a 1-slot PackedCalendarMultiSummarize struct as
// well if it saves on gas!  This new struct will not have the mining nor
// reserve supply.
        uint88 miningSupply;

        // slot 2
        // A value of 0 means to summarize all work available!
        uint16 maxWork;
        // whether this is a 1-, 10-, 100-, or 1,000-day summary
// TODO: DEPRECATED
// This is not irrelevant with the Calendar's performance accumulation method
        uint16 period;
// TODO: refactor and put activeKey (for the active miner) in here.  We are going
// to need it in order to activate some shiz...  we MAY NOT NEED the active Miner's
// owner account for this...?

// TODO: gas optimization: pack to 128 bits to save that 1 pip of gas ;x
        uint88 reserveSupply;
        // 136 bits remaining
// TODO: if many bits are still remaining... then we should just use standard
// types (8, 16, 32, 64, etc bits) for less gas usage.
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
// TODO: verify that this will be uint8 or something similar... but btw, we do
// not need to be concerned with parameter packing -.-
        AuctionType auctionType;
        // Boolean uint: 0 if false
        uint8 mintNft;

        // Slot 2
// TODO: consider removing the need for an active owner if the extra gas cost is considered not necessary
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
// TODO: gas optimization: do we save gas by having this here?  if not... let's
// remove it!  Or have it as `reserved1` for future stuff.
// TODO: remove this.  unused1 won't be used anyways and coAccess will go to another slot
        uint64 unused1;
// TODO: gas optimization
// ^-- have flags uint32 and promiseDays uint64? may cost less with packing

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
// TODO: research
// Is the actual limit uint64?  In regards to the maximum supply amount, I believe
// that the actual limit is 83-85 bits.
        uint96 genius;

        // slot 2
        address token;
        uint16 premiumDays;
        uint8 mintNft;
// TODO: remove this if it continues to not be used
        uint72 unused;
    }

    /***************************************************************************
     *
     *
     * Data Structures
     *
     *
     **************************************************************************/

    // TODO: put all errors within here. -- it won't cost more gas versus removing "library LibGenius", right? =X
    // TODO: All constants within here. -- as long as it doesn't cost more gas versus removing "library" declaration.

// TODO: turn these boolean flags into uint256 (better for cache structs?)
// ^-- in regards to this TODO, we cannot turn boolean into uint256 for the sake
// of backwards compatibility with RRC.  If RRC is turned into a v2, then yes,
// we can even remove LegacyMiner :)

// TODO: consider removing all cached structures -- unless they actually help
// with a meaningful amount of gas for the end user!

    // Fundamental data for Miners created by the existing Dapp UI.  This data will
    // not help developers become aware of more complicated states for the Genius
    // Miner, because the Transfer Flags only communicate whether or not the Miner
    // can be transferred to another account.
    //
    // TODO: consider calling this a name that lets you know it is the "smaller"
    // Miner data set.  "Simple"?  "Simplified"?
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
// TODO: consider naming this "full"?
    struct Miner {
        // 8 bits of encoded data to describe the Miner's most current condition
        // TODO: is it better to leave this out?  keep it as a struct?  or keep the
        // data as 256 bits?
        MinerState state;
        // The original amount of Genius used to create the Miner
        uint256 genius;
        uint256 promiseDays;
        // 8 bits of encoded data for the Miner's share of the Genius economy
        // TODO: is it better to leave this out?  keep it as a struct?  or keep the
        // data as 256 bits?  Or separate the "shares" and the data struct?
        // or even just have a separate MinerShareFlags struct and 'rewardShares'
        // data will be uint256?  This will be more compatible with Genius's code...
        MinerShare share;
        uint256 startDay;
        // The first day that the Miner begins collecting revenue.  This value
        // defaults to the startDay if it is set to zero.
        uint256 eraStart;
        // The market premium for Early End Mining at the time the Miner was created
        uint256 premiumStart;

        // Extra information
        //
        // TODO: only populate this information if a function asks for it... because
        // we don't always need to do all of these extra reads just to get this info
// TODO: have the Miner Account specify if all (new) miners will have the Reserved
// Data available?
        MinerReserved reserved;
        MinerCredit credit;
    }

// TODO: turn these boolean flags into uint256 (better for cache structs?)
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
// TODO:
        // This is currently unused in storage by the Genius contract ecosystem.
        // This may also be removed from this memory data structure in the future
        // before officially publishing this Genius Library.
        bool nonTransferable;
        // The Account's Registered User (RU) has access to transfer the Miner under
        // its own exclusive control.
        bool ruAccess;
        bool auction;
// TODO:
        // The Miner's user guarantees that the Miner will fulfill serving all of
        // the Genius days that it promised to serve.  Therefore, this flag signals
        // for the Genius contract to lock-in that promise.  Furthermore, any miner
        // that is Guaranteed can also NOT be transferred!  It is non-Transferable.
        bool guaranteed;
    }

// TODO: turn these boolean flags into uint256 (better for cache structs?)
    struct MinerShare {
// TODO: THIS MUST BE UPDATED!!!  The maximum value is actually 83 bits!! (2^82.23)
// Therefore, the 'reserved' flag will absolutely be removed.
        // The maximum value is 83 bits
        uint256 amount;
        // The rewards are paid to a beneficiary and not the Miner's primary owner.
// TODO: inform the world that when miners are transferred, their beneficiary
// loses all of their benes.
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

// TODO: perhaps something like "a GENFT ability is preventing this from being transferred" ?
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
// TODO: let's implement a way so that if an account already has an RU / CO Access, that
// account is able to get those accounts removed (securely) so that the Miner can be auctioned
// or set to be Guaranteed.  To solve this, we need these functions for Sub Accounts:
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

// TODO: ^-- this can be set any time as long as 1) no Beneficiary exists, and
// 2) rewards have not been scraped yet (Miner exists and eraStart == 0)
// Beneficiary account can withdraw at any time without electing another.
//
// TODO: FOR GAN:
// Can we create a way to override a beneficiary being paid?  We'd have to remove
// the Beneficiary flag...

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
//// TODO: gas optimization:
//// Pack and optimize MinerEnd and everything that uses it @.@
//
//// TODO: turn these boolean flags into uint256 (better for cache structs?)
//    struct MinerEnd {
//// TODO: set these to uint8 (faster?)
//        // Early Rewards Access
//        bool era;
//        bool exodus;
//        bool auction;
//// TODO: do we have a function to set a miner as a guaranteed miner?
//// (for example, the miner was converted to a 'guaranteed' miner
//        bool guaranteed;
//        bool policy;
//>>>>>>> cv-fixes-views-dev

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
// TODO: implement a system-wide max of uint88 basic shares
        uint88 amount;

// TODO: implement a max of uint80 basic shares per day being added to the
// system.  Therefore, the Mining contract will check this variable when adding
// Basic shares to the system.  If the amount of shares goes over, then the
// function needs to revert with a message stating so *AND* supply the amount of
// basic mining shares REMAINING that may be allotted.
        uint80 pending;

// TODO: the max BASIC locked up in 1,000 years will be ~2^82.35
// For advanced supply locked, since this number can include Genius Credit that
// is locked up, that will be (in 1,000 years) ~2^83.05
//
// Therefore, this number should not be... uint88
//
// TODO: since there is a cap on Basic Miner shares, then the amount locked may
// be lesser than uint88... research needed!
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

// TODO: discuss
// If it is determined that this can be a struct inside of MinerAccountStorage
// and keep its small 168-bit size, then embed this into the MinerAccountStorage
// data structure :)  Wooohoo!  I hope we save data :D
    struct TrustStorage {
        address trustee;
        // The Registered User's status
        uint8 status;
        uint40 replacedOn;
// TODO: what about the remaining 48 bits?
// TODO: we are likely going to need to put a timestamp in here so 'replaced'
// status doesn't stay for too long :(  that will be uint40
    }

    // When creating miners, you will have to grab the Next Miner Key from here.
    // When ending a miner, you may avoid reading this from storage by looking
    // at the Miner State Flag for `ruAccess`.
// TODO: gas optimization
// NEW GAS POLICY???
// When we can default many values to 0, set the value as...
//      memory = Struct(); param1 = _, param2 = _, etc.
// instead of setting it as...
//      memory = Struct({ param1: _, param2: _, etc. });
// Less gas? :) Dunno...research :D
//    struct MinerAccountStorage {
    struct MinerOwnershipStorage {
// TODO: research
// Is TrustStorage here 1 full slot?  Or is it just 208 bits?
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

// TODO: clean up the many unused items within Lib Genius

    /**
     * @dev Data structure used between function calls to assist in the End Mining
     * functionality.  This is the Miner's "End Results".
     */
    struct MinerEndResults {
        // Slot 1
// TODO: Reuse this as much as possible within the Rewards # End Mining functionality!
        LibGenius.MinerStorage data;

        // Slot 2
        uint16 servedDays;
        uint24 lastDayServed;
        uint64 rsPremium;
        uint64 currentShareRate;
// TODO: Genius Rewards -- AND BENEVOLENCE!!! Wow this packs nice :D
        uint88 unused1;

// TODO: maybe put this slot last?
        // Slot 3
        address collateral;
// TODO: cgd ?
        uint96 creditIssueRate;

        // Slot 4
        address beneficiary;
// we can put the miner key here?  Seems to be a common thing desired...
        uint24 key;
        uint72 unused3;
// TODO: may add the Reserved Data here
    }

    struct RewardSummary {
        // The gross rewards earned by the Miner at the time of Ending the Miner
        uint80 rewards;
// TODO: naming:
// Why not call all premiums the amount "Exiled" since all premiums are exiled?
// For example, geniusExiled, rewardsExiled, etc.
// TODO: question:
// does the Premium Genius contain the LEM Claimed?  I believe so...
//      From my research so far, NO IT DOES NOT INCLUDE IT.  Luckily, when End
//      Mining, the `MiningEndResults` data structure contains the RS Premium.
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

// TODO -- what is the point of the temp? Is it only for testing?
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

// TODO: yea this one will be nice if we don't want to round up :)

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

// TODO: but does this protect itself against overflows? :(
/// @dev Returns `max(0, x - y)`.
function zeroFloorSub(uint256 x, uint256 y) pure returns (uint256 z) {
    /// @solidity memory-safe-assembly
    assembly {
        z := mul(gt(x, y), sub(x, y))
    }
}

// TODO: Solady also has some cool assembly language for 'ceil' functions =X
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
// TODO: assembly.  May as well.
// TODO: show that overflow is not possible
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
// TODO: gas optimization
// doing (--promiseDays) is faster ... we just gotta make sure we're not
// modifying the promiseDays value that is used AFTER this function call =X
// I think we would be..........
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

// TODO: Share Precision is 18.  Does that effect this calculation?  Check! :(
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
// TODO: is it better on gas / contract size to have memory rewardSummary?
function endMinerPremium(
// TODO: wait, this is massive... with lots of 256-bit values... if that's the case, then
// this should be packed?  OR: should none of these be packed?  I feel that we may not want to pack these
// values at all because these are NOT external functions.
    LibGenius.MinerEndResults calldata miner,
// TODO: if PackedEndMinerPremium is not part of LibGenius, then technically this is "closed source";
// we should consider also adding LibGenius.PackedEndMinerPremium ...
    PackedEndMinerPremium memory packed
//    LibGenius.RewardSummary memory rewardSummary
// TODO: maybe it's not possible to have the parameter and return the same variable? =X
) pure returns(LibGenius.RewardSummary memory rewardSummary) {

// TODO: gas optimization: pass LibGenius.RewardSummary as memory as we can just modify it
// directly; there will be no need to copy values.
    rewardSummary.rewards = packed.grossRewards;

// TODO: double check all of this math with the Misc. Genius Math Proofs:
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
// TODO: need a comment to prove that Overflow is not possible
                multiplier(packed.premiumLevel, miner.data.premiumStart, true)
                    * miner.data.promiseDays * PHI_NPOW_1 * packed.grossRewards
                    / miner.servedDays
                    / PHI_PRECISION
// TODO: prove that this calculation is correct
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
        // TODO: is this the proper way to exit the function when we have the
        // return variable declared already in memory? =X
        return rewardSummary;
    }

    // Else: the miner is possibly late.  Let's see!
    unchecked {
// TODO: gas optimization:
// a lot of these checks may be redundant; however, if it costs less gas to be redundant rather than
// store / pass these values into memory, then be redundant! :)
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
// TODO: verify the math!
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

// TODO: gas optimization:
// this will loop as many as 49 times (4444/90) -- is that healthy for 'while' gas? =X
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

// TODO: this is experimental.  Discuss this before implementation.
// TODO: ^-- implement that for anywhere that needs the use the Miner's Premium Start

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
// TODO: research:
// May want to use PHI_POW_2 instead of PHI_10
// https://docs.google.com/spreadsheets/d/1Ox_J7el5XjZd4WVbOSBgXxeNjd0eqRcGJo6u5hXco_o/edit?usp=sharing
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
// TODO: this may be a better way to pack parameters
// Yea, let's keep the struct here because it is only used for the function below...

// TODO: gas optimization
// It's likely MUCH better on gas to simply pass the Miner data struct!
struct PackedLemClaimAmount {
// TODO: ^-- LEM = RS Premium
    uint64 genius;
    uint24 startDay;
    uint16 promiseDays;
// TODO: gas optimization: set as uint8 ?  will that be faster? only do if better gas ;x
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
// TODO: discuss
// For any RS Premium (ERA and non-ERA), the PHI_NPOW_4 portion of the Miner's
// Genius should be redistributed immediately.
    unchecked {
        premium = genius * PHI_NPOW_4 / PHI_PRECISION;
    }

// TODO: test case
// Is it possible that we overflow when a Miner of 1 Genito:
//  - Has an RS Premium paid out
//  - AND: ends normally OR is force-ably shutdown ?
    if (premium == 0) {
        premium = 1;
    }
}

// TODO: maybe it's inappropriate to pack these considering this is NOT an external function...
// abi.encodePacked may also help, too :)
function rsPremium(PackedLemClaimAmount memory miner) pure returns(uint256) {
// TODO: WAIT! are we still even using this functionality?
//      YES!!!!  The Miners contract is using this.  Very valuable.  But probably no need to pack
//               the parameters since this is not an external function...

// TODO: this could be an external view (pure?) for the UI to figure out this shiz...
    if (miner.rsPremiumDay == 0) {
        return 0;
    }

    unchecked {
        uint256 firstLateDay = miner.startDay + miner.promiseDays + 7;
        // NOTE: the minimum daily fee is 1 Genito
        uint256 lemClaimDailyFee = _min(
            miner.genius,
            _ceiling(
// TODO: verify that at least 1 Genito is charged for a Premium even with the
// smallest amount of Genius held by the Miner (1 Genito).
// TODO: gas optimization -- use mulDiv
                miner.genius * (miner.policy ? PHI_POW_2 : PHI) / 700,
//                miner.genius * (miner.policy ? PHI_POW_2 : PHI) / 7 / 100,
                PHI_PRECISION
            ) / PHI_PRECISION
        );

// TODO: implement a MAXIMUM RS Premium.  Original suggestions in V2 specs suggest
// 14.5% (PHI^-4) of the Principal, but we may be able to squeeze 23.6% of the
// principal, max :D
        return _min(
            miner.genius,
            (
// TODO: gas optimization: do what you have to do to use '>' with the equation
// below...
// TODO: gas optimization -- use solady's assembly function to subtract but not go below 0
                miner.rsPremiumDay >= firstLateDay
                    ? miner.rsPremiumDay - firstLateDay
                    : 0
            ) * lemClaimDailyFee
        );
    }
}

// TODO: rename everything ReserveSupply and reserveSupply -> EntireSupply
function calculateReserveSupply(IGeniusPublic.SupplyAccounting memory s)
    pure returns(uint88 reserve)
{
    unchecked {
        reserve = uint88(s.normal + s.mining + s.exiled);
    }
// TODO: is this faster to use named return variable?  or not?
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
// TODO: gas optimization
// Is it better on the end user's gas that the contracts use this function?
// Or is it better for contracts to calculate this themselves?  Probably the
// latter...
    unchecked {
        day = startDay + promiseDays;
// TODO: gas optimization
// Is it better on gas to do the bitwise check?  Or just check if `eraStart` is
// non-zero? :)
//            if (miner.data.state & MINER_STATE_ERA != 0) {

        if (eraStart != 0) {
// TODO: discuss
// Verdict may be 14 days, and on the 15th day ANYONE can shut the miner down...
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
// TODO: gas optimization
// If this calculation is the same as the assembly function to subtract until a
// floor of zero, then replace this with that assembly function :)  But then
// again, I believe that function implements the overflow check...?  And we do
// not want to do an overflow check.
                    _min(
//                        4444 * PHI_PRECISION,
                        PHI_PRECISION_4444,
                        _ceiling(
// TODO: gas optimization
// When we are adding constants, replace them with another constant.
//                            commitment * (PHI_PRECISION + PHI_NPOW_3),
                            commitment * PHI_PRECISION_PLUS_PHI_NPOW_3,
                            PHI_PRECISION
                        )
                        - PHI_PRECISION
                    )
                )
                / 1456
            )
// TODO: gas optimization
// Is it less gas to use a constant instead of 10**18 ?  Or does the solidity
// compiler treat 10**18 as a constant?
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

/**
 * @dev Pack inflation data from uint192
 */
function packInflationData(uint32 lastInflationDay, uint32 nextInflationDay, uint128 inflationMultiplier) 
    pure returns (uint192) 
{
    return uint192(
        (uint256(inflationMultiplier) << 64) |
        (uint256(nextInflationDay) << 32) |
        uint256(lastInflationDay)
    );
}

/**
 * @dev Unpack inflation data from uint192
 */
function unpackInflationData(uint192 inflationData) 
    pure returns (uint32 lastInflationDay, uint32 nextInflationDay, uint128 inflationMultiplier) 
{
    lastInflationDay = uint32(uint64(inflationData));
    nextInflationDay = uint32(uint64(inflationData >> 32));
    inflationMultiplier = uint128(inflationData >> 64);
}

struct SummarizeDayState {
    uint256 localGeniusDay;
    uint256 cgd;
    uint256 newInflation;
    uint256 shareRateInc;
    uint256 i;
}
