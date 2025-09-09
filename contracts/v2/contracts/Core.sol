// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "./LibGenius.sol";

// TODO: remove this AND ALL CODE WRAPPED WITH IT before deploy
bool constant DEVELOPMENT_MODE = true;

/*******************************************************************************
 *
 * Genius Core -- inherited by all Genius contracts
 *
 * A "Private Library" for all Genius functionality shared between almost
 * all contracts.  None of this information is to reside in LibGenius.sol, which
 * is meant to be public information for community developers.  Therefore,
 * functionality that will not be exposed to the community--such as Exodus,
 * cross-contract-call structures and functions (for privileged access only),
 * deployment-specific items, etc.--will only exist in this document.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE ERRORS SPECIFIC TO THIS CONTRACT
 *
 * Only put errors here if there is a reason to not show these errors to the
 * public, such as Migration errors or errors that specifically refer to Genius
 * "version 1" or "version 2".  Genius v1 errors will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

// Calendar Summary Calculations may only have `period` 1, 10, 100, and 1,000
error DevInvalidPeriod(uint256 period);

// Certain storage arrays disallow the developer from allowing the end user to
// access or modify the 0th element, as a way to prevent higher gas costs for
// unlucky users.
error EFirstIndexProhibited();

/*******************************************************************************
 *
 * PRIVATE INTERFACES SPECIFIC TO THIS CONTRACT
 *
 * Only put interfaces here if there's a reason to not show the interface data,
 * such as Exodus-specific functions, Genius v1 functionality, and cross-contract
 * (or internal-use-only) calls.
 *
 ******************************************************************************/

interface IAuctionsAccess is IAuctionsPublic {}

interface ICalendarAccess is ICalendarPublic {
    // Required for Auctions and Genius
    function increaseRevenue(uint256 rev) external;

    // Required for Genius
    function forcedShutdownCleanup(uint256 revenue, LibGenius.MinerStorage calldata miner) external;

    // Required for Miners
    function moveBasicToAdvancedShares(uint256 _amount) external;
    function incAdvSharesNext(uint256 _amount) external;
    function incBasicSharesNext(uint256 _amount) external;
    function newMiner(
        address owner,
        uint256 rewardShares,
        LibGenius.ShareSummary memory ss,
        bool mintNft
    ) external returns(CalendarResults memory);

    function decPopulation(uint256 shares) external;

    // Required for Rewards
    function endMining(
        PackedCalendarEndMining calldata packed,
        LibGenius.MinerEndResults calldata miner
    ) external returns(LibGenius.RewardSummary memory);

// TODO: pack parameters
    function eraMiningRewards(
        address beneficiary,
        uint256 start,
        uint256 last,
        uint256 mintNft
    ) external returns(RewardsDist memory dist);

    function forceShutdownRewards(
        LibGenius.MinerStorage memory miner,
        address caller,
        bool mintNft
    ) external returns (uint256 rewards);

    function forceShutdownDecPopulation(LibGenius.MinerStorage calldata miner)
        external;

    function summarizeAllPeriods(address _beneficiary, bool _mintNft) external;

    // Required for the NFT Controller
    function shareWeight(uint256 shares) external returns(uint256 weight);

    function makeGeniusSummary(
        LibGenius.PackedCalendarSummarize calldata packed
    ) external returns(uint256 rewards);

// TODO -- review if this should be here
    function getCurrentGeniusDay() external view returns (uint256);
}

interface ICollateralAuctionsAccess is ICollateralAuctionsPublic {}

interface IVaultAccess is IVaultPublic {

    // Required for Collateral Auction
// TODO: this will be deprecated
    function existingCollaterals(address token) external view returns(bool);

    // Required for Miners contract
//        // credit information
//    struct MinerCreditStorage {
//        address collateral;
//        uint96 creditIssueRate;
//    }

    function exodusAddMiner(
        address owner,
        uint256 minerKey,
        uint256 genius,
        LibGenius.MinerCredit calldata credit
    ) external;

    function minerTransferCredit(
        address receiver,
        uint256 nextKey,
        address owner,
        uint256 key
    ) external;

    function minerCredit(address owner, uint256 minerKey)
        external view returns(LibGenius.MinerCredit memory);

    function minerCollateralAuction(address token) external view returns(uint256 p);

    // Required for Genius
    function clearGeniusCredit(PackedClearGeniusCredit calldata param)
        external returns(uint256 netGeniusCredit);

    function releaseSharesRedeem(
        address minerOwner,
        uint256 minerKey,
        address beneficiary,
        uint256 rsPremium,
        uint256 premiumDays
    ) external returns(uint256 settledGenius);

    // Required for Rewards
//    function releaseShares() external;

// TODO -- I'm not sure where settleClear and PackedVaultSettleClear came from and it it is an error from Github during merge
/// Originally, it had more of a python naming convention
    // For Credit Miners, Forced Shutdown will need to Settle and Clear the
    // remaining Genius Credit.
    function settleClear(PackedVaultSettleClear memory param) external;
}

interface IGenftAccess is IGenftPublic {
// TODO: remove
// Only if this is deprecated...is it?
    // Genius Version 1 NFT Edition support
    function mint(address _to, uint256 _amount, uint256 _rand1, uint256 _rand2)
        external returns(uint256, uint8, uint8);

    // Genius Version 2
    function mint(address _to, uint256 _rand1, uint256 _rand2)
        external returns(uint256);
    function burn(address _account, uint256 _id, uint256 _amount) external;

    function burnBatch(
        address account,
        uint256[] calldata ids,
        uint256[] calldata amounts
    ) external;
}

interface IGenftController {
    struct Edition {
        address editionAddress;
        uint56 id;
        uint40 startTime;
    }

    function currentEdition() external view
        returns (IGenftController.Edition memory);

    // upgraded call
    function currentEditionAddress() external view returns (address);
}

interface IGeniusAccess is IGeniusPublic {
    // Required for Auctions
    function batch(
        IGeniusAccess.AccountingEntry[] calldata journal,
        IGeniusAccess.TransferEvent[] calldata txs
    ) external;

    // Privileged Access for Calendar
    function mintSummaryReward(address _to, uint256 _amount) external;
    function exiledAndReserveSupply()
        external view returns(uint88 exiledSupply, uint88 reserveSupply);
    function updateSupplyBySummary(
        address beneficiary,
        uint256 period,
        CalendarResults memory results
    ) external;

    // Required for Miners contract
    function exile(address owner, uint256 _amount) external;
    function mintShareToken(uint256 amount) external;
    function transferToTreasury(address _from, uint256 _amount) external;

    // Required for Rewards
    function eraPayout(address beneficiary, RewardsDist calldata dist) external;

    function handleAuctionDistribution(
        address owner,
        uint256 ownerAmount,
        uint256 treasuryAmount,
        uint256 revenueAmount,
        uint256 exileAmount,
        address newBidder,
        uint256 newBidAmount,
        address priorBidder,
        uint256 refundAmount,
        uint256 feeAmount
    ) external;

    function eePayout(
        address minerOwner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external;

    function nePayout(
        address minerOwner,
        uint16 benevolence,
        uint80 rewards,
        LibGenius.MinerEndResults calldata miner
    ) external;

    function lePayout(
        address minerOwner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external;

    function neCreditPayout(
        address minerOwner,
        uint16 benevolence,
        uint80 rewards,
        LibGenius.MinerEndResults calldata miner
    ) external;

    function leCreditPayout(
        address minerOwner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external;

//    function releaseShares(address beneficiary, uint256 premium, address token)
    function releaseSharesAccounting(
        address minerOwner,
        uint256 minerKey,
        uint256 minerGenius,
        address beneficiary,
        uint256 rsPremium,
        uint256 premiumDays,
        bool credit
    ) external returns(uint256 settledGenius);

    function miningToExiled(uint256 value) external;

    function distributeFsReward(
        address caller,
        bool callerIsOwner,
        uint256 premium,
        uint256 outstandingCredit,
        LibGenius.MinerStorage calldata miner
    ) external returns (uint256 normalSupply);

    function forceShutdownNoPremium(LibGenius.MinerStorage calldata miner)
        external returns(uint256 normalSupply);

    // Required for the Vault
// TODO: WAIT! Does the Vault even need to call 'burn'?  Surely the Vault will
// ultimately need a function to perform many other operations... and one of them CAN be 'burn'...
    function burn(address account, uint256 value) external;
// TODO: gas optimization: do we pack these? ;x  does that help for gas? ;x
    function vaultRelease(address receiver, uint256 amount, uint256 premium)
        external;

    function proofOfBenevolence(
        uint256 tokenAmount,
        address callbackContract,
        uint256 params,
        bool mintNft
    ) external;
}

interface IRewards {
    function endMining(uint256 minerKey, bool benevolence, bool mintNft)
        external;
}

interface IGiftAccess is IGiftPublic {
    // Permissible use by Miners
    function redeem(PackedGiftRedeem calldata packed)
        external returns(uint88 genius);
}

struct PackedAuctionOfferMiner {
    // Slot 1
    address owner;
    uint24 key;
    uint72 permitExpiration;
    // Slot 2
    address token;
}

// Non-public interface functions specifically implemented by IMinersAccess
interface ITrustManagerAccess is ITrustManagerPublic {
    function assignmentLock(LibGenius.MinerOwnerKey calldata param) external;

    function setTrustees(
        LibGenius.MinerStorage memory miner,
        LibGenius.PackedAbilitySetTrust calldata param
    ) external;

    function auctionMiningTransfer(
        LibGenius.MinerOwnerKey calldata _param,
        address _receiver
    ) external returns(uint24 nextMinerKey);

    function newMiner(
        LibGenius.PackedAbilitySetTrust calldata _param,
        LibGenius.MinerStorage memory _miner
    ) external returns(uint256 minerKey);

    function removeMiner(LibGenius.MinerOwnerKey calldata param) external;
}

interface IMinersAccess is IMinersPublic {
    // Required for (Collateral) Auction
    function auctionOfferMiner(PackedAuctionOfferMiner calldata param)
        external returns(uint256 firstBid);
//    function auctionOfferMiner(address owner, uint256 key, address collateral)
//        external returns(uint256 firstBid);

    function auctionCancel(address owner, uint256 key) external;
    function auctionMiningTransfer(
                address owner, 
                uint256 key, 
                address receiver, 
                uint256 ownerAmount,
                uint256 treasuryAmount,
                uint256 revenueAmount,
                uint256 exileAmount
            )
        external returns(uint24 nextMinerKey);

    // Required for NFT Controller contract
// TODO: discuss: we may not need this at all... if v2 can successfully work with RRC / Editions / Etc :(
    function delegateBurnGenft(address _account, uint256 _genftId) external;

    function extendMiner(LibGenius.PackedAbilityExtendMiner calldata param)
        external returns(
            LibGenius.MinerStorage memory miner,
            uint256 originalPromise
        );

    function cancelMiner(LibGenius.MinerOwnerKey calldata packed)
        external returns(LibGenius.MinerStorage memory miner);

    function upgradeToAdvanced(LibGenius.MinerOwnerKey calldata packed)
        external returns(LibGenius.MinerStorage memory miner);

    function setComment(LibGenius.MinerOwnerKey calldata packed) external;

    function setTrustee(LibGenius.PackedAbilitySetTrust calldata param)
        external;

    function setGuaranteed(LibGenius.MinerOwnerKey calldata param)
        external returns(LibGenius.MinerStorage memory miner);

    // Required for the Calendar contract
    function calendarSummarize(uint256 increase) external;
    function activatePendingShares() external;
    function increaseShareRate(uint64 increase) external;

    // Required for Vault contract

    // Required for Rewards
    function endMiningData(address owner, uint256 minerKey)
        external returns(LibGenius.MinerEndResults memory miner);
//    function releaseShares(PackedMinersReleaseShares calldata packed)
//        external returns(LibGenius.MinerStorage memory miner);

    function eraData(address caller, address owner, uint256 key)
        external returns(MinerEraResults memory miner);

    function releaseSharesData(LibGenius.PackedRewardsReleaseShares calldata packed)
        external returns(LibGenius.MinerStorage memory miner);

    function forceShutdownData(
        address _owner,
        uint256 _key,
        bool _mintNft
    ) external returns(
        LibGenius.MinerStorage memory miner,
        uint256 rsFee,
        uint256 rewards
    );

    function ownerCappedDistGenius(
        uint256 amount, 
        address owner, 
        uint256 minerKey
    ) external returns (OwnerCappedDistGenius memory dist);

//    function getMiners(address owner, uint256 offset, uint256 length)
//        external view returns(LibGenius.MinerStorage[] memory);

//    function activeGetMiner(PackedMinersActiveGetMiner calldata packed)
//        external view returns(LibGenius.MinerStorage memory miner);
}

interface INftControllerAccess is INftControllerPublic {
    // Necessary for many contracts -- Privileged functions
    function burnGenft(address account, uint256 id) external;
    function burnGenftBatch(
        address account,
        uint256[] calldata ids,
        uint256[] calldata amounts
    ) external;

    function mintNft(PackedMintNft calldata _packed) external returns(uint256);

    function gasRebateLatestEdition(
        address _account,
        uint256[] calldata _deadClaims
    ) external;

    function gasRebatePriorEdition(
        address _account,
        uint256[] calldata _deadClaims
    ) external;

//    // Required by Inactive Shares contract
//    // Required by Miners contract
//    function burnGenft(address _owner, uint256 _genftId) external;
}

/*******************************************************************************
 *
 * PRIVATE CONSTANTS SPECIFIC TO THIS CONTRACT
 *
 * Only put constants here if there's a reason to not show the constant data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

/*******************************************************************************
 *
 *
 * STORAGE DATA BITS (FLAGS)
 *
 *
 ******************************************************************************/

/**
 * @dev Collateral Vault Storage - Flags.
 */
// TODO: consider moving EXISTS and ACTIVE to LibGenius so everyone knows and
// can use these flags.
uint8 constant VAULT_EXISTS = 0x1;
uint8 constant VAULT_ACTIVE = 0x3;
uint8 constant VAULT_MASK_FLAGS = 0x3;
uint8 constant VAULT_REFUND_OVERAGE = 0xfc;

/**
 * @dev Genius Shares (No-need to be Public)
 */
// TODO: consider moving to LibGenius so everyone knows this initial amount :)
uint256 constant INITIAL_SHARE_RATE = 2618033988749;
uint256 constant INITIAL_SHARE_RATE_POW_2 = 2618033988749 ** 2;

/**
 * @dev NFT Controller {mintNft} modes to communicate which Miner weight to use
 * to skew the probability of minting a Genius NFT.
 */
// TODO: consider changing these to uint8 so that lots of bit packing doesn't have to be done.....
uint8 constant MODE_PRECALC = 0;
uint8 constant MODE_GENIUS = 1;
uint8 constant MODE_SHARES = 2;

/*******************************************************************************
 *
 *
 * GENERIC VALUE CONSTANTS (multipurpose)
 *
 *
 ******************************************************************************/

// Default permit deadlines
// TODO: the permit deadlines should NOT be constant!  Instead, automatically
// calculate a deadline.  The gas is cheap, and the security will be worth it!
uint256 constant DEADLINE
    = 0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

// TODO: at the end of dev, if any of these items are NOT shared between contracts,
// then move them to be located only in the contract that needs them.

// For the Miner's Account and (Collateral) Auctions
uint256 constant MAX_MINER_KEY = type(uint24).max;

// SUMMARY_REWARD = 10_000 GENI
// NOTE: the 100-day summary reward will be 100_000 GENI, and
// the 1,000-day summary reward will be 1_000_000 GENI!
uint256 constant SUMMARY_REWARD_1_DAY = 10000000000000;
uint256 constant SUMMARY_REWARD_10_DAYS = SUMMARY_REWARD_1_DAY;
uint256 constant SUMMARY_REWARD_100_DAYS = 10 * SUMMARY_REWARD_1_DAY;
uint256 constant SUMMARY_REWARD_1000_DAYS = 100 * SUMMARY_REWARD_1_DAY;

/**
 * @dev constants from Royalty Rewards
 */
uint256 constant MAX_ISSUED_GENITOS = 2**254 - 1;
// TODO -- find replacement in LibGenius or move this there


/*******************************************************************************
 *
 *
 * PACKED MEMORY STRUCTURES (For Function Parameters and Returns)
 *
 *
 ******************************************************************************/

/**
 * @dev Extra Revenue Distribution Models.  All of these models must be applied
 * to the Miner's rewards and the Miner's Genius (or Credit).  Genius Credit, or
 * any Collateral that could result from its settlement or clearance, will still
 * follows the CV rules:
 *
 *      - Advanced Miners cannot earn Genius Credit
 *      - Genius Credit may never enter the Genius or Mining Supply
 *      - Genius Credit will remain in the CV instead of being burned or exiled
 *      - The Treasury may never earn Genius Credit.
 *
 * Note: when a supply is being distributed from a Genius Miner's holdings, it
 * is important to be aware of where the Miner's supply is located.  It will be
 * either in the Mining Supply or the Exiled Supply, and tokens distributed for
 * exile may mean that the tokens *remain* in exile.  Check the Supply Account
 * documentation for more info.
 *
 * For the Genius token, the Extra Revenue is accounted for in the Calendar;
 * however, to abide by the Cross-Contract-Call (CCC) Policies, this location
 * may be changed in the future without this comment block being updated.
 *
 *      61.8% (PHI_NPOW_1) -- Extra Revenue for the Genius economy (Exiled)
 *      23.6% (PHI_NPOW_3) -- Exiled or remains in Exile
 *      14.5% (PHI_NPOW_4) -- Treasury (Genius Supply)
 *
 * For Genius Credit, no structure is necessary because the entire amount will
 * remain in the Collateral Vault.
 *
 * Furthermore, for all calculation remainders, which are likely only a few of
 * the smallest units of GENI, the priority will be to give these amounts to the
 * following accounts, respectively:
 *
 *      1. Extra Revenue to Advanced Miners
 *      2. Genius Credit (as Collateral) to the Vault
 */
struct ExtraRevenueDist {
    uint256 revenue;
    uint256 exile;
    uint256 treasury;
}

// TODO: Consider pre-pending 'core' to these names
// Same with lib Genius: consider pre-pending "lib".

function _extraRevenueDist(uint256 amount)
    pure returns(ExtraRevenueDist memory dist)
{
// TODO: gas optimization
// When the 'returns' is already allocated for memory, it may be better on gas
// to set the variable using the '.' accessor instead of assigning to the struct
// itself.
//    dist = ExtraRevenueDist({
//        revenue: amount - (PHI_NPOW_3 + PHI_NPOW_4) / PHI_PRECISION,
//        exile: amount * PHI_NPOW_3 / PHI_PRECISION,
//        treasury: amount * PHI_NPOW_4 / PHI_PRECISION
//    });

// TODO: do not use `mulDiv` -- it is significantly slower than unchecked
// multiply-then-divide operations.  Same with the other Distribution functions.
    dist.treasury = mulDiv(amount, PHI_NPOW_4, PHI_PRECISION);
    dist.exile = mulDiv(amount, PHI_NPOW_3, PHI_PRECISION);
    unchecked {
        dist.revenue = amount - dist.treasury - dist.exile;
    }
}

// TODO: consider renaming this to ActiveDist -- a distribution for Active Rewards.

/**
 * @dev Reward Distribution for Miners that directly receive an active reward
 * when calling Genius functions.  Use this for items that ultimately caused
 * Genius to be Exiled indefinitely, such as functions where the Miner possibly
 * help onto Genius Shares beyond its commitment period.  These "inactive"
 * Shares still technically collect rewards; however, those rewards end up
 * remaining in the Exiled Supply forever!
 *
 * The revenue distribution is as follows:
 *      61.8% (PHI_NPOW_1) -- to the function caller
 *      38.1% (PHI_NPOW_2) -- will be redistributed using the same means used
 *          within {_extraRevenueDist}.
 *          -> 61.8% extra revenue -- 23.6% (PHI_NPOW_3) of the entire amount
 *          -> 23.6% exiled forever -- 9% (PHI_NPOW_5) of the entire amount
 *          -> 14.5% to the Genius Treasury -- 5.6% (PHI_NPOW_6) of the amount
 *
 * Functions that give rewards and can use this method of distribution:
 *      Release Shares
 *      Forced Shutdown
 */
struct RewardsDist {
    uint256 reward;
    uint256 revenue;
    uint256 exile;
    uint256 treasury;
}

/**
 * @dev Splits the `amount` into the Rewards Distribution
 * @param amount of Genius
 * @return dist RewardsDist distribution
 */
function _rewardsDist(uint256 amount) pure returns(RewardsDist memory dist) {
    dist.treasury = mulDiv(amount, PHI_NPOW_6, PHI_PRECISION);
    dist.exile = mulDiv(amount, PHI_NPOW_5, PHI_PRECISION);
    dist.revenue = mulDiv(amount, PHI_NPOW_3, PHI_PRECISION);
    unchecked {
        dist.reward = amount - dist.treasury - dist.exile - dist.revenue;
    }
}

/**
 * @dev Owner-Capped Distribution Models
 *
 * For the Genius token, the distribution is:
 *      38.1% (PHI_NPOW_2) -- to the Owner (Genius Supply)
 *      38.1% (PHI_NPOW_2) -- Exiled or remains in Exile
 *      14.5% (PHI_NPOW_4) -- Treasury (Genius Supply)
 *       9.0% (PHI_NPOW_5) -- Extra Revenue for the Genius economy (Exiled)
 */
struct OwnerCappedDistGenius {
    uint256 owner;
    uint256 exile;
    uint256 treasury;
    uint256 revenue;
}

// NOTE: implemented within Auctions

/**
 * @dev Owner-Capped Distribution Model for Genius Credit
 *
 * Default Tier -- should any GENFTs even be required? o.O
 * 3?
 * 5? (anything +1 more than what 1 pack yields -- perhaps the NFT controller should receive the pack size from the new Editions NFT?)
 *
 * ...maybe just 1 GENFT so the user doesn't have to wait 24 hours MWA HAHAHAHA...
 * ...that way, the Collateral Auction winning is promoted for longer? ;x
 * ...in a "recently ended and pending claim" area? ;x
 *
 *      38.1% (PHI_NPOW_2) -- to the Owner (Transfer from the contract)
 *      61.8% (PHI_NPOW_1) -- transfer to the Collateral Vault
 *
 * Next Tier (21 GENFTs required)
 *
 *      61.8% (PHI_NPOW_1) -- to the Owner
 *      38.1% (PHI_NPOW_2) -- to the CV
 *
 * Next Tier (55 GENFTs required!)
 *
 *      76.4% (PHI_NPOW_2 * 2) -- to the Owner
 *      23.6% (PHI_NPOW_3) -- transfer to (or remains in) the Vault
 *
 * FINAL TIER (144 GENFTs required!)
 *      85.4% (PHI_NPOW_2 * 2 + PHI_NPOW_5) -- to the Owner
 *      14.5% (PHI_NPOW_4) -- for the Vault ;x <3
 *
 * NOTE: do the calculation for the 'fee' to the CV first.  The remainder will
 * go to the other account ;D
 *
 */
struct OwnerCappedDistCredit {
    uint256 owner;
    uint256 vault;
}

/**
 * @dev Owner Rewards Distribution Model.  Since Rewards are always in the form
 * of Genius token, we are not concerned with the handling of Genius Credit for
 * this distribution model.
 *
 *      61.8% (PHI_NPOW_1) -- to the Miner's Beneficiary (Genius Supply)
 *      23.6% (PHI_NPOW_3) -- Exiled or remains in Exile
 *      14.5% (PHI_NPOW_4) -- Extra Revenue (Exiled), incentivizing Advanced
 *                            Miners who aren't opting for Early Rewards Access.
 */
struct OwnerRewardsDist {
    uint256 beneficiary;
    uint256 exile;
    uint256 revenue;
}
// TODO: ^-- is this even used?  yet?

/**
 * @dev Function Parameters
 */

struct CalendarResults {
    // The actual maximum amount minted is specified in ERC1618 as an amount
    // smaller than 128 bits.  For the calendar summarizations, the maximum
    // per day is 64 bits, and for multiple days, this can be >64 bits.
    // NOTE: for a 1,000-year period, the sum of the minted amounts is <2^83
    uint128 minted;

    // The amount that the share rate increased as a result of summarizing the
    // period(s).  It'll really be smaller than uint64, since this is the max
    // value of `shareRate` itself; however, the actual size of the increase is
    // a value no greater than 64 bits.
    uint64 shareRateInc;

    // The max number of periods (supported) is 1,000 years, or ~365,000 days.
    // were summarized?
    uint32 numPeriods;
    uint32 premiumLevel;
}

struct PackedCalendarEndMining {
    address msgSender;
    uint24 lastDayServed;
    // the current Genius day
    uint24 cgd;
// TODO: consider changing to uint8 (better on gas? when checking != 0 / == 0 ?)
    bool mintNft;
    uint40 unused;
// TODO: probably need 'benevolence' into the Calendars thingy...
//    bool benevolence;
//    uint32 reserved;
}

struct PackedClearGeniusCredit {
    // slot 1
    address owner;
    // actual size is 24 bit; but standard solidity type size 32 is used
    uint24 minerKey;
    uint8 benevolence;
// TODO: suggestion for naming: this could be less ambiguous by calling this
// `credit` instead of `genius`.
    uint64 genius;

    // slot 2
// TODO: isn't it possible that beneficiary is ALWAYS the owner?  Maybe not...
// inspect existing contracts that call Clear Genius Credit...
// <reply> No because the beneficiary can also be no one, like in the instance
// where a Miner is forced to shutdown.
    address beneficiary;
    // When benevolence is set, `normalSupply` allows the Clear Genius function
    // to determine if Genius AI is in Phase 3.  When we are NOT in Phase 3, the
    // Genius AI is better off making the choice to turn a "benevolence" into a
    // situation where the entire Genius credit returned goes to the NFT Royalty
    // Receiver.  Btw, when collateral *IS* remaining, chances are greater that
    // the Genius AI ecosystem *IS* in Phase 3...
    uint88 normalSupply;
    uint8 unused;

    // Slot 3
    // Actual size for `startDay` is 24, but we'll use the type 256 standard :)
    uint256 startDay;
}

// Packed version to call the Vault's {settleClear}
struct PackedVaultSettleClear {
    // Slot 1 -- Clear
    address owner;
    uint32 minerKey;
    uint64 netGenius;

    // Slot 2 -- Settle
    uint256 startDay;
}

struct PackedMintNft {
    // Slot 1
    address recipient;
    uint96 chances;

    // Slot 2

    // MODE_PRECALC
    // Mode = 0 when the weight was pre-calculated by the function caller.
    //      , This value will only be supplied if the Miner's contract is
    //      , able to calculate the weight without doing a CCC.
    //
    //      About Mode 0: this costs the user more for the transaction to {mintNft}.
    //
    // MODE_GENIUS
    // Mode = 1 means the caller is requesting the contract to calculate the
    //      , ultimate resulting weight by using the `weight` value as the
    //      , Miner's Genius amount.
    //
    //      About Mode 1: this is a good mode to use when the principal amount is the
    //          important factor.  Use Mode 2 when "the amount of time the miner has
    //          been in the ecosystem" is important, like a loyalty program.
    //
    //      Furthermore, this mode is better on gas because the user can decide when
    //          they want to claim the NFT (to see if they won) in the future.  In
    //          other words, the end user can wait until gas costs are cheap :)
    //
    // MODE_SHARES
    // Mode = 2 means the caller requests this contract to calculate the
    //      , ultimate resulting weight by using the `weight` value as the
    //      , Miner's amount of Shares.
    //
    //      About Mode 2: this is a good mode to use when the principal amount is the
    //          important factor.  Use Mode 2 when "the amount of time the miner has
    //          been in the ecosystem" is important, like a loyalty program.
    //
    //      Furthermore, this mode is better on gas because of the same reasoning
    //          mentioned in Mode 1.
    //
    uint8 mode;

    // The weight is the number of principal or shares; however, when Mode is 0,
    // the weight becomes the pre-calculated weight (uint32).
// TODO: POTENTIAL OVERFLOW
// NOTE: doesn't weight need to be 96 since the Share amount can be set to weight?
// Weight will ultimately be "crunched down" to a 32 bit number.
    uint88 weight;
    uint40 salt;
// TODO: REMAINING DATA SPACE
// Remove this if it is not used when deploy time comes:
//    uint120 unused;
}

// NOTE: Due to the MINER_MAX_GENIUS constraint, the maximum bit size of the
// GIFT shares will be determined by it.  Based on a maximum of 4.444 Billion
// Genius, the max bit size is:
//
// 4.444 * 10^9 (Billion) * GENIUS_PRECISION * SHARE_PRECISION
//      / INITIAL_SHARE_RATE = ~80.5 bits
//
// Therefore, we will pack the entire range of this value into a uint96 since
// that's also the nearest amount that'll fill up the remainder of the 1 slot
// target struct size.
struct PackedGiftRedeem {
    // slot 1
    address owner;
    uint96 amount;
    // slot 2
    uint256 shareRate;
}

// Used for paying Genius and the Miner's Collateral
struct PackedGeniusPayout {
    uint64 genius;
    uint64 premiumGenius;
    uint64 netGenius;

    uint80 grossRewards;
    uint80 premiumRewards;
//    uint80
}

struct PackedMinersActiveGetMiner {
    address owner;
    uint96 minerKey;
    address activeOwner;
    uint96 activeKey;
}

/*******************************************************************************
 *
 *
 * Cross-Contract Call Memory Structures
 *
 *
 ******************************************************************************/

//struct AuctionsMiner {
//    promiseDays;
//    //
//    state;
//}

//struct CollateralAuctionsMiner {
//}

// TODO: rename?
// Kind of a tongue twister...how about EraMiningResults?
// Or EraMinerResults?
struct MinerEraResults {
    // Slot 1
    LibGenius.MinerStorage data;

    // Slot 2: if the rewards must go to a Beneficiary, we need to know
    // that!
    address beneficiary;
// TODO: remove if this continues to be unused
    uint96 unused;
}

/*******************************************************************************
 *
 *
 * ABSTRACT CONTRACT
 *
 *
 ******************************************************************************/

abstract contract GeniusCore is ReentrancyGuard {
    // How about set all Genius Contract addresses through here...?  That sounds nice :)
    constructor() {
        _v2genius = IGeniusAccess(GENIUS_CONTRACT_TOKEN);
// TODO: consider removing Miners since not every contract interracts with it.  Well, does every contract interract with Miners ???
        _v2miners = IMinersAccess(GENIUS_CONTRACT_MINERS);
// TODO: if every contract doesn't use the NFT Controller, consider removing it
        _v2nftController = INftControllerAccess(GENIUS_CONTRACT_NFT_CONTROLLER);
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    IGeniusAccess internal immutable _v2genius;
    IMinersAccess internal immutable _v2miners;
    INftControllerAccess internal immutable _v2nftController;

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

// DEVELOPMENT_MODE
    error MustRemoveDevelopmentMode();

// DEVELOPMENT_MODE
    modifier DEVELOPMENT_ONLY {
        if (DEVELOPMENT_MODE) {
            _;
        }
        else {
            revert MustRemoveDevelopmentMode();
        }
    }

// TODO: is there a way to save gas with this?  perhaps each contract can have
// 'treasury' with cache, and Grantor can just not be grantor: it just costs more
// for the CCC.
    modifier onlyGrantor {
        // TODO -- _v2genius.grantor is no longer implemented
        /// implement _v2genius.grantor() or similar
        if (msg.sender != _v2genius.grantor()) {
            revert EUnauthorized();
        }
        _;
    }

    modifier genftAbility {
        if (msg.sender != GENIUS_CONTRACT_NFT_CONTROLLER) {
            revert EUnauthorized();
        }
        _;
    }

// TODO: consider moving this to contracts that actually use it -- so that other
// contracts do not get the extra bloat.
    /**
     * @dev Checks that the index does not equal zero.  Use this for functions
     * where accessing the 0th ("first") element of an array is prohibited.
     */
    modifier prohibitFirstIndex(uint256 index) {
        if (index == 0) {
// TODO: this should be a Dev[description]() error
            revert EFirstIndexProhibited();
        }
        _;
    }
}
