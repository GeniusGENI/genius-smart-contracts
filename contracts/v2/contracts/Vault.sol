// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
// TODO: do we even want this IERC20 and/or SafeERC20 thing? o.O
//import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
// TODO: note that when working with an ERC20 token, yes we want the permit that
// is below; however, if it's an ERC1618 token, we want ERC1618's permit.  Right?
// or is the ERC1618 permit backwards compatible and we can just use that?
import "@openzeppelin/contracts/token/ERC20/extensions/draft-IERC20Permit.sol";
import {IERC1618} from "./ERC1618/IERC1618.sol";
import "./Core.sol";
import "./WeightedByGenius.sol";
import "./helpers/Console.sol";

/*******************************************************************************
 *
 * Genius Vault - WISH LIST!!!
 *
 * 1. when someone issues credit, they won't issue credit if the rate has changed
 *      greater than their threshold.  (This is done to prevent something similar
 *      to "MEV" -- it's an optional, new call so that people don't spend as much
 *      gas...)
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * Genius Vault
 *
 * Explanation of the purpose of this contract.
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

error ErrorNativeTokenTransfer(address to, uint256 amount);
error ErrorInsufficientDeposit();
// TODO V2: remove this unused thing
error ErrorInvalidRefund();
error RefundNotExpiredYet();
error ErrorNoActiveCollateral();
error ErrorCollateralInvalid();
error ErrorMaxIssuedGenitos();
error ErrorIssuedGenitosInvalid();
error ErrorLastIssuanceInvalid();
error ErrorCollateralAmountInvalid();
error ErrorPromiseDaysInvalid();
error ErrorExistingCollateral();

// private errors for development / testing
error DevNotCreditMiner();

/*******************************************************************************
 *
 * PRIVATE INTERFACES SPECIFIC TO THIS CONTRACT
 *
 * Only put interfaces here if there's a reason to not show the interface data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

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

// Used to convert the Genius price of a collateral, i.e. the amount of Genius
// that will yield (in value) from 1 token of a Vault's collateral.
uint256 constant GENIUS_AND_VAULT_PRECISION = GENIUS_PRECISION * VAULT_PRECISION;

// The minimum rate (in reciprocal form) of the Credit Issue Rate that can be
// pumped by the weight of a Miner in the 0th percentile.  This value is some-
// what arbitrary, but it is important because the decay rate will not be
// allowed to become lower than this amount.  It must be certain that the
// Collateral accepted within this Vault cannot possibly drop under this price.
//
// For example, using the current constant value below, let's say that the
// current Credit Issue Rate is 180,000 units of Ether and the market price of
// Ether is $5,000.  Therefore, with this Credit Issue Rate, 1 GENI Credit can
// be issued with 0.00000000000018 ETH, or @ $5,000 ETH/USD, 0.0000000009 USD.
// So for every 9/10 Billionth of a Dollar of value, 1 Genius Credit is issued.
// Therefore: 9/10 Billionth of a Dollar = 1,000,000,000 Genitos of Credit.
//
// Permissioned Research document located here:
// https://docs.google.com/spreadsheets/d/1ZUs62IU3qN02bMZPmEQl_s__BGzRmMvKyCrk5Ww6WKE/edit?usp=sharing
uint256 constant MIN_PUMPABLE_RATE = 180000;
// This is the maximum rate for Credit Issuance / Collateral Redemption
uint256 constant MAX_ISSUE_RATE = type(uint96).max;
uint256 constant MAX_REDEEM_RATE = type(uint128).max;
uint256 constant PHI_DECAY_SCALE_UP = 10 ** 8;

// TODO: consider giving this a less ambiguous name.  What it really is, is the
// default data size for all user refunds in the system.  Then there are extra
// "overage" bits so that the total of all user refunds can be as large as 94
// bits.
uint256 constant STORAGE_REFUNDS_SIZE = type(uint88).max;
uint256 constant MAX_TOTAL_REFUNDS = 2 ** 94 - 1;
uint256 constant MAX_USER_REFUND = type(uint88).max;

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract Vault is GeniusCore, WeightedByGenius {
// TODO:
// Why we using this? ;x  Research this wrapper...
    using SafeERC20 for IERC20;

    /**
     * @param nativeTokenRate will be the stored value of the initial Issue Rate
     * of Genius Credit for the Native Token.  NOTE THAT THE ONLY TOKENS THAT
     * SHOULD EVER BE ADDED ARE ONES THAT HAVE 18 DIGITS OF PRECISION, or tokens
     * that are wrapped to represent 18 digits of precision.
     *
     * Using excel-style math, the calculation is:
     * Issue Rate
     *      = FLOOR(
     *          USD Price of GENI / USD Price of Native Token
     *              * 10^18,
     *          1
     *      )
     *
     * Example:
     *      - GENI = 0.00001 USDC
     *      - ETH = 2,184.78 USDC
     *
     * Issue Rate = FLOOR(0.00001 / 2184.78 * 10^18, 1)
     *      = 4,577,119,893
     *
     * In solidity, both "USD Price" numbers should use 10^18 precision for
     * atomic units.  For example, the above calculation will be in this format:
     * Issue Rate = 10**18 * 10_000_000_000_000 / 2_184_780_000_000_000_000_000
     *
     * If you want to get the price of the Native token denominated in DAI, for
     * example, you can use the GENI price() functions to calculate this.  But
     * you will need to go to the spreadsheet of misc. math proofs for that :)
     *
     * See Sheet: "Vault Formulas"
     * https://docs.google.com/spreadsheets/d/1Ox_J7el5XjZd4WVbOSBgXxeNjd0eqRcGJo6u5hXco_o/edit?usp=sharing
     */
    constructor(uint256 nativeTokenRate) payable {
        // Set version 1 contracts (if applicable)

        // Set version 2 contracts
//        _v2premium = IPremiumPublic(GENIUS_CONTRACT_PREMIUM);
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);

        // Set initial credit issuance values
        _beginCreditIssuance(address(0), nativeTokenRate);
        _beginCreditIssuance(GENIUS_CONTRACT_TOKEN, GENIUS_PRECISION);

        // NOTE: the OA must call the public version of this, separately, once
        // all Genius contracts have been deployed:
        //
        // TODO: we may not do this... will likely remove support for this.

// MIGRATION TODO:
// We need a way to migrate Genius Credit Miners -- the ones with their collateral set to GENI token.
// For these Miners, make them regular NON-CREDIT miners that have "guaranteed" set.  Yea, they won't
// be able to auction these bad boys... so maybe that's not a great idea... but if there is a way to
// have them force their commitment, then plz do that <3

// TODO: also, perhaps we don't even need to add 'genius' to the existing collaterals since that is
// handled in a special way? ;x

        // Setup the initial vault collateral
// TODO: implement
//        vault.push(address(0));
//        // now set the rate... set it to whatever the constructor says?
    }

    /**
     * @dev Fallback function must be declared as external
     */
    fallback() external payable {}

    /**
     *  @dev  Receive is a variant of fallback that is triggered when msg.data
     *        is empty.
     */
    receive() external payable {}

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
//    IPremiumPublic public immutable _v2premium;
    ICalendarAccess internal immutable _v2calendar;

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

    // V1 Events that may still be used -- the account address is indexed for V2
    // Also for V2, all refund amounts are set to uint88, or whatever the size
    // is for the MAX_USER_REFUND.
    event ExpireRefund(address indexed account, uint88 amount);

    // V2 Events
// TODO: put this into the docs
// TODO: actually USE NewRefund
    event NewRefund(address indexed account, uint88 amount, uint40 expiration);
    event ClaimRefund(address indexed account, uint88 amount);

    // Token Limitations -- the Grantor, DAO, community, etc. will want to know
    // about this so they can act accordingly to create a wrapped token of this
    // collateral that will allow more credit to be issued, resume this token
    // collateral once the credit amount drops, etc.
// TODO: implement collateral pause
    event VaultIssueRateLimit(address token);

// TODO: is it even possible to fix the issue with the Vault Redeem Rate Limit
// being reached? :(  Perhaps to compensate for this, we prevent the rate from
// pumping by automatically sending the excess to the Treasury?  First, we will
// want to see under what conditions this limit is reached...
//
// TODO: RESEARCH
// TODO: IMPLEMENT
    event VaultRedeemRateLimit(address token);
// TODO: implement collateral pause
    event CollateralIssueLimit(address token);

// TODO: update public documentation
    event MiningCreditIssued(
        address indexed powner,
        uint24 minerKey,
        address indexed collateral,
        uint96 amount,
// TODO: we don't need this... we could calculate it instead with the Genius amount issued.
//        uint96 issueReciprocal,
        uint64 geniusCreditIssued
//        uint96 newIssueReciprocal
// TODO: ^-- this currently removed to prevent stack too deep
    );

// TODO: update documentation on this -- it will be renamed from CreditSettlement
// to CollateralRedeemed
    event CollateralRedeemed(
        address indexed collateral,
        address indexed beneficiary,
        uint64 genius,
        uint104 amount,
        // NOTE: the `premium` is purposely missing.  It should only go here if
        // it will be useful for the UI to report what accounts are the most
        // "benevolent" to the ecosystem.
        uint128 newRate
    );

    event MiningCreditClear(
        address indexed powner,
        uint24 minerKey,
        address indexed collateral,
// TODO: naming!  have it be more consistent: `releaseTokens`, `remainsInVault`
// TODO: update public documentation
        uint96 collateralReturned,
        uint96 collateralPremium,
// TODO: discuss: maybe remove this?  it can be here for accounting purposes; however, it's redundant...
// maybe that's fine for the UI...
        uint64 creditCleared,
        // The amount of Genius Credit returned to the Collateral Vault contract
        // and was buend...
// TODO: ^-- (?? was this intended to say 'burned'?  Document it to the correct diction!)
        uint64 creditReturned,
        // The amount of Genius Credit that turned into GENI
        uint64 creditReleased,
        uint64 creditPremium,
// TODO: discuss
// Yeaaaa just don't even give them the applicable redeem rate.  or maybe we should cause people will get
// pissed if we don't >.<
//        uint96 newRedeemRate,
        uint8 benevolence
    );

    event NewRedeemRate(address indexed token, uint128 rate);

// TODO: add to the public documentation
    event CreditPaused();
    event CreditResumed();


    // Events added that are emitted by connected contracts
    event MinerNew(
        address indexed powner,
        uint24 minerKey,
        uint24 startDay,
        uint16 promiseDays,
        uint64 genius,
        uint8 shareFlags,
        uint88 shares
    );

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

//    struct TotalCreditStorage {
//        uint88 issued;
//        uint88 settled;
//        uint40 autoPause;
//        uint40 autoResume;
//    }
//
//    struct MinerCreditStorage {
//        address collateral;
//        uint96 creditIssueRate;
//    }

// 2 slots each :(  shiz was over by only 64 bits :(
// Well, if we are only SETTLING Credit, then technically we do not have to read
// the "issueRate" and "lastIssuance" data, totaling 136 bits.
//    struct CollateralCreditStorage {
//        uint88 issued;
//        uint88 settled;
//
//// TODO: what if we have overage bits?
///**
//        With just 3 overage bits, we can support up to +970 years into the future (not +1000, unfortunately)
//        Lawlz.  Maybe Credit can just END at that time??
//
//        HELL, the following is supported:
//            < 186 years: 80 bits
//            < 298 years: 81 bits
//            < 522 years: 82 bits
//            < 970 years: 83 bits
//
//        uint80 issued;
//        uint80 settled;
//        // Total: 160 bits
//
//        uint8 overage;
//        // Issued Overage Bits      data[2-0]
//        // Settled Overage Bits     data[5-3]
//        // Exists? :)               data[6]
//        // Active? :)               data[7]
//        // To check if this record exists, just check that overage > 0.
//        // Total: 168 bits
//
//// TODO: do some research.  We should have a document that will tell us the theoretical maximums and
//// minimums for everything in the collateral vault.
//        uint96 issue rate;
//        // Total: 264 bits >.<
// */
//// ^-- END TODO
//
//
//        // collateral exists and this isn't just a zero-record!  Once this flag
//        // is set, it remains set indefinitely.
//        bool exists;
//        // active: collateral is active versus being paused.  Note that once
//        //         this is set for the Native Token (zero address), it can never
//        //         be set back to false.
//        bool active;
//        // The latest issue bid rate.  If this value is 0, then the collateral
//        // must be activated by the Grantor calling {beginCreditIssuance}.
//        uint96 issueRate;
//        // and the time that it was set
//        uint40 lastIssuance;
//        // The amount of refunds for the Native Tokens (NTs), or zero if this
//        // token collateral is not the NT.
//        uint128 refunds;
//        // Unused and reserved for the future.
//        uint56 reserved;
//    }

// POSSIBLY SPLIT THE CREDIT DATA INTO THESE STRUCTS...
// The first struct is designed for settlement.  SETTLEMENT MAY ALWAYS HAPPEN, regardless of whether or not
// a collateral is active in the acceptance of new deposits.
    struct CreditAccountingStorage {
// Note: the Collateral Maximum could be uint80, which will occur on Genius year 368
// In this case, tokens can be "wrapped" and put as other ERC20 as a solution -- instead
// of implementing 'overage' bits.
        uint80 issued;
        uint80 settled;

        // exists = bit[0],
        // active = bit[1],
        // overage for refunds = bits[7, 2]
        uint8 flags;
        // TOTAL: 168 bits

// TODO: only allow refunds to be a very small amount.
// And that "maximum refund storage" is the most that can be claimed.
// So people with refunds best step up they game!  Benefit: people must be much
// quicker with their refunds.  Another benefit: less storage space allocated
// for refunds, which gives more space for storing the "cleared" credit :)

        // The actual maximum of refunds is MAX_TOTAL_REFUNDS
        // At the current max of 2^94-1, the maximum amount of refunds that can
        // be held as a balance is ~19.8 Billion
        uint88 refunds;
// With 18-decimal precision, the native tokens can hold "refunds" for up to ~309 Million tokens.
// ~309 Million = (2^88 - 1) / 10^18
    }

    /**
     * @dev Cached Credit Accounting, but for the sake of properly storing and
     * representing the 'refunds' value.  This is only used for functions that
     * claim and expire Native Token refunds.
     */
    struct RefundAccounting {
        uint256 flags;
        uint256 refunds;
    }

// And the 2nd struct is designed only for issuing Credit; which will be more expensive since this extra
// struct is necessary.  That's fine, and that's good because it is better for Credit Settlement to cost
// less in transaction fees -- this makes the "arbitrage" gap even wide to assist the open-market Genius
// price to rise from market/contract arbitrage.
    struct CreditRateStorage {
        // Any bits over 96 are truncated.  The sizing here is specified so that
        // the data conforms to solidity's standard data types.
// TODO: gas optimizations
// does using the standard sizes "work better"?
        uint128 rate;
        // any bits over 40 are truncated
        uint64 when;
        // TOTAL: 136 bits
        // +120 reserved bits
// TODO: implement accessors to read/write to this... maybe even 'inject' these? ;x
// TODO: remove if this remains unused
        uint64 unused;
    }

    struct RefundStorage {
        // Max refund anyone can have is 2^88-1, stored as MAX_USER_REFUND
        uint88 amount;
        uint40 expiration;
// TODO: implement reservation access
// if remains unused, then just delete? ;x
        uint128 unused;
    }

//    struct NativeTokenRefundCache {
// TODO: remove this if it continues to not be used
//    struct Refund {
//        uint256 amount;
//        uint256 expiration;
////        uint256 unused;
//    }

    // Penalty Counter Precision: 10 ** 12
// NOTE: this has been changed to 1000, soooo we gotta test that the calculations are still good... ;x
//    uint256 internal constant PREMIUM_PRECISION = 1000000000000;

    /***************************************************************************
     *
     * LEGACY
     * GENIUS V1 STATE DATA
     * --> These will all be deprecated
     *
     **************************************************************************/

// TODO: all 3 of these will be deprecated >D
//    mapping(address => Collateral) public collateral;
//    mapping(address => bool) public existingCollaterals;
//    mapping(address => bool) public activeCollaterals;

// Is there a "cached" way to read this?  For example, the end user can "save
// gas" by providing (via parameter) the OAB and OAG?
    // NOTE: same oa grantor as the genius contract
// TODO: the oaBeneficiary can be cached and supplied by the UI; however, that comes at the cost of:
//      1 - The constructor must set the Beneficiary's initial, cached value.
//      2 - People can dishonestly pay the old Treasury account if the Grantor does not "update the
//          treasury account" (which should be done anyways with the functions that update the treasury...
//          hmmm...)
//      3 - Ok yes, allow the Grantor to have a function "ResetTreasuryCache" which will force the
//          cache to be updated to save everyone the gas :) <3

    // the total refunds across all users.
// TODO: Deprecated...use the new storage structures
//    uint256 public totalNativeTokenRefunds;
//    uint256 public totalIssuedGenitos;
//    uint256 public totalSettledGenitos;
//    uint256 public totalClearedGenitos;

    /***************************************************************************
     *
     * PUBLIC ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Data that appears in both Genius v1 and v2

    // Refunds Tracker:
    //
    // The individual (mapping) amount of native token due to each account as
    // a refund.
// TODO: will be DEPRECATED >D
//    mapping(address => NativeTokenRefund) public nativeTokenRefund;

    // Genius v1

    // Genius v2
    IVaultPublic.TotalCreditStorage public totalCredit;

    // Mapping of Miner Owner => Miner Key to discover their Credit :)
// TODO: consider making this public...may want to do it for the UI.  For example,
// the UI may only be able to read the Genius Miners by reading directly from Storage =X
// If that's the case, the UI will need a way to know a Miner's collateral, issue rate,
// etc.
    mapping(address => mapping(uint256 => IVaultPublic.MinerCreditStorage))
        public minerCredit;
    // Accounting per Collateral (issued, settled, refunds, etc)
    mapping(address => CreditAccountingStorage) public creditAccounting;
    // Information specifically on Credit Issuance (per collateral)
    mapping(address => CreditRateStorage) public creditRate;
    mapping(address => RefundStorage) public refund;

    /***************************************************************************
     *
     * INTERNAL ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    // Data that appears in both Genius v1 and v2

    // Genius v1

    // Genius v2

    /***************************************************************************
     * Both v1 and v2 state data
     **************************************************************************/

    // A list of all existing collateral tokens with the Vault.
    address[] public vault;

    /***************************************************************************
     *
     *
     * NEW STATE DATA
     *
     *
     **************************************************************************/

    // The sum of all collateral credit
//    TotalCreditStorage public totalCredit;
//
//    // Credit accounting mapped to the collateral address. A null address
//    // represents the blockchain network's Native Token.
//    mapping(address => CollateralCreditStorage) internal collateralCredit;

    // These are the maximum values for the system credit until we revert to the
    // error ECollateralOverflow.
//    uint256 internal constant MAX_TOTAL_ISSUED = type(uint88).max;
//    uint256 internal constant MAX_TOTAL_SETTLED = type(uint88).max;

// TODO: may not be necessary since we are not (yet) doing overage bits
// ...besides, the name is ambiguous.  Max Tx Credit Issued is a good term, but
// those "per transaction" maximums already exist as a function.
//    uint256 constant internal MAX_COLLATERAL_ISSUED = 2 ** 83 - 1;
//    uint256 constant internal MAX_COLLATERAL_SETTLED = 2 ** 83 - 1;

    // NOTE: Look carefully!  This bit size is 8 less than the above max totals.
    // These are the max storage sizes, and any size greater is stored as bits
    // inside of "overage" data.
// TODO: get rid of this -- or keep it so we can do overage bits?
//    uint256 constant internal MAX_COLLATERAL_STORAGE_VALUE = type(uint80).max;

    /***************************************************************************
     *
     * END END END
     * >> (NEW STATE DATA) <<
     * END END END
     *
     **************************************************************************/

    // TODO V2:
    // Below, the phith day decay rate is PHI^-5 (~9%) per day.  There have been
    // questions on whether this is too aggressive, where the lack of open-
    // market interest could pull the Genius price down too quickly.  For
    // example, if a whale buys at the beginning of the decay, which can be as
    // much as ~9% under the open-market rate,
    //
    // Therefore, after a phith day has past and no credit has been issued, the
    // issue rate will be less ~9% (PHI^-5).  Perhaps the phith-day should not
    // decay so quickly.  This is currently being evaluated in the "New Problem-
    // Solution Calculations" spreadsheet.  By the current results, it appears
    // that a decay of PHI^-6 (~5.6%) will be more beneficial to the economy as
    // a whole.

    // 10**27
// TODO V2:
// IS THERE A BETTER WAY TO STORE THIS???
// Maybe by specifying this to be a known array size uint256[20] ?
//
// OMG YES.  THIS NEEDS TO BE IN MEMORY!!!  That's terrible to read it from
// storage all the time... holy shit!
//    uint256[] public PHI_DECAY_DAY = [
//        1000000000000000000000000000,
//        909830056250525758977065828,
//        827790731256834866701855766,
//        753148887583069918376400851,
//        685237494754725405172797636,
//        623449668397661165105959909,
//        567233246867615689476704825,
//        516085856904731147031603730,
//        469550424217732327167095415,
//        427211088878477635824599365,
//        388689489025153666881742183,
//        353641379663743675392055356,
//        321753556351977444397555624,
//        292741056274526347855614188,
//        266344611697090633749872589,
//        242328333042388412336587584,
//        220477600883052389127040108,
//        200597148013408522949057992,
//        182509314460734517940312701,
//        166052459842054980784427200
//    ];

    /** Data Structure */

// TODO V2: issuedGenitos should not be larger than 1000-year estimate for 1/phi
// of the reserved supply.  Right?
//
// TODO V2: with v2, miner's can "clear" their credit any time, and therefore,
// the 'cleared' and 'issued genitos' should be deducted, making the number
// smaller.

// *************************************************************************************************
//
//      CONTINUE FROM HERE... CONVERTING STRUCTS...
//
//      (most of this is likely old, deprecated, and will be removed...)
//
// *************************************************************************************************

//    struct Collateral {
//        uint40 lastIssuance;
//        uint96 latestIssueBidRate;
//        uint256 issuedGenitos;
//        uint256 settledGenitos;
//        uint256 clearedGenitos;
//    }
//
//    struct CollateralCache {
//        uint256 lastIssuance;
//        uint256 latestIssueBidRate;
//        uint256 issuedGenitos;
//        uint256 settledGenitos;
//        uint256 clearedGenitos;
//    }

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
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev used by the Miners contract to transfer Miner credit information
     * @param receiver that will have the new Genius Credit Miner
     * @param nextKey the receiver's next Miner Key for Miner storage
     * @param owner of the Genius Credit Miner being transferred
     * @param key of the owner's Miner storage
     */
    function minerTransferCredit(
// TODO: do we even need this function???
// TODO: do we save gas by packing this? prob not since it's a CCC :(
// YES!  Pack this!  We can turn 4 parameters into 3 (miner keys are 24 bits)
        address receiver,
        uint256 nextKey,
        address owner,
        uint256 key
    ) external {
// TODO: non reentrant?
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        minerCredit[receiver][nextKey] = minerCredit[owner][key];
        delete minerCredit[owner][key];
    }

    // TODO -- the functions here do not exist, but they were expected by RoyaltyReceiver.sol. Implement.
    /// @dev This function provides a consolidated view of various metrics related to system stability for a specific royalty receiver.
    /// @param _rSupply The reference supply amount used to calculate certain stability metrics.
    /// @param _token The address of the token for which to fetch the issuance rate.
    /// @return localMaxSystemDebt The maximum allowable system debt based on the reference supply.
    /// @return rate The current issuance rate of the token.
    /// @return totalIssuedGenitos The total number of Genitos issued within the system.
    /// @return maxTxDebt The maximum transaction debt allowable for the given reference supply.
    /// @notice This function is designed to provide crucial stability metrics in one call to support efficient decision-making processes for royalty receivers.
    function getStabilityMetricsForRoyaltyReceiver(uint256 _rSupply, address _token)
        external
        view
        returns (
            uint256 localMaxSystemDebt,
            uint256 rate,
            uint256 totalIssuedGenitos,
            uint256 maxTxDebt
        )
    {
        // TODO -- determine if this is gated or not
        return (
            // TODO -- confirm accuracy of replacement
            // TODO -- implement/replace maxSystemDebt(_rSupply)
            _maxSystemDebtReplacement(_rSupply),
            _issueRate(
                creditAccounting[_token],
                creditRate[_token],
                totalCredit,
                _token
            ),
            // TODO -- confirm accuracy of replacement
            totalCredit.issued, // TODO -- implement/replace totalIssuedGenitos(),
            // TODO -- confirm accuracy of replacement
            // TODO -- implement/replace maxTxDebt(_rSupply)
            _maxTxDebtReplacement(_rSupply)
        );
    }

    // TODO -- this is a placeholder
    /**
     * @dev Replacement for maxSystemDebt
     */
    function _maxSystemDebtReplacement(uint256 _rSupply) internal pure returns(uint256) {
        return 9999999999999;
    }

    // TODO -- this is a placeholder
    /**
     * @dev Replacement for maxSystemDebt
     */
    function _maxTxDebtReplacement(uint256 _rSupply) internal pure returns(uint256) {
        return 9999999999999;
    }



    /**
     * @dev Used by the Miners contract when adding a Miner to auctions for a
     * collateral accepted by the Vault.
     * @param token is the contract address for the token collateral
     * @return p is the amount of tokens that equals 1 GENI
     */
    function minerCollateralAuction(address token)
        external view returns(uint256 p)
    {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        // STEP 1: ensure that the token is actively accepted by the Vault
        CreditAccountingStorage memory cas = creditAccounting[token];
        if (cas.flags != VAULT_ACTIVE) {
            revert EInvalidCollateral();
        }

        // STEP 2: get the price of token per GENI
// TODO: verify that p = amount of tokens that equal 1 GENI
        p = _price(token, cas);
    }

    /**
     * @notice function not public because it has the {onlyGrantor} modifier.
     *
     * WHEN ADDING A TOKEN, NOTE THAT THE ONLY TOKENS THAT SHOULD EVER BE ADDED
     * ARE ONES THAT HAVE 18 DIGITS OF PRECISION, or tokens that are wrapped to
     * represent 18 digits of precision.
     *
     * @dev begin a new collateral mapping
     * @param token address of the collateral token to add to the mapping
     * @param initRate the initial rate at which genitos will be issued per unit of collateral token
     */
// TODO: have instructions on how to set the `initRate` based on the current
// token's USD rate and the GENI token's rate <3
    function beginCreditIssuance(
// TODO: param struct packed? ;x
        address token,
        uint256 initRate
    ) external onlyGrantor {
// TODO: is there a way to prevent GENFTs? ;x  what checks are there to prevent
// some non-ERC20 token from having credit issued?  Do we even need to consider
// this?  GENFTs may be a great idea with an ERC20 wrapper...so we may want to
// just ignore this :)
        if (token == GENIUS_CONTRACT_LEGACY ||
            token == V1_GENIUS_CONTRACT_TOKEN ||
            token == GENIUS_CONTRACT_GIFT_TOKEN ||
            initRate == 0 ||
            initRate > MAX_ISSUE_RATE
        ) {
            revert EInvalidCollateral();
        }

        // Ensure that the collateral does not already exist...
        if (creditAccounting[token].flags != 0) {
            revert ECollateralExists();
        }

        // FINALLY: add the collateral to the Vault :)
        _beginCreditIssuance(token, initRate);
    }

    /**
     * @notice This is only internal so that the constructor can work with this
     * function and get around the extra gas and limitations :)
     *
     * @dev The Initial Issue Rate for any ERC20 asset can be calculated as:
     *
     * Init Rate = FLOOR(GENI price in USD / TOKEN price in USD
     *      * GENIUS_PRECISION * VAULT_PRECISION, 1)
     */
    function _beginCreditIssuance(address token, uint256 initRate) internal {
        vault.push(token);
        creditAccounting[token].flags = VAULT_ACTIVE;

// TODO: discuss: for GENI token, this credit is never updated, so why not just
// NOT update this value?  Maybe it's better to spend the gas so that UI's can
// work the same instead of making an exception when handling Genius Credit that
// is issued with Genius from the UI's perspective?
        CreditRateStorage memory col = CreditRateStorage({
            rate: uint96(initRate),
            when: uint40(block.timestamp),
            unused: 0
        });
        creditRate[token] = col;
    }

    /**
     * @dev Pauses an already activate collateral token
     */
    function pauseCreditIssuance(address token) external onlyGrantor {
        // The native token and the Genius token can never be "ended" (paused)
        // by the Grantor / DAO.  However, this can be paused by this contract
        // (itself) when necessary.
        if (token == address(0) || token == GENIUS_CONTRACT_TOKEN) {
            revert EUnauthorized();
        }

        // Ensure that the Collateral already exists and is active!
// TODO: if overage flags will be used, then:
//        if (use some other logic) {
        if (creditAccounting[token].flags != VAULT_ACTIVE) {
            revert EInvalidCollateral();
        }

        _pauseCreditIssuance(token);
    }

    function _pauseCreditIssuance(address token) internal {
        // End (pause) the collateral by removing the Active flag
// TODO: bitwise order-of-operations: do we even need the parenthesis?
        creditAccounting[token].flags
            = (creditAccounting[token].flags & VAULT_REFUND_OVERAGE)
            | VAULT_EXISTS;
    }

// TODO: if the current issue rate is the maximum issue rate,
// or it happens to be less than the minimum pump for some reason,
// allow the Grantor to set the new rate (if a non-0 rate was set)
// new rate size will be uint96 :)  perfect for packing.
    function resumeCreditIssuance(address token) external onlyGrantor {
        // Since these tokens cannot be paused, do not allow them to be resumed,
        // either!
        if (token == address(0) || token == GENIUS_CONTRACT_TOKEN) {
            revert EUnauthorized();
        }

        // First, the Collateral must already exist and be in the paused state
        if (creditAccounting[token].flags != VAULT_EXISTS) {
            revert EInvalidCollateral();
        }

// TODO: bitwise order-of-operations: is the parenthesis necessary?
        creditAccounting[token].flags
            = (creditAccounting[token].flags & VAULT_REFUND_OVERAGE)
            | VAULT_ACTIVE;

        // To prevent the issue rate from decaying, the 'when' for the rate
        // change is set to the current timestamp.  This way, too much time will
        // not have passed since the last issuance, and therefore, the price
        // will not decay further by the code's logic.
        creditRate[token].when = uint40(block.timestamp);
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev calculate and issue genius credit to a new credit miner with transferable
     * nonTransferable = false so that it can be auctioned
     * @param params from LibGenius.PackedNewGeniusMiner
     * @param comment is the encoded Miner name/ comment.
     */
// TODO: we can register ~160 bits of RESERVED DATA here :)
    function issueGeniusCredit(
        LibGenius.PackedNewGeniusMiner calldata params,
        bytes32 comment
    )
// TODO: for this function and w/ Permit, make a function that can delegate the miner?
// but wait, if the miner is delegated... then shouldn't that contract just hold onto
// the miner?  for example, people issuing genius credit w/ GENI itself (and they end
// up paying a fee) ... such as with GAN passports?
        external payable nonReentrant
    {
        // The GENI token must use a separate internal function
        if (params.token == GENIUS_CONTRACT_TOKEN) {
            _issueGeniusCreditWithGenius(params, comment);
        }
        else {
            _issueGeniusCredit(params, comment);
        }
    }

// TODO: JOHNATHAN or JOSE: implement DAI permit so people can approve DAI (gasless)
// for deposit into the CV.

    /**
     * @dev   permit token approval and settle genius credit for the specified collateral
     * with nonTransferable = false so that it can be auctioned
     * @param params from LibGenius.PackedNewGeniusMiner
     * @param comment is the encoded Miner name/ comment.
     * @param v signature value
     * @param r signature value
     * @param s signature value
     */
    function issueGeniusCreditWithPermit(
        LibGenius.PackedNewGeniusMiner calldata params,
        bytes32 comment,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant payable {
        if (params.token != address(0)) {
// TODO: if the token is DAI, then there's a specific DAI permit we need to use >.<
// Maybe the solution is to have a boolean that is set to True if, "this is a dai permit"?
//
// TODO: is this IERC20Permit backwards compatible with IERC1618?
// Or how about we just use IERC1618 instead if that is compatible with ERC20?
            IERC20Permit(params.token).permit(msg.sender, address(this),
                params.amount, DEADLINE, v, r, s);
        }
        // Else: the permit parameters are ignored

        // The GENI token must use a separate internal function
        if (params.token == GENIUS_CONTRACT_TOKEN) {
            _issueGeniusCreditWithGenius(params, comment);
        }
        else {
            _issueGeniusCredit(params, comment);
        }
    }

//    /**
//     * @dev Migrates Genius v1 Credit Miner and accounting to v2.  This assumes
//     * that all Genius v1 Credit is settled.  Which it is :)
//     */
//// TODO: pack these parameters <3
//    function migrationAddMiner(
//        address owner,
//        uint256 minerKey,
//        uint256 genius,
//        LibGenius.MinerCredit calldata credit
//    ) external nonReentrant {
//// TODO: re-implement and finish implementing this shiz
//// TODO: wait, what contract uses this?
//
//        // STEP 1: Only allow the migration contract
//// TODO:
////        if (msg.sender != _migration) {
////// TODO: which library function is it again? :D
////            revert EUnauthorized;
////        }
//
//        // STEP 2: CV contract initialization -- and Update Collateral Account
//        //
//        // If the collateral vault does not yet exist in this contract, then add
//        // it.  The default status for the collateral will be inactive so that
//        // an Issue Rate can be specified by the Grantor.
//        //
//// TODO: need to implement the "begin collateral" function so that it anticipates that the collateral could've been one
//// that was migrated and never added by the Grantor in the past.  The Grantor will need to specify an issue rate!
//// Another restriction we need is in regards to "resume collateral".  When we resume, we should tell the Grantor to call
//// the "begin collateral" function when they resume collateral if we discover that the collateral's issue rate is 0.
//
//        // STEP 2: update collateral credit accounting
//// TODO: re-implement this
////        LibGenius.CollateralCredit memory cc = _cacheCollateralCredit(credit.collateral);
////// TODO: don't forget "unchecked" for these migration functions...
////        unchecked {
////            cc.issued += genius;
////        }
//
//// TODO: instead, set all collaterals automatically within the constructor
//// Set the credit for every credit ever accepted in the current vault.
//// If the collateral is paused, have it be in the paused state.
//// Update the price to the latest -- especially for Native Tokens :)
//
//        // If the collateral does not exist yet, then the Grantor needs to create it!!! :(
////        if (cc.flags == 0) {
////// TODO: we do need to ensure that, once this is created, "active" flag is not true :)
////// to make this collateral active, the Grantor will need to set the initial "issue" rate.
////            _saveCollateralCredit(credit.collateral, cc);
////        }
//
//        // STEP 2: save miner's collateral mapping
//// TODO: remember, Do Repeat Yourself until it becomes a problem :)
//        minerCredit[owner][minerKey] = IVaultPublic.MinerCreditStorage({
//            collateral: credit.collateral,
//            creditIssueRate: uint96(credit.creditIssueRate)
//        });
//
//        // STEP 3: update the total credit accounting
//        totalCredit.issued = uint88(genius);
//// TODO: implement
//// Since we are assuming that all credit is already settled, we also need to update the `settled` amount, right?
//    }

    /**
     * @dev When EOA's deposit native token collateral (e.g. Ether) to Issue
     * Genius Credit, it's possible that they will have over-spent the
     * native token and will be issued a refund.  This function allows
     * them to claim that refund.  The claim comes back primarily as
     * GENI if there is unsettled credit in the vault, and secondarily as
     * the native token when no credit can be settled.
     */
    function claimRefund() external nonReentrant {
// TODO: is there a way we can get rid of the need for claiming a refund?  For
// example, can we just instantly "give the change" to the user who issues
// credit with the native token (NT)?  Can we simply change the amount of NT
// being transferred?
        emit ClaimRefund(msg.sender, _processRefund(msg.sender, true));
    }

    /**
     * @dev Handles all logic necessary for processing refunds; the accounting
     * and the remittance.
     * @param owner is the account that is the beneficiary (owner) of the refund
     * @param send is true when the refund will be sent to the owner
     * @return amount of the refund
     */
    function _processRefund(address owner, bool send) internal returns(uint88) {
// TODO: gas optimization: is there a more efficient way to read the value and
// then delete it?  Which reminds me... we should search for .pop(), because I
// believe .pop() will also return the value of the array... that may be more
// gas efficient <3 ;x

        // STEP 1: save the end user's refund to memory (to adjust the value
        // later) and remove the item from storage.
        RefundStorage memory rs = refund[owner];
        if (rs.amount == 0) {
            revert EInvalidRefund();
        }

        delete refund[owner];

        // STEP 2: remove the user's refund from the credit storage accounting
        RefundAccounting memory ra = _cacheRefundAccounting();
        unchecked {
            ra.refunds -= rs.amount;
        }
        _saveRefundAccounting(ra);

        // FINALLY: send the payment if this process will include that operation
        if (send) {
            (bool success,) = payable(owner).call{value: rs.amount}("");
            if (!success) {
                revert ENativeTransfer(owner, rs.amount);
            }
        }

        return rs.amount;
    }

//    function _formatRefunds(CreditAccountingStorage memory cas)
//        internal pure returns(uint256 r)
//    {
//        // If the overage flags are set, then we need to add these bits to our
//        // final value for RefundStorage `refunds`.
//        if (cas.flags & VAULT_REFUND_OVERAGE != 0) {
//            r = (cas.flags & VAULT_REFUND_OVERAGE << 88) | rs.refunds;
//        }
//        else {
//            r = rs.refunds;
//        }
//    }

// TODO: _cache and _save Refund Accounting are expensive on contract byte size!

// TODO: need test case :D
    function _cacheRefundAccounting()
        internal view returns(RefundAccounting memory ra)
    {
        ra.flags = creditAccounting[address(0)].flags;
        ra.refunds = creditAccounting[address(0)].refunds;
//        ra = RefundAccounting({
//            flags: creditAccounting[address(0)].flags,
//            refunds: creditAccounting[address(0)].refunds
//        });

        if (ra.flags & VAULT_REFUND_OVERAGE != 0) {
            // The overage bits are shifted to the right 2 bits to remove the
            // VAULT_EXISTS and VAULT_ACTIVE flags, and then they are shifted
            // to the left 88 bits to add the overage bits tot he refunds value.
            // This results in a net shift of 86 bits to the left.
            ra.refunds |= (ra.flags & VAULT_REFUND_OVERAGE) << 86;
        }
    }

// TODO: need test case :D
    function _saveRefundAccounting(RefundAccounting memory ra) internal {
        // NOTE: the check to ensure that ra.refunds does not become greater
        // than the Vault's maximum total refunds (MAX_TOTAL_REFUNDS) will
        // be performed at the only place within the Vault that INCREASES the
        // system-wide refund amount.  That code must revert with the error
        // EUnableToRefund, which calculates the amount of collateral that the
        // end user can re-try to deposit for credit issuance.
        //
        // This code remains here only for reference of the check that any
        // calling internal functionality must perform:
        // if (ra.refunds > MAX_TOTAL_REFUNDS) {
        // }

        if (ra.refunds > STORAGE_REFUNDS_SIZE) {
            // STEP 2: save the most significant 6 bits to the overage flag
            creditAccounting[address(0)].flags = uint8(
                // Part A: just save the credit accounting flags as to whether
                // the credit exists and/or is active.
                (ra.flags & VAULT_MASK_FLAGS) |
                // Part B: save the "overage" bits of the refunds; the bits
                // beyond the 88th bit.  These will need to be shifted left by 2
                // bits so that they do not overwrite the vault's Active and
                // Exists flag.
                (ra.refunds >> 88) << 2
                // TODO: ^-- are these order-of-operations correct?  Does | take
                // precedence over the bit shift operators?
            );
        }

        // FINALLY: save only the first 88 bits for refunds.  The acceptable
        // bits beyond this limit were saved in the accounting 'flags' property.
        creditAccounting[address(0)].refunds = uint88(ra.refunds);
// TODO: gas optimization: does this cost 2 writes of 2 x ~2900 gas?  Or is
// there a "warm write" cost as well?  Probably not... Look at the next scope:

// TODO: gas optimizations: there has got to be a way for this to be more gas
// efficient... maybe have to use Assembly to only write to flags / refunds part
// of the storage slots?
//        CreditAccountingStorage memory cas = CreditAccountingStorage({
//            issued: _creditAccounting[address(0)].issued,
//            settled: _creditAccounting[address(0)].settled,
//            flags: ra.refunds > STORAGE_REFUNDS_SIZE
//                ? uint8(ra.flags | (ra.refunds >> 88))
//                : 0,
//            refunds: uint88(ra.refunds)
//        });
    }

    /**
     * @dev permit token approval and settle genius credit for the specified collateral
     * @param packed is the struct: PackedSettleGeniusCredit
     * @param approvalAmount approval amount.
     * @param v signature value
     * @param r signature value
     * @param s signature value
     * @return effectiveGenius the actual amount settled
     */
    function settleGeniusCreditWithPermit(
        LibGenius.PackedSettleGeniusCredit calldata packed,
        uint256 approvalAmount,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant returns(uint256 effectiveGenius) {
        if (packed.token == GENIUS_CONTRACT_TOKEN) {
            revert ECannotRedeemForGenius();
        }

        effectiveGenius = _settleGeniusCredit(
            packed,
            creditAccounting[packed.token]
        );
    }

    /**
     * @dev settle genius credit for the specified collateral
     * @param p is the struct: PackedSettleGeniusCredit
     * @return effectiveGenius the total amount settled
     */
    function settleGeniusCredit(LibGenius.PackedSettleGeniusCredit calldata p)
        external nonReentrant returns(uint256 effectiveGenius)
    {
        if (p.token == GENIUS_CONTRACT_TOKEN) {
            // We disallow settling Genius Credit because it makes no economical
            // sense for the end user.  They will always lose upon doing this,
            // and there is no benefit for the remainder of the economy since
            // settling Genius Credit will not improve the economy.
            revert ECannotRedeemForGenius();
        }

        effectiveGenius = _settleGeniusCredit(p, creditAccounting[p.token]);
    }

//    /**
//     * @dev    Proof of Benevolence way to Settle Genius Credit.
//     * @param  token the collateral to settle credit for
//     * @param  settleAmount the amount of genius credit to settle
//     * @return effectiveGenius the actual amount settled
//     */
//// TODO: consider removing this, OR consider only allowing this to run if Genius
//// is in Phase 3.  POB Settlement is less efficient when not in Phase 3.
//    function pobSettleGeniusCredit(
//// TODO: gas optimization: is it better to pack these into a struct?  Or is the
//// token / uint96 settlementAmount sufficient?
//        address token,
//        uint96 settleAmount
//    ) external nonReentrant returns(uint256 effectiveGenius) {
//// TODO: this may need to be updated...
//        if (msg.sender != GENIUS_CONTRACT_MINERS) {
//            revert EUnauthorized();
//        }
//
//        if (token == GENIUS_CONTRACT_TOKEN) {
//            revert ECannotRedeemForGenius();
//        }
//
//        effectiveGenius = _settleGeniusCredit(
//            LibGenius.PackedSettleGeniusCredit({
//                beneficiary: address(0),
//                genius: settleAmount,
//                token: token,
//                premiumDays: 0,
//                mintNft: 0,
//                unused: 0
//            }),
//            creditAccounting[token]
//        );
//    }

    /**
     * @dev clears the entire credit miner converting the Miner's Genito Credit
     * back into the collateral token, minus the premium the Miner will pay for
     * for holding onto the credit.  NOTE THAT THIS DOES NOT "Settle" CREDIT!
     * The fact of settling credit will redeem collateral from the pool without
     * deducting the amount of credit that has been issued.
     *
     * NOTE: this functionality can only happen at the time that the Credit
     * Miner is ended (or shutdown) by the owner or forced to shutdown.
     *
     * @param param is the parameters packed by PackedClearGeniusCredit
     *
     * @return netGeniusCredit the actual amount of Genius Credit required to
     * clear (entirely resolve) the Miner's unsettled Credit.  This amount is
     * forced to be "paid back" to the Vault to resolve the credit and result
     * in the end user receiving their Collateral tokens back, minus the premium
     * for the time the Miner held onto the credit.
     */
// TODO: move this function to the privileged section
    function clearGeniusCredit(
// TODO: gas optimization:
// is it better to pack the function instead of a struct?
// is it better to use standard sizes when packing (8, 16, 32, etc.) or custom?
        PackedClearGeniusCredit calldata param
//        LibGenius.LegacyMiner calldata miner,
//        address minerOwner,
//        uint256 minerIndex,
//        address beneficiary,
//// TODO V2: if we have a beneficiary for the miner ending, should there also be
//// a beneficiary for the interest?
//        uint256 cgd,
//        bool benevolent
    ) external nonReentrant returns(uint256 netGeniusCredit) {
// TODO: does this even need to be nonReentrant?
// will be the rewards contract, right?
        if (msg.sender != GENIUS_CONTRACT_TOKEN &&
            msg.sender != GENIUS_CONTRACT_REWARDS
        ) {
            revert EUnauthorized();
        }

        IVaultPublic.MinerCreditStorage memory mc
            = minerCredit[param.owner][param.minerKey];

//        netGeniusCredit = _clearGeniusCredit(param, mc);
//    }
//// TODO: ^-- will not need this if we do not need a settle/clear combo :) <3
//
//// TODO: remove this internal function...I do not believe that we will need it!
//    function _clearGeniusCredit(
//        PackedClearGeniusCredit memory param,
//        IVaultPublic.MinerCreditStorage memory mc
//    ) internal returns(uint256 netGeniusCredit) {
        IVaultPublic.TotalCreditStorage memory total = totalCredit;

        // STEP 0: if the beneficiary was set to address(0) *AND* this is a
        // benevolent clearance--meaning that the collateral is meant to stay in
        // the Vault--move the collateral to the NFT Royalty Receiver contract
        // instead.  Why?  Because this is better for the Genius AI economics.
        // This Vault, also referred to as the AI's wallet, is meant to do what
        // is best for the Genius AI economy.
// TODO: discuss
// Should the 'if' statement be param.benevolence != 0 ?
        address beneficiary = param.beneficiary;
        if (beneficiary == address(0)) {
// TODO: research
// I believe the *only* time beneficiary is address(0) is when a Miner ends
// benevolently or there is a forced shutdown.  Therefore, we may have an
// opportunity to simplify this scope's logic.
            // If the Genius AI is not in Phase 3, then change the beneficiary
            // to be the NFT Royalty Receiver.
            unchecked {
                // If this is not Phase 3 (the normal supply can exhaust all of
                // the collateral in the Vault) ...
                if (param.normalSupply > total.issued - total.settled) {
                    // ^-- technically, this should be >= issued-settled, but we
                    // will just use ">" for simplicity.  When the GENI Normal
                    // Supply == total.issued - total.settled, then it is still
                    // considered...not possible?
                    // TODO: discuss --^  (may be better to just do ">=")
                    beneficiary = GENIUS_CONTRACT_NFT_ROYALTIES;
                }
            }
        }

// TODO: implement somewhere (not here)
// When the entire Vault is drained from redeeming collateral, put the "remains
// in vault" fee into the Royalty Receiver contract.

        // STEP 1: ensure there is credit ... else this may ultimately be an
        // issue influenced by the developer.
        if (mc.creditIssueRate == 0) {
// TODO: remove after development done?
// NOTE: if creditIssueRate is 0, then this Miner does not exist!  That will be handled
// by the function that is calling clearGeniusCredit...
//
// TODO: we will remove this check if we implement the Grantor's ability to purge
// a collateral token (non-native) that has credit issued BUT no outstanding
// credit :)
            revert DevNotCreditMiner();
        }

// TODO V2:
// Test that ending a Credit Miner (where collateral is GENI) results
// in the expected return amount of GENI :)

        // STEP 2: settle the remaining credit
        // If the collateral is GENI itself, then all of the specified GENI will
        // be cleared.  You see, when we are clearing Credit for a Miner that
        // used Collateral other than GENI, that Collateral was able to be
        // settled by the public.  Therefore, all collaterals other than GENI
        // will only have a partial amount of GENI due to clear the entire Miner
        // Credit that was borrowed for the IQ Shares.
        //
        // So if the collateral is GENI--a token that cannot be partially
        // settled by the public--then we know that it is NOT a partial amount
        // of Miner's GENI Credit to clear, but it is always the full amount.
        // Therefore, the netGeniusCredit due is exactly the Miner's credit.
        CreditAccountingStorage memory cas;
        if (mc.collateral == GENIUS_CONTRACT_TOKEN) {
            // Since GENI is not permitted to settle Genius Credit, the amount
            // of Genius necessary to clear the Credit for this type of Miner
            // will always be the full Miner Genius.
// TODO: consider giving this a more descriptive name such as "geniusCreditCleared"
// or "clearedGeniusCredit".
//
// TODO: likewise with the Settle Genius Credit function:
//      1. Consider renaming it to Redeem Collateral
//      2. Give the return variable a better name such as "geniusReturned" or
//          "geniusCreditSettled" or "settledGeniusCredit".
            netGeniusCredit = param.genius;
        }
        else {
            // As noted in the above STEP 2 comment, any token other than GENI
            // could have been settled by the public user base.  And therefore,
            // we will need to calculate the amount of {genitosRequiredToClear}.
            // This is done because we do not need to calculate the
            // {genitosRequiredToClear}.
            cas = creditAccounting[mc.collateral];
            netGeniusCredit = genitosRequiredToClear(cas, param.genius);
        }
//        mc.creditIssueRate < _redeemRate(mc.collateral) ? mc.creditIssueRate : _redeemRate(mc.collateral);

        // STEP 3: calculate the payout distribution
// TODO: cannot there be a dry function for this?
        uint256 remainsInVault;
        uint256 releaseTokens;

        if (param.benevolence == 0) {
            // Do calculations
            unchecked {
                uint256 unlocked = mc.collateral == GENIUS_CONTRACT_TOKEN
                    ? netGeniusCredit
                    // Overflow not possible.  The maximum value is:
                    // = 4.444 * 10^9 * GENIUS_PRECISION (61.9 bits)
                    // * (2^96-1) (_min() forces this) --> <160 bits
                    : netGeniusCredit
                        * _min(
                            mc.creditIssueRate, _redeemRate(cas, mc.collateral))
                        / GENIUS_PRECISION;

                uint256 premium
                    = creditPremium(currentGeniusDay() - param.startDay);

                // Overflow not possible.
                // Max Unlocked --> ~128 bits
                // * PHI_2_POW_2 * 4900 / 36000 --> ~217.25 bits
                remainsInVault = unlocked * premium / PHI_PRECISION;

                // If no tokens remain in the fault, then this is a very small
                // GENI amount being settled!  Do not revert, as done with the
                // Redeem functionality, or else that may prevent the Credit
                // from ever becoming cleared!
                //if (remainsInVault == 0) {
                //    revert EGeniusSettlementTooSmall();
                //}

// NOTE: this will not be done -- why?  To reduce CCCs and call a combined function
// for releasing the Collateral and exiling what will remain in the vault.
//
// TODO: research
// So what happens with the Virtual (Credit) Tokens?  I believe they are burned.
// And what happens with the GENI itself?  Well, if it is to be paid to a user,
// then the GENI goes to the Normal Supply.  If it is benevolenced, it then goes
// to the Exiled Supply.  Right?
//
//            // If the token is GENI itself, then the tokens do not remain in the
//            // Vault.  Instead, they are Exiled.
//            if (mc.collateral == GENIUS_CONTRACT_TOKEN && remainsInVault != 0) {
//                _v2genius.exile(address(this), remainsInVault);
//            }

                releaseTokens = unlocked - remainsInVault;
// TODO: not done yet... so commented for now.
//            ca.settled += netGeniusCredit;
//// TODO: gas optimization: is it less on gas to directly set
//// creditAccounting[packed.token].settled = ca.settled?
//
//            // Save state variables
//            totalCredit.settled += netGeniusCredit;
//            creditAccounting[packed.token] = ca;
            } // end unchecked
        }

        // Else this is a benevolent Clearing of credit.  In other words, all of
        // the Miner's collateral (and credit) will remain in the Vault.
        else {
            remainsInVault = mc.collateral == GENIUS_CONTRACT_TOKEN
                ? netGeniusCredit
                // Overflow not possible.  See comment in the scope, above.
                : netGeniusCredit
                    * _min(mc.creditIssueRate, _redeemRate(cas, mc.collateral))
                    / GENIUS_PRECISION;
        }

//        unchecked {
//        // NOTE if settlementRate is 0, following variables such as colUnlocked and remainsInVault will be 0
//        // So here is a chance to save gas fee by checking the settlementRate.
//        // If the probability for settlement fee to be zero is very rare, we don't need to take care of the gas fee
//        // REVIEW: netGeniusCredit is GENI, settleRate is ERC20 Precision.
//        // Therefore its current unit is "GENI-ERC20"
//        uint256 colUnlocked = netGeniusCredit * settleRate;
//
//        // Clearance Fee Days = Current Genius Day - miner.startDay
//        uint256 clearanceFeeDays = currentGeniusDay() - param.startDay;
//
//        /**
//         *  Clearance Fee = Clearance Fee Days < 360 ? φ^1.275 / 100 : φ^1.275 * FLOOR(Settlement Fee Days / 180, 1) / 100
//         */
//
//        // wow, max clearance fee is 0.456 (0983504) ~45.6%
//        uint256 clearanceFee = clearanceFeeDays < 360 ? PHI_POW_2_DIV_100 : PHI_POW_2 * (clearanceFeeDays / 180) / 100;

        // Amount To Vault Beneficiary = Collateral Unlocked * Clearance Fee
//        uint256 remainsInVault = colUnlocked * clearanceFee / PHI_PRECISION;
        // TODO V2:
        // If this is a nonTransferable miner with GENI as the collateral
        // deposit, is there a way to find the Embassy (or Sovereign) for where
        // to redistribute the GENI to 1) Advanced Miners, 2) Burned
        // Indefinitely, and 3) the Embassy?  If no Embassy, Treasury?
        //
        // Will need to check the Grantor if there's a function that will find
        // and return the embassy address for us...

        // STEP 4: Update credit accounting

        // If the token's Credit Accounting was at its maximum, then we will
        // reset the last time credit was issued so that the rate will not have
        // decayed to an unreasonably low value.
        if (cas.issued == VAULT_MAX_ISSUED_PER_TOKEN) {
            creditRate[mc.collateral].when = uint40(block.timestamp);
        }

        // Same with Total Credit: if we were at the system maximum credit, then
        // also resume credit issuance if it were paused.
// TODO: gas optimization: is it better to save block.timestamp to memory or
// invoke it twice?

        // NOTE: the maximum *STORAGE* size is never checked because it will
        // take over 1,000 years for this point to be reached, and that goes
        // beyond the requirements for Genius's economy.
// TODO: may be better to do this anyways just incase some serious shit hits the
// fan with there being a problem in the code...
        //if (total.issued == VAULT_MAX_SYSTEM_CREDIT) {
        //}

        // NOTE: to avoid race conditions, the Vault is not permitted to resume
        // on the same block time that credit was paused.
        if (total.autoPause > total.autoResume &&
            block.timestamp != total.autoPause)
// TODO: unit test: within 1 block, attempt to pause the credit, clear credit, and
// clearing the credit within the same block where a prior transaction paused the
// credit should NOT emit CreditResumed().
        {
            total.autoResume = uint40(block.timestamp);
            emit CreditResumed();
        }

        unchecked {
            // When Credit is cleared, the FULL amount of Genius Credit held by
            // the Miner is removed from the Issued amount.
            cas.issued -= uint80(param.genius);
            total.issued -= uint88(param.genius);

            // If no Genius was settled for this collateral, then the credit
            // account `settled` does not need to be adjusted.
            if (param.genius != netGeniusCredit) {
                // Overflow not possible: `netGeniusCredit` is <= 100% of the
                // Miner's Genius.
                cas.settled -= uint80(param.genius - netGeniusCredit);
                total.settled -= uint88(param.genius - netGeniusCredit);
            }
        }
        creditAccounting[mc.collateral] = cas;
        totalCredit = total;

//        uint256 minerPrincipal = param.genius;
//        CollateralCache memory col;
//        _loadCollateral(collateral[mc.collateral], col);
//        col.settledGenitos += netGeniusCredit;
//        col.clearedGenitos += param.genius;
//        totalSettledGenitos += netGeniusCredit;
//        totalClearedGenitos += param.genius;
//        uint256 colTransferAmount = (colUnlocked - remainsInVault) /
//            GENIUS_PRECISION;

        // STEP 5: token payouts

//        uint256 effectiveGenius2 = netGeniusCredit;
//        address colToken2 = mc.collateral;

// TODO: gas optimization: do we even need to check that param.beneficiary is
// not equal to the null account?  It may be redundant considering the privileged
// function that calls Clear Genius Credit...
//
// Here is the original documentation from GENIUS V1:

                // TODO V2:
                // Only pay if the colTransferAmount is greater than 0 :)
                //
                //
                // BUG FIX!!!
                //
                // If the beneficiary is the null address, then do not transfer.
                // This will keep the collateral in the vault, thus pumping the
                // redeem rate :)
                //
                // Actually wait...for that to happen, the "benevolent" flag was set :)
                //
                // It appears that clearGeniusCredit is only called by Genius (when end mining happens),
                // and a zero address is never specified.

// TODO: this is a logical flaw that we need to fix!  Here's the change that should happen...
//
// if (releaseTokens == 0)
//      just emit stuff.
// else:
//      if benevolence == 0:
//          payout the collateral
//          emit stuff
//      else:
//          emit different stuff

        // If this is not a benevolent Clear Genius Credit, then we will release
        // the tokens from the Vault...if we are actually releasing a token
        // amount that is greater than 0!

        // We will release the tokens from the Vault as long as a beneficiary is
        // specified (non-zero address).

// TODO: gas optimization
// When benevolence is set, we do not need to do any calculations to know how
// much collateral will be sent to the end user.  Consider not calculating the
// variables used for determining the amount to remit.  For example, the
// releaseTokens variable can be set to 0 if benevolence is set.
        if ((beneficiary != address(0) || param.benevolence == 0) &&
            releaseTokens != 0
// TODO: implement (bug)
// If releaseTokens == 0, then we run into a problem where the "Clear Credit"
// event log is not emitted.  We will need to catch and implement that, mmmkay?
        ) {
            // Release the Native Token
            if (mc.collateral == address(0)) {
                (bool success,) = payable(beneficiary)
                    .call{value: releaseTokens}("");

                if (!success) {
// TODO: this will only be "not successful" if the balance of the Vault's native token
// is less than the amount that needs to be paid out, right?  If that's the case, we
// should not fail so that the end user still clears credit and gets their Genius Mining
// Rewards!  We should inspect all functions for, "do we really need to revert if the
// revert potentially threatens the economy to a halt?"
//
// ^-- dayum that's important!
                    revert ENativeTransfer({
                        to: beneficiary,
                        amount: releaseTokens
                    });
                }
            }

// TODO: what about when the collateral is GENI?  Is there a more efficient call to make?
// probably not... then again, we do not need to do the checks to ensure that the transfer
// happened...!

// TODO: gas optimization: it likely is less gas for the most often selected collateral
// (assuming those will be NT or non-GENI tokens) to come now (and spend gas by doing !=)
// versus not coming now, doing ==, and having a 'jump' opcode to jump to the next if thingy?
// or maybe the 'jump' only matters when the condition isn't the last one on the 'if'
// blocks?

            // Release the ERC20 token collateral
            else if (mc.collateral != GENIUS_CONTRACT_TOKEN) {
// TODO: is this the proper way to handle the return value for ERC20s?
// {safeTransfer} will not return a value and it assumes that non-reverting
// calls are successful >[
// https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/utils/SafeERC20.sol
                IERC20(mc.collateral).safeTransfer(beneficiary, releaseTokens);

// TODO: isn't it more gas efficient to do == false ?  or false == ?
// It's also easier to read with false == ....
// TODO: implement
//                if (!success) {
//                    revert ETransfer({
//                        to: param.beneficiary,
//                        amount: releaseTokens
//                    });
//                }

// TODO V2: ERC1618
// for any tokens that are released, the GENI amount (not Genius Credit) must be
// {_unlock}'d as normal, right?  Or was that collateral released just always
// considered to be in the CV as the Genius supply?
//
// However, the Genius Credit amount that is released as a non-GENI token, that
// amount must be {burnLock}'d -- i.e. removed from the locked supply in a way
// where the destination is NULL (burned).  Right?  Research!

//                address beneficiary2 = param.beneficiary;
// TODO: bug!  This must be moved down a scope so that it is also emitted when
// Native Token is cleared.

// TODO: discuss the MiningCreditClear data with UI integration.
// Perhaps we do not need to emit so much data....?
                _emitMiningCreditClear(param, mc, releaseTokens, remainsInVault,
                    netGeniusCredit);

                // No need to emit the new redeem rate if this is GENI token :)
                if (mc.collateral != GENIUS_CONTRACT_TOKEN) {
                    _emitNewRedeemRate(
                        mc.collateral, _redeemRate(cas, mc.collateral));
                }

// TODO: make this 'unchecked' if Credit Released remains as a difference.

                // TODO: remove this reference
                //event MiningCreditClear(
                //    address indexed powner,
                //    uint24 minerKey,
                //    address indexed collateral,

// TODO: do we want to put the beneficiary in here?
// only if the beneficiary is someone OTHER THAN the owner... and btw, maybe it's
// possible for the Registered User or Co-Access User to call a Delegate End Miner
// function and THEY are the beneficiary for everything? :D <3

                //    uint104 collateralReturned,
                //    uint96 collateralPremium,

                //    uint64 creditCleared,
                //    uint64 creditReturned,
                //    uint64 creditReleased,
                //    uint64 creditPremium,
                //    uint96 newRedeemRate,
                //    uint8 benevolence
                //);
            }

            // The token is GENI itself
            else {
// TODO: if benevolence, *all* of the Miner's Genius Credit must be Exiled.  Yassss.
                _v2genius.vaultRelease(beneficiary, releaseTokens,
                    remainsInVault);
            }

        }

        // If the beneficiary is the zero address, then this is also considered
        // to be a benevolence Clear Genius Credit, where we only need to emit
        // the event log.
        else if (beneficiary == address(0)) {
// TODO: update to the proper event
//            emit CreditCleared(colToken2, 0, colUnlocked / GENIUS_PRECISION,
//                address(0), settleRate, effectiveGenius2, minerPrincipal,
//                _redeemRate(colToken2));
//    event CreditCleared(address indexed collateralToken, uint256 colAmount,
//        uint256 colRemainsInPool, address beneficiary,
//        uint256 settleRate, uint256 amountSettled, uint256 principalCleared,
//        uint256 latestSettlementRate);

            unchecked {
                _emitMiningCreditClear(
                    param,
                    mc,
                    0,
                    releaseTokens + remainsInVault,
                    netGeniusCredit
                );
            }

            if (mc.collateral != GENIUS_CONTRACT_TOKEN) {
                _emitNewRedeemRate(mc.collateral,
                    _redeemRate(cas, mc.collateral));
            }
        }

        // STEP 6: treasury payouts (for "Great Reset")
        //
        // This likely *never* happens, but if it does, then the Treasury will
        // benefit for the greater good of the network.
// TODO: if we have contract space, do this stuff.  If not, then well, we just
// gotta accept that it'll stay locked within the vault FOREVA!!!
//        if (cas.issued == 0) {
//            if (total.issued == 0) {
//                _moveAllCollateral();
//            }
//            else if (mc.collateral != GENIUS_CONTRACT_TOKEN) {
//                _moveCollateral(mc.collateral);
//            }
//        } // end if (logic to determine what Collateral will be paid out)

        // FINALLY: remove the Miner information from storage
        delete minerCredit[param.owner][param.minerKey];
// TODO: bug
// When doing the Forced Shutdown, will this be the proper value?  Also, {_decPopulation}
// is already being called.  We may need to remove {_decPopulation} from the external
// function called by {forceShutdown}.
        _decPopulation(param.genius);
    }

    /**
     * @dev over time, the `vault` could get extremely large.  This is used by
     * the Grantor to remove collaterals that are no-longer used.
     *
     * @param beneficiary the Genius Treasury
     * @param index So that we do not have to iterate through the vault and find the
     * collateral token address, enforce that the Grantor supplies the vault's
     * index.  This will delete the collateral token from the existing vault
     * entries and ensure that it is removed from the Credit Accounting.
     *
     * This can only be done for tokens that have no credit issued *and* that
     * are not the native token nor the Genius token itself.
     */
// TODO: packed parameters? ;x
// TODO: implement 'beneficiary' to be cached
// TODO: allow this to be used as a batch function -- because chances are that
// there will be lots of collaterals we will want to purge at a time.  It can be
// anticipated that this function would only be called maybe ever 3-5 years.
    function purgeVault(address beneficiary, uint256 index) external onlyGrantor {
// TODO: doesn't need to be nonReentrant, right?
        // STEP 1: enforce that the token is *not* the Native Token.  The Native
        // Token is always allowed to be in the Vault.
        address token = vault[index];
        if (token == address(0) || token == GENIUS_CONTRACT_TOKEN) {
            revert EInvalidCollateral();
// TODO: what if this is the Genius token?  Do we disallow purging?
        }

        // STEP 2: only remove this collateral if no credit has been issued.
        // Even if there's no outstanding credit, this must be available until
// TODO: WAIT!!!!!  We should be able to purge it when everything is settled!
// That way, maybe we can free up credit and allow end users to add more Vault
// liquidity? ;D  Fuck yea!
        CreditAccountingStorage memory cas = creditAccounting[token];

        if (cas.issued == 0) {
// TODO: research: can miners still end (and clear credit) if the collateral
// does not have a creditAccounting or creditRate record? ;x
//
// TODO: if we allow the purge of vaults with zero outstanding credit, then we
// will add the || cas.issued == cas.settled clause *and* we must modify the
// genitosRequiredToClear and clearGeniusCredit functions.
//        if (cas.issued == cas.settled) {
            // Remove the collateral from the vault
            unchecked {
                // If this is any index other than the last one, copy the last
                // vault token address before we purge (pop) the last element.
                if (index < vault.length - 1) {
                    vault[index] = vault[vault.length - 1];
                }
            }
            vault.pop();

            // If there is a balance, send it to the Genius Treasury
            uint256 balance = IERC20(token).balanceOf(address(this));
            if (balance != 0) {
// TODO: should the Grantor be able to say who the beneficiary is?  Or should
// the beneficiary be checked against the cached address for the treasury? ;x
                IERC20(token).transfer(beneficiary, balance);
            }

            // FINALLY: remove the credit accounting and credit rate storage
            // data for the collateral.
            delete creditAccounting[token];
            delete creditRate[token];
        }
    }

//    /**
//     * @dev Moves all collateral (within the vault) to the Genius Treasury.
//     * See: {_moveCollateral}
//     */
//    function _moveAllCollateral() internal {
//// TODO: discuss: maybe this should only be called by the Grantor / Treasury?
//// and it can be as "_scrapeAllCollateral()" -- the idea is that this can be a
//// huge problem (with gas) for Clear Genius Credit to call this functionality.
//// TODO: consider a Grantor function to purge 'existing' collaterals.
//// A collateral may be 'purged' if there is 0 credit issued.
//        address[] memory v = vault;
//
//        uint256 i;
//        do {
//            if (v[i] == GENIUS_CONTRACT_TOKEN) {
//                unchecked { ++i; }
//                continue;
//            }
//
//            _moveCollateral(v[i]);
//            unchecked { ++i; }
//        } while(i < v.length);
//    }

//    /**
//     * @notice This expects `token` TO NOT BE THE GENIUS TOKEN CONTRACT ADDRESS
//     *
//     * @dev Moves the collateral's entire balance (of this contract) to the
//     * Genius Treasury.
//     *
//     * @param token should never be the Genius Token Contract
//     */
//    function _moveCollateral(address token) internal {
//        address treasury = _v2genius.treasury();
//
//        // NOTE: if the Credit Accounting for the native token was already
//        // loaded, then this will be an extra cost of 100 gas for the "warm
//        // read" from storage.
//// TODO: gas optimization: can we make this more efficient? --^
//        if (token == address(0)) {
//            uint256 amount =
//                address(this).balance - creditAccounting[address(0)].refunds;
//// TODO: VAULT_MAX_NATIVE_TOKENS
//
//            if (amount != 0) {
//                (bool success,) = payable(treasury).call{ value: amount}("");
//                if (!success) {
//// TODO: why would this ever not be successful?  Could it halt the economy?  What's
//// the worst case scenario if this happens?
//                    revert ENativeTransfer({to: treasury, amount: amount });
//                }
//            }
//        }
//
//        // Release ERC1618 collateral
//// NOTE: this is already handled within the Clear Genius Credit functionality
////        else if (token == GENIUS_CONTRACT_TOKEN) {
////// TODO: v2 Genius's contract has a "transfer to treasury" function that prevents
////// the extra CCC.  Use that?
////            bool success = _v2genius.transferAll(treasury);
////            if (!success) {
////                revert ETransfer({
////                    to: treasury,
////                    amount: _v2genius.balanceOf(address(this))
////                });
////            }
////        }
//
//        // Release ERC20 collateral
//        else {
//// TODO: ERC1618 should have a 'transferAll' implemented?  It can prevent a contract
//// from having to incur the transactional expense of another CCC to first find out
//// the account's balance before transferring all of it...?
//            uint256 amount = IERC20(token).balanceOf(address(this));
//// TODO: is this the proper way to handle the return value for ERC20s?
//// {safeTransfer} will not return a value and it assumes that non-reverting
//// calls are successful >[
//// https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/utils/SafeERC20.sol
////            (bool success,) = IERC20(token).safeTransfer(treasury, amount);
//            IERC20(token).safeTransfer(treasury, amount);
//
//// TODO: implement
////            if (!success) {
////                revert ETransfer({
////                    to: treasury,
////                    amount: amount
////                });
////            }
//        }
//    }

//    function getMinerColAddress(address owner, uint256 minerIndex) external view returns (address) {
//        return minerCollateralToken[owner][minerIndex];
//    }

//    /**
//     * @dev intended for the User Interface to gather the Miner Credit data
//     */
//    function minerCredit(address owner, uint256 minerKey)
//        external view returns(LibGenius.MinerCredit memory)
//    {
//// TODO: is this even in use?  if not, remove it
//// TODO: it's not necessary.  Instead, set minerCredit contract property to 'public'.
//        IVaultPublic.MinerCreditStorage memory mcs
//            = minerCredit[owner][minerKey];
//        return LibGenius.MinerCredit({
//            collateral: mcs.collateral,
//            creditIssueRate: mcs.creditIssueRate
//        });
//    }

    /** Public functions */
    // For dapp UIs

//// TODO: JOHNATHAN: heads up!  This function was renamed.
//    function unsettledCredit(address token) external view returns(uint256) {
//        CreditAccountingStorage memory ca = creditAccounting[token];
//        if (ca.flags != 0) {
//            unchecked {
//                return ca.issued - ca.settled;
//            }
//        }
//        return 0;
//    }

    /**
     * @dev Removes an expired refund, thus pumping the redeem rate.
     */
// TODO: needs unit testing
    function expireRefund(address account) external nonReentrant {
        // STEP 1: require that the refund has actually expired
        RefundStorage memory r = refund[account];
        if (block.timestamp < r.expiration || r.expiration == 0) {
            revert ERefundNotExpired();
        }

        // FINALLY: process the expiration -- this will incur a "warm read" gas
        // expense since {_processRefund} reads the Refund Storage again.
        emit ExpireRefund(msg.sender, _processRefund(account, false));
    }

// TODO: batch the {expireRefund} call?

    /**
     * @dev external function for anyone to immediately expire their own refund.
     */
// TODO: unit test
    function expireOwnRefund() external nonReentrant {
        // NOTE: passing 'false' will NOT transact the refund
        emit ExpireRefund(msg.sender, _processRefund(msg.sender, false));
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /**
     * @notice PUBLIC FACING
     * @param token contract's address
     * @return rate current issue rate
     */
// TODO: may want to have this be public, instead.
// maybe not since other functions will have already loaded the credit accounting / rate.
    function issueRate(address token) external view returns(uint256 rate) {
        rate = _issueRate(
            creditAccounting[token],
            creditRate[token],
            totalCredit,
            token
        );
    }

    /**
     * @dev  calculates and returns the latest collateral issue rate for
     *       issuing credit into a collateral miner.  This "issueRate" calculator
     *       must enforce a rule that if the Miner's Weight is a weighted value
     *       within the 25-30th percentile, then 36 units for a precision 6
     *       ERC-20 token's issue rate will effectively increase the issue rate
     *       when it is pumped by the "_issueGeniusCredit" function.
     *
     *  This value must
     *          not be less than a certain value, or else it will become
     *          impossible for the Credit Issue Rate to be pumped by math.  This
     *          value is effectively a "Market Value" for receiving GENI Credit.
     *
     * @param ca is the Credit Accounting loaded from storage
     * @param col is the collateral rate information
     * @return rate is the credit issue rate when depositing this collateral
     */
// TODO: call the "issue rate" the price floor...?  People will understand this
// terminology in regards to Genius's pumpamentals.
    function _issueRate(
        CreditAccountingStorage memory ca,
        CreditRateStorage memory col,
        IVaultPublic.TotalCreditStorage memory tc,
        address token
    ) internal view returns(uint256 rate) {
        // TODO: within the far future, the weight of most miners will be closer
        // to a weight that is less than the minimum 'pumpable' weight.

        // TODO V2
        //
        // Since it is useful to use GENI as Collateral for Genius Credit,
        // REMOVE the accounting for issued Genius Credit with GENI collateral,
        // instead.  Will this work?  Research it!  To do this, I believe all we
        // need to do is not update totalIssued/Settled/ClearedGenitos when the
        // collateral is GENI and not write/read the totals for the GENI token's
        // Collateral struct.

        // if the collateral is GENI itself, return "1 GENI"
// TODO: any function calling {_issueRate} should check if the token is GENI
// because that function will save the end user on gas =X
        if (token == GENIUS_CONTRACT_TOKEN) {
// TODO: gas optimization: can the overall gas consumption be improved by changing
// this constant to be its expected size of uint96 ?
            rate = GENIUS_PRECISION;
            return GENIUS_PRECISION;
        }

        // STEP 1: handle non-active collaterals

        // If the token is not active, return the latest issue rate.  In this
        // case, the storage flags value will simply just be "exists".
//        CreditAccountingStorage memory ca = creditAccounting[token];
        if (ca.flags & VAULT_MASK_FLAGS == VAULT_EXISTS ||
            tc.autoResume < tc.autoPause
        ) {
            rate = col.rate;
            return col.rate;
        }

        // STEP 2: calculate the number of phi'th days that have passed since
        // the last that Genius Credit was issued.  If it's less than 1 day,
        // then we do not need to decay the credit issue rate.
        unchecked {
        // The number of phi'th-day periods (1/phi) since the Collateral's rate
        // was last set.
        uint256 phiSinceLastSet;

// TODO: gas optimization: can we make it more efficient with the ternary operator?
// TODO: what about when autoPause == 0 ?  I feel like this condition should not
// execute when autoPause == 0.
//
// so maybe it's better on gas logic:
// if (tc.autoPause == 0)
//      normal calculation
// else if (col.when < tc.autoPause)
//      pause/resume calculation
// else:
//      normal calculation

        // If the Vault has paused issuing credit, calculate the rate until the
        // point of Pause or Last Issued (`when`), whichever is greater.
// TODO: does the vault's price resume from this rate/time?

        // Likewise, if credit is currently paused, (autoResume < autoPause)
        // then return the time that had passed between the last time credit
        // was issued for the collateral.

        // This might be the result of most of the contract's life: where the
        // Vault has yet to have its first pause.
        //
        // If collateral issuance has never before paused
        if (tc.autoPause == 0) {
            // The Vault has never paused, and calculating the periods is easy
            phiSinceLastSet = (block.timestamp - col.when) * PHI
                / (1 days * PHI_PRECISION);
        }

        // If collateral issuance resumed from recently being paused
        else if (tc.autoResume > tc.autoPause) {
            phiSinceLastSet
                = (block.timestamp - col.when + tc.autoResume - tc.autoPause)
                    * PHI / (1 days * PHI_PRECISION);
        }

        // The Vault is currently paused
        else {
            // Shift the bits by 1 instead of multiplying by 2 -- acceptable
            // gas optimization :)
            //
            // Original formula:
            //  = (block.timestamp - col.when + block.timestamp - tc.autoPause)
            //      * PHI / (1 days * PHI_PRECISION);
            phiSinceLastSet
                = ((block.timestamp << 1) - col.when - tc.autoPause)
                    * PHI / (1 days * PHI_PRECISION);
        }

        if (phiSinceLastSet == 0) {
            rate = col.rate;
            return col.rate;
// TODO: this looks like a bug...so just incase it is not, I am keeping this code here.
// Remove once it's known that this is NOT the correct thing to do :)
//            return col.when;
        }

        // STEP 3: decay the credit issue rate based on the number of phi'th
        // days that have passed.

        // TODO V2: consider implementing an "emergency explode" feature, which
        // will multiply the result by 1000.  These would be the fundamental
        // mechanics:
        //
        //      emergencyExplode value: only the Grantor/DAO may set this.
        //      Contract views: apply emergency explode to return value of this
        //          function.
        //      Contract 'write' functions: applies the emergency explode value
        //          to the return of this function and then sets the emergency
        //          explode flag back to false.

        // TODO V2: if the max credit amount has been reached, DO NOT DECAY the
        // issue rate.  return the latestIssueBidRate.

        // We will remove 8 of the least significant digits, and then add 8
        // digits when calculating the phi decay.  This allows the number to fit
        // into 64 bits, allocating only 5 slots of memory instead of 20 slots!
        // We do not need so much accuracy for the credit issue rate's decay per
        // phi-day...
// TODO: ensure this 'decay' amount is the new amount... (use PHI^-6 instead of PHI^-5 !)
        uint64[20] memory PHI_DECAY_DAY;
        PHI_DECAY_DAY[0] = 10000000000000000000;//00000000;
//        PHI_DECAY_DAY[1] = 9098300562505257589;//77065828;
        PHI_DECAY_DAY[1] = 9442719099991587856;//366946749251049417624734384461
//        PHI_DECAY_DAY[2] = 8277907312568348667;//01855766;
        PHI_DECAY_DAY[2] = 8916494400134594298;//1288520119832093180042498486235
//        PHI_DECAY_DAY[3] = 7531488875830699183;//76400851;
        PHI_DECAY_DAY[3] = 8419595197711896931;//8095157962854415939277525733999
//        PHI_DECAY_DAY[4] = 6852374947547254051;//72797636;
        PHI_DECAY_DAY[4] = 7950387238763157861;//1093794511642835852239564035785
//        PHI_DECAY_DAY[5] = 6234496683976611651;//05959909;
        PHI_DECAY_DAY[5] = 7507327343179825131;//202181521938528139260738717142
//        PHI_DECAY_DAY[6] = 5672332468676156894;//76704825;
        PHI_DECAY_DAY[6] = 7088958329333323678;//5151668676120871354114829829833
//        PHI_DECAY_DAY[7] = 5160858569047311470;//31603730;
        PHI_DECAY_DAY[7] = 6693904221544023242;//992234469223056061588091746539
//        PHI_DECAY_DAY[8] = 4695504242177323271;//67095415;
        PHI_DECAY_DAY[8] = 6320865724628806968;//3669183742244971811742597831089
//        PHI_DECAY_DAY[9] = 4272110888784776358;//24599365;
        PHI_DECAY_DAY[9] = 5968615950643460394;//0050575199769420866213114148829
//        PHI_DECAY_DAY[10] = 3886894890251536668;//81742183;
        PHI_DECAY_DAY[10] = 5635996383765545189;//7897736679608815128471738916151
//        PHI_DECAY_DAY[11] = 3536413796637436753;//92055356;
        PHI_DECAY_DAY[11] = 5321913070046643267;//4445416322569691803862003722847
//        PHI_DECAY_DAY[12] = 3217535563519774443;//97555624;
        PHI_DECAY_DAY[12] = 5025333019502430757;//5237125712625973193755763092872
//        PHI_DECAY_DAY[13] = 2927410562745263478;//55614188;
        PHI_DECAY_DAY[13] = 4745280808707400158;//7332649759099497761699850079594
//        PHI_DECAY_DAY[14] = 2663446116970906337;//49872589;
        PHI_DECAY_DAY[14] = 4480835372720489580;//6471615256423606912894608212446
//        PHI_DECAY_DAY[15] = 2423283330423884123;//36587584;
        PHI_DECAY_DAY[15] = 4231126975790569249;//3776552042814253580883869874369
//        PHI_DECAY_DAY[16] = 2204776008830523891;//27040108;
        PHI_DECAY_DAY[16] = 3995334350878725300;//312101141774965331217181340923
//        PHI_DECAY_DAY[17] = 2005971480134085229;//49057992;
        PHI_DECAY_DAY[17] = 3772681998589503185;//0488650001033604299392903442228
//        PHI_DECAY_DAY[18] = 1825093144607345179;//40312701;
        PHI_DECAY_DAY[18] = 3562437636627553844;//2117782667456784204462559472028
//        PHI_DECAY_DAY[19] = 1660524598420549807;//84427200;
        PHI_DECAY_DAY[19] = 3363909791391189453;//3933877337229121518885503523206

        /**
         * @dev RESEARCH NEEDED
         *
         * Lowest Issue Bid Rate (spreadsheet)
         * https://docs.google.com/spreadsheets/d/1ZUs62IU3qN02bMZPmEQl_s__BGzRmMvKyCrk5Ww6WKE/edit#gid=1171256214
         *
         * Verify that the "minimum bid rate" is also applicable for 6-digit
         * precisioned tokens such as USDC / USDT.
         */

// TODO: unit test to test phiSinceLastSet up to the maximum that it can be
// (1,000 years!)

        // @dev this is the correct calculation verified
        if (phiSinceLastSet < 94) {
// TODO: gas optimization: Instead of multiplying by PHI_DECAY_SCALE_UP, can we
// optimize gas by instead setting the PHI_DECAY_DAY values to a lower value by
// (precalculating) the bits shifted to lower the value? And then shift the bits
// back with this "scale up"? Does that math produce a similar result as this?

            // The phi-day decay is used only when < 20 phi days have passed
            uint256 phiDecayDay = PHI_DECAY_DAY[phiSinceLastSet < 20
                ? phiSinceLastSet
                : 19
            ] * PHI_DECAY_SCALE_UP;// / (phiSinceLastSet < 20
//                ? 1
//                : 2 ** (phiSinceLastSet - 19)
//            );

// TODO: gas optimization: is this faster than the tertiary operator?  If not,
// switch code back to using the tertiary operator...
            if (phiSinceLastSet > 19) {
// TODO: gas optimization: shift the bits instead
// Also, how about a condition where if bits are shifted to a level that
// will guarantee (via calculation) that the rate is less than the MIN_PUMPABLE_RATE,
// then let's just set the variable that is tracking the "amount to decay to by
// percentage" to 0.  If condition can be more efficient w/ gas by checking that
// the percentage is 0.
//
// ^-- also note, that may just be the 'else' clause below.
// TODO: research: --^
                phiDecayDay >>= phiSinceLastSet - 19;// /= 2 ** (phiSinceLastSet - 19);

// TODO: find all 'div 2', use shifting instead.
            }

// TODO V2: also consider NOT decaying by a power of 2.
// TODO: is it possible to overflow here?
//            uint256 latestIssueRate = uint96(col.rate * phiDecayDay / PHI_PRECISION);

            // This is calculating the *DECAY*, which will always be an amount
            // UNDER the issue rate that was loaded from storage.  Therefore, as
            // long as overflow is not possible, then the rate will not be
            // greater than the maximum allowable (storable) rate.

            // Overflow not possible:
            // max value = (2^96-1) * 10^27 --> 185.69 bits
            rate = col.rate * phiDecayDay / PHI_PRECISION;
            if (rate < MIN_PUMPABLE_RATE) {
                rate = MIN_PUMPABLE_RATE;
            }

//            if (col.rate * phiDecayDay / PHI_PRECISION < MIN_PUMPABLE_RATE) {
//                rate = MIN_PUMPABLE_RATE;
//            }
//            else {
//                rate = col.rate * phiDecayDay / PHI_PRECISION;
//            }
        }

        // Else: 94 or more (phi'th) days since the last issuance of Credit with
        // this collateral.
        else {
            rate = MIN_PUMPABLE_RATE;
        }
        } // end unchecked
    }

    /**
     * @dev For the Genius contract that wants the GENI Price relative to
     * another token, this prevents the Genius contract from performing multiple
     * CCCs.
     * @return value of the Genius token price as VAULT_PRECISION
     */
    function price(address token) public view returns(uint256 value) {
// TODO: test what happens when token is not in the Vault!
        if (token == GENIUS_CONTRACT_TOKEN) {
            value = GENIUS_PRECISION;
        }
        else {
// TODO: is it better for gas to put into _issueRate's parameters directly?
// From prior solidity lessons learned, probably not!
            CreditAccountingStorage memory cas = creditAccounting[token];

            if (cas.issued == cas.settled) {
// TODO: need to test that these values are what we're looking for!
                IVaultPublic.TotalCreditStorage memory total = totalCredit;
                CreditRateStorage memory crs = creditRate[token];
                value = _issueRate(cas, crs, total, token);
            }
            else {
                value = _redeemRate(cas, token);
            }
        }
    }

    /**
     * @notice This gives the current amount of Genius (in Genitos) that will
     * yield from 1 token of the Vault collateral.  This function is intended
     * to be read as returning the value of the "genius per" (token address).
     * @param token contract address
     * @return genitos uses GENIUS_PRECISION
     */
    function geniusPer(address token) public view returns(uint256 genitos) {
// TODO: test what happens when token is not in the Vault!
// TODO: prove that overflow is not possible -- and "divide by zero" will also
// not happen???  make sure it doesn't!
// TODO: use unchecked
        genitos = GENIUS_AND_VAULT_PRECISION / price(token);
    }

    /**
     * @notice This gives the "Price Per Token" in the `denomination` token.
     * For example, if you want the "Price Per ETH" in USDC, you will call this
     * function as:
     *
     *      pricePerToken(address(0), usdcTokenAddress);
     *
     * @dev Both the `token` and `denomination` must both be in the Vault.
     * This function is meant to be read as, "The Price Per Token ETH is USDC."
     * @param token contract address to calculate how much 1 Token unit is equal
     * to.  Not that 1 Token unit = VAULT_PRECISION atomic units.
     * @param denomination token's contract address
     * @return value of the amount of `denomination` tokens per `token`,
     * expressed in VAULT_PRECISION.
     */
// TODO: consider a less ambiguous name, such as _1 token Per?
    function pricePerToken(address token, address denomination)
// TODO: move to another section in the code since this is no-longer public/internal
// TODO: test what happens if either token/denomination is not in the Vault!
        external view returns(uint256 value)
    {
// TODO: prove that overflow is not possible
// TODO: use unchecked
        value = geniusPer(token) * price(denomination) / GENIUS_PRECISION;
    }

    /**
     * @dev The rate which GENI can be redeemed for the `token` collateral.
     * @param token collateral's contract address
     * @return rate is the current redeem rate for collateral
     */
// TODO: may want to have this be public, instead.
// TODO: move to another section in the code since this is no-longer public/internal
    function redeemRate(address token) external view returns(uint256 rate) {
        if (token == GENIUS_CONTRACT_TOKEN) {
            rate = GENIUS_PRECISION;
        }
        else {
            rate = _redeemRate(
                creditAccounting[token],
                token
            );
        }
    }

    /**
     * @notice calculates the number of collateral atomic units the user will
     * receive per each Genius atomic unit settled.  With a GENI price of
     * ~0.000005 and an Ether price of ~$3500, the amount of atomic ETH units
     * per Genius atomic unit comes out to about 2 atomic ETH units.  Therefore,
     * the value returned will receive an extra VAULT_PRECISION.
     *
     * @param ca is the credit accounting for the collateral
     * @param token is the collateral token that we'll calculate its settlement
     * rate.
     *
// TODO: update overflow predictions based on the extra VAULT_PRECISION
// TODO: what precision is the rate considered???  WAD?  RAD?
// TODO: what's the maximum value???  we need to know that so we do not overflow...
     * @return rate in GENIUS_PRECISION.  If 1 GENI yields 1 Quadrillion of the
     * `token` units (multiplied by 10^18 precision), then _redeemRate will be
     * ~110 bits.  Since the formula for the redeem rate approaches infinity, we
     * will still cap this value to 128 bits for safety.  And security.
     */
    function _redeemRate(
        CreditAccountingStorage memory ca,
        address token
    ) public view returns(uint256 rate) {
// TODO: calling function (within this contract) needs to check if the token ==
// GENIUS_CONTRACT_TOKEN !

// TODO: the Vault's token balance cannot be >96 bits for this to happen :|
// At 18 digits of precision, a balance of ~79.2 Billion is the maximum.

        unchecked {
        if (ca.issued == ca.settled) {
            // Likewise, this condition is true if the Credit Accounting item
            // is not in storage.

            // There is no credit to settle, and therefore the rate will be 0
// TODO: considering that the 'price' of GENI is the _redeemRate, can we grab
// the 'price' elsewhere?  like from the floor?  yea that's a good fallback :)
// but this will be implemented into the Genius contract, directly.
            rate = 0;
        }
        else {
            // Redeem Rate for the EVM's native token
            if (token == address(0)) {
// TODO: VAULT_MAX_NATIVE_TOKENS
// TODO: update overflow predictions based on the extra VAULT_PRECISION
                // Overflow not possible: native token balance would have to be
                // greater than 226 bits for this to happen!
                rate = (address(this).balance - uint256(ca.refunds))
                    * GENIUS_PRECISION * VAULT_PRECISION
                    / (ca.issued - ca.settled);
            }

            // Redeem Rate for any other ERC20-compatible token
            else {
// TODO: document this ecosystem vulnerability!  Any collateral accepted by the vault
// must not have an admin function that can manage/change this balance at will.  Because
// if this ability exists, then the controlling entity can manipulate the Redeem Rate
// for their own greed!
//
// Furthermore, does the token's number of digits *really* need to be 18?  Most ERC20
// tokens have 18 digits of precision, but if there are less than this number of digits,
// is it really even a problem?  Test, test, test!

// TODO: update overflow predictions based on the extra VAULT_PRECISION
// Furthermore, TAX TOKENS SHOULD NOT BE PERMITTED TO BE IN THE CV.
                // Overflow not possible: token balance would have to be greater
                // than 226 bits for this to happen!
                rate = IERC20(token).balanceOf(address(this))
                    * GENIUS_PRECISION * VAULT_PRECISION
                    / (ca.issued - ca.settled);
            }

// TODO: update overflow predictions based on the extra VAULT_PRECISION
// ^-- also look at ANY AREA that uses _redeemRate and ensure that there is no
// overflow AND that the VAULT_PRECISION is removed at the end of the calculation.
//
// TODO: Consider using a variable such as MAX_REDEEM_RATE_WITH_VAULT_PRECISION ?
// We need a convention when "mixing" (multiplying, adding, etc.) constants with
// one another...
            if (rate > MAX_REDEEM_RATE * VAULT_PRECISION) {
                rate = MAX_REDEEM_RATE * VAULT_PRECISION;
            }

        rate /= VAULT_PRECISION;
        
        }
        } // end unchecked

// TODO V2: NOTE THAT THIS IS A FLAW.  IF THERE *IS* OUTSTANDING CREDIT, and the end user settles at least
// something, then the minimum amount of tokens they should receive is 1 (the smallest unit).  This would
// only happen if Genius's price was insanely low.  As in the whole market cap of Genius was maybe a few
// hundred dollars, heh.  This can indeed cause some awesome arbitrage if the amount being settled for the
// user is just 1 of the smallest units of another token.  The Grantor / DAO will have to be very careful
// with approving a new collateral to issue Genius Credit.  If this situation does happen, then the aim is
// for these actions to pull the market value of GENI upwards.
//
// The solution is to return 0 here, but in the function that is calculating the amount of tokens to receive
// for settlement should make sure that the minimum value is 1 if there is outstanding credit due to be
// settled.
    }

// TODO: move to the public section

    /**
     * @notice Do not use this function when the Genius Credit minted from GENI
     *
     * @dev the amount of previously-credited Genitos required to clear a Credit
     * Miner's credit.
     *
     * @param cas is the Credit Accounting Storage in memory
     * @param genius is the Miner's original Genius amount
     * @return netGeniusCredit the actual amount of Genius Credit required to
     * clear (entirely resolve) the Miner's unsettled Credit.  This amount is
     * forced to be "paid back" to the Vault to resolve the credit and result
     * in the end user receiving their Collateral tokens back, minus the premium
     * for the time the Miner held onto the credit.
     */
    function genitosRequiredToClear(
        CreditAccountingStorage memory cas,
        uint256 genius
    ) public pure returns(uint256 netGeniusCredit) {
        if (cas.issued == cas.settled) {
            // All Genius Credit has been settled, and therefore no Genius
            // Credit is necessary to clear the Miner's Credit.
            netGeniusCredit = 0;
        }
        else {
            unchecked {
// TODO: double check this math.  it was proved within some Genius calculations
// spreadsheet...
                netGeniusCredit = genius - (
                    // This is the amount of Genius Credit (outstanding) that is
                    // considered to have already been paid by the public on
                    // behalf of this Miner.
// TODO: research this math.  It appears that proportions were unfavorably changed
// by not having the 'cleared' amount specified :(
                    genius * cas.settled / cas.issued
                );
            }
        }
    }

// TODO: move to the public section

    /**
     * @dev Calculates the total amount of Genius Credit that is unsettled, as
     * this is the *virtual* supply of Genius.
     *
     * NOTE: the prior calculations in GENI v1 use the amount of Credit that
     * has been issued and not yet cleared.  The calculations with GENI v2 are
     * more concerned with *not* the outstanding Credit (that has yet to be
     * cleared) but is more concerned with the amount that has not been settled.
     *
     * It's important to make this calculation based on the *unsettled* Genius
     * credit because it prevents Collateral liquidity from dropping over time
     * as a result of multiple maximum Promise Day Credit Miners.
     */

    /**
     * @notice The maximum amount of Genius that can be used to redeem
     * Collateral from the Vault.  This is the amount of Genius Credit that has
     * yet to be settled.  "Genius Credit is *outstanding*!" :D
     */
    function outstandingCredit() public view returns(uint256 supply) {
        unchecked {
// TODO: gas optimization: verify that this will only perform 1 storage read
            supply = totalCredit.issued - totalCredit.settled;
        }
    }

// TODO: move to internal section

    /**
     * @dev An implementation of Genius's ERC1618 "Max Supply".  This is re-
     * implemented to avoid redundant CCCs.
     */
    function _geniusMaxSupply() internal view returns(uint256 maxSupply) {
        IERC1618.SupplyAccounting memory s = _v2genius.supply();

        // Max Supply will now be:
        // Normal
        // + Normal that was exiled to Settle Credit (because it will later come back)
        // ^-- when GENI is "burned" for credit, it goes to the exiled supply.  here's why:
        //      -> GENI that is Mining on Credit gets burned when it is done
        //          -- it never enters the Normal Supply!
        //      -> However, Credit Miners are able to admit as much as 100% of their Genius
        //          Credit from the Exiled Supply.
        // + Mining
        // + Exiled
        // - Total Credit Issued

        unchecked {
            // Overflow not possible: `totalCredit.issued` is enforced to not be
            // larger than the Mining Supply because `totalCredit.issued` is
            // always <= the Mining Supply.  Remember: the Mining Supply
            // includes the Total Credit Issued.
            maxSupply = s.normal + s.mining + s.exiled - totalCredit.issued;
        }
    }

    /**
     * @notice The Credit Capacity, also known as the Maximum System Credit.
     * This amount is equal to 1/phi of the Maximum Supply plus the Total Credit
     * Settled.  The Total Credit Settled is (re-)added so that every time the
     * crowd settled credit, that much more credit has been "freed up" and is
     * now available for the crowd to issue as new Genius Credit.
     */
    function creditCapacity(uint256 _maxSupply, uint256 _totalSettled)
        public pure returns(uint256 max)
    {
        unchecked {
            // 1/phi of the {_maxSupply}
            max = _maxSupply * PHI_NPOW_1 / PHI_PRECISION + _totalSettled;

            // NOTE: in 1,000 years, the maximum system credit that can be
            // issued will be less than 82 bits worth.  And therefore, we will
            // not check if the size maximum has been reached.  When Genius is
            // beyond 1,000 years old, someone will need to Exodus the Credit to
            // support the actual VAULT_MAX_SYSTEM_CREDIT amount with the code
            // below... ;)
            //
            // if (max > VAULT_MAX_SYSTEM_CREDIT) {
            //     max = VAULT_MAX_SYSTEM_CREDIT;
            // }
        }
    }

//    /**
//     * @notice The maximum amount of Genius Credit that can be issued within a
//     * single transaction to create a Genius Miner.  Note that if this amount is
//     * greater than the Miner's Maximum Genius, the Max. Genius is honored.
//     */
//    function maxTxCredit(uint256 _maxSupply, uint256 _totalSettled)
//        public pure returns(uint256 max)
//    {
//// TODO: consider NOT having a maximum since there is already a miner maximum.
//// However, we may want to have a maximum at the "beginning of the economy" for
//// some reason...?
//        unchecked {
//            // 1% of the {maxSystemCredit}
//// TODO: unit test: research that this is indeed 1% of the {creditCapacity} :)
////            max = _maxSupply * PHI_NPOW_1 / (100 * PHI_PRECISION);
//
//// TODO: supply a comment that proves overflow is not possible -- will need to
//// consider the max supply within 1,000 years!
//            // Overflow not possible:
//            // Max Value = 2^83.05 * 10^27 --> ~172.7 bits
//            max = (_maxSupply * PHI_NPOW_1 / PHI_PRECISION + _totalSettled)
//                / 100;
//        }
//    }

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

// TODO: move above internal functions to this area.

    /**
     * @notice this one is used internally to avoid an additional storage read.
     * It does not check if the token is the Genius token since it is not
     * required.  Any function implemented within this contract, or any function
     * that calls an external function within Vault that calls {_price} needs to
     * ensure that the token is not GENIUS_CONTRACT_TOKEN.
     */
    function _price(address token, CreditAccountingStorage memory cas)
        internal view returns(uint256 value)
    {
        if (cas.issued == cas.settled) {
// TODO: need to test that these values are what we're looking for!
            IVaultPublic.TotalCreditStorage memory total = totalCredit;
            CreditRateStorage memory crs = creditRate[token];
            value = _issueRate(cas, crs, total, token);
        }
        else {
            value = _redeemRate(cas, token);
        }
    }

    /**
     * @notice Handles the pumping of the credit issue rate along with overflow
     * protection.  This avoids a Stack Too Deep within the Issue Genius Credit
     * functionality.
     *
     * @dev the caller of this function is responsible for emitting the log for
     * VaultIssueRateLimit, should the new rate be the maximum.  This is done to
     * prevent passing the token address to this function.  Yes, we want those
     * gas savings that badly!
     *
     * @param currentRate is the token's current issuance rate before the pump
     * @param genius is the amount of Genius Credit allotted to the new Miner
     */
    function _pumpIssueRate(
        uint256 currentRate,
        uint256 genius
    ) internal view returns(uint256 newRate) {
// TODO: SOLVE THIS!  IT IS UNSOLVED!
// How do we know how much weight to pump a miner?  We cannot use Share Weight
// Ideas...
//
// new method of pumping:
// 1. what is the percentile of the miner compared to 4.444 B?
// 2. wait... damn >.<  that *still* doesn't tell us the average miner's size
//      relative to the masses :( !
//
// doing weight by shares makes no sense :|
// maybe determine the percentile by the MAXIMUM amount of shares that can
// be done (today) for 90 days? ;x
//
// have the weight be based on it being a 90-day miner? o.O

        // Overflow not possible:
        // Max size = (2^96-1) * (10^27 * (2^32 - 1) + 10^4 * 10^27)
        // = 217 bits !!
        unchecked {
            // NOTE: since the Genius Weight is used here, the maximum pump is
            // PHI_NPOW_6 (5.5%) * 1.99 (Approx. Max. Weight) = ~11.1%
            newRate = currentRate * (
                PHI_NPOW_6 * geniusWeight(genius)
// TODO: gas optimization
// Pre-calculate this precision
                + PREMIUM_PRECISION * PHI_PRECISION
// TODO: gas optimization
// Will it be more optimized to pre-calculate this as a constant for the Solidity compiler?
            ) / (PREMIUM_PRECISION * PHI_PRECISION);
        }

        if (newRate > MAX_ISSUE_RATE) {
            newRate = MAX_ISSUE_RATE;
        }
    }

//    /**
//     * @dev loads values from a collateral store into a collateral cache
//     * @param colStore "Collateral" object to be loaded
//     * @param colCache "CollateralCache" object to be populated with storage data
//     */
//    function _loadCollateral(
//        Collateral storage colStore,
//        CollateralCache memory colCache
//    ) internal view {
//        colCache.clearedGenitos = colStore.clearedGenitos;
//        colCache.issuedGenitos = colStore.issuedGenitos;
//        colCache.lastIssuance = colStore.lastIssuance;
//        colCache.settledGenitos = colStore.settledGenitos;
//        colCache.latestIssueBidRate = colStore.latestIssueBidRate;
//    }
//
//    /**
//     * @dev saves values from a collateral cache into a collateral
//     * @param colStore "Collateral" object to be loaded
//     * @param colCache "CollateralCache" object to be populated with storage data
//     */
//    function _saveCollateral(
//        Collateral storage colStore,
//        CollateralCache memory colCache
//    ) internal {
//        colStore.clearedGenitos = colCache.clearedGenitos;
//        colStore.issuedGenitos = colCache.issuedGenitos;
//        colStore.lastIssuance = uint40(colCache.lastIssuance);
//        colStore.settledGenitos = colCache.settledGenitos;
//        colStore.latestIssueBidRate = uint96(colCache.latestIssueBidRate);
//    }

//    /**
//     * @dev loads values from a NativeTokenRefund into a NativeTokenRefund cache
//     * @param refundStore "NativeTokenRefund" object to be loaded
//     * @param refundCache "NativeTokenRefundCache" object to be populated with storage data
//     */
//    function _loadNativeTokenRefund(
//        NativeTokenRefund storage refundStore,
//        NativeTokenRefundCache memory refundCache
//    ) internal view {
//        refundCache.amount = refundStore.amount;
//        refundCache.expiration = refundStore.expiration;
//    }

// TODO: are we actually using this?  if not, plz remove

//    /**
//     * @dev caches the Collateral Credit.
//     */
//    function _cacheCollateralCredit(address addr)
//        internal view returns(LibGenius.CollateralCredit memory collateral)
//    {
//// TODO: if the collateral storage will be public, then this this function will be internal with the
//// "_cache" prepended.
//        CollateralCreditStorage memory cc = collateralCredit[addr];
//
//        // TODO: implement any overage for issued/settled
//        LibGenius.CollateralCredit memory collateral = LibGenius.CollateralCredit({
//            issued: cc.issued,
//            settled: cc.settled,
//            flags: cc.flags,
//            refunds: cc.refunds
//        });
//
//// TODO: is this the correct way to "build" the values?  Testing needed.
//// The test can do the following: save the values to storage.  Load the values (as cache).  Are the values the same?
//// Will need to test multiple "overage" (maybe do a for loop count?)
//// And will need to do it for multiple non-overage amounts.  (Overage = value > 80 bits, non-overage = value < 80 bits)
//
//        if (collateral.flags > 0) {
//            // STEP 1: handle the issued overage
//            if (collateral.flags & VAULT_MASK_OVERISSUED > 0) {
//                unchecked {
//                collateral.issued
//                    |= collateral.flags & VAULT_MASK_OVERISSUED << 80;
//                } // end unchecked
//            }
//
//            // STEP 2: handle the settled overage
//            if (collateral.flags & VAULT_MASK_OVERSETTLED > 0) {
//                unchecked {
//                collateral.settled
//                    |= collateral.flags & VAULT_MASK_OVERSETTLED << 80;
//                } // end unchecked
//            }
//
//            // STEP 3: overwrite cached "flags" to encode whether the Collateral
//            // Exists or is Active within the CV.
//            if (collateral.flags & VAULT_ACTIVE > 0) {
//                collateral.flags = VAULT_ACTIVE;
//            }
//            else {
//                // Since we already know that collateral.flags is > 0, then we
//                // will always AT LEAST set the "exists" flag.
//                collateral.flags = VAULT_EXISTS;
//            }
//        }
//    }

//// TODO: test in remix (with a report) and find out, "Does this return named variable save gas versus the alternative?"
//// And, "Is it worth it to cache this?"
//    function _cacheIssueCredit(address addr)
//        internal view returns(LibGenius.IssueCredit memory issue)
//    {
//        CreditRateStorage memory col = creditRate[addr];
//
//        LibGenius.IssueCredit memory issue = LibGenius.IssueCredit({
//            rate: col.rate,
//            when: col.when,
//            reserved: col.reserved
//        });
//    }

//    function _saveCollateralCredit(address addr, LibGenius.CollateralCredit memory collateral) internal {
//        // If the record did not already exist, then we will change that :)
//        if (collateral.flags == 0) {
//            vault.push(addr);
//            collateral.flags |= VAULT_EXISTS;
//        }
//
//        collateralCredit[addr] = CollateralCreditStorage({
//            issued: uint80(collateral.issued),
//            settled: uint80(collateral.settled),
//            flags: _packCollateralFlags(collateral),
//            refunds: uint88(collateral.refunds)
//        });
//    }

// TODO: remove flag constants and such (below) that are not in use anymore.

//    function _packCollateralFlags(LibGenius.CollateralCredit memory collateral)
//        internal returns(uint8 flags)
//    {
//// TODO: needs test cases
//        // Check if issued / settled overflows its overage bit size
//        if (
//// TODO: should this be 'unchecked'?  not sure if overflow check happens during > operations; however,
//// we can test by simply doing: if (value > 2**300) ... hehehe...
//            collateral.issued > MAX_COLLATERAL_ISSUED ||
//            collateral.settled > MAX_COLLATERAL_SETTLED
//        ) {
//            revert ECollateralOverflow();
//        }
//
//        unchecked {
//            // If the record is already active...
//            if (collateral.flags == VAULT_ACTIVE) {
//                flags |= uint8(VAULT_ACTIVE);
//            }
//            else {
//                // The record is always considered to "exist" when we are
//                // preparing the bits :)
//                flags |= uint8(VAULT_EXISTS);
//            }
//        } // end unchecked
//
//        if (collateral.issued > MAX_COLLATERAL_STORAGE_VALUE) {
//            unchecked {
//                flags |= uint8(
//                    collateral.issued >> 80 & VAULT_MASK_OVERISSUED);
//            }
//        }
//
//        if (collateral.settled > MAX_COLLATERAL_STORAGE_VALUE) {
//            unchecked {
//                flags |= uint8(
//                    collateral.settled >> 80 & VAULT_MASK_OVERSETTLED);
//            }
//        }
//    }

//    function _saveIssueCredit(address addr, LibGenius.IssueCredit memory issue) internal {
//        creditRate[addr] = CreditRateStorage({
//            rate: uint96(issue.rate),
//            when: uint40(issue.when),
//            reserved: uint120(issue.reserved)
//        });
//    }

// Read 1 property (128bit)
// used for logic:
//      -> 2100 gas.
// used for a formula:
//      -> 2100 gas (only the formula will take the extra gas: +96 gas)
// used for CACHE (to cache the whole storage object)
//      -> 2100 gas + 96 gas per property.
//          (2292)

// Read 2 property


// Answer: will I cache this storage object?
//      How many slots is the storage struct?
//      Total # of properties?
//      How many properties will be used for Logic?
//      How many properties will be used within a formula's stored result?
//      (how many formula stored results?)
//      otherwise, is an issue w/ stack size?


// Read 2 properties (128bit * 2)
// 2100 storage read
//      -> what's happening with this storage?
//      -> is it used in a formula?  (no extra gas)
//      -> saved to memory?
//
//

//    /**
//     * @notice Public facing way to get the Total Credit accounting.
//     */
//    function _cacheTotalCredit() internal view returns(LibGenius.TotalCredit memory) {
//// TODO: make this a coding practice!
////      1. Save contract space (deployment): function public view
////      2. read from storage as many times as possible -- do not copy to memory!
////        TotalCreditStorage memory total = totalCredit;
//// TODO: ^-- only do this if it is more gas efficient for the end user.  This is
//// gas efficient for contract deployment; however, if it is not gas efficient
//// for the user, then don't do it.
//        return LibGenius.TotalCredit({
//            issued: totalCredit.issued,
//            settled: totalCredit.settled,
//            autoPause: totalCredit.autoPause,
//            autoResume: totalCredit.autoResume
//        });
//    }

//    function _saveTotalCredit(LibGenius.TotalCredit memory total) internal {
//        if (
//            total.issued > MAX_TOTAL_ISSUED ||
//            total.settled > MAX_TOTAL_SETTLED
//        ) {
//            revert ECollateralOverflow();
//        }
//
//// TODO:
//// also test setting each one individually calling totalCredit.issued,
//// totalCredit.settled, etc.
//// Which one is better on gas for the end user?
//        totalCredit = TotalCreditStorage({
//            issued: uint88(total.issued),
//            settled: uint88(total.settled),
//            autoPause: uint40(total.autoPause),
//            autoResume: uint40(total.autoResume)
//        });
//    }

    /**
     * @notice this is the internal function to use when GENI collateral is
     * being deposited for Genius Credit.
     * @param params from LibGenius.PackedNewGeniusMiner
     * @param comment is the encoded Miner name/ comment.
     */
    function _issueGeniusCreditWithGenius(
        LibGenius.PackedNewGeniusMiner calldata params,
        bytes32 comment
    ) internal {
// TODO: review: ensure that these are implemented :)
        // PART A: the collateral token's limitations and requirements
        //  1) Collateral amount and Genius Credit amount is Not 0
        //  2) Not greater than the maximum collateral amount allowed (uint96?)
        //      **We do not need to test this for GENI**
        //  3) Active
        //      **GENI will always be active**
        //  4) Has not been paused due to system credit limit being reached
        //      **GENI will not influence the limitations**

        // CHECK 1: token amount limitations -- no need to check whether or not
        // params.amount > VAULT_MAX_TOKEN_UNITS because it will not
        // be possible for this much GENI to be in circulation within 1,000 yrs.
        if (params.amount == 0) {
            revert EInvalidTokenAmount();
        }

//        TotalCreditStorage memory total = totalCredit;
//        CreditAccountingStorage memory cas = creditAccounting[params.token];
//        CreditRateStorage memory col = creditRate[params.token];

        // PART C: Create the Miner and send the user's GENI to the Vault

        // Step 1: Do not allow the newly issued credit for the Genius Miner to
        // become greater than the Miner's maximum Genius amount: 4.444 Billion.
        uint256 newIssuedCredit = _min(MINER_MAX_GENIUS, params.amount);
        _incPopulation(newIssuedCredit);

        // STEP 2: Create the miner
// TODO: contract size
// These 2 'meta' memory items add 39 bytes to contract size.  Maybe the
// contract size can be smaller by embedding this directly into the contract
// call itself?  Or maybe that's worse on gas for the end user?  Remember: the
// top priority is less gas for the end user!
        LibGenius.PackedNewGeniusMinerMeta memory meta
            = LibGenius.PackedNewGeniusMinerMeta({
                owner: msg.sender,
                credit: uint96(newIssuedCredit)
            });

        uint256 minerKey = _v2miners.newGeniusMiner(params, meta, comment);

        minerCredit[msg.sender][minerKey] = IVaultPublic.MinerCreditStorage({
            collateral: GENIUS_CONTRACT_TOKEN,
            creditIssueRate: uint96(GENIUS_PRECISION)
        });

        // STEP 3: move the user's GENI to the Vault
        _v2genius.transferFrom(msg.sender, address(this), newIssuedCredit);

        // NOTE: we do not need to update credit accounting for GENI.  The
        // accounting is satisfied by the Vault's GENI balance.  Furthermore,
        // the Total Credit accounting is unchanged by GENI because there are
        // no enforced limitations for Issuing Genius Credit with GENI token.

        // For GENI collateral, the `newIssuedCredit` is the collateral amount
        // that was deposited.
        emit MiningCreditIssued(msg.sender, uint24(minerKey),
            GENIUS_CONTRACT_TOKEN, uint96(newIssuedCredit),
            uint64(newIssuedCredit));
    }

    /**
     * @notice to save gas for depositors of non-GENI collateral, this function
     * will purposely be less gas-efficient for GENI collateral by not checking
     * if the collateral token is GENI.
     *
     * @dev calculate and issue genius credit to a new credit miner
     * @param params for LibGenius.PackedNewGeniusMiner
     * @param comment is the encoded Miner name/ comment.
     */
    function _issueGeniusCredit(
        LibGenius.PackedNewGeniusMiner calldata params,
        bytes32 comment
//        address token,
//// TODO: on parent calling function, implement the maximum uint96 size for the
//// token amount.
//        uint256 tokenAmount,
//        uint256 promiseDays,
//        bool _nonTransferable,
//        bool mintNft
    ) internal {
// TODO: test case where the collateral is USDC (or anything that has 6-digits
// of precision) and the end user deposits 0.000001 USDC.  Use the Minimum pump
// rate of 180,000 and see how this is affected.
        uint256 maxSupply = _geniusMaxSupply();
//        uint256 localMaxSystemCredit = creditCapacity(maxSupply);

// TODO: review: ensure that these are implemented :)
        // PART A: the collateral token's limitations and requirements
        //  1) Collateral amount and Genius Credit amount is Not 0
        //  2) Not greater than the maximum collateral amount allowed (uint96?)
        //  3) Active
        //  4) Has not been paused due to system credit limit being reached

        // STEP 1: CV hasn't been paused due to system limitations
        IVaultPublic.TotalCreditStorage memory total = totalCredit;
//        if (params.token != GENIUS_CONTRACT_TOKEN &&
        if (total.autoPause > total.autoResume) {
            // if system credit issuance has been paused, let's inspect if we
            // can resume credit.
            // TODO: ^-- this can be done within the Calendar, right???  Maybe
            // it should to handle all of the CCCs.

            // If a new Genius day came since the pause, then resume issuance!
// TODO: this CCC can be avoided if... (see next TODO)
            uint256 recentDayStart = _v2calendar.newGeniusDayTimestamp();
// TODO: unit tests needed!  If the calendar was paused, wouldn't the autoPause
// time come AFTER the latest summarized Genius day's day timestamp???
            if (total.autoPause < recentDayStart) {
                // When issuing Genius Credit from GENI token, Credit issuance
                // is never paused because the GENI token cannot consume any of
                // the Genius Credit limitations.
// TODO: test all of the internal GENI accounting (ERC1618) with issuing and
// clearing Genius Credit with GENI token.
                revert ECreditTemporarilyPaused(total.autoPause);
            }

            else {
                // NOTE: to avoid race conditions, the Vault is not permitted to
                // resume on the same block time that credit was paused.  Since
                // it is not possible for the current block timestamp to be
                // greater than `total.autoPause` (a new period passed) then we
                // do not need to check for this race condition, and therefore,
                // it is safe to do "else" instead of "else if (condition)".

                // Resume credit issuance
// TODO: we can save gas by forcing the CALENDAR to resume issuing of credit.
// The strategy to force as many CCCs to come from the calendar (Genius Mining)
// can be a big part of what has people happy about doing Genius Mining <3
//
// TODO: discuss !!!  Is there a way to store the daily gas price, calculate the
// GENI reward for calculations (or store the reward for calculations per day),
// and pay a summary reward equal to the total gas consumed (use the Genius price
// per Native Token) plus the extra GENI ?
//
// This would be awesome: gas would always be worth calculating the day......
// BUT, do we want the Periodic summaries to pay as high of a reward?  Probably.
                total.autoResume = uint40(block.timestamp);
                emit CreditResumed();
            }
        }

        // STEP 2: token amount limitations
        if (params.amount == 0 ||
            params.amount > VAULT_MAX_TOKEN_UNITS)
        {
            revert EInvalidTokenAmount();
        }

        // STEP 3: collateral is active
        CreditAccountingStorage memory cas = creditAccounting[params.token];
// TODO: verify that it's not possible for the GENI token to != VAULT_ACTIVE
        if (cas.flags & VAULT_MASK_FLAGS != VAULT_ACTIVE) {
            revert EInvalidCollateral();
        }

// TODO: need to enforce the maximum on a SYSTEM TOTAL basis
        // PART B: Enforce credit issuance limitations.  If we are already at
        // the token's max amount of credit that can be issued, then end now.
        if (cas.issued == VAULT_MAX_ISSUED_PER_TOKEN) {
            revert EMaxTokenCredit();
        }
// TODO: is this even necessary?  I see that it can help the UI determine if
// the maximum token credit was received--versus debugging to figure out why
// no credit was issued.  During Genius v1, confusion on the latter made it more
// difficult to pin-point the actual Vault issue.

        // Step 1: calculate the Genitos to issue as new credit.  Note that the
        // total credit's `autoResume` will change if the CV's credit issuance
        // was previously paused and will now resume.
        CreditRateStorage memory col = creditRate[params.token];
        uint256 rate = _issueRate(cas, col, total, params.token);
//        uint256 rate = params.token == GENIUS_CONTRACT_TOKEN
//            ? GENIUS_PRECISION
//            : _issueRate(cas, col, total, params.token);

        uint256 geniusCredit;
        uint256 newIssuedCredit;
        // The token collateral amount may change
        uint256 lCollateralAmount = params.amount;

        // Generated by the function that creates the new Genius Miner
        uint256 minerKey;
//        uint256 rewardShares;

        unchecked {
        // Step 2: calculate Genius Credit Amount
        // Overflow not possible:
        // max value = (2^96-1) * 10^9 --> 125.89 bits
// TODO: VAULT_MAX_NATIVE_TOKENS -- ensure no overflow!!!
        // NOTE: we don't need to do this when the collateral is GENI, but eh,
        // let's save gas for the non-GENI collateral :)
        geniusCredit = params.amount * GENIUS_PRECISION / rate;

        // Step 3: adjust the Genius Credit Amount if we have hit the limit for
        // credit per collateral deposit within 1 transaction.
//        newIssuedCredit = _min(
//            geniusCredit,
//            maxTxCredit(maxSupply, total.settled)
//        );
        newIssuedCredit = _min(geniusCredit, MINER_MAX_GENIUS);

//        geniusCredit > maxTxCredit(maxSupply)
//            ? maxTxCredit(maxSupply)
//            : geniusCredit;

        // STEP 4: if we are over the maximum system credit, only issue new GENI
        // credit in the amount of credit remaining.
// TODO: use {_min} here?
        if (total.issued + newIssuedCredit >
            creditCapacity(maxSupply, total.settled))
        {
// TODO: research: is this the proper calculation?
            // Issue the remaining credit capacity above the total issued so far
            newIssuedCredit = creditCapacity(maxSupply, total.settled)
                - total.issued;

// TODO: implement situation where ALL COLLATERAL needs to be paused.  That's
// when the maximum system credit has been hit!  This will be implemented within
// this scope.
            // NOTE: the code (above) that checks if total.audoPause <
            // total.recentDayStart has an 'else' clause that prevents the Vault
            // from emitting CreditPaused every time someone tries to issue more
            // Credit once the Vault has paused credit issuance.
            total.autoPause = uint40(block.timestamp);
            emit CreditPaused();
        }

// TODO V2:
// REMOVE THIS CODE...new code appears to work nice <3
// The following code, which is commented, capped the total credit issued to be
// only 4.444 Billion GENI :( !!!
        // be sure the new issued is not greater than the max.
//        if (total.issued + newIssuedCredit > MINER_MAX_GENIUS) {
//            newIssuedCredit = MINER_MAX_GENIUS - total.issued;
//        }

        // TODO V2:
        // The above condition should be changed.  How it exists, now, will
        // prevent the total issued credit from going beyond the MAX_ GENITO_
        // PRINCIPAL until all Collateral Miners have ended.  Here is the new
        // code that shall replace the above code...

        // STEP 5: ensure that the new issued credit is not greater than the
        // remaining supply of credit for this token.
        if (newIssuedCredit > VAULT_MAX_ISSUED_PER_TOKEN) {
// TODO: test case: is this the proper way to calculate the remaining amount of
// credit for the collateral token's max allocation?  (the max size)
            newIssuedCredit = VAULT_MAX_ISSUED_PER_TOKEN - cas.issued;
            _pauseCreditIssuance(params.token);
            emit CollateralIssueLimit(params.token);
        }

        // TODO V2:
        // Whether the condition above happened or not, we will only reach this
        // section if the condition already happened in the past.  Right? o.O
        // Should prove this situation...
        if (newIssuedCredit == 0) {
            revert ENoCreditIssued();
        }

// TODO: implement situation where we need to pause the collateral.  This should
// be handled here.
//        if (pauseCollateral) {
//            // we hit a condition where the collateral needed to be paused!
//        }

// TODO:
// NEW FEATURE:
// - Auto Pause All, when system max is met!
// - Auto Resume All, when Calendar pushes forward... do we need to auto resume?
// - Auto Resume All, when any Credit is settled
// - Auto Pause Token, when uint80 is met!
// - Auto Resume Token, when any of that collateral is settled.

// TODO V2:
//
// Once this point is reached, we need a solution to stop all collaterals from
// decaying in price. Collateral can then resume decaying once this flag is
// reset.
//
// Here's a possible solution:
//  - 1. During this scope, set: "lastAutoPauseTime = timestamp"
//          lastAutoResumeTime will remain unset (so possibly zero).
//          Do this because as long as last Auto Pause Time is GREATER THAN the
//          resume time, then we know that collaterals are paused right now :)
//          else they have resumed ;D
//  - 2. Write the current "credit issue rate" values to the collateral struct.
//          ^-- we don't need to do this if we set all "last issuance" times
//              to "now" once the collateral resumes.
//
// Next, when the latest Genius Day is calculated via the Calendar's summary,
// if the Pause Collateral Decay flag is true, then we must 'un-pause' all
// collateral decaying.  That will happen like so:
//      ^-- may not be necessary.  Instead, do the procedure below...
//
// Next, when the "issue rate" is calculated for a collateral, if the "last issuance
// rate" is LESS THAN the lastAutoPauseTime, then:
//  - 1. Set Pause Collateral Decay to false.
//  - 2. For all collaterals, set the "last issuance" property to the "now"
//       unix time-stamp.
//
//      ^-- IS THIS COMPATIBLE WITH THE "pause" feature for the Grantor manually
//          pausing collateral acceptance?
//          ^-- consider this: when Grantor resumes credit issuance for a collateral,
//              allow the Grantor to specify a new rate that is HIGHER than the
//              previous rate.  They cannot select a lower rate because this may
//              negatively affect the Genius economy.
//
// Therefore, there will be a side-effect: the rate will not be able to decay
// until ~15 hours after the new Genius Day has been summarized.

        // Final Step: if the Genius Credit Amount changed, then we we need to
        // alter the Collateral Amount.
// TODO: give a less hideous name :)

        if (newIssuedCredit != geniusCredit) {
// TODO: VAULT_MAX_NATIVE_TOKENS -- ensure no overflow!!!
// TODO: implementation: collateral amount here cannot be in the 'params' >[
            lCollateralAmount = newIssuedCredit * rate / GENIUS_PRECISION;
            if (lCollateralAmount == 0) {
                revert EInvalidTokenAmount();
            }
        }

// TODO: when testing compilation, remove all of the extra variables we do not
// need anymore (as long as no stack too deep error).
//        uint256 lRate = rate;
        address lCollateralToken = params.token;
//        bool lNonTransferable = _nonTransferable;
//        bool lMintNft = mintNft;
//        uint256 lPromiseDays = params.promiseDays;

// TODO: gas optimization
// Idea: save ourselves from "stack too deep" by splitting this function into 2
// functions: _issueGeniusCredit, and _regulateGeniusCredit.  The regulation func
// can handle issuance limitations, end user payment transfers, and event
// emission.
//        minerCollateralToken[owner][minerIndex] = token;

//        uint256 minerKey = _v2miners.mintCreditMiner(msg.sender, newIssuedCredit,
//            lPromiseDays, lRate, lCollateralToken, lNonTransferable, lMintNft);

//        uint16 flags;
        // TODO: Non-Transferable will be set with a GENFT ability.  So we can
        // get rid of this flag being set here.
//        if (_nonTransferable) {
//            flags |= uint16(MINER_STATE_NOTX);
//        }

// TODO: make sure newGeniusMiner is covering this
// TODO: will the account's Registered User have access?
// TODO: pack dis sheit
//        if (coAccess != address(0)) {
//            if (ruAccess) {
//                flags |= MINER_STATE_RUACCESS);
//            }
//            else {
//                flags |= uint16(MINER_SHARE_PACK16_COACCESS);
//            }
//        }

// TODO: check that newGeniusMiner is handling this properly
// TODO: is there a beneficiary to the rewards?
//        if (beneficiary != address(0)) {
//            flags |= uint16(MINER_SHARE_PACK16_BENEFICIARY);
//        }

// TODO: 'unchecked' should really end here...

// TODO: gas optimization: CCC
// Since the Miners function ultimately needs to read data from Genius, can we
// supply Genius data to this contract?  I ask because the beginning of this
// {_issueGeniusCredit} function ultimately calls Genius to get the supply
// accounting (to determine the {maxSupply} of Genius), so perhaps other data
// can be grabbed in the mean time?

        // PART C: Create the Miner
        _incPopulation(newIssuedCredit);

        LibGenius.PackedNewGeniusMinerMeta memory meta
            = LibGenius.PackedNewGeniusMinerMeta({
                owner: msg.sender,
                credit: uint96(newIssuedCredit)
            });

        minerKey = _v2miners.newGeniusMiner(params, meta, comment);

        minerCredit[msg.sender][minerKey] = IVaultPublic.MinerCreditStorage({
            collateral: lCollateralToken,
            creditIssueRate: uint96(rate)
        });

        // NOTE: as mentioned in the "_issueRate" function in this contract,
        // if the issue bid rate is < 36 units, then the issue bid rate will
        // not be increased.  The DAO or Grantor must be aware of this rate
        // limitation in regards to the Collateral Token's precision.
        //
        // For example, let's take an ERC-20 that requires less than 36 units
        // to represent the market value (or credit issue rate) of a single Genito
        // unit (0.000000001 GENI / 1 Genito).  In order to pump the issue rate
        // within this Collateral Vault (StabilityPool contract), the Miner's
        // Percentile (See: Penalty.sol) must be greater than 25%.  For any
        // lower percentile, the issue rate will never pump.
        //
        // Therefore, if the market rate for GENI is less than 36 units of
        // another token, that token becomes a dangerous option for the Genius
        // DAO or Grantor to activate in the Stability Vault.  Here's an example
        // of a token that would be dangerous to use should its market value be
        // less than 36 units:
        //
        // 1 GENI = 0.000036 USDC
        //
        // USDC from Circle has a precision of 6, meaning that 0.000036 * 10^6
        // = 36 units.
        //
        // Any Credit Issue Rate under 36 units requires significant collateral
        // to mint enough Genius Credit (credit) in order to increase the DIR
        // (Credit Issue Rate) to be able to grow higher than 36 units.

        // TODO V2:
        // Is there a solution to resolve the possibility of the Native Token
        // becoming less than 36 units?  For example, is there a condition we
        // can find to give the DAO / Grantor the ability to change the Native
        // Token's Issue Rate?
        //
        // Alternatively, the DAPP UI can always wrap the Native Token, give it
        // a standard "permit" for spending, and then scale up the precision of
        // the ERC-20 so that super low prices of GENI (versus the Native Token)
        // are compatible with the CV.  Still, the Genius contract would suffer
        // the reality that the Native Token itself depends on a DAO.
        //
        // Recommendation: find a way to describe the "special condition" that
        // allows the DAO / Grantor to access a function to "reset" the Native
        // Token's value.

        // PART D: if the collateral is the native token, give the end user a
        // refund if native token is due to them--this happens when less credit
        // is issued than what was expected from their original deposit amount.

        if (lCollateralToken == address(0)) {
// TODO: VAULT_MAX_NATIVE_TOKENS -- ensure no overflow!!!
            if (msg.value < lCollateralAmount) {
                revert ErrorInsufficientDeposit();
            }

            if (newIssuedCredit != geniusCredit) {
// TODO: if this does a 'stack too deep', then perhaps we need to make this a
// separate function: 'creditUserRefund' ? ;x
                // Register a refund for the end user :)  Refunds can be
                // claimed by using the claimRefund function.
                RefundStorage memory rs = refund[msg.sender];

// TODO: VAULT_MAX_NATIVE_TOKENS -- ensure no overflow!!!
                // Prevent storage size overflow
                if (rs.amount + lCollateralAmount > MAX_USER_REFUND) {
                    revert EUnableToRefund(
                        MAX_USER_REFUND - rs.amount - lCollateralAmount);
                }
                rs.amount += uint88(lCollateralAmount);
                rs.expiration = uint40(block.timestamp + 30 days);
                refund[msg.sender] = rs;

                // Add the refunds to the system total refunds
// TODO: is there a way to just forward the refund to the user? o.O
// instead of storing this value...
// TODO: VAULT_MAX_NATIVE_TOKENS
//                uint256 caRefunds = cas.refunds;
                RefundAccounting memory ra = _cacheRefundAccounting();
                if (ra.refunds + lCollateralAmount > MAX_TOTAL_REFUNDS) {
                    revert EUnableToRefund(MAX_TOTAL_REFUNDS
                        - ra.refunds - lCollateralAmount);
                }

                ra.refunds += lCollateralAmount;
                _saveRefundAccounting(ra);

//                caRefunds += uint88(msg.value - lCollateralAmount);
//                if (caRefunds > type(uint88).max) {
//                    revert EUnableToRefund(lCollateralAmount);
//                }
//// TODO: VAULT_MAX_NATIVE_TOKENS
//                cas.refunds = uint88(caRefunds);

//                nativeTokenRefund[msg.sender].amount += uint96(msg.value - lCollateralAmount);
//                nativeTokenRefund[msg.sender].expiration = uint40(block.timestamp + 30 days);
//                totalNativeTokenRefunds += (msg.value - lCollateralAmount);

// TODO: end of "let's make sure there's no STD" (Stack Too Deep)
            }
        }

        // Else any other ERC20
        else {
// TODO: CHECK THE RETURN VALUE!  Older tokens will not revert if there is a
// balance issue, but instead, they will simply return 0 or false.  Therefore,
// check this :)  Research the ERC20 implementation for some of the oldest
// ERC20s.

// TODO: is this the proper way to handle the return value for ERC20s?
// {safeTransfer} will not return a value and it assumes that non-reverting
// calls are successful >[
// https://github.com/OpenZeppelin/openzeppelin-contracts/blob/master/contracts/token/ERC20/utils/SafeERC20.sol
            IERC20(lCollateralToken).safeTransferFrom(msg.sender, address(this),
// TODO: VAULT_MAX_NATIVE_TOKENS -- ensure no overflow!!!
                lCollateralAmount);
// TODO: implement checking the return value
        }
        } // end unchecked

// TODO: do the pump sooner as to save the end user gas incase the code reverts

        // PART E: write updated Credit information to storage
        if (col.rate != MAX_ISSUE_RATE) {
            col.rate = uint128(_pumpIssueRate(rate, newIssuedCredit));
            if (col.rate == MAX_ISSUE_RATE) {
                // Alert everyone that the maximum rate has been reached.
                // The Grantor / DAO / community must be aware of this so
                // that they can consider issuing a 'wrapped' token that
                // will adjust the precision of the collateral token so that
                // it can be properly accepted into the Vault without over-
                // flowing the acceptable rate size.
                emit VaultIssueRateLimit(params.token);
            }
        }

//        col.rate = uint96(rate * (
//            PHI_NPOW_6 * _v2calendar.shareWeight(rewardShares)
//            + PREMIUM_PRECISION * PHI_PRECISION
//        ) / (PREMIUM_PRECISION * PHI_PRECISION));

//        col.latestIssueBidRate = lRate *
//            (PHI_NPOW_6 * _v2calendar.shareWeight(rewardShares) +
//                (PREMIUM_PRECISION * PHI_PRECISION)) /
//            (PREMIUM_PRECISION * PHI_PRECISION);
        col.when = uint64(block.timestamp);
        creditRate[params.token] = col;

// TODO: calculate that overflow is not possible, and document.  Likely, it is
// not logically possible due to newIssueCredit being "sized down" to fit the
// remaining amount of collateral available in the Collateral vault and the
// Total Credit amount permitted.
        unchecked {
            // Overflow not possible: prior code within function checks
            cas.issued += uint80(newIssuedCredit);
            creditAccounting[params.token] = cas;

            // Overflow not possible: total.issued + newIssuedCredit > 88 bits
            // will never happen within the 1,000-year requirements of Genius.
            // Around Genius year 1,000 there will be ~83 bits of credit issued
            // at maximum.
            // if (total.issued + newIssuedCredit > VAULT_MAX_SYSTEM_CREDIT) {
            total.issued += uint88(newIssuedCredit);
        }
        totalCredit = total;

//        col.issuedGenitos += newIssuedCredit;
//        col.lastIssuance = block.timestamp;
//        _saveCollateral(collateral[lCollateralToken], col);

//        msg.sender, newIssuedCredit,
//            lPromiseDays, lRate, lCollateralToken, lNonTransferable, lMintNft);

// TODO: cap the token amount to type(uint96).max
        emit MiningCreditIssued(
            msg.sender,
            uint24(minerKey),
            params.token,
// TODO: VAULT_MAX_NATIVE_TOKENS -- ensure no overflow!!!
            uint96(lCollateralAmount),
            uint64(newIssuedCredit)
        );//,
// TODO: fix the stack too deep issue that this causes :)  use less stack xD
//            uint96(col.latestIssueBidRate));

//        emit CreditIssued(lCollateralToken, lCollateralAmount,
//            msg.sender, rate, col.latestIssueBidRate, _redeemRate(lCollateralToken));
    }

    /**
     * @dev Genius function to Redeem Collateral for a Release Shares caller
     */
    function releaseSharesRedeem(
        address minerOwner,
        uint256 minerKey,
        address beneficiary,
        uint256 rsFee,
        uint256 premiumDays
    ) external returns(uint256 settledGenius) {
// TODO: move to external function section
// TODO: nonreentrant?? does it need to be?  probably if Native Token is the
// token that gets redeemed... =X
        if (msg.sender != GENIUS_CONTRACT_TOKEN) {
            revert EUnauthorized();
        }

        // STEP 1: get the token that we will settle credit for
        address token = minerCredit[minerOwner][minerKey].collateral;

        // We will not settle Genius Credit when the collateral token is the
        // Genius token itself.  The reason for this is the Genius Credit rule
        // that Genius Credit (a virtual token!) may never enter the Normal
        // Supply.
        if (token == GENIUS_CONTRACT_TOKEN) {
            settledGenius = 0;
        }

        else {
            // STEP 2: settle the Genius Credit for this collateral token
            settledGenius = _settleGeniusCredit(
                LibGenius.PackedSettleGeniusCredit({
                    beneficiary: beneficiary,
                    genius: uint96(rsFee),
                    token: token,
                    premiumDays: uint16(premiumDays),
                    // Minting the NFT will be handled in the Rewards contract
                    mintNft: 0,
                    unused: 0
                }),
                creditAccounting[token]
            );
        }
    }

    /**
     * @notice Do not use if packed.token is GENIUS_CONTRACT_TOKEN
     *
     * @dev settle genius credit for the specified collateral
     * @param packed parameters: LibGenius.PackedSettleGeniusCredit
     * @param ca is the credit accounting data for the collateral token
     * @return effectiveGenius the effective amount of Genius that was settled.
     * This amount may differ than the amount requested to be redeemed.
     */
    function _settleGeniusCredit(
// TODO: don't do redundant loading of collateral and such
// TODO: is there any possible way to make this calldata? :(  it seems not possible
// only because the function is being called internally :(
        LibGenius.PackedSettleGeniusCredit memory packed,
        CreditAccountingStorage memory ca
// TODO: for dapp UI security, consider only allowing a 'beneficiary' to be
// passed when a Genius contract is calling {settleGeniusCredit}.  When the
// general public is calling this function, then force msg.sender.
//     * @param  beneficiary the beneficiary to receive the collateral
//     * @param  colToken the collateral to settle credit for
//     * @param  settleAmount the amount of genius credit to settle
//     * @param  settleFeeDays the amoutn of settlement fee days
//     * @param  mintNft if true, the end user has a chance of minting an NFT.
//        address beneficiary,
//        address colToken,
//        uint256 settleAmount,
//        uint256 settleFeeDays,
//        bool mintNft
    ) internal returns(uint256 effectiveGenius) {
// TODO V2:
// We must check whether any of these ERC20 tokens return False when transferring for
// the "Settle Genius Credit".  If false, then we must revert the Settle functions.
// SafeERC20 (from OZ?) can wrap the ERC20 to ensure it reverts if False is returned.
//
// ^-- we must do the same for the functions that Issue and Clear credit.  The tokens
// must successfully transfer.
//
// TODO: implement a maximum amount of credit that can be settled at once.  Perhaps this should be
// 1/phi'th of the limit to how much credit can be issued within 1 transaction.  By doing this, we
// enforce that the Redeem Rate does climb up more and more for each subsequent settler :)

        // STEP 0: ensure there is credit that can be settled for this token!
        // NOTE: if the collateral does not exist, then the amount of credit
        // outstanding will be calculated as 0, and we will revert.
        unchecked {
            effectiveGenius = _min(packed.genius, ca.issued - ca.settled);
        }
//        uint256 unsettledCredit = col.issuedGenitos - col.settledGenitos;

        // NOTE: since this is an internal function that can be used from
        // multiple external wrappers, let us not fail if the amount of
        // unsettled credit is 0.  Instead, return 0 as the miner settlement
        // amount because nothing had (could have) been settled.
        //require(unsettledCredit > 0, "U");

        // For all general purposes of settling Genius Credit, we will revert
        // if there is no credit to settle by the public.
        //
        // However, we will not revert if the public is not calling this
        // functionality.  For example, the Genius contract will call this when
        // an RS Premium will be paid to the end user (via credit settlement)
        // during the Release Shares functionality.  We must not interrupt the
        // execution when the Genius contract is settling Genius Credit.
        if (effectiveGenius == 0) {
// TODO: or will the msg.sender be GENIUS_CONTRACT_REWARDS when Release Shares happens?
            if (msg.sender != GENIUS_CONTRACT_TOKEN) {
                revert ENoCreditOutstanding();
            }
            // Else escape this execution; the remaining functionality is not
            // necessary.
            return 0;
        }

// TODO: discussion
// What if we only ever allowed 98.38% (1 - phi/100) of the Collateral to ever
// be removed (with 1 single instance of removal/settlement) from the Vault?
// Could this easily compound with the tokenomics for a desirable rising in
// price?
        if (effectiveGenius > VAULT_MAX_GENIUS_SETTLED) {
            effectiveGenius = VAULT_MAX_GENIUS_SETTLED;
        }

        // Settlement Amount = MIN(Param:settlementAmount, collateral.issuedGenitos - collateral.settledGenitos)
//        effectiveGenius = packed.genius < unsettledCredit ? packed.genius : unsettledCredit;

        // STEP 1: calculate the amount of Collateral to Unlock from the GENI
        uint256 remainsInVault;
        uint256 releaseTokens;

        unchecked {
            uint256 cachedRedeemRate = _redeemRate(ca, packed.token);
            // Overflow not possible.  The maximum value is:
            // = 2^64-1 * max theoretical redeem rate of 128 bits --> 192 bits
            uint256 unlocked = effectiveGenius * cachedRedeemRate
                / GENIUS_PRECISION;
            console.log("Unlocked from Contract: ", unlocked);
// TODO: gas optimization
// Is there even a need to save the 'premium' to memory when it's only accessed
// once?  Check this for {clearGeniusCredit}, too.
            uint256 premium = redeemPremium(packed.premiumDays) * _weight(effectiveGenius) / PHI_PRECISION;
            console.log("Premium from contract: ", premium);

            // Overflow not possible.
            // Maximum Value = max unlocked (<162.11 bits)
            //      * PHI_2_POW_2 * 4900 / 36000 --> <251.4 bits
            uint256 fullPremium = unlocked * premium / PHI_PRECISION;
            console.log("Full Premium from contract: ", fullPremium);

            if (_v2genius.phase3()) {
                uint256 extraRevenueCollateral = fullPremium / 2;
                remainsInVault = fullPremium - extraRevenueCollateral;
                console.log("remainsInVault from contract: ", remainsInVault);

                uint256 extraRevenueGeni = effectiveGenius * premium / (2 * PHI_PRECISION);
                console.log("extraRevenueGeni from contract: ", extraRevenueGeni);
                if (msg.sender != GENIUS_CONTRACT_TOKEN) {
                    _v2genius.exile(msg.sender, extraRevenueGeni);
                }
                _v2calendar.increaseRevenue(extraRevenueCollateral);
            }
            else {
                remainsInVault = fullPremium;
            }
// TODO: possible bug...
// Then what amount of GENI is the minimum to settle that will result in the
// "remains in vault" to be 1 atomic unit of the collateral?  In this case, it
// should be noted somewhere that the ERC20 that is accepted by the vault MUST
// BE some token wrapped so that it uses 18 decimals of precision.
            if (remainsInVault == 0) {
                revert EGeniusSettlementTooSmall();
            }

            // STEP 2: update the acccounting to reflect the settlement
// TODO: don't we need to divide by the GENIUS_PRECISION ?  Probably not because
// we already did when calculating `unlocked`; however, we should go for the
// option that does not lose accuracy...  (this may be why {clearGeniusCredit}
// does not remove the precision decimals until later...)
            releaseTokens = unlocked - remainsInVault;
            ca.settled += uint80(effectiveGenius);
// TODO: gas optimization: is it less on gas to directly set
// creditAccounting[packed.token].settled = ca.settled?

            // Save state variables
            totalCredit.settled += uint88(effectiveGenius);
            creditAccounting[packed.token] = ca;
        } // end unchecked

        // STEP 3: redeem the Collateral Tokens for the GENI
        //
        // The tokens are always burned unless this function were called from
        // within a Genius contract.  In those cases, the Genius contract will
        // hold the responsibility of managing the token supply and accounting.
// TODO: I believe that only Release Shares needs this?

// TODO:
// So far, only the main Genius contract ultimately calls {_settleGeniusCredit}

//        if (msg.sender != GENIUS_CONTRACT_REWARDS &&
//            msg.sender != GENIUS_CONTRACT_MINERS) {

        // STEP 3: payout the collateral to the user (beneficiary) who is
        // settling the Genius Credit.

        // But if there is no beneficiary, then do nothing.  Therefore, all of
        // the tokens will remain in the Vault.
        if (packed.beneficiary == address(0)) {
// TODO: ^-- is it more gas efficient to have this blank scope?  Or is it more
// efficient to do != address(0) ?
        }

        // Transfer the collateral to the beneficiary
        else {
            if (packed.token == address(0)) {
                // Transfer the Native Token
// TODO: gas optimization
// Possibly remove the nonReentrant modifier and use a mutex here.  To prevent
// a reentrancy attack that will drain all native tokens from the Vault!
                (bool success,) = payable(packed.beneficiary)
                    .call{value: releaseTokens}("");

                if (!success) {
                    revert ENativeTransfer({
                        to: packed.beneficiary,
                        amount: releaseTokens
                    });
                }
            }

            // Else transfer the ERC20
            else {
// TODO: research:
//
// What is the effect of settlement of GENI for GENI w/ beneficiary == null?
// (i.e. POB settlement.)  We may need to _exile the CV's GENI balance (the
// `releaseTokens` amount plus the `remainsInVault` amount) since those tokens
// are currently in the Genius Supply.
//
// TODO: research: how do we handle issueGeniusCredit when beneficiary is not
// null and Genius is settled with Genius.

// TODO: if this is Genius v2 token, shouldn't we use IERC1618 ???  I believe so!
// Also, when Genius v2, is there any additional accounting we need to do?

// TODO: CHECK THE RETURN VALUE!  Older tokens will not revert if there is a
// balance issue, but instead, they will simply return 0 or false.  Therefore,
// check this :)  Research the ERC20 implementation for some of the oldest
// ERC20s.
                console.log("releaseTokens from contract: ",releaseTokens);
                console.log("contract collateral balance from contract: ", IERC20(packed.token).balanceOf(address(this)));
                IERC20(packed.token).safeTransfer(
                    packed.beneficiary,
                    releaseTokens
                );

// TODO: implement: how do we determine if the ERC20 actually did not transfer?
// is there a way to check besides having an additional CCC to check the balance
// of the user's account being less than it was before the transfer?
//                if (!success) {
//                    revert ETransfer({
//                        to: packed.beneficiary,
//                        amount: releaseTokens
//                    });
//                }

// TODO: unit test: attempting to set packed.token to the Genius contract must
// result in this function reverting.  Therefore, this condition should not be
// possible.
//                if (packed.token == GENIUS_CONTRACT_TOKEN) {
//                    // To prevent the CV's GENI rate from "pumping" as a result
//                    // of settlement / redeeming, the amount that was supposed
//                    // to remain in the vault will now go to the Treasury.
//
//                    // Prevent GENI's Collateral value from "pumping" so that it
//                    // remains 1-to-1 with GENI collateral and GENI credit.
//                    remainsInVault = _min(
//                        remainsInVault,
//                        IERC20(packed.token).balanceOf(address(this))
//                    );
//
//                    if (remainsInVault != 0) {
//                        _v2genius.transferToTreasury(address(this), remainsInVault);
//                    }
////                    IERC20(packed.token).safeTransfer(oaBeneficiary, remainsInVault);
//                }
            }
        }

// TODO: changes should be much higher when "benevolence" is done!
        // STEP 4: register the beneficiary's chance to mint a Genius NFT.  Do
        // not attempt to mint if the beneficiary is the null account.
        if (packed.mintNft != 0 && packed.beneficiary != address(0)) {
            _v2nftController.mintNft(PackedMintNft({
                recipient: packed.beneficiary,
                chances: uint96(PHI_NPOW_3),
// TODO: all mode constants should already be 8 bit
                mode: MODE_GENIUS,
                weight: uint88(effectiveGenius),
                salt: 50000
            }));
        }

// TODO: it seems that there will always be an amount that "Remains In Vault".
// What do we do with this collateral once the Collateral Vault is emptied?
//
// I believe the best answer is: the Collateral remains there for anyone to grab
// by first issuing more credit.  Once a Miner Clears its Credit *and the amount
// issued is 0*, then someone can receive that stuff ;x

// TODO: remove the extra variables that were preventing Stack Too Deep.  They
// may not be necessary any more with the new implementation.
//        address colToken2 = packed.token;
//        emit CreditSettled(colToken2, releaseTokens, packed.beneficiary,
//            effectiveGenius, _redeemRate(ca, colToken2));

        emit CollateralRedeemed(
            packed.token,
            packed.beneficiary,
            uint64(effectiveGenius),
            uint104(releaseTokens),
            uint128(_redeemRate(ca, packed.token))
        );
// TODO: the above event combines the logged info below.  Since the only other
// functionality that uses {_emitNewRedeemRate} is the Clear Genius Debt function,
// perhaps update that to include the 'new redeem rate'?  UI Dev should just know
// that if they wanna graph the Redeem Rate over time, they gotta look for 2
// events instead of 1.
// TODO: JOHNATHAN: ^-- I hope this is acceptable from a UI dev's perspective ;x
//        _emitNewRedeemRate(
//            mc.collateral, _redeemRate(cas, mc.collateral));


// since this is a named variable, we may not need to do this
//        return effectiveGenius;
    }

    /**
     * @dev implemented to prevent stack-too-deep :)
     */
    function _emitNewRedeemRate(address token, uint256 rate) internal {
// TODO: event kinda needs the collateral ;D
        emit NewRedeemRate(token, uint128(rate));
    }

    /**
     * @dev implemented to prevent stack-too-deep :)
     */
    function _emitMiningCreditClear(
        PackedClearGeniusCredit calldata param,
        IVaultPublic.MinerCreditStorage memory mc,
// TODO: gas optimization
// Since these are already packed/truncated later, let's just do that here?  If
// we can defeat the Stack Too Deep...
        uint256 collateralReturned,
        uint256 premium,
        uint256 netGeniusCredit
    ) internal {
        unchecked {
            emit MiningCreditClear(
                param.owner,
                uint24(param.minerKey),
                mc.collateral,
                // Collateral amounts
                // returned: (to the user)
                uint96(collateralReturned),
                // premium: (remains in the vault and not returned to the user)
                // ...unless this is GENI :)
                uint96(premium),

                // Credit amounts
                // gross cleared (Miner's Genius)
                param.genius,

                // Credit Returned: the amount settled/cleared
// TODO: currently, this is the netGeniusCredit.
                // returns (Credit that became GENI and sent to the user)
                // ...hmm, maybe this is genius - netGeniusCredit?
// TODO: `netGeniusCredit` should be documented, defined, and actual return value's
// name must be non-ambiguous!  I have a feeling it is currently ambiguous.
//
// TODO: research that this is the right amount!
                uint64(netGeniusCredit),

                // Credit Released: this is the amount given up into circulation.
                // Shouldn't this be done on the contract that calls this function?
                // maybe...
// TODO: ^-- heh.  at the moment, this will just be the Miner's Genius - netGeniusCredit
                uint64(param.genius - netGeniusCredit),

                // Credit Premium: ahhhh yes!  we forgot
// TODO: ah yes!  the credit premium... forgot to remove this :)  TODO: remove it and
// set it below!  at the moment, param.genius will be used.
                uint64(param.genius),

                // New Redeem Rate as a result of credit being cleared. Should
                // the user really spend the gas to log this?
// TODO: --^
//                    uint96(_redeemRate(cas, mc.collateral)),

                // Benevolence
                param.benevolence
            );
        } // end unchecked
    }

    /***************************************************************************
     *
     * PRIVATE FUNCTIONALITY -- Abstract Contracts ONLY!!!
     *
     * For abstract contracts, the private functionality will be within their
     * very own section.  If this contract is not abstract, do not implement
     * private functions, and remove this comment block!
     *
     **************************************************************************/

    // /**
    //  * @dev saves values from a NativeTokenRefundCache into a NativeTokenRefund
    //  * @param refundStore "NativeTokenRefund" object to be loaded
    //  * @param refundCache "NativeTokenRefundCache" object to be populated with storage data
    //  */
    // function _saveNativeTokenRefund(
    //     NativeTokenRefund storage refundStore,
    //     NativeTokenRefundCache memory refundCache
    // ) internal {
    //     refundStore.amount = uint96(refundCache.amount);
    //     refundStore.expiration = uint40(refundCache.expiration);
    // }
}
