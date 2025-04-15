// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-IERC20Permit.sol";
import "./Core.sol";

/*******************************************************************************
 *
 * MINERS CONTRACT
 *
 * The policies and procedures for creating and managing Genius Miners.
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

// TODO: these may be still in use.  Check when cleaning up the code...
error EOverLegacyMaximum();
error ENeedRewardShares();
error EInvalidExodusContract();
error EInvalidBenevolenceContract();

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

interface ICalendarV1 {
    function shareRate() external view returns(uint256);
}

// Version 1 interfaces to remove

// TODO V2: use this damn interface!!! :)  Will need to update the exodus and
// benevolence definitions to support callback parameters.
//
// IF this interface is still unused, remove it.
interface IGeneral {
    /*
     * @param address  communicates the msg.sender so the receiving contract
     *                 knows who originated this function and is the beneficiary
     *                 for anything that results in the contract's exodus
     *                 function.
     * @param uint256  the amount of Genitos that were burned.
     * @param calldata array of all of the owner's (beneficiary's) miners
     *                 that were exodused, and thus, have exodus=true set.
     */
// TODO: figure out what format of Miners that "exodus" will receive.  Probably better to receive the full
// Miner format... and ya it'll be better as packed call data, right???  For now, the Legacy struct will
// be used.
    function exodus(address beneficiary, uint256 amountGenitos,
        LibGenius.LegacyMiner[] calldata miners) external;

    /*
     * @param account  communicates the msg.sender so the receiving contract
     *                 knows who originated this function and is the beneficiary
     *                 for anything that results in the contract's benevolence
     *                 function.
     * @param settleCollateral address of settlement collateral token
     * @param tokenAmount token amount for benevolence
     * @param principalWeight weight of principal
     */
    function benevolence(
        address account,
        address settleCollateral,
        uint256 tokenAmount,
        uint256 principalWeight
    ) external;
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

// TODO: many of these may be deprecated
/* ~ CONSTANTS ~ */

// TODO V2: move these constants to a "numbers" file.  These take up a lot of
// contract space!!  But of course, keep "PHI" because it is a way to signal
// that this contract is part of the Genius ecosystem :)

uint256 constant LGENI_GENI_DIFF_PRECISION = 1000000000;
// 10 ** 18
//    uint256 internal constant SHARE_PRECISION = 1000000000000000000;

// 4.444 Million LGENI (10^18 precision)
uint256 constant MINER_MAX_LEGACY = 4444000000000000000000000;

// TODO: consider giving Genius in the form of a miner for people "migrating".
// (free miner! limited while supply lasts! miner is 365 days! -- yea, keep people watchin...)
// how can YOU get it?  1) buy GENI V1, 2) create a miner, 3) migrate dat miner!
// ...make sure people understand miner must end on or after day 555.

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract Miners is GeniusCore {
    constructor() {
        // Pre-Genius Contracts
//        _legacyGenius = IERC20(GENIUS_CONTRACT_LEGACY);

        // Genius contracts
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);
// TODO: calling a function by using _v2gift will add 40 bytes of contract byte code
//        _v2gift = IGiftPublic(GENIUS_CONTRACT_GIFT_TOKEN);

        // Migration Genius v1 contract state
        g_share.rate = uint64(ICalendarV1(V1_GENIUS_CONTRACT_CALENDAR).shareRate());
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
//    IERC20 internal immutable _legacyGenius;

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    IAuctionsAccess internal immutable _v2auctions;
    ICalendarAccess internal immutable _v2calendar;
    ICollateralAuctionsAccess internal immutable _v2collateralAuctions;
    IVaultAccess internal immutable _v2vault;
//    IGiftPublic internal immutable _v2gift;

    /***************************************************************************
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/

    event ProofOfExodus(address callbackContract,
        address beneficiary, uint256 amountGenitos, uint256 totalMiners);

    // V2 Genius
// TODO: implement main interface for primary account registering Users
    event AccountUserRegistration(address indexed account, address indexed registeredUser);
    event AccountUserReplaced(address indexed account, address indexed newRegisteredUser);

    // A non-auction transfer -- Transfer to the Registered User or Co-Owner
// TODO: implement
    event MiningTransfer(
        address indexed powner,
        uint24 minerKey,
        address indexed newOwner,
        uint24 newMinerKey
    );

// TODO: implement moar...
    event MinerNew(
        address indexed powner,
        uint24 minerKey,
        uint24 startDay,
        uint16 promiseDays,
        uint64 genius,
        uint8 shareFlags,
        uint88 shares
    );

// TODO: consider moving the "miner GENFT ability" stuff into a new contract? :(
// this will include the share tokenization stuff... then there will be cross-
// contract calls and extra costs ;(

    event MiningExtension(
        address indexed powner,
        uint24 minerKey,
        uint16 newPromiseDays
    );

    event MinerCancel(
        address indexed powner,
        uint24 minerKey,
        uint64 genius,
        uint16 promiseDays,
        uint8 shareFlags,
        uint88 shares
    );

    event MinerUpgraded(address indexed powner, uint24 minerKey, uint64 genius,
        uint88 shares);

// TODO: consider removing for a "special" flag that prevents the miner from ending =X
    event MinerNonTransferable(address indexed powner, uint24 minerKey);

    // Previously, the Miner was not guaranteed.  And now the Miner will be
    // guaranteed!
    event MiningNowGuaranteed(address indexed powner, uint24 minerKey);

    /**
     * @dev Non-Miner related events.  These have to do with the overall Genius
     * economy and are mostly here to reduce the number of CCCs.
     */

    event NewShareRate(uint24 cgd, uint64 shareRate);

    /***************************************************************************
     *
     *
     * Storage Data Structures
     *
     *
     **************************************************************************/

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

// TODO: we need to find a way to restrict ERA mining -- like, allow the
// Miner's Share beneficiary to also call the ERA mining function?

//    struct MinerStorage {
//        uint8 state;
//        uint64 genius;
//        uint16 promiseDays;
//        uint88 share;
//        uint24 startDay;
//        uint24 eraStart;
//        uint32 premiumStart;
//    }

// TODO: GAS OPTIMIZATION!
// Is there a way to save gas here?  Or are we doomed for the first Miner
// created to cost more? :(

    // When creating miners, you will have to grab the Next Miner Key from here.
    // When ending a miner, you may avoid reading this from storage by looking
    // at the Miner State Flag for `ruAccess`.
    struct MinerAccountStorage {
        address registeredUser;
// TODO:
// NOTE: these should be 20 bit numbers.........
// max is ~1 million miners per account.
// Fits great into uint64 bit, but 4 bits unused -- could be part of "reserved" bits???
//  ... that gives 28 reserved bits.
        uint24 nextMinerKey;

// TODO: it may not be feasible to store the oldest miner :(  in this case, perhaps the
// UI should keep an account of this value?  The best this contract can do is just check
// whether or not a miner is the first one :|  or store whether the oldest miner key
// is known or not... for example, the value is 0 if the oldest miner is 'unknown' (and
// the interface should start checking the oldest miner from zero), and if the oldest
// miner value is POSITIVE, then the oldest miner key is known =X
//
// TODO: remove the value if a solution isn't found ;(
        uint24 oldestMinerKey;
        uint24 minerCount;
// TODO: program access for GAN
// TODO: may need to update the specs on the new size of `unused` and the
// `oldestMinerKey` addition.
        uint24 unused;
    }

    // Avoid reading this from storage by inspecting the Miner State Flag for
    // `reserved` and `lemClaimed`.
// TODO: need function to read and set the Reserved data.
// NOTE: if the owner has not permitted access, then only the LEM Claim Day is
// read.  The other values are zeroed.

// TODO: probably better to name this Extra Storage :\
    struct MinerReservedStorage {
        uint24 rsPremiumDay;
        // Can be set only during Miner creation
        uint160 creation;
        // Can only be set *after* Miner creation
        uint72 reserved;
    }

// TODO V2: remember, when the RRC needs to get a miner from storage, we must
// give it the Legacy struct.

//// TODO V2: shouldn't these all be inside of include files...?  Because that
//// would really save a lot of programming space... :)
//    struct Miner {
//        // slot 1: 256
//        bool policy;
//        bool auctioned;
//        bool exodus;
//        uint16 startDay;
//        uint16 promiseDays;
//        uint16 rsPremiumDay;
//        uint88 rewardShares;
//        uint96 penaltyDelta;
//
//        // slot 2: 208
//// TODO V2: nonTransferable miners will have a "mapping" that says where the
//// interest (if any) will be sent to.  If there is no record in the mapping,
//// then the end user receives all of their interest.
////
//// mapping(address => Embassy) public interestTransfers
//// Where Embassy is a struct copy from the DAO.  Perhaps "Embassy" can just be
//// the Embassy's account address or Array Index.  Embassies should have 3
//// accounts that handle changes to the DAO:
////      1 of 3 -> President (can be removed at any time)
////          -> Vice President (cannot vote differently than the President)
////      2 of 3 -> Congressional Representative (can be removed at any time)
////      3 of 3 -> Treasurer
////
//// NOTE: there is no "judicial" or "justification" representative.  Users of the
//// contract may not enforce judgement or anything beyond someone's will.
////
//// This will allow GENFTs to specify an owner of the miner's interest.  For
//// example, let's say someone transfers their miner to a GENFT, or they create a
//// miner from the GENFT contract (e.g. the DAO).  If the GENFT holds onto the
//// miner, then chances are that miner.nonTransferable = true and interestMapping
//// will say that the USER account (or the GENFT) gets the interest.
//        bool nonTransferable;
//        uint40 ended;
// // in genitos (10^9)
//        uint64 principal;
//        uint96 debtIssueRate;
//    }

    /***************************************************************************
     *
     *
     * Memory Data Structures
     *
     *
     **************************************************************************/

    struct AdvShare {
        uint256 amount;
        uint256 pending;
        uint256 rate;
    }

    struct BasicShare {
        uint256 amount;
        uint256 pending;
        uint256 mining;
    }

    /***************************************************************************
     *
     * LEGACY
     * GENIUS V1 STATE DATA
     * --> These will all be deprecated
     *
     **************************************************************************/

    // V1 DEPRECATED: this is the old miner storage.
//    mapping(address => Miner[]) _minerStore;

    /***************************************************************************
     *
     *
     * PUBLIC ACCESS STATE DATA
     *
     *
     **************************************************************************/

// TODO: consider making 'public' since there's no complex packing
    mapping(address => MinerAccountStorage) public minerAccount;

    // Does the Miner have a co-owner account that can receive Miner ownership?
    // To avoid unnecessarily reading this mapping, inspect the Miner Storage
    // Share Flags to see if the coOwner flag is set.
    mapping(address => mapping(uint256 => address)) public minerCoAccess;

    // Does the Miner have a beneficiary account to where all rewards are sent?
    // To avoid this check, inspect the Miner Storage Share Flags to see if the
    // beneficiary flag is set.
    mapping(address => mapping(uint256 => address)) public minerBeneficiary;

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

    AdvShareStorage public g_share;
    BasicShareStorage public g_basicShare;

    // Maps the Owner (address) and Miner Key (uint256) to the MinerStorage struct
// TODO: gas optimization -- use arrays? :D  what are the trade-offs?
    mapping(address => mapping(uint256 => LibGenius.MinerStorage))
        public minerStorage;

// TODO: make a view that grabs the reserved data *ONLY IF* the owner allows it
// likewise, make a view that sets the reserved data *ONLY IF* owner permits
    mapping(address => mapping(uint256 => MinerReservedStorage))
        internal _reservedStorage;

    // EXAMPLES OF WHEN CONTRACTS MAY WANT TO USE RESERVED DATA:
    //
    //      1. An address (uint160) is recorded as the "original account" that
    //          reserved the data.
    //      2. A contract wants to "leave its mark" that it interracted with a
    //          miner at some point.  Perhaps some contracts won't want to allow
    //          a Miner to interact with the contract twice without checking the
    //          contract's own state data?  For this to remain true, all future
    //          GENFT contracts (and GAN contracts) must enforce this or abandon
    //          it.

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

// TODO: remove this if there's only 1 use of this modifier
    modifier onlyExodusContract {
        if (msg.sender != GENIUS_CONTRACT_EXODUS) {
            revert EUnauthorized();
        }
        _;
    }

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev Combines both {activatePendingShares} and {increaseShareRate} so
     * that the Calendar can do only 1 CCC instead of 2.
     */
    function calendarSummarize(uint256 increase) external {
        if (msg.sender != GENIUS_CONTRACT_CALENDAR) {
            revert EUnauthorized();
        }
        _updateShares(increase);
    }

    /**
     * @dev gas-optimized procedure to update the Shares accounting and increase
     * the rate of buying Genius Shares with GENI token.
     * @param _rateIncrease is the amount that the share rate will increase
     */
// TODO: ensure that no calling functions are calling this internal function
// with _rateIncrease = 0.
    function _updateShares(uint256 _rateIncrease) internal {
        // STEP 1A: update advanced share accounting
        AdvShareStorage memory shareData = g_share;
// TODO: gas optimization
// Is there any way to get rid of storing _rate into memory? =X
        uint256 _rate;
        if (shareData.pending != 0) {
            unchecked {
                shareData.amount += shareData.pending;
            }
            shareData.pending = 0;

            // SETP 1B: Save the `_rate` so we can signal to the code to update
            // the Share Rate even if there were no pending advanced shares.
            _rate = shareData.rate;

            // STEP 1C: increase the share rate
            if (_rate != MAX_SHARE_RATE) {
                // If the rate has not yet hit the maximum, then increase the
                // share rate and ENSURE THAT IT DOES NOT GO BEYOND THE MAXIMUM
                // ALLOWABLE VALUE :)
                unchecked {
                    shareData.rate += uint64(_rateIncrease);
                }

                if (shareData.rate > MAX_SHARE_RATE) {
// TODO: gas optimization
// Does this need to be unchecked?  I doubt it since they are the same sizes...
                    shareData.rate = MAX_SHARE_RATE;
                    emit NewShareRate(
                        uint24(currentGeniusDay()),
                        MAX_SHARE_RATE
                    );
                }
                else {
                    emit NewShareRate(
                        uint24(currentGeniusDay()),
                        shareData.rate
                    );
                }
            }

            // Save the share data to storage
            g_share = shareData;
        }

        // STEP 2A: update basic share accounting
// TODO: is it more gas efficient to load g_basicShare to memory, alter that
// memory slot, and then save it?
        BasicShareStorage memory basicData = g_basicShare;
        if (basicData.pending != 0) {
            unchecked {
                basicData.amount += basicData.pending;
            }
            basicData.amount = 0;
            // Save the BASIC data to storage
// TODO: gas optimization
// Surely, somewhere the new accounting amount for basic shares is NOT being
// saved....right?  Or too many reads are going on.  Research this and
// find a way to optimize for gas.
            g_basicShare = basicData;
        }

        // STEP 3: if the Share Rate was not already increased, then perform the
        // increase here.
        if (_rate == 0) {
            _rate = g_share.rate;

            // But do not increase the rate if it is already at the maximum
            // value permitted.
            if (_rate != MAX_SHARE_RATE) {
                unchecked {
                    _rate += _rateIncrease;
                }

                // FINALLY: save the new share rate to storage
                if (_rate > MAX_SHARE_RATE) {
                    g_share.rate = MAX_SHARE_RATE;
                    emit NewShareRate(
                        uint24(currentGeniusDay()),
                        MAX_SHARE_RATE
                    );
                }
                else {
                    g_share.rate = uint64(_rate);
                    emit NewShareRate(
                        uint24(currentGeniusDay()),
                        uint64(_rate)
                    );
                }
            }
        }
    }

    /**
     * @dev Offers a Miner to be Auctioned
     */
    function auctionOfferMiner(
        address _owner,
        uint256 _key,
        address _token
// NOTE: keep the 'firstBid' as uint256 -- because Collateral auctions will need
// to cast to a larger size.
    ) external returns(uint256 firstBid) {
// TODO: non reentrant?  may not be necessary considering Auctions is calling this, and
// auctions may be nonReentrant...

// TODO: if contract space runs out, consider moving some of this functionality
// into the Auction contract.

// TODO: if many functions check for the same contract's privilege, consider
// creating a modifier :)

// TODO: does it cost less to cache msg.sender? o.O  asking for a friend
        if (
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_COLLATERAL_AUCTIONS
        ) {
            revert EUnauthorized();
        }

        if (_key > MAX_MINER_KEY) {
            revert EInvalidMinerKey();
        }

        // STEP 1: verify that this Miner may be offered for auction
// TODO: perhaps this can be a 'view' in LibGenius.  CollateralAuction.sol could
// really use this!
        LibGenius.MinerStorage memory miner = minerStorage[_owner][_key];

// TODO: consider NOTX being "credit auction"?  We have no real use for NOTX,
// except GUARANTEED doesn't allow any modifications ;x


        // TODO -- temp dev functionality
//        if (miner.state & MINER_STATE_EXODUS != 0) {
//            revert("Miner is in Exodus state");
//        }
//
//        if (miner.state & MINER_STATE_NOTX != 0) {
//            revert("Miner is non-transferable");
//        }
//
//        if (miner.state & MINER_STATE_AUCTION != 0) {
//            revert("Miner is already in auction");
//        }
//
//        if (miner.state & MINER_STATE_GUARANTEED != 0) {
//            revert("Miner is guaranteed");
//        }
//
//        if (miner.promiseDays == 0) {
//            revert("Miner has ended or been deleted");
//        }
//
//        if (miner.startDay + miner.promiseDays <= currentGeniusDay()) {
//            revert("Miner's promise period has expired");
//        }

        // TODO -- end temp dev functionality

        unchecked {
        if (
            // == Miner State ==
            //
            // state.era: N/A -- ERA Scraping disabled when state.auction=True
            // state.exodus: NOT PERMITTED
            // state.allowReserved: N/A
            // state.lemClaimed: N/A
            // state.nonTransferable: NOT PERMITTED
            // state.ruAccess: N/A
            // state.auction: NOT PERMITTED, the Miner is already in the pool!
            // state.guaranteed: NOT PERMITTED
            miner.state & MINER_STATE_EXODUS != 0 ||
            miner.state & MINER_STATE_NOTX != 0 ||
            miner.state & MINER_STATE_AUCTION != 0 ||
            miner.state & MINER_STATE_GUARANTEED != 0 ||

            // == Miner Days ==
            // NOT PERMITTED: promiseDays == 0, Miner already ended or deleted
            // NOT PERMITTED: Current Genius Day >= startDay + promiseDays
            miner.promiseDays == 0 ||
            miner.startDay + miner.promiseDays <= currentGeniusDay()

            // == Miner Shares ==
            // share.beneficiary: N/A
            // share.coAccess: N/A
            // share.released: N/A
            // share.credit: N/A
            // share.policy: N/A
        ) {
            revert EInvalidMinerForAuction();
        }

        // STEP 2: update the Miner's data to signal an auction is offered
        minerStorage[_owner][_key].state |= uint8(MINER_STATE_AUCTION);

        // STEP 3: all the contract needs to know is the amount of Genius to use
        // as the first bid.  A Collateral Auction should convert the Genius to
        // the approximate collateral amount on the first bid, and if the amount
        // cannot be determined, than allow the suggestion from the bidder.
        if (_token == GENIUS_CONTRACT_TOKEN) {
            // Overflow is not possible since the maximum Miner Genius is 4.444
            // Billion GENI.
            // | 1 to force minimum of 1
            firstBid = (miner.genius * PHI_NPOW_5 / PHI_PRECISION) | 1;
        }
        else {
            // Collateral Auctions - this will revert if the auction is not
            // accepted by the Vault.
            // | 1 to force minimum of 1
            firstBid = (miner.genius * _v2vault.minerCollateralAuction(_token)
                * PHI_NPOW_5 / PHI_PRECISION) | 1;
        }

        } // end unchecked
    }

    /**
     * @dev Sets a Miner's `state` to be rid of the Auction flag
     */
    function auctionCancel(address _owner, uint256 _key) external {
        if (
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_COLLATERAL_AUCTIONS
        ) {
            revert EUnauthorized();
        }

// TODO: test case to ensure that XOR this flag *ONLY* turns off the Miner State
// Auction flag.  (All other flags in the `state` are preserved.)
        // NOTE: This does not set the flag to zero; rather, it negatives that
        // flag.  This assumes that the Auctions contract knows what it's doing.
        minerStorage[_owner][_key].state ^= MINER_STATE_AUCTION;
    }

// TODO: we may have a pretty useful packed struct pair: _owner/_key
// TODO: AHHHH yes, we can definitely 'internalize' a DRY _miningTransfer() :)
    function auctionMiningTransfer(address owner, uint256 key, address receiver)
        external returns(uint24 nextMinerKey)
    {
// TODO: non reentrant?
        if (
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_COLLATERAL_AUCTIONS
        ) {
            revert EUnauthorized();
        }

// TODO: REMEMBER!!!  There are special state/flag items for Miners that must be
// reset when transferring ownership by auction, co-owner, registered user, etc.

        LibGenius.MinerStorage memory miner = minerStorage[owner][key];
//        uint256 nextMinerKey = minerAccount[receiver].nextMinerKey;

        // STEP X: update Miner Account
// TODO: is this the best way to handle the gas costs?
// TODO: PERHAPS...give the auction winner 24 hours to do the transfer themselves.
// this allows them to specify a Registered User, Beneficiary, Co-Access, etc.  After
// 24 hours, someone else is allowed to transfer the miner.  They should get a reward
// tho... mebe not since all of the burning ;x  (But then again, it all remains in the
// Exiled Supply...so if no one does anything, that it really is everyone's benefit,
// right?  Or maybe people with Miners can do the auction transfer?

//        uint256 nextMinerKey;
        unchecked {
// TODO: be sure this increments AFTER the value is assigned ;)
            nextMinerKey = minerAccount[receiver].nextMinerKey++;
            ++minerAccount[receiver].minerCount;
            --minerAccount[owner].minerCount;
// TODO: how do we increment/change the prior owner's oldest Miner Key?
        }

        // STEP 1: First, copy the Miner's "extra" information to the control of
        // the new owner.  Also, clear up data to grab those gas rebates.
        //
        // - Reserved Data
        // - Collateral Vault Credit
        // - Shares Beneficiary
        // - Shares Co-Access

        if (miner.state & MINER_STATE_RESERVED != 0) {
            _reservedStorage[receiver][nextMinerKey]
                = _reservedStorage[owner][key];
            delete _reservedStorage[owner][key];
        }

        if (miner.share & MINER_SHARE_CREDIT != 0) {
            _v2vault.minerTransferCredit(receiver, nextMinerKey, owner, key);
        }

        if (miner.share & MINER_SHARE_BENEFICIARY != 0) {
            // The Beneficiary flag is not allowed to be copied to new owner
// TODO: but what if the new owner wanted to specify a bene? :(
            miner.share ^= uint8(MINER_SHARE_BENEFICIARY);
            delete minerBeneficiary[owner][key];
        }

        if (miner.share & MINER_SHARE_COACCESS != 0) {
            // The Co-Access flag is not allowed to be copied to new owner
// TODO: but what if the new owner wanted to specify a co owner? :(
            miner.share ^= uint8(MINER_SHARE_COACCESS);
            delete minerCoAccess[owner][key];
        }

        // Furthermore, the RU Access flag may not be copied to the new owner
        // unless the new owner opts to allow their RU to transfer this Miner at
        // another point in the future.
        miner.state ^= uint8(MINER_STATE_RUACCESS);
        miner.state ^= uint8(MINER_STATE_AUCTION);

// TODO: make functionality so a user can *LATER* specify a co-owner, beneficiary,
// or set the Miner to work with their Registered User :D

        // FINALLY: delete the owner's miner using local (internal) function:)
        minerStorage[receiver][nextMinerKey] = miner;
        delete minerStorage[owner][key];

        // Return to the Auction contract, which will emit the log :)
// TODO: finish implementing handle miner ownership transfer...
// TODO: finish implementing the whole Auctions# transfer() function :)
    }

//    /**
//     * @dev Migrates Genius v1 Miners to v2.
//     *
//     * @param  owner  of the miners.
//     * @param  registeredUser  the Miner Key to begin populating miners.
//     * @param  miners  array of LibGenius.Miner (cache)
//     */
//// TODO: we could...
////      1. implement external function exodusAddMiner(singular!)
////      2. implement internal function _exodusAddMiner(singular!)
////          which handled the stuff in-between the for loop.
//    function exodusBatchAddMiners(
//        address owner,
//        address registeredUser,
//// TODO: we really need to use MinerStorage instead!  It'll be crazy to use this
//// big structure!
//        LibGenius.Miner[] calldata miners
//    ) external nonReentrant onlyExodusContract {
//        LibGenius.MinerAccount memory ma = _cacheMinerAccount(owner);
//
//        // If account owner specified to register a user to manage the mining
//        // account's transfers, but a registered user already exists, then we
//        // must revert because the mining account owner is not allowed to
//        // set a registered user twice.
//        if (registeredUser != address(0) && ma.registeredUser != address(0)) {
//            revert EUnauthorized();
//        }
//
//// TODO: need to gate function
//
//        // Indexes of all of the credit miners added.
//// TODO: unused for now... we need to use it!  gotta handle credit miners separately?
////        bool[] memory creditMiners = new bool[](miners.length);
//
//        // Start from the 'next index' and go to 'next index' + miners.length
//        uint256 newestKey = uint256(minerAccount[owner].nextMinerKey);
//
//        // NOTE: we are trusting the exodus contract to *NOT* send a batch of 0
//        // miners to this contract... Yes, it's better to check, but we'll trust
//        // the contract and its security audit :)
//        uint256 i;
//        do {
//            // TODO: notice that this may not even populate the miner.reserved
//            // structure or the miner.share structure!  You'll have to inspect
//            // it to know for sure!
//            LibGenius.Miner memory miner = miners[i];
//
//            // STEP 1: Add the Miner to storage
////            minerStorage[owner][i] =
//            _saveMiner(owner, i + newestKey, miner);
//
//            // STEP 2: add reserved data if necessary
//            if (miner.reserved.rsPremiumDay != 0) {
//// TODO: since the Miner is being created upon its Exodus, set 'creation' data.
//                _reservedStorage[owner][i + newestKey] = MinerReservedStorage({
//                    rsPremiumDay: uint24(miner.reserved.rsPremiumDay),
//                    creation: 0,
//                    reserved: 0
//                });
//            }
//
//            // STEP 3: update Collateral Vault accounting if necessary.
//            // NOTE: All debt on Genius v1 is considered to be FULLY SETTLED.
//            //
//            // TODO: only directly call the CV now if the amount of memory (per
//            // miner) is more than the extra gas to call the Migration contract.
//            if (miner.share.credit) {
//                _v2vault.exodusAddMiner(
//                    owner, i + newestKey, miner.genius, miner.credit);
//            }
//
//            // TODO: Allan, what's the best way to account for credit miners?
//            // The idea is to save gas (if possible) by only calling the other
//            // contract once or as little as possible.
////            if (miner.share.credit) {
////                creditMiners[i] = true;
////            }
//
//            if (miner.share.policy) {
//                // STEP 4: Update Miner accounting (Shares)
//// TODO: account for Shares within the Miner contract.
////                shares?
//
//                // STEP 5: Update Genius accounting
//            }
//            else {
//                // See notes below...
//            }
//
//// STEP 6-ish ?
//// oh shaith... we will need to copy the SUMMARY DAY (and summary periods) over to Genius v2...
//// Maybe this should be done by the calendar contract for ONLY until the MIGRATION DEADLINE DAY? =X
//
//                // TODO: if any of this can avoid a cross-contract call, then avoid it! :D
//                // STEP 4: Upgrade the Genius Accounting
//                if (miner.share.policy) {
//                    // This is an advanced miner
//                    // PART A: Advanced Supply
//
//                    // TODO:
//                    // Advanced Supply: need to mint that supply to the Miners
//                    // contract so that it can transfer the Genius back to the owner...
//
//                    // PART B: Advanced IQ Shares
//
//                    // PART C: Miner Population - tracking and calculations for
//                    // calculating Miner EEM premiums.
//
//                    // PART D: update the Collateral's credit accounting
//                    // TODO: do we save gas if the Miner's contract does a cross-contract call? ;x
//                    // I doubt it ;x
//                }
//                else {
//                    // This is a basic miner
//
//                    // PART A: Basic Supply
//
//                    // PART B: Basic IQ Shares
//
//                    // PART C: Miner population
//
//                    // PART D: Credit Accounting
//                    // Do nothing.  Basic miners cannot be created from credit.
//                }
//
//            unchecked { ++i; }
//        } while(i < miners.length);
//
//        // TODO: Allan, possibly implement here? ;D
//        // TODO: replacement for STEP 3 (above)
//
//        // FINALLY: update the user's miners account.
//        if (registeredUser != address(0)) {
//// TODO: go through the Spreadsheet to determine if caching or storage should be used here.
//            ma.registeredUser = registeredUser;
//            unchecked {
//                ma.nextMinerKey += miners.length;
//                ma.minerCount += miners.length;
//            }
//            _saveMinerAccount(owner, ma);
//            emit AccountUserRegistration(owner, registeredUser);
//// TODO: yea it'll be good to do a function because we MUST EMIT for the
//// Registered User.
//        }
//        else {
//// TODO: Does it actually cost more gas to do += uint24(miners.length); ??
//// I believe so...
//            unchecked {
//                minerAccount[owner].nextMinerKey = uint24(newestKey + miners.length);
//            }
//        }
//    }

// TODO: should this be a nonReentrant???

//// Maybe we can have the Abstract have a "delegate burn" where contracts are given yes/no permission to
//// be able to burn tokens on behalf of the person?
//    function delegateBurnGenft(address owner, uint256 genftId) external {
//// TODO: only allow contracts that need this gate.  NOTE: if RRC and Editions will be re-implemented,
//// then let's please just give these contracts access to the GENFT Editions :)  BUT WAIT, the Editions
//// contract CANNOT be upgraded :(  Sheitttt... :(  Maybe have it hard coded...
//        if (msg.sender != GENIUS_CONTRACT_GIFT_TOKEN) {
//            revert EUnauthorized();
//        }
//
//// TODO: WOW!!! this is a lot of extra contract address reading :(
//// maybe we should just call the NFT Controller instead? :(
//// The NFT Controller can do this shiz on its own...
////
//// Good point: it's better to call the NFT Controller for this because,
//// ultimately, the controller is going to know the latest edition without spending
//// too much gas to check the new edition address cache.
//        IGenftAccess(_v2nftController.currentEditionAddress())
//            .burn(owner, genftId, 1);
//    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

//    /**
//     * @dev Returns 1 if the Miner has started serving days.  Miners are only
//     * considered active when the current Genius day is their Start Day and the
//     * current Genius day is before the promised end day.
//     */
//    function active(LibGenius.MinerStorage memory miner)
//        public view returns(uint8 act)
//    {
//        unchecked {
//            // The miner is active if the Current Genius Day is less than the
//            // Miner's "end day" (start day + promise days).  Note that if the
//            // Miner does not exist, it will not be possible for the CGD to be
//            // < the end day.
//            act = currentGeniusDay() < miner.startDay + miner.promiseDays ? 1 : 0;
//        }
//    }

//    /**
//     * @dev Retrieves Miner information, but reverts if the owner does not have
//     * an active Miner.
//     */
//    function activeGetMiner(PackedMinersActiveGetMiner calldata packed)
//        external view returns(LibGenius.MinerStorage memory miner)
//    {
//        miner = minerStorage[packed.owner][packed.minerKey];
//        if (isMining(miner) == 0) {
//            revert EActiveMinerRequired();
//        }
//    }

//    function rewardsUpdateMiner(
//        LibGenius.PackedMinerId calldata miner,
//        LibGenius.MinerStorage calldata minerData
//    ) external {
//// TODO: nonReentrant?
//        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
//            revert EUnauthorized();
//        }
//
//        // STEP 1: write the core miner data
//        minerStorage[miner.owner][miner.key] = minerData;
//
//        // STEP 2: write the RS Premium information
//    }

//    /**
//     * @dev Reverts if the `activeKey`
//     */
//// TODO: implement: since we cannot get around calling this contract twice (SINCE
//// MINERS SPACE IS LIMITED),
//    function releaseShares(PackedMinersReleaseShares calldata packed)
//        external returns(LibGenius.MinerStorage memory miner)
//    {
//        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
//            revert EUnauthorized();
//        }
//
//        // STEP 1: revert if the account calling this function does not have an
//        // active Miner.
//        if (isMining(packed.activeOwner, packed.activeKey) == 0) {
//            revert EActiveMinerRequired();
//        }
//
//        // STEP 2: read the original Miner data that the Rewards contract needs
//        // to finish its job of verifying and releasing Miner shares...
//        miner = minerStorage[packed.owner][packed.minerKey];
//
//        // STEP 3: update Miner storage.  Note that this will not write if the
//        // Rewards contract reverts.  The Rewards contract's responsibility is
//        // to verify that this is a valid Miner that can have its shares
//        // released.
//        miner.share |= MINER_SHARE_RELEASED;
//
//        // If the Miner is over 7 days late, there will be an RS Premium :(
//// TODO: verify this is how we determine if a miner is late...
//        if (currentGeniusDay() > miner.startDay + miner.promiseDays + 6) {
//            miner.state |= MINER_STATE_RSPREMIUM;
//        }
//        minerStorage[packed.owner][packed.minerKey] = miner;
//
//        // Hmm, isn't the
//    }

// TODO: if we absolutely need the contract byte space, removing this and having
// all other Contracts call `g_share().rate` will save 53 bytes :(
    function shareRate() external view returns(uint64 rate) {
        return g_share.rate;
    }

// TODO: search for functions that call shareRate() and fetch g_share.rate instead :(

//    /**
//     * @dev Breaks down the supply of Miners that are dedicated to advanced,
//     * basic, and credit :)
//     */
//    function lockedSupply() external view {
// TODO: implement
//    }

    /**
     * @dev Registers another user account to be able to manage access for any
     * Genius Miner with RU Access permission.  For more information on RUs,
     * visit https://geni.to/upgrades
     *      -> Unlocked Features
     *          -> Genius
     *              -> Sub-Accounts
     * @param user is the EOA/contract that will have RU permission
     */
    function registerUserAccount(address user) external {
        LibGenius.MinerAccount memory account = _cacheMinerAccount(msg.sender);
        if (user != address(0) && account.registeredUser == address(0)) {
            // NOTE: user may only once specify an additional user
            minerAccount[msg.sender].registeredUser = user;
        }
    }

    /**
     * @dev Initiates a new Genius Miner
     * @param params are packed into the LibGenius.PackedNewGeniusMiner struct
     * @param owner is only permitted to be used by the CV; the Miner's owner
     * @param credit is ignored if the msg.sender is not the Genius Vault
     * @return minerKey is the new Miner Key used for this miner.
     */
// TODO: make a research report to show how much gas doing 'params' saves, if
// any gas is saved at all!
// TODO: we can register ~160 bits of RESERVED DATA here :)
    function newGeniusMiner(
        LibGenius.PackedNewGeniusMiner calldata params,
// TODO: consider allowing the UI to specify the owner of the Miner
// TODO: implement
// Since the Vault needs to pass `owner` and `credit`, pack these into the
// function call parameters.
        address owner,
// TODO: research
// Is this the Miner's Genius Credit?  Or Credit Issue Rate?  I think it might
// be the Genius Credit, since that is different than the parameters used to
// describe the token and AMOUNT of the token that generates the Genius Credit.
        uint96 credit
    ) external nonReentrant returns(uint256 minerKey) {
        // STEP 1: Manage token accounting and token-specific requirement checks
        uint256 genius;
// TODO: uncomment if ANYONE will be allowed to specify the Miner owner
//        address owner = msg.sender == GENIUS_CONTRACT_VAULT
//             ? params.owner
//             : msg.sender;

// TODO: gas optimization
// For any of these functions that are calling the _v2genius contract, Genius is
// able to return the Supply Accounting to save on CCCs.

        // CREDIT MINER
        // Miner created by the Collateral Vault with a collateral deposit
        if (msg.sender == GENIUS_CONTRACT_VAULT) {
            // we will not override `owner` parameter when it is set by the CV
            genius = credit;

            // Flags must be set: credit and policy (advanced)
            if (params.flags & MINER_SHARE_PACK16_CREDIT == 0 ||
                params.flags & MINER_SHARE_PACK16_POLICY == 0)
            {
                revert DevMustBeAdvancedCredit();
            }

// TODO: CCC policy: damn, can we get around calling this contract twice? :(
// One way (to prevent READING the first CCC and then writing the second) is to
// allow the UI to specify the value that will be read from the CCC.  Of course,
// we skip the first CCC that reads the value (because the UI supplied it) but
// then the code performs the CCC to write data, that CCC also checks the
// validity of the value supplied by the UI.  The only problem with this is that
// it may restrict and only allow 1 Miner to end (or start) per transaction :\
//
// ^--- THIS IS A HUGE PROBLEM WITH CONVERTING 2 CCCs TO A SINGLE
//      READ-VERIFICATION-DATA-WRITE CCC!  The CVV CCC (Combined-Via-
//      Verification Cross Contract Call) is only a viable option if it is
//      acceptable for the function to only be called once per block.  This can
//      be a bad choice for most functions that are potentially high-traffic!

// TODO: receive Supply() to pass to NEW MINER :)
// ...make a new function that's more descriptive?  as long as no one else is using this variable...
// we only need to pass the (new) mining supply and the (updated) reserve supply.
// NOTE: this could be moved to the Vault...
            _v2genius.mintMining(genius);
        }

        // Which token is used to create the Genius Miner?  Start with the most
        // probable token: native GENI.
        else if (params.token == GENIUS_CONTRACT_TOKEN) {
            // The Credit flag must be False!
// TODO -- we can pull this if out of all the loops if we use the same revert
            if (params.flags & MINER_SHARE_PACK16_CREDIT != 0) {
                revert DevCannotBeCredit();
            }

// TODO: discuss
// Will have to get rid of this if anyone is allowed to create a Miner for
// someone else.
            owner = msg.sender;
            genius = params.amount;
// TODO: receive Supply() to pass to NEW MINER :)
// ...make a new function that's more descriptive?  as long as no one else is using this variable...
// we only need to pass the (new) mining supply and the (updated) reserve supply.
//
// Another option for creating a single CCC is to create a gated function within
// Genius.sol that performs the transfer and many other things :)
            _v2genius.transferFrom(owner, address(this), genius);
        }

        // User burns their GIFT token for actual, active IQ Shares
        else if (params.token == GENIUS_CONTRACT_GIFT_TOKEN) {
            // The Credit flag must be False!
            if (params.flags & MINER_SHARE_PACK16_CREDIT != 0) {
                revert DevCannotBeCredit();
            }

            // If this is a Basic Miner, the Developer needs to update their
            // parameters to set it as an Advanced Miner.
            if (params.flags & MINER_SHARE_PACK16_POLICY == 0) {
                revert DevMustBeAdvanced();
            }

// TODO: contract byte size
// may be able to reduce byte size by changing to msg.sender with an
// 'if' at the beginning of this function: if (not Vault contract) owner = msg.sender
            owner = msg.sender;
// TODO: implement
// GIFT will become an ERC-1155 NFT.  May not need to update any of these items
// besides updating the functionality to burn the GIFT...
            genius = IGiftAccess(GENIUS_CONTRACT_GIFT_TOKEN).redeem(
                PackedGiftRedeem({
                    owner: owner,
                    amount: uint96(params.amount),
// TODO: gas optimization: is there any way to get around this?  I guess a warm read isn't too bad!
                    // Will cause a warm-read when the Share Rate is read again
                    // in {_newGeniusMiner}.
                    shareRate: g_share.rate
                })
            );

// TODO: receive Supply() to pass to NEW MINER :)
// ...make a new function that's more descriptive?  as long as no one else is using this variable...
// we only need to pass the (new) mining supply and the (updated) reserve supply.
//
// REMEMBER: potentially better to combine CCCs with a personal _v2genius call?
            _v2genius.mintShareToken(genius);
        }

        // The Legacy Token (Genius "pre"-token)
// TODO: discuss deprecating the Legacy Token?  Not sure if this will be healthy
        else if (params.token == GENIUS_CONTRACT_LEGACY) {
            // The Credit flag must be False!
            if (params.flags & MINER_SHARE_PACK16_CREDIT != 0) {
                revert DevCannotBeCredit();
            }

            if (params.amount > MINER_MAX_LEGACY) {
                revert EOverLegacyMaximum();
            }

            if (params.flags & MINER_SHARE_PACK16_POLICY == 0) {
                revert DevMustBeAdvanced();
            }
// TODO: remove owner = msg.sender ONLY IF we allow anyone to give someone else
// a Miner.  Probably better to use GIFT tho =X
            owner = msg.sender;
            // New GENI will be minted into the Mining Supply.  At this point
            // (with Genius v2 launch) the Legacy Miner burn bonus cannot be
            // greater than 16.9x the LGENI amount.
            genius = params.amount * 169 / LGENI_GENI_DIFF_PRECISION / 10;

            IERC20(GENIUS_CONTRACT_LEGACY).transferFrom(owner, address(0),
                params.amount);
// TODO: receive Supply() to pass to NEW MINER :)
// ...make a new function that's more descriptive?  as long as no one else is using this variable...
// we only need to pass the (new) mining supply and the (updated) reserve supply.
            _v2genius.mintMining(genius);
        }

        // The token is some other unauthorized token
        else {
// TODO: how about something like 'invalid genius miner'? :D  makes more sense

// TODO: discuss: we can also have this be an address of a GENFT that will take
// advantage of the 'reserved data' for GENFT functionality? ;x  Like, we can
// pass that information to the GENFT, and the GENFT can do cool shit...
            revert EInvalidGeniusMiner();
        }

        // STEP 2: Load the Miners account and manage Registered/Co-Access user
        LibGenius.MinerAccount memory ma = _cacheMinerAccount(owner);
        if (_coAccess(params.flags)) {
            // NOTE: when the end user wants to register a user to manage the
            // Miner, this function sets ma.registeredUser so that it will be
            // saved to storage during {_newGeniusMiner}.
            _setupAccountAccess(ma, owner, params.flags, params.coAccess,
                params.beneficiary);
        }

        // STEP 3: Create Miner with the Miner account's parameters.
        uint256 rewardShares = _newGeniusMiner(
            owner,
            ma.nextMinerKey,
// TODO: gas optimization
// Why not just pass the params here?  Wouldn't that be better on gas?
            genius,
            params.promiseDays,
            params.flags
        );
// TODO: would having 'unchecked' wrap {_newGeniusMiner} also NOT check for
// overflows within {_newGeniusMiner} ?

        unchecked {
            // This must be variable++
            minerKey = ma.nextMinerKey++;

            emit MinerNew(
                owner,
// TODO: does this pass the next miner key value to the function and THEN
// increment the value after the 'emit' line?  If so, we can just increment
// it here and probably shave a lil pip of gas...
                uint24(minerKey),
                uint24(currentGeniusDay() + 1),
                params.promiseDays,
                uint64(genius),
                uint8(params.flags >> 8),
                uint88(rewardShares)
            );

            // STEP 4: Update account information
            ++ma.minerCount;
        } // end unchecked
        _saveMinerAccount(owner, ma);

        // FINALLY: give the owner a chance to mint a Genius NFT
        if (params.flags & MINER_SHARE_PACK16_MINT_NFT != 0) {
// TODO: gas optimization: is the gas savings worth converting IF statements of
// 4 (or more) conditions to an assembly switch?  The New Genius Miner function
// could really use this! :)  The more gas savings for New Miner and End Miner
// that we have...the better!!!
//
// TODO: Jose --^

            // Default Advanced Miner parameters
            uint96 chances;
// TODO: all logic that must act when a flag is not set should by default to
// == 0.  The else statement will handle the flag being on (!= 0).
            if (params.flags & MINER_SHARE_PACK16_POLICY == 0) {
                // If this is a Basic Miner, then the token can only be the raw
                // GENI v2 token.
                chances = uint96(params.promiseDays == 4444
                    ? PHI_NPOW_2
                    : PHI_NPOW_6
                );
            }

            // This is an Advanced Miner.  But what kind?
            else {
                // Genius token...
                if (params.token == GENIUS_CONTRACT_TOKEN) {
                    chances = uint96(params.promiseDays == 4444
                        ? PHI_NPOW_1
                        : PHI_DIV_10
                    );
                }

                // NOTE: if a Credit Miner is created with Genius token as the
                // collateral, than this condition will not execute--AND THIS IS
                // THE INTENDED FUNCTIONALITY!  Genius Miners that are issued by
                // Genius collateral for Genius Credit will not receive the
                // higher probability of minting a Genius NFT.

                // Credit Miner...
                else if (msg.sender == GENIUS_CONTRACT_VAULT) {
// TODO: update documentation
// If promiseDays < 181, then give an NFT :)  ... if their weight is 1!!! :D
// Chances lower when > 180 days (from PHI_NPOW_1 -> PHI_NPOW_2)
                    chances = uint96(params.promiseDays < 181
                        ? PHI_PRECISION
                        : PHI_NPOW_2
                    );
                }

                // GIFT token...
                else if (params.token == GENIUS_CONTRACT_GIFT_TOKEN) {
                    chances = uint96(params.promiseDays == 4444
                        ? PHI_NPOW_1
                        : PHI_NPOW_3
                    );
                }

                // Else this can only be the Legacy GENI token
                else {
                    chances = uint96(params.promiseDays == 4444
                        ? PHI_NPOW_1
                        : PHI_NPOW_3
                    );
                }
            } // end if (basic miner) else (advanced miner)

            _v2nftController.mintNft(PackedMintNft({
                recipient: owner,
                chances: chances,
                mode: MODE_SHARES,
                weight: uint88(rewardShares),
                salt: 1
            }));
        } // end if Mint NFT flagged
    }

//    /**
//     * @dev Only allowed to be called by Collateral Vault, mints a credit miner
//     * @param params are the Packed New Genius Miner parameters (data structure)
//     * @param owner of the new miner
//     */
//// TODO: use the new Miner external function instead?  we could save a lot of byte code...
//    function mintCreditMiner(
//        LibGenius.PackedNewGeniusMiner calldata params,
//        address owner
////        uint256 genius,
////        uint256 promiseDays,
////// TODO: I believe that issueRate and collateralToken will be saved on the CV in
////// Genius v2.
//////        uint256 issueRate,
//////        address collateralToken,
////// Setting nonTransferable must come by GENIUS NFT ability
//////        bool _nonTransferable,
////        bool _mintNft
//    ) external returns(uint256 minerKey) {
//// TODO: does this still need to be nonReentrant?  The function called on the CV
//// is already nonReentrant (double check that it is still nonReentrant, tho!)
//        if (msg.sender != GENIUS_CONTRACT_VAULT) {
//            revert EUnauthorized();
//        }
//
//        // STEP 1: update Genius accounting
//// TODO: well, there's no token to burn... instead
//        _v2genius.mintMining(params.genius);
//
//        // STEP 2: Load the Miners account and manage Registered/Co-Access user
//        LibGenius.MinerAccount memory ma = _cacheMinerAccount(owner);
//        if (_coAccess(params.flags)) {
//            _setupAccountAccess(ma, params.flags, params.coAccess,
//                params.beneficiary);
//        }
//
//        // STEP 3: Create Miner with the Miner account's parameters
//        uint88 rewardShares = _newGeniusMiner(owner, ma.nextMinerKey,
//            params.genius, params.promiseDays, params.flags);
//
//        unchecked {
//            // This must be variable++, necessary for the Collateral Vault
//            minerKey = ma.nextMinerKey++;
//
//            emit MinerNew(
//                owner,
//                uint24(minerKey),
//                uint24(currentGeniusDay() + 1),
//                params.promiseDays,
//                params.genius,
//                uint8(params.flags >> 8),
//                rewardShares
//            );
//
//            // STEP 4: Update account information
//            ++ma.minerCount;
//        } // end unchecked
//        _saveMinerAccount(msg.sender, ma);
//
//        // FINALLY: give the msg.sender a chance to mint a Genius NFT
//        if (params.flags & MINER_SHARE_PACK16_MINT_NFT != 0) {
//            _v2nftController.mintNft(owner, PackedMintNft({
//// TODO: update documentation
//// If promiseDays < 181, then give an NFT :)  ... if their weight is 1!!! :D
//// Chances lower when > 180 days (from PHI_NPOW_1 -> PHI_NPOW_2)
//                chances: uint96(params.promiseDays < 181
//                    ? PHI_PRECISION
//                    : PHI_NPOW_2
//                ),
//                mode: MODE_SHARES,
//                weight: rewardShares,
//                salt: 1,
//                unused: 0
//            }));
//        }
//
//// TODO: review the following v1 code and ensure that this v2 flow (within this
//// function) is doing this!!!  Delete the code, and this TODO, as you work.
//
//        // NOTE: this requirement is performed in the Stability Pool
//        //require(principal > 0, "T");
//
//        // NOTE: this requirement is performed in the Stability Pool
//        //require(promiseDays <= 4444 && promiseDays >= 90, "d");
//
//        // NOTE: can Credit miners mint 0 shares??? they best!
//        // Furthermore, any miners created via GIFT and LGENI should also have
//        // shares...
//
//// OR SIMPLIFY THINGS: allow people to create a miner with no shares no matter what!
//// that way, the Miner can run any functions they want!  Like for active income.
//
//// NOTE: are we doing this?
////        _v2premium.incMinerPopulation(principal);
//    }
//
//    /**
//     * @dev Set params.genius to the amount of GIFT tokens to convert to a Miner
//     */
//    function convertGift(LibGenius.PackedNewGeniusMiner calldata params)
//        external nonReentrant
//    {
//        // STEP 1: Burn the GIFT token :D
//        uint64 genius = //_v2gift.extractGenius(IGiftPublic.PackedGiftExtractGenius({
//        IGiftPublic(GENIUS_CONTRACT_GIFT_TOKEN).extractGenius(IGiftPublic.PackedGiftExtractGenius({
//            owner: msg.sender,
//            amount: params.genius,
//            unused: 0
//        }));
//
//        // GIFT holds Genius within the Exiled Supply, and therefore, the GENI
//        // amount extracted from GIFT will go into the Mining Supply.
//        _v2genius.mintShareToken(genius);
//
//        // STEP 2: Load the Miners account and manage Registered/Co-Access user
//        LibGenius.MinerAccount memory ma = _cacheMinerAccount(msg.sender);
//
//        if (_coAccess(params.flags)) {
//            _setupAccountAccess(
//                ma,
//                params.flags,
//                params.coAccess,
//                params.beneficiary
//            );
//        }
//
//        // STEP 3: Create Miner with the Miner account's parameters
//        uint88 rewardShares = _newGeniusMiner(
//            msg.sender,
//            ma.nextMinerKey,
//            genius,
//            params.promiseDays,
//            // Note: Genius IQ Feature Token's (GIFT)'s policy must be Advanced!
//            params.flags | uint16(MINER_SHARE_PACK16_POLICY)
//        );
//
//        unchecked {
//            emit MinerNew(
//                msg.sender,
//                uint24(ma.nextMinerKey++),
//                uint24(currentGeniusDay() + 1),
//                params.promiseDays,
//                genius,
//                uint8(params.flags >> 8),
//                rewardShares
//            );
//
//            // STEP 4: Update account information
//            ++ma.minerCount;
//        } // end unchecked
//        _saveMinerAccount(msg.sender, ma);
//
//        // FINALLY: give the msg.sender a chance to mint a Genius NFT
//        if (params.flags & MINER_SHARE_PACK16_MINT_NFT != 0) {
//            _v2nftController.mintNft(msg.sender, PackedMintNft({
//// TODO: document that chances are a *wee* bit higher when minting from GIFT <3
//                chances: uint96(params.promiseDays == 4444
//                    ? PHI_NPOW_1
//                    : PHI_NPOW_3
//                ),
//                mode: MODE_SHARES,
//                weight: rewardShares,
//                salt: 1,
//                unused: 0
//            }));
//        }
//    }
//
//// TODO: use the new Miner external function instead?  we could save a lot of byte code...
//// For example, the New Genius Miner external function can accept a collateral address,
//// and the collateral address can be: LGENI, GENI v2, GIFT, or any token acceptable by
//// the CV.
////
//// TODO: Should GENI v1 be explicitly not allowed?
//
//    /**
//     * @dev creates a new genius miner with legacy tokens
//     * @param _legacyAmount amount of the Legacy GENI tokens to burn.
//     * @param _promiseDays amount of time pledged to mine
//     * @param _mintNft spend extra gas to possibly mint an NFT.
//     */
//    function mintGeniusMiner(
//// TODO: convert/simplify to use New Genius Miner?
//        uint256 _legacyAmount,
//        uint256 _promiseDays,
//        address _user,
//        address _beneficiary,
//        bool _mintNft
//    ) external nonReentrant {
//        if (_legacyAmount > MINER_MAX_LEGACY) {
//            revert EOverLegacyMaximum();
//        }
//
//        // STEP 0: Create the Miner's State and Share flags.  Note that Miners
//        // minted from Legacy tokens must use the Advanced Policy.
//        uint16 flags = uint16(MINER_SHARE_PACK16_POLICY);
//
//        if (_beneficiary != address(0)) {
//            flags |= uint16(MINER_SHARE_PACK16_BENEFICIARY);
//        }
//
//        if (_user != address(0)) {
//            flags |= uint16(MINER_SHARE_PACK16_COACCESS);
//        }
//
//        // the `_mintNft` parameter flag must be encoded in the Miner flags for
//        // {_newGeniusMiner}.
//        if (_mintNft) {
//            flags |= uint16(MINER_SHARE_PACK16_MINT_NFT);
//        }
//
//        // STEP 1: Burn the Legacy GENI token :D
//// TODO: try transferring more LGENI than is available in the user's balance =X
//        IERC20(GENIUS_CONTRACT_LEGACY).transferFrom(msg.sender, address(0),
//            _legacyAmount);
//
//        // New GENI will be minted into the Mining Supply.  At this point (with
//        // Genius v2 launch) the Legacy Miner burn bonus cannot be greater than
//        // 16.9x the LGENI amount.
//        unchecked {
//            _v2genius.mintMining(
//                _legacyAmount * 169 / LGENI_GENI_DIFF_PRECISION / 10);
//        }
//// TODO: gas optimization: do we save on gas by saving the GENI principal into
//// memory instead of making the calculations each time?
//
//        // STEP 2: Load the Miners account and manage Registered/Co-Access user
//        LibGenius.MinerAccount memory ma = _cacheMinerAccount(msg.sender);
//
//        // Side note: When Minting a Genius Miner from Legacy GENI, the end user
//        // may not set a Registered User, but they may set Co Access.  Why?
//        // Simply to lessen implementation time since the number of Legacy GENI
//        // tokens in existence is extremely small...
//        _setupAccountAccess(ma, flags, _user, _beneficiary);
//
//        // STEP 3: Create Miner with the Miner account's parameters.  Note that
//        uint88 rewardShares;
//
//        unchecked {
//            rewardShares = _newGeniusMiner(
//                msg.sender,
//                ma.nextMinerKey,
//                _legacyAmount * 169 / LGENI_GENI_DIFF_PRECISION / 10,
//                _promiseDays,
//                flags
//            );
//
//            emit MinerNew(
//                msg.sender,
//                uint24(ma.nextMinerKey++),
//                uint24(currentGeniusDay() + 1),
//                uint16(_promiseDays),
//                uint64(_legacyAmount * 169 / LGENI_GENI_DIFF_PRECISION / 10),
//                uint8(flags >> 8),
//                rewardShares
//            );
//
//            // STEP 4: Update account information
//            ++ma.minerCount;
//        } // end unchecked
//        _saveMinerAccount(msg.sender, ma);
//
//// TODO: will {_newGeniusMiner} mint the LGENI even if shares == 0?
//// Check, because we should allow shares to be 0 as long as the principal
//// amount is positive!
//
//        // FINALLY: give the msg.sender a chance to mint a Genius NFT
//        if (_mintNft) {
//            _v2nftController.mintNft(msg.sender, PackedMintNft({
//// TODO: update documentation on chances being higher <3
//                chances: uint96(_promiseDays == 4444 ? PHI_NPOW_1 : PHI_NPOW_3),
//                mode: MODE_SHARES,
//                weight: rewardShares,
//                salt: 1,
//                unused: 0
//            }));
//        }
//    }

//// TODO: if we're delegating this, how about Allow Reserved and set reserved data too?  the delegator may want to have some info.
//    function delegateNewGeniusMiner(
//    ) external nonReentrant {
//        // FIRST OF ALL... contract/address needs ability to create miners...
//        // 1. Should the Registered User be able to create the miner on behalf
//        //      of the user?  I don't see why not!  The Register User can always
//        //      transfer anything from that User away from that user...
//        // 2. GENFTs should be able to do this... but only if RESERVE access is
//        //      allowed...eh??? :D
//
//// TODO: Since only GENFTs will be allowed to do this, make a function for the
//// NFT Controller to have privileged access to this external function.
//
//
//// TODO: maybe allow ANYONE to do this...???  people can give miners to other
//// people xD
//    }

// TODO: allow a "delegated" call to come from Genius NFTs?  This way, GENFTs can be used to make miners.  Yay!

// TODO: I do not believe that "permit" will be necessary; ERC1618 allows the "Locked Account" (which is the
// Miners contract) to already be permitted to perform these functions.
//
//    /**
//     * @dev Permits token approval and initiates a new genius miner
//     * @param  _geniPrincipal    amount of GENI allocated to this miner
//     * @param  _miningPolicy     0 = basic, 1 = advanced
//     * @param  _promiseDays      amount of time pledged to mine
//     * @param  _mintNft          spend extra gas to possibly mint an NFT.
//     * @param  _approvalAmount   amount of GENI to approve
//     * @param  v  signature value
//     * @param  r  signature value
//     * @param  s  signature value
//     */
//    function newGeniusMinerWithPermit(
//        uint256 _geniPrincipal,
//        bool _miningPolicy,
//        uint256 _promiseDays,
//        bool _mintNft,
//        uint256 _approvalAmount,
//        uint8 v,
//        bytes32 r,
//        bytes32 s
//    ) external nonReentrant {
//        _v2genius.permit(msg.sender, address(this), _approvalAmount, DEADLINE,
//            v, r, s);
//        _newGeniusMiner(_geniPrincipal, _miningPolicy, _promiseDays, _mintNft);
//    }

    // TODO V2: function to EXTEND a miner.
    //
    // Implementation thoughts: Consider implementing this into GENFT First
    // Edition v2.  Here are the pros and cons to doing that:
    //
    // PROS:
    //      1. No need to implement burning access
    //      2. The Web3 DAPP has more "intuitive" access to the smart contract?
    //         "Intuitive" meaning that it makes sense to call the function
    //         directly from the GENFT ERC1155 instead of calling it from the
    //         Miner UI...but wait, end users will want to call it from the
    //         Miner UI anyways, right?
    //
    // CONS:
    //      1. Need to implement GENFT access -- maybe implement access from the
    //         GENFT Controller?  This could be easier since the Controller has
    //         direct access to the array of all approved GENFT editions... and
    //         it can be implemented to count backwards to save gas...?  Or use
    //         a mapping to see if it were an edition?
    //      2. Every future edition of GENFTs must have the same implementation
    //
    //
    // There should be a cost to do this.  Considerations...
    //      1. Burn a GENFT?
    //          (use Controller.getEditionByAddress, catch ErrorEditionIndex
    //      2. Burn an amount of GENI equal to phi/100 of the miner's
    //          revenue?  Rule: length can only be extended by 1 year.
    //
    // Another rule:
    //      * Can only extend UP TO 4,444 days!!
    //      * For example, if miner is 500 days, extension can only be a maximum
    //        of +3,944 days.
    //      * When they extend, the "promise days" property changes.
    //      * Be weary of miners with 4,445 promise days.  we don't want a weird
    //        bug or security issue... :)
    //      * The Miner's Shares MUST BE IN-TACT, i.e. if the shares were
    //        previously released using the ReleaseShares function, then the
    //        miner is ineligible :(
    //      * Extending must have a minimum number of days.  Maybe 90?  Or 30?
    //        Maybe any minimum is fine since this is ultimately good for every-
    //        one in the ecosystem and there are no negative consequences.
    //
    // Extra Gotcha:
    //      * If someone wants to extend an EXODUSed miner's promise, then go
    //        ahead!  Not much benefit in that, but ok...

// NOTE: GENFT Abilities are 7,451 bytes! @.@
// TODO: consider putting these abilities into the Editions abstract xD  It
// makes sense, and if we have to redo GENFTs / RRC / Packs, then it makes
// sense.

//    /**
//     * @dev  increases the promise days of the Miner
//     * @param  minerKey  the user's miner
//     * @param  extraDays  the number of days to extend the promise, must be
//     *                    at least 360 days.
//     * @param  genftId  the GENFT necessary for "extra functionality"
//     */
// TODO: does it make sense to save 1 param?  As determined previously, this
// will benefit the end user more when we are saying more than 1 memory slot...
//struct PackedExtendMinerPromise {
//    uint24 minerKey;
//    uint16 extraDays;
//    uint256 genftId;
//}

// TODO: upgrade this to use v2 miner data

    /**
     * @dev GENFT Ability to extend the length of a Miner's promise.  Note that
     * the end user will not be allowed to extend their Miner's promise if their
     * shares were released ;(
     * @param minerKey is the user's miner index to locate the Miner to extend
     * @param extraDays the number of days to the Miner's Promise Days
     * @param genftId to burn for payment of this action
     */
    function extendMinerPromise(
        uint256 minerKey,
        uint256 extraDays,
        uint256 genftId
    ) external {
// TODO: non reentrant?

// TODO: discuss
//
// How about having a callback and params? a GENFT project could call
// this and have some cool things happen...  Soooo how about having any
// GENFT Edition contract be able to implement the function (optionally)
//  extendMinerPromiseResponse ?  We can have a try/catch to prevent
// anything from crashing.
//
// ANOTHER DISCUSSION:
//
// How about for any contract that can be 'upgraded' (GAN / GENFTs) we
// have all of their function calls (from Genius) wrap the function call
// in a try/catch?  This would have allowed everyone to "exodus" their
// Miners even though there was that issue >.<

        // Checking for extraDays > 4444 prevents an overflow
        if (extraDays < 30 || extraDays > 4444) {
// TODO: instead of failing, how about just like, set the days to
// the minimum? (30)  Or max 4444 when extraDays is beyond 4444?
// Discuss...
            revert EPromiseDays();
        }

        // STEP 1: load the miner
        LibGenius.MinerStorage memory m = minerStorage[msg.sender][minerKey];

        // STEP 2:
        //
        // - The miner must exist, still have its shares, and have NOT been
        //   Proof of Exodus.
        if (m.promiseDays == 0 || m.state & MINER_SHARE_RELEASED != 0 ||
            m.state & MINER_STATE_EXODUS != 0
        ) {
            revert EMinerNotActive();
        }

        // - Miner cannot be in the auction pool.  This way, people who are
        //   bidding on the auction do not get any surprises, such as a longer
        //   Promise Period than they have expected!
        if (m.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        // - Policy must be Advanced!  Basic miners may try to "game" their
        //   Promise Period so that they can get their miner outside of the
        //   Blackout Period, which prevents them from ending early.
        if (m.share & MINER_SHARE_POLICY == 0) {
            revert EBasicNotEligible();
        }

        // STEP 3: burn the user's latest edition GENFT.  All GENFTs allow
        // The Miners contract to have access.  GENFTs of the future may allow
        // other contracts to have access...
        _v2nftController.burnGenft(msg.sender, genftId);

        // TODO: test case for both of these should yield no problems.  Remember
        // that promiseDays is uint16.
        //
        // STEP 4: change the number of days.  NOTE: end users will waste gas if
        // they run this function on a miner that is already at the maximum of
        // 4,444 days.
        unchecked {
            // Overflow not possible since extraDay's value was checked at the
            // beginning of this function's implementation.
            if (m.promiseDays + extraDays > 4444) {
                // ^-- TODO V2: ensure that setting extraDays to 2^256-1 will fail:)
                // Follow-up: well, if it fails, then the person needs to not input
                // weird shit...

                // NOTE: if the miner was created on the very first day for 4,444
                // promise days, then this will switch their 4,445 days to 4,444.
                // They may not want to use this function if they already have the
                // max days!
                minerStorage[msg.sender][minerKey].promiseDays = 4444;
                emit MiningExtension(msg.sender, uint24(minerKey), 4444);
            }
            else {
                minerStorage[msg.sender][minerKey].promiseDays
                    = uint16(m.promiseDays + extraDays);
                emit MiningExtension(msg.sender, uint24(minerKey),
                    uint16(m.promiseDays + extraDays));
            }
        }

        // TODO: discussion.  Should the miner NOT be allowed to be transfered
        // after this?  Auctions may be a little misleading...  For example,
        // someone could try to make their Miner seem more valuable since it has
        // been running for so long... maybe that's not a problem.  The idea is:
        // do we disable the miner's ability to be transferable after someone
        // extends the promise?
        //
        // ANSWER: No, do not make miner non-transferable.
        // (keep this answer until end of upgrades.)
    }

// TODO V2: cancel Miner:)
//
// NEEDS TO BE IMPLEMENTED NEXT:
// TODO V2: if this were a Credit Miner, than the credit must be canceled.  So eh.  Unfortunately,
// when someone does this, there are serious issues...
//
// WELP!  Looks like it's settled: Collateral Miners cannot be canceled.
    /**
     * @dev  Cancel Miner (if user made a mistake) -- requires burning 2 GENFTs
     * @param  minerKey  Account's Miner ID
     * @param  genftId1  The first GENFT to be burned.
     * @param  genftId2  The second GENFT to be burned.
     */
    function cancelMiner(
        uint256 minerKey,
        uint256 genftId1,
        uint256 genftId2
    ) external {
        // STEP 1: load the pertinent data from the Miner's storage.
        LibGenius.MinerStorage memory m = minerStorage[msg.sender][minerKey];

        // STEP 2: upgrade rules and restrictions
        //
        // - The miner must exist and have NOT been Proof of Exodus
        if (m.promiseDays == 0 || m.state & MINER_STATE_EXODUS != 0) {
            revert EMinerNotActive();
        }

        // - Miner cannot be in the auction pool.  This way, people who are
        //   bidding on the auction do not get any surprises, such as having
        //   placed a bid on a Miner that ends up getting canceled!
        if (m.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        // - The Miner's creation (or new state) should not have been Guaranteed
        //   by the owner.  Remember: a guaranteed Miner is GUARANTEED to serve
        //   its promise days, which means that it is guaranteed to not cancel
        //   at any time.
        //
        // - The same is true for Credit Miners: Credit Miners cannot be canceled
        //   because their creation involved putting up liquidity for the Genius
        //   token.  It's too complicating to cancel it.  And we don't want to
        //   do all of that programming work.
        if (m.state & MINER_STATE_GUARANTEED != 0 ||
            m.share & MINER_SHARE_CREDIT != 0
        ) {
            revert ECancelNotEligible();
        }

        // - The Miner has not started yet!
        if (currentGeniusDay() >= m.startDay) {
            revert EMinerAlreadyStarted();
        }

// TODO: what if the GENFT ID is 0? =X

        // STEP 3: burn both GENFTs
// TODO: gas optimization
// Is it better on gas to create this as a new scope?
        uint256[] memory genfts;
        uint256[] memory amount;

        if (genftId1 == genftId2) {
            // save some gas :)
            genfts = new uint256[](1);
            amount = new uint256[](1);
            genfts[0] = genftId1;
            amount[0] = 2;
        }
        else {
            genfts = new uint256[](2);
            amount = new uint256[](2);
            genfts[0] = genftId1;
            genfts[1] = genftId2;
            amount[0] = 1;
            amount[1] = 1;
        }
        _v2nftController.burnGenftBatch(msg.sender, genfts, amount);

        // STEP 4: delete the miner -- call a function to delete the Miner.
        // Because then we can guarantee that the "Oldest Miner Key" is set
        // properly.
// TODO: contract size
// Is it better to just remove this function?
        _removeMinerStorage(true, msg.sender, minerKey, m);

        emit MinerCancel(
            msg.sender,
            uint24(minerKey),
            uint64(m.genius),
            uint16(m.promiseDays),
            _unpackShareFlags(m.share),
            _unpackShareAmount(m.share)
        );
    }

// TODO V2:
    /**
     * GENFT upgrade idea: co-owner?
     *
     * This function allows another account to be the "co-owner" of a miner.
     * Therefore, that account is allowed to do things with the miner (extend,
     * end, POB, etc.) as if they are the owner.  They receive the Genius token
     * principal and interest.  They do not receive the interest if there is an
     * Interest Beneficiary specified.
     */

//// private struct ONLY to be used for the function below...
//// makes things more efficient.  Hehe.
//        struct _MinerGenftUpgrade {
//            uint256 auction;
////            uint256 guaranteed;
////            uint256 credit;
//            uint256 startDay;
//            uint256 promiseDays;
////            uint256 genius;
//// we want the policy :)
//            uint256 share;
//        }

// TODO V2: upgrade to an advanced miner.
    /**
     * @dev  Upgrades a Basic Miner to an Advanced Miner
     * @param  minerKey  the user's miner
     * @param  genftId  the GENFT being paid (burnt) for this functionality
     */
// TODO: upgrade this to use v2 miner data
    function upgradeToAdvanced(
        uint256 minerKey,
        uint256 genftId
    ) external {
        // TODO V2: should this be non-reentrant? o.O
        // my guess is YES because supply accounting is adjusted here...

        // STEP 1: load the pertinent data from the Miner's storage.
//        _MinerGenftUpgrade memory miner;
// TODO: gas optimization: how about no cache?  will that be better on gas?
        LibGenius.MinerStorage memory m = minerStorage[msg.sender][minerKey];

        // Separate scope to handle miner loading (less chance of overflow?)
//        {
//            MinerStorage memory m = minerStorage[msg.sender][minerKey];
//        miner.auction = m.state & MINER_STATE_AUCTION;
//        miner.startDay = m.startDay;
//        miner.promiseDays = m.promiseDays;
//        miner.share = m.share;
//        }

        // STEP 2: upgrade rules and restrictions
        //
        // - The miner must exist
        if (m.promiseDays == 0) {
            // If they are upgrading an Exodus'd miner, then that's cool!  This
            // will net more benefit to the entire Genius economy.
            revert EMinerNotActive();
        }
        // - Miner cannot be in the auction pool.  This way, people who are
        //   bidding on the auction do not get any surprises, such as having
        //   placed a bid on a Miner that ends up getting canceled!
        if (m.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        // - Only Basic Miners are allowed!
        if (m.share & MINER_SHARE_POLICY != 0) {
            // These are "Advanced Shares", Basic Shares are required :(
            revert ENeedRewardShares();
        }

        // - Upgrade can only happen before the miner starts!
        if (currentGeniusDay() >= m.startDay) {
            revert EMinerAlreadyStarted();
        }

        // STEP 3: burn the user's latest edition GENFT.
        _v2nftController.burnGenft(msg.sender, genftId);

        // TODO !!!!
        // Checklist of things to be sure this remains compatible...
//        //  -> Exodus
//        //  -> Non Transferable
//        //  -> Policy?
//        //  -> Auctioned?
//        //  -> startDay?
//        //  -> promiseDays?
//        //  -> rsPremiumDay? -- -- -- not possible for rsPremiumDay to be set!
//        //  -> rewardShares?
//        //  -> penaltyDelta?
//        //  -> ended? -- -- -- not possible for 'ended' to be set!
//        //  -> principal?
//        //  -> debtIssueRate?

        // STEP 4: update miner's policy to Advanced and ensure that the minimum
        // Promise Days are set.
        m.share |= MINER_SHARE_POLICY;
        if (m.promiseDays < 90) {
            m.promiseDays = 90;
        }
        minerStorage[msg.sender][minerKey] = m;

        // STEP 5: adjust accounting accordingly!
        // TODO V2: this is pretty dangerous... needs to be researched!!!
// TODO: combine these and emit the event!
// TODO: gas optimization
        uint256 shareAmount = uint256(_unpackShareAmount(m.share));
        unchecked {
            BasicShare memory bs = _cacheBasicShare();
            // No need to incredment the amount of Advanced Miner Genius that is
            // locked up because we derive it by subtracting the value of the
            // Basic Miner Genius that's locked.
            bs.mining -= m.genius;
            bs.pending -= shareAmount;
            _saveBasicShare(bs);

// TODO: maybe we don't need to cast this to uint96?  (since shareAmount uint88 < uint96)
// let's see what the compiler says :)
            // Increase the system's newest Advanced Shares by the share amount
            g_share.pending += uint96(shareAmount);
        }

//        _v2genius.moveBasicToAdvancedSupply(m.principal);
//        _v2calendar.moveBasicToAdvancedShares(m.rewardShares);
        emit MinerUpgraded(msg.sender, uint24(minerKey), uint64(m.genius),
            uint88(shareAmount));
    }

    // TODO V2:
    // External function that will allow a user to set their miner as
    // "non-transferable".  Note: there will be NO WAY for the user to set
    // the miner back to being transferable!  This is a 1-way function that is
    // used to make an "existing" miner nonTransferable for special future
    // purposes...such as Project Autonomous Nations (PAN).
    //
    // Non Transferable Miner?  Sure, you're wasting gas tho...
    // Exodus?  Sure, you're wasting gas tho...

    /**
     * @dev  Sets the Miner nonTransferable attribute to True.
     * @param  minerKey  the end user's miner ID.
     * @param  genftId  the GENFT being paid (burnt) for this functionality
     */
// TODO: upgrade this to use v2 miner data
// TODO: Can this AND Guaranteed be combined?
    function setNonTransferable(uint256 minerKey, uint256 genftId) external {
        _genftChangeFlag(minerKey, genftId, MINER_STATE_NOTX);
        emit MinerNonTransferable(msg.sender, uint24(minerKey));
    }

// TODO: upgrade this to use v2 miner data
    /**
     * @dev  Sets the Miner's Guaranteed state flag, which means that the miner
     * becomes both non-transferable and unable to end until all promise days
     * are served.
     * @param  minerKey  the end user's miner ID.
     * @param  genftId  the current edition's GENFT token ID.
     */
// TODO: upgrade this to use v2 miner data
// TODO: may be able to shave some contract byte space by combining this with
// {setNonTransferable}...
//
// TODO: how about this feature does not burn a GENFT, BUT it will guarantee that
// you get a GENFT if the miner weight is >1.  But eh, they probably should not
// get this because they can do ERA mining and get a free GENFT >.<  Ok so maybe
// not.
    function setGuaranteed(uint256 minerKey, uint256 genftId) external {
        _genftChangeFlag(minerKey, genftId, MINER_STATE_GUARANTEED);
        emit MiningNowGuaranteed(msg.sender, uint24(minerKey));
    }

// ^-- TODO V2: end code

// TODO: suggestion!  Also have GENFT abilities to START ERA MINING.  As in,
// The end user must burn 1 GENFT to turn on this feature...

// TODO: suggestion!  Also have GENFT ability for allowing Reserve Data to be
// used?  This could be super valuable for a Miner to have extra abilities or
// something.... hmmm...

    /**
     * @dev Allows a GENFT to set a miner's flag after a Miner has been created.
     * Here are the flags that can be set after Miner creation by GENFTs...
     *
     *  - NOTX (sets the miner as non-transferable)
     *  - GUARANTEED (sets the miner as guaranteed)
     */
    function _genftChangeFlag(uint256 minerKey, uint256 genftId, uint256 flag)
// TODO: discuss
// This function name states that a flag is *CHANGED*, however, upon inspection,
// the flag is simply "added".  Therefore, we need to change the function name
// and ensure that all functionality which calls this is intending on adding the
// flag to the Miner state.
        internal
    {
// TODO: discuss with development... WHAT IS GUARANTEED?
// Guaranteed to not end early?
// Guaranteed that no Miner data will ever be permitted to changed?  (Except
// the miner ending... shares being released... forced shutdown, etc.)
        if (flag != MINER_STATE_NOTX && flag != MINER_STATE_GUARANTEED) {
            revert EUnauthorized();
        }

        // STEP 1: load pertinent miner information
        LibGenius.MinerStorage memory m = minerStorage[msg.sender][minerKey];

        // STEP 2: upgrade rules and restrictions
        //
        // - The miner must exist.
        if (m.promiseDays == 0) {
            // If they are upgrading an Exodus'd miner, then that's cool!  This
            // will net more benefit to the entire Genius economy.
            revert EMinerNotActive();
        }

        // - Miner cannot be in the auction pool.  Auctioned Miners are never
        //   allowed to have any of their properties changed.
        if (m.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        // - Miners with a Registered User or a Co-Owner are disallowed to
        //   prevent transfers.
// TODO: JOHNATHAN: let's discuss this.  Users MAY want to know that if there's an
// account that can transfer user access, then they will not be able to do an
// auction.  However, this can be quite a problem that we should discuss.  The purpose
// of RU/CO access is to improve security, should an account get hacked or the main
// owner loses access to their miner.  However, in the event that the Miner account
// does get compromised, the hacker can simply send the Miner to auction.
//
// Perhaps a solution is to allow an auction *if* the RU/CO also approves of the
// Miner going to auction?
//
// Or the end user will want to know that doing this to a Miner will not permit
// it to ever go to auction...

        // - Cannot be accessible by the Registered User or Co-Owner
        // - Miners with a Registered User or a Co-Owner are disallowed to
        //   prevent transfers, and a Guaranteed Miner is one that is guaranteed
        //   to remain under the same account and not end early.
// TODO: perhaps a Guaranteed Miner should not extend its days?  For example,
// the GAN protocol may need a Miner to guarantee that they also will not mine
// beyond the reasonable period...
        if (m.state & MINER_STATE_RUACCESS != 0 ||
            m.share & MINER_SHARE_COACCESS != 0
        ) {
            revert EOwnerExclusiveRequired();
        }

        // STEP 3: burn the user's latest edition GENFT
        _v2nftController.burnGenft(msg.sender, genftId);

        // TODO !!!!
        // Checklist of things to be sure this remains compatible...
//        //  -> Exodus
//        //  -> Non Transferable
//        //  -> Policy?
//        //  -> Auctioned?
//        //  -> startDay?
//        //  -> promiseDays?
//        //  -> rsPremiumDay? -- -- -- not possible for rsPremiumDay to be set!
//        //  -> rewardShares?
//        //  -> penaltyDelta?
//        //  -> ended? -- -- -- not possible for 'ended' to be set!
//        //  -> principal?
//        //  -> debtIssueRate?

        // FINALLY: Set the Miner's flag, and we are done!
// TODO: we could probably be more DRY and just return 'true' as to whether this
// flag can be set or not.
//        miner.state |= flag;
        minerStorage[msg.sender][minerKey].state = uint8(m.state | flag);
//        emit MiningNowGuaranteed(msg.sender, uint24(minerKey));
    }

// TODO V2: can we have a contract's "set non-transferable"?  This will not use
// msg.sender, and it will directly affect an account *OR* contract's miner.
//
// In this case, there needs to be a flag where someone MAY NOT set the transfer
// stuff.


// TODO V2: removing the 'nonTransferable' functionality.  Why?  Because non-
// transferable miners are bloating this contract and making it larger than
// allowed by Solidity's limitations.
//
// To set it as nonTransferable, a user has to use a special contract to do this
// or they have to purposely set it as nonTransferable.
//
// SHEIT!!! the "non-transferable" upgrade for RRC must change :(  because this
// can be a major problem...
//     * @param _nonTransferable  if it's transferable or not

// TODO: the initial "miner state" will be packed, getting rid of bools
//        bool _miningPolicy,
// TODO: gunna need to add these parameters...
//        uint8 state (flags)
//        uint8 share (flags)
// TODO: these will be done in the external New Genius functionality.  A Separate internal function
// should be made for contract functionality that needs to set the txAccess and the Beneficiary.
//
// Yea, this stuff should be done NOT within this internal function:
//
//        address txAccess (the person who has extra access, depending on the flags...)
//        address beneficiary (maybe this should be done OUTSIDE of _newGeniusMiner...)

// TODO V2: consider removing Hexodus.  That extra supply could go for something
// else...like giving GENI v2 as a reward to people who Migrate Miners.  There
// can also be more of a GENI reward for people who Migrate Credit Miners...
// Migrate Summaries (damn those gone be huge!), etc.
//
// Note:
// People's "Special Access NFT" can be a number to indicate their "share" in the network for LP...
// ...and for exodusMinerBonus, they get this as a bonus <3  probably better that they
// get the tokens from the Sacrifice address directly...?  (Sac address needs to already have
// an "approve" done for it...)

// TODO: implement - here are some naming ideas that we can use...
// getMiner(
// miner?
// loadMiner?
//    function minerStorage(address owner, uint256 minerKey) external view returns(LibGenius.Miner memory) {
//        // welllll, shouldn't we also give the normal 'storage' version?
//        // TODO: we have 2 options right now:
//        // 1. Return the packed version.
//        // 2. Return the unpacked version.
//        // 3. Implement 2 separate functions that unpack both ways, separately
//        // 4. Implement 1 function with a boolean of whether it's packed or
//        //      unpacked.
//        //
//        // For now, we'll do nothing until this function is required, we can
//        // discuss, and then we can choose our implementation :D
//    }

    // TODO: have another struct (in the rewards section) that holds the Miner
    // Accounting.  This will store the: Net Genius, Genius Premium, Net
    // Rewards, Rewards Premium.  Genius Premium = LEM Claim Amount +
    // End Premium.
    //
    // Anything else necessary? :D

// TODO: gas optimization: make 'policy' compatible with uint8 (should set the
// constant value for the policy flags to uint8 or something?  uint88?  whichever
// is better on gas!)
//    /**
//     * @notice Only intended to be called by Rewards#releaseShares
//     *
//     * @dev performs the accounting for releasing shares.  Note that when shares
//     * are removed for Basic Miners, the Genius supply that is Mining is also
//     * removed since the MIners contract keeps an account of the Basic Mining
//     * supply.  ERC1618 does not keep track of this value.
//     *
//     * @param policy is 0 if basic, != 0 if advanced
//     * @param amount of shares to be released
//     * @param mining supply -- this value only needs to be set if the policy is
//     * 0 for Basic Mining.
//     */
//    function releaseSharesAccounting(uint256 policy, uint256 amount, uint256 mining)
//        external
//    {
//        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
//            revert EUnauthorized();
//        }
//
//        // Return value is ignored
//        _releaseSharesAccounting(policy, amount, mining);
//    }

// TODO: gas optimization: for CCCs, is it better to pass the MinerStorage struct?
// Or just pass the miner information we need (policy, number of shares, Mining supply...)
//    function releaseSharesData(PackedMinersActiveGetMiner calldata packed)
    function releaseSharesData(LibGenius.PackedRewardsReleaseShares calldata packed)
        external returns(LibGenius.MinerStorage memory miner)
    {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

//// TODO: make nonReentrant ?
//        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
//            revert EUnauthorized();
//        }
//
//        // STEP 1: Handle Shares accounting
//        _releaseSharesAccounting(
//            miner.share & MINER_SHARE_POLICY,
//            miner.share & MINER_SHARE_MASK_AMOUNT,
//            miner.genius
//        );
//
//        // FINALLY: Update miner information
//        minerStorage[owner][key] = miner;

// ===================================================================================================
// NEW CODE:

        // STEP 1: Require the caller (`activeOwner`) to have an active miner.
        // This is quite an extra cost!  We may want to consider removing this
        // restriction...
// TODO: gas optimization --^
        miner = minerStorage[packed.activeOwner][packed.activeKey];
        if (isMining(miner) == 0) {
            revert EActiveMinerRequired();
        }

        // STEP 2: load the Miner with shares to release
        miner = minerStorage[packed.owner][packed.minerKey];

        // STEP 3: set the Miner data to reflect that the shares were released
        // and what sort of Premium was applied.
        miner.share |= MINER_SHARE_RELEASED;

        // Set the day that the RS Premium was given for this Miner.  Note: the
        // day is saved so that the Premium can be recalculated to properly
        // account for payouts during End Mining or Forced Shutdown.
        unchecked {
// TODO: gas optimization
// is it better to save currentGeniusDay() to memory?
            if (currentGeniusDay() > miner.startDay + miner.promiseDays + 6) {
                // If Shares were Released after the grace period, then a RS
                // Premium was definitely paid!
                miner.state |= MINER_STATE_RSPREMIUM;

                // If this is NOT an ERA Miner, then the RS Premium collection
                // day will be saved to storage so that the premium can be
                // calculated later.
                if (miner.eraStart == 0) {
                    MinerReservedStorage memory reserved
                        = _reservedStorage[packed.owner][packed.minerKey];
                    reserved.rsPremiumDay = uint24(currentGeniusDay());
                }
            }
        }

        // STEP 4: remove the Miner from auction
        // (if the dapp does not provide a valid Auction ID, then revert!)
        if (miner.state & MINER_STATE_AUCTION != 0) {
            uint256 auctionCanceled;

            // Check if the Auction information is valid -- alert the Dev!
            if (packed.auctionType == AuctionType.None ||
                packed.auctionIndex == 0)
            {
                revert DevMustGiveAuctionSpecs();
            }

            // STEP 4: attempt to cancel the Genius auction
            if (packed.auctionType == AuctionType.Genius) {
                auctionCanceled = _v2auctions.cancel(
                    packed.auctionIndex, packed.owner, packed.minerKey);
            }
            // Else the Auction Type must be Collateral
            else {
                auctionCanceled = _v2collateralAuctions.cancel(
                    packed.auctionIndex, packed.owner, packed.minerKey);
            }

            // If the auction was successfully canceled, then remove the flag on
            // behalf of the Miners contract.
            //
            // NOTE: this is the same as {auctionCancel} (an external function),
            // except this is the functionality pasted here:)
            if (auctionCanceled != 0) {
                miner.state ^= MINER_STATE_AUCTION;
            }
        }

        // STEP 5: Handle Shares accounting
        _releaseSharesAccounting(
            miner.share & MINER_SHARE_POLICY,
            miner.share & MINER_SHARE_MASK_AMOUNT,
            miner.genius
        );

        // FINALLY: Update miner information
        minerStorage[packed.owner][packed.minerKey] = miner;
    }

    /**
     * @notice Internal functionality to handle Release Shares accounting
     * @dev THIS DOES NOT ALTER GENIUS SUPPLY ACCOUNTING--Only Share Accounting!
     * @param policy is the Miner's Policy flag value
     * @param amount of shares to release
     * @param mining supply of Genius that preserved this amount of shares
     * @return csr is the current share rate
     */
    function _releaseSharesAccounting(uint256 policy, uint256 amount, uint256 mining)
// TODO: gas optimization: pack variables if it saves us gas (pretty much already proven that
// this will save gas...)
        internal returns(uint64 csr)
    {
        // If Basic Mining
        if (policy == 0) {
            // Overflow not possible: these shares were only added to the Miner
            // from Miner creation, and Shares can only be removed from the
            // existing Miner once.
            unchecked {
// TODO: gas optimization: is this the most optimal way to update the data?
// Perhaps we can do something like ( , , ) = ( , , ) ?
                BasicShareStorage memory bs = g_basicShare;
                bs.amount -= uint88(amount);
                bs.mining -= uint88(mining);
                g_basicShare = bs;
            }

            csr = g_share.rate;
        }

        // Else: Advanced Mining
        else {
            AdvShareStorage memory shareData = g_share;
            csr = shareData.rate;
            // Overflow not possible: for the same reason above.
            unchecked {
                shareData.amount -= uint96(amount);
            }
            // Update the share data storage
            g_share = shareData;
        }
    }

// TODO: isn't the proper naming convention to have the contract name + function ?
    /**
     * @return miner the state of the Genius Miner as loaded from storage
     * @return rsFee the Release Shares fee paid to the Release Shares caller
     * @return rewards the total Genius Rewards earned from the Genius Shares
     */
    function forceShutdownData(
        address _owner,
        uint256 _key,
        bool _mintNft
    ) external returns (
        LibGenius.MinerStorage memory miner,
// TODO: gas optimization
// Future proofing from future EIPs that may target these types of calls!
        uint256 rsFee,
        uint256 rewards
    ) {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        // STEP 1: load the Miner data
        miner = minerStorage[_owner][_key];
        if (miner.promiseDays == 0) {
            // Quit now if the Miner does not exist in storage
            revert EInvalidGeniusMiner();
        }

        // STEP 2: do we need to release the Miner's shares?  We also need to
        // provide the Release Shares day (if necessary) so the Rewards contract
        // can calculate the RS premium paid.
        uint256 currentShareRate;
        if (miner.state & MINER_STATE_RSPREMIUM == 0) {
            if (miner.share & MINER_SHARE_RELEASED == 0) {
// TODO: gas optimization
// How do we get the currentShareRate when a premium has already been collected?
// Maybe do that in Rewards?  Maybe we do not need to return the currentShareRate?
                currentShareRate = _releaseSharesAccounting(
                    miner.share & MINER_SHARE_POLICY,
                    miner.share & MINER_SHARE_MASK_AMOUNT,
                    miner.genius
                );

                // Miner data: need to turn this on for the Rewards contract
//                miner.share |= MINER_SHARE_RELEASED;
// TODO: NOOO!!!!  Do not turn it on!  This way, the Rewards contract knows
// whether or not shares were released BEFORE this function was called.
//                miner.share |= MINER_SHARE_RELEASED;
            }
        }

        // Shares were already released and a premium was collected!
        else {

            // STEP 2A: Calculate the RS Premium
            if (miner.eraStart == 0) {
                rsFee = eraRsPremium(miner.genius);
            }
            else {
                rsFee = rsPremium(PackedLemClaimAmount({
                    genius: miner.genius,
                    startDay: miner.startDay,
                    promiseDays: miner.promiseDays,
                    policy: miner.share & MINER_SHARE_POLICY != 0,
                    rsPremiumDay: _reservedStorage[_owner][_key].rsPremiumDay,
                    reserved: 0
                }));
            }
        }

        // STEP 3: If there are rewards to pay out, then calculate the Miner's
        // gross rewards.
        //  - The start day is either miner.startDay or miner.eraStart :)
        //  - The last day served is either miner.startDay+miner.promiseDays-1
        //      or miner.eraStart.
        //  - If miner.eraStart is equal to startDay+promiseDays, then the
        //      rewards for all days served have already been collected.
//        uint256 rewards;

// TODO: gas optimization
// Is it better to do the "most common" thing first and check share amount != 0 ?
// Because == 0 will then jump to a new location...right?
        // If the Miner has no shares, then there is no revenue!
        if (miner.share & MINER_SHARE_MASK_AMOUNT == 0) {
            // Enforce that the end user summarizes all available periods
            _v2calendar.summarizeAllPeriods(msg.sender, _mintNft);
        }

        // else: the Miner has shares!  Calculate the Mining rewards.
        else {
            unchecked {
                if (miner.eraStart == 0 ||
                    miner.eraStart < miner.startDay + miner.promiseDays)
                {
// TODO: gas optimization
// Is it better to save the share amount to memory?
                    rewards = (miner.share & MINER_SHARE_MASK_AMOUNT)
                        * _v2calendar.forceShutdownRewards(miner, msg.sender,
                            _mintNft);

//                    rewards = (miner.share & MINER_SHARE_MASK_AMOUNT)
//                        * _v2calendar.forceShutdownRewards(
//                            msg.sender,
//  START FROM                  miner.eraStart == 0
//                                ? miner.startDay
//                                : miner.eraStart,
//  LAST DAY                miner.startDay + miner.promiseDays - 1,
//  POLICY                  miner.share & MINER_SHARE_POLICY,
//                            _mintNft
//                        );
                }
            }   // end unchecked
        }   // end if Miner has shares :)

        // STEP 4: based on this Miner, what should the new share rate be?
        uint256 newRate;
        unchecked {
// TODO: consider giving this function a less ambiguous name such as
// {calculateNewShareRate}.
            newRate = newShareRate(
                miner.promiseDays,
                miner.share & MINER_SHARE_MASK_AMOUNT,
                miner.genius + rewards
            );
        }

        // STEP 5: increase the share rate only if necessary!
        // We will increase the share rate if it is NOT already at the maximum
        // value permitted and if the new rate is greater than the current rate.
        if (currentShareRate != MAX_SHARE_RATE && newRate > currentShareRate) {
            if (newRate > MAX_SHARE_RATE) {
                g_share.rate = MAX_SHARE_RATE;
                emit NewShareRate(uint24(currentGeniusDay()), MAX_SHARE_RATE);
            }
            else {
                g_share.rate = uint64(newRate);
                emit NewShareRate(uint24(currentGeniusDay()), uint64(newRate));
            }
        }

// TODO: is this even necessary?  Remove...
        // STEP 3: increase the share rate -- we need to know the new calculable
        // share rate in order to do this!
//        if (newShareRate > currentShareRate) {
//            _increaseShareRate(newSharRate, currentShareRate);
//        }

        // FINALLY: remove all of the Miner data -- we do not need this Miner
        // any more!  False is sent because the Calendar already handled
        // decreasing the Miner's population--CCC policy :)
        _removeMinerStorage(false, _owner, _key, miner);
// TODO: implementation
// Create an internal function to do this so contract space does not get too
// bloated...!
    }

    /**
     * @dev Used with Early Rewards Access.  `caller` must be the msg.sender.
     * @param caller is the msg.sender, and therefore, the Rewards contract will
     * not set this value to address(0).
     * @param owner is the owner of the Miner
     * @param key is the Miner key identifier
     * @return miner storage data including relevant information for ERA mining
     */
// TODO: many of these functions need to be moved to the 'privileged' section!
    function eraData(address caller, address owner, uint256 key)
        external returns(MinerEraResults memory miner)
    {
// TODO: gas optimization
// Is it better on gas that we return a miner struct (which contains a struct within a struct) or
// is it better that we just return (miner data, beneficiary, other data in the struct) ?
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        // STEP 1: grab the Miner's information
        miner.data = minerStorage[owner][key];

        // STEP 2: load any beneficiary to the Miner's Rewards
        if (miner.data.share & MINER_SHARE_BENEFICIARY != 0) {
            miner.beneficiary = minerBeneficiary[owner][key];
        }

        // STEP 3: is the caller (calling) account is NOT the owner of this
        // Genius Miner, we must check if it is an authorized Beneficiary of the
        // ERA Mining rewards.
        if (caller != owner && caller != miner.beneficiary) {
            revert EUnauthorized();
        }

        // STEP 3: update Miner information assuming that ERA mining completes
        // successfully -- calling contract must revert otherwise :)
        miner.data.state |= MINER_STATE_ERA;
// TODO: discuss
// Do we even need the ERA flag?  We can simply determine if the Miner has ERA
// by checking whether the Miner data `eraStart` is non zero.
// ^-- copied from LibGenius.sol
//
// Likewise, should MINER_STATE_GUARANTEED be set? ;x

        // Calculate and save the new `eraStart` day.  When the end user calls
        // the Rewards contract's {earlyRewardsAccess} function in the future,
        // this will be the next period that the Miner resumes collecting its
        // rewards.
        uint256 oldEraStart = miner.data.eraStart;
        unchecked {
// TODO: Is this correct??
// YES!  If eraStart == startDay + promiseDays, then all rewards have been scraped ;x
            miner.data.eraStart = uint24(_min(
                miner.data.startDay + miner.data.promiseDays,
                currentGeniusDay()
            ));
        }
        minerStorage[owner][key] = miner.data;

        // FINALLY: update the miner's data
        //      - IF THIS IS NOT AN ERA MINER YET: (Miner.eraStart = 0)
        //          - Miner.state.1 = true
// NOTE: Miner.state.8 ("Guaranteed") may not need to be set.
        //          - Miner.state.8 = true
        //      - Miner.eraStart = untilCollectDay
// eraStart = _min(miner.startDay + miner.promiseDays, currentGeniusDay());
// ^-- is this calculation correct to use the current Genius Day?
//     we should double check this!  The math needs to be reviewed.

        // FINALLY: restore the `eraStart` value so the Rewards contract can
        // properly grab the Miner's current range of Genius Rewards :)
        miner.data.eraStart = uint24(oldEraStart);
    }

// TODO: pack the params?
// TODO: make sure all commands that can be called by an RU contract receive a
// value that tells them how much THEY were paid!
    function endMiningData(address owner, uint256 minerKey)
        external returns(LibGenius.MinerEndResults memory miner)
    {
// TODO: does this even need to be nonReentrant?  maybe... since other EOAs can
// attempt to jump into this...?
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        // STEP 1: load the miner
        // Reverts as EInvalidGeniusMiner if the miner does not exist
        miner = minerEndResults(owner, minerKey);

        // If the Miner has not yet started, then revert!

        // STEP 2: If the shares have not already been released, now is the time
        // to release them!  (Remove the shares from the accounting.)
        if (miner.data.share & MINER_SHARE_RELEASED == 0) {
            miner.currentShareRate = _releaseSharesAccounting(
                miner.data.share & MINER_SHARE_POLICY,
                miner.data.share & MINER_SHARE_MASK_AMOUNT,
                miner.data.genius
            );
        }
        else {
            // We still need the share rate even if we are not releasing shares!
            miner.currentShareRate = g_share.rate;
        }

        // STEP 3: Update mining information
        if (miner.data.share & MINER_SHARE_BENEFICIARY != 0) {
            miner.beneficiary = minerBeneficiary[owner][minerKey];
        }

        // FINALLY: Remove the Miner's data!  False is set as a parameter
        // because this function should not handle removing the Miner from the
        // population.  Per the CCC policy, the Rewards contract will directly
        // call the Calendar, which will manage removing the Miner's shares from
        // the population.
// TODO: research
// Does the Rewards contract handle the removal of the Miner from population?
        _removeMinerStorage(false, owner, minerKey, miner.data);
    }

// TODO: pack parameters 160 / 96 ?
    /**
     * @dev Returns the results of the Miner ending now, such as how much GENI
     * the owner will have received, how much earnings they will receive, etc.
     * @param owner of the Miner
     * @param minerKey of the Miner
     * @return miner LibGenius.MinerEndResults
     */
    function minerEndResults(address owner, uint256 minerKey)
        public view returns(LibGenius.MinerEndResults memory miner)
    {
        // STEP 1: load the miner data from storage
        LibGenius.MinerStorage memory ms = minerStorage[owner][minerKey];
// TODO: test: does the UI reading the view get a blank MinerEndResults?  This is what
// implementation is expecting.
        if (ms.promiseDays == 0) {
            revert EInvalidGeniusMiner();
        }
//        if (ms.promiseDays == 0) {
//            // The miner was not found, so return a blank miner struct
//// TODO: does this actually return a blank MinerEndResults struct?
//// Learning more about solidity every day...
//            return miner;
//        }

// TODO: gas optimization: is it better on gas for us to NOT store this value
// and just keep on calling currentGeniusDay() ?  The operations may be simple
// enough to warrant calling the pure function multiple times.
        uint256 cgd = currentGeniusDay();
        if (cgd <= ms.startDay) {
            revert ENoDaysServed();
        }

        // Save the Miner Storage data into the Miner End Results
        miner.data = ms;

        // STEP 2: calculate the Miner's statistics for the number of days
        // served and the last day served.
        unchecked {
            // Overflow not possible when cgd > `startDay`.  The revert (above)
            // ensures that cgd > `startDay`.
// TODO: gas optimization: if the shares were released, then we already know that
// the Miner served all of its days, and we can just set servedDays == promise Days ;)
// that's a nice little shortcut, eh? :D <3
// I guess it's only a nice shortcut if the miner is ending late :|
            miner.servedDays = uint16((
                cgd < ms.startDay + ms.promiseDays
                    ? cgd
                    : ms.startDay + ms.promiseDays
            ) - ms.startDay);

            // Overflow not possible: `startDay` is > 0, and if the number of
            // days served is less than 1 full day, this transaction will revert
            // to ENoDaysServed() (above).
            //
            // For example, if a Basic Miner ends on the day that it started or
            // was created, then < 1 day was served and the code will not even
            // make it this far.
            miner.lastDayServed = ms.startDay + miner.servedDays - 1;
        }

        // STEP 3: If rewards were claimed from the miner itself for being late,
        // then calculate the LEM Claim Amount.
        if (ms.state & MINER_STATE_RSPREMIUM != 0) {
            // If the Miner DID NOT HAVE EARLY ACCESS REWARDS (NOT ERA Mining)
            if (ms.eraStart == 0) {
                // Fetch the day that Release Shares was called on the Miner to
                // obtain a piece of its Genius as a reward.
                MinerReservedStorage memory mrs
                    = _reservedStorage[owner][minerKey];

                // If the day is not 0, then a reward was claimed!  Now, let's
                // calculate the reward claimed.
                if (mrs.rsPremiumDay != 0) {
// TODO: ensure this is the same bit size
                    miner.rsPremium = uint64(rsPremium(PackedLemClaimAmount({
                        genius: ms.genius,
                        startDay: ms.startDay,
                        promiseDays: ms.promiseDays,
                        policy: ms.share & MINER_SHARE_POLICY != 0,
                        rsPremiumDay: mrs.rsPremiumDay,
                        reserved: 0
                    })));
                }
            }
            else {
                miner.rsPremium = uint64(eraRsPremium(ms.genius));
            }
        }

// TODO: instead of getting the credit Miner information, just call the Clear Genius
// Credit functionality, and depend on that to do everything :)

/*******************************************************************************
 *
 *
 *                          * * * ATTENTION * * *
 *
 * To reduce CCCs, do not load the Credit Miner information.  If it's determined
 * that we do need this information at some point, such as when Genius handles
 * the payouts, then that credit information will be grabbed.
 *
 *
 ******************************************************************************/

//        // STEP 4: Is this a Credit Miner?  Get the Miner Credit information.
//        if (ms.share & MINER_SHARE_CREDIT != 0) {
//// TODO: gas optimization: how about just have v2minerCreditStorage return the data we
//// need?  For example, is it better to return (token, rate) ?
//            IVaultAccess.MinerCreditStorage memory mcs = _v2vault.v2minerCreditStorage(owner, minerKey);
//            miner.collateral = mcs.collateral;
//            miner.creditIssueRate = mcs.creditIssueRate;
//// TODO: perhaps this is a good time to remove the credit data, too?
//        }

        // FINALLY: if there is a rewards beneficiary, then this is important
        // information to know!
        if (ms.state & MINER_SHARE_BENEFICIARY != 0) {
            miner.beneficiary = minerBeneficiary[owner][minerKey];
        }
    }

// TODO: have this return (as a view) the Gross Rewards.  This will be extremely convenient
// for Genius UIs!  (Hehe: GUIs) -- however, we won't populate the data struct with the
// Gross Rewards if the Rewards contract is fetching the data from this Miners contract
// because that will result in more CCCs than necessary.  However, the UI gets this data
// for free...and it'll be very convenient :)
//
//    /**
//     * @dev retrieves miner data for the purpose of End Mining
//     */
//    function minerEndResults(address owner, uint256 minerKey)
//        external view returns(MinerEndResults memory results)
//    {
//// TODO: perhaps this functionality can return the end data?
//// such as ... the amount of rewards?  penalty?  etc.
////
//// TODO:
//// Nahhhh probably better to put that into the Rewards contract???
//        results = _endMinerData(minerStorage[owner][minerKey]);
//    }

//    /**
//     * @notice public facing view, length of miner store array
//     */
//// TODO: if this is not being used, rename it
//    function minerStoreLength(address owner) external view returns(uint256 length) {
//// TODO V2: this old code was updated to support v2
////        return _minerStore[owner].length;
//// V2 implementation:
//        length = minerAccount[owner].minerCount;
//    }

//    /**
//     * @notice public facing view, get all miners of a specified owner.  Notice
//     * that if an offset of 0 is specified, then the oldest known Miner Key is
//     * selected, instead.
//     */
//    function getMinersComplete(address owner, uint256 offset, uint256 length)
//        external view returns(LibGenius.Miner[] memory)
//    {
//        if (offset == 0) {
//            offset = minerAccount[owner].oldestMinerKey;
//        }
//        return _getMinersComplete(owner, offset, length);
//    }

    /**
     * @notice the "lean" version merely returns the exact data from Storage.
     * @param owner of the Miner
     * @param offset is starting index location of the Miner data
     * @param length is the number of Miner records to return
     * @return LibGenius.MinerStorage[]
     */
    function getMiners(address owner, uint256 offset, uint256 length)
        external view returns(LibGenius.MinerStorage[] memory)
    {
        if (offset == 0) {
            offset = minerAccount[owner].oldestMinerKey;
        }
        return _getMiners(owner, offset, length);
    }


    // TODO -- this is meant only as a temporary version to help with testing
    /**
     * @notice get miner from private _minerStorage mapping
     */
    function getMiner(address _addy, uint256 _key)
        external view returns(LibGenius.MinerStorage memory)
    {
        return minerStorage[_addy][_key];
    }


//// TODO: make this part of the public function if we do not need the DRY-ness
//    function _getMinersComplete(address owner, uint256 offset, uint256 length)
//        internal view returns(LibGenius.Miner[] memory)
//    {
//// TODO: how about prepare the LibGenius.Miner so that all information is given
//// to the UI?  UI doesn't have to fetch a ton of things... but maybeeee there
//// can be a lean version of this massive thing...
//        LibGenius.Miner[] memory miners = new LibGenius.Miner[](length);
//        LibGenius.MinerStorage memory miner;
//        LibGenius.MinerState memory state;
//        LibGenius.MinerShare memory share;
//
//        uint256 i;
//        do {
//            unchecked {
//                miner = minerStorage[owner][i + offset];
//            }
//
//            // STEP 0: if no miner exists, then prevent all of this extra, heavy
//            // processing.
//            if (miner.promiseDays == 0) {
//// TODO: is settings miners[i] redundant?  Considering that a bunch of blank
//// LibGenius.Miner's were already set at the declaration above... it might be!
//// And if it is, remove it.
////                miners[i] = LibGenius.Miner();
//                unchecked { ++i; }
//                continue;
//            }
//
//            // STEP 1: get (unpack) the Miner State
//            state = LibGenius.MinerState({
//                era: miner.state & MINER_STATE_ERA != 0,
//                exodus: miner.state & MINER_STATE_EXODUS != 0,
//                allowReserved: miner.state & MINER_STATE_RESERVED != 0,
//                lemClaimed: miner.state & MINER_STATE_RSPREMIUM != 0,
//                nonTransferable: miner.state & MINER_STATE_NOTX != 0,
//                ruAccess: miner.state & MINER_STATE_RUACCESS != 0,
//                auction: miner.state & MINER_STATE_AUCTION != 0,
//                guaranteed: miner.state & MINER_STATE_GUARANTEED != 0
//            });
//
//            // STEP 2: get (unpack) the Miner's Share data
//            share = LibGenius.MinerShare({
//                amount: miner.share & MINER_SHARE_MASK_AMOUNT,
//                beneficiary: miner.share & MINER_SHARE_BENEFICIARY != 0,
//                coAccess: miner.share & MINER_SHARE_COACCESS != 0,
//                released: miner.share & MINER_SHARE_RELEASED != 0,
//                credit: miner.share & MINER_SHARE_CREDIT != 0,
//                policy: miner.share & MINER_SHARE_POLICY != 0
//            });
//
//            // STEP 3: get the Miner's Reserved Data -- if permission for this
//            // data was granted.
//// TODO: check that having the declaration here definitely zeros-out the data.
//            LibGenius.MinerReserved memory reserved;
//
//// IMPORTANT:
//// TODO:
//// if a Miner's shares were released, is MinerReserved.rsPremiumDay set?
//// if so, its name should be less ambiguous and just be: releaseDay
//// therefore, state.lemClaimed can ONLY refer to whether or not another user
//// received an LEM Claim Reward for releasing shares...which is different than
//// the shares being released and no one claiming a reward -- which means that
//// the Miner will have not incurred a premium on its Genius.
//
//// TODO: from the above important note/TODO information, if rsPremiumDay is set
//// whether or not the Miner's Genius incurred a premium, we may want to consider
//// only writing this information to storage if a premium was incurred.
////
//// Likewise, if no premium was incurred, we have no need to write the day to
//// storage.  All we need to know is whether or not shares were released.  For
//// the code, below:
////
//// IF state.allowReserved is set, give all of the information.
//// IF state.allowReserved IS NOT SET, then check if state.lemClaimed is set,
////  because if it is, then we need to load the LEM Claim Day :)
//            if (state.allowReserved || state.lemClaimed) {
//                MinerReservedStorage memory mrs;
//                unchecked {
//                    mrs = _reservedStorage[owner][i + offset];
//                }
//
//// TODO: implement the end miner data (and any other data encoding) the same way
//// ...but then again, End Miner doesn't need any reserved data.  Only other
//// contracts are going to want that information--mainly future Genius NFT
//// Edition contracts.
//                reserved = LibGenius.MinerReserved({
//                    rsPremiumDay: mrs.rsPremiumDay,
//                    reserved: state.allowReserved ? mrs.reserved : 0
//                });
//            }
//
//            // STEP 4: get the Miner's Credit information, if applicable.
//            LibGenius.MinerCredit memory credit;
//            if (share.credit) {
//                unchecked {
//// TODO: this is likely going to need its own struct =X  or the struct from the
//// Vault =X
//                    credit = _v2vault.minerCredit(owner, i + offset);
//                }
//            }
//
//            // STEP 5: build the Miner structure
//            miners[i] = LibGenius.Miner({
//                state: state,
//                genius: miner.genius,
//                promiseDays: miner.promiseDays,
//                share: share,
//                startDay: miner.startDay,
//                eraStart: miner.eraStart,
//                premiumStart: miner.premiumStart,
//                reserved: reserved,
//                credit: credit
//            });
//            unchecked { ++i; }
//        } while (i < length);
//
//        return miners;
//    }

// TODO: we may be able to remove the public function for this to save contract space.
// Why do we even need the internal one?
    function _getMiners(address owner, uint256 offset, uint256 length)
        internal view returns(LibGenius.MinerStorage[] memory)
    {
        LibGenius.MinerStorage[] memory miners
            = new LibGenius.MinerStorage[](length);

        uint256 i;
        do {
            unchecked {
                miners[i] = minerStorage[owner][i + offset];
                ++i;
            }
        } while (i < length);

        return miners;
    }

// Deprecated v1 implementation
//    function getMiners(address owner) external view returns(Miner[] memory miners) {
//        return _minerStore[owner];
//    }

// TODO V2:
// Allow miners to be transferred to contracts that are managed and approved by
// the Grantor.  Is this a good idea...?  What are the security issues?
//
// RULE: people can transfer--at any time--Miners to the following...
//      1. Any prior or current GENFT.
//       a. If the GENFT contract has a "transfer tax", then that amount or
//          percentage must be accounted for during the transfer.  The GENFT
//          itself will hold the balance.  Who can grab that balance?  Is it
//          simply burnt or POB'd?  At this point, should we allow the POB
//          contract to accept giving the "extra revenue accounting" to these
//          contracts?  Probably not, because then Genius's security WILL ALWAYS
//          DEPEND on the security of new contracts... that's not a good idea...
//       b. The GENFT contract pay specify a GENFT tax -- where the end user
//          must provide X number of their own GENFTs to be burnt from the
//          contract's own edition.
//      2. The Beneficiary -- if the bene is a contract with a hook function,
//          then call that function.
//      3. The Grantor -- if the grantor is a contract with a hook function,
//          then call that function.
//
// We are trusting that miners are going to be managed properly...
//
// IDEA: allow users to transfer their miners to be managed by GENFTS *IF*...
//      1. They pay a "tax" of phi/100 percent of the principal in GENI.
//      2. They burn a GENFT.
//      3. The "Bene" can pre-fund this contract (and withdraw at any time)
//         to provide a service to allow people to withdraw funds early.
//
// IDEA: a contract can "send GENI" to allow miners to end early.  And in return
// they get more GENI?  Eh, it may not be as great of an idea as just making a
// miner, lawlz.

// TODO: implement
// TODO: David
// PROOF OF EXODUS WILL LIKELY BE MOVED TO GENIUS.SOL (for CCC items)

    /**
     * @dev    public facing, sets all miners owned by the sender as exodus
     *         status and does the necessary accounting
     * @param  callbackContract the contract with the 'exodus' function implemented that will be
     *         invoked as a result of proofOfExodus' success.
     * @param  mintNft  If true, the end user has a chance of minting an NFT.
     */
// TODO V2: REQUIRED FOR GAN -- allow the user to specify a range.  Because for
// accounts with >100 miners, the call may not find a blockchain validator
// willing to accept the transaction!
//
// TODO V2: specify a POE function that uses a different "Miner" storage format.
// Fundamental and Short.

// TODO: this can probably be simplified and moved to the Genius contract.
    function proofOfExodus(address callbackContract, bool mintNft)
        external nonReentrant
// TODO: does this really need to be nonReentrant?
// Actually PROBABLY YES since any `callbackContract` can be specified.
// Perhaps we can avoid the extra expense by using an internal function that
// applies the nonReentrant mutex?
    {

// TODO: CCC policy
// Probably better to put this into Genius to prevent unnecessary CCCs?
// Or put into Miners?
        uint256 balance = _v2genius.balanceOf(msg.sender);
        if (balance > 0) {
            _v2genius.exile(msg.sender, balance);
// TODO: exile replaces burn/increaseBurnedSupply
//            _v2genius.burn(msg.sender, balance);
//            _v2calendar.increaseBurnedSupply(balance);
        }

        // NOTE: Load state mapping array variable _minerStore into local memory
        // array miners before exoduses are processed. Good for gas optimization
// TODO: fix the line, below!  It was altered so that the code will compile.
// The previous line is the commented one that follows.
        LibGenius.LegacyMiner[] memory miners;// = _minerStore[msg.sender];
//        LibGenius.LegacyMiner[] memory miners = _minerStore[msg.sender];
        uint256 length = miners.length;
        uint256 day = currentGeniusDay();
        LibGenius.LegacyMiner[] memory exodusMiners = new LibGenius.LegacyMiner[](length);
        uint256 counter;

        unchecked {
        uint256 i;
        do {
            LibGenius.LegacyMiner memory miner = miners[i];
            // cannot exodus a miner that has already been exodused,
            // is currently being (or was) auctioned, or has ended.
            if (miner.exodus || miner.auctioned) {// || miner.ended > 0) {
                ++i;
                continue;
            }

            // TODO V2: why 100% chance for exodus tho?  If someone is doing an
            // exodus, then the idea is that they're moving onto another eco-
            // system.  It is likely that this ecosystem is a Genius upgrade,
            // too.  So, shouldn't the incentive be carried out on the next
            // contract?
            //
            // Idea: do not give a 100% chance of minting a GENFT.  Instead,
            // remove this code entirely so that the gas fees are less.  There
            // is a lot of room for gas optimization within Genius!
            //
            // WHY NOT MINT A GENFT?  Because ANYONE can create an Exodus
            // Receiver contract!  And then anyone can get GENFTs for free.
            // BUT, at the same time... the GENFT is gone...
            //
            // How about mint an ERC-721 that "marks" the account as being
            // Exodus'd?  What's interesting is that ERC-721s could be "fines"
            // that the account can only remove by paying the contract that is
            // able to burn the fine NFT...

            // Another idea...
            // CREATE AN EXODUS RECEIVER CONTRACT!!!  This can be a way to allow
            // us to upgrade tokens and miners within the same contract, eh? :D
            // no? :D  ok nevermind...

            // 100% chance of minting an NFT if miner is not late. This
            // 100% chance is modified by the weight.
            // NOTE: "<= ... + 7" is now "< ... + 8" for better gas cost.
            // TODO V2: BTW!  if the miner isn't late, then the actual logic is
            // day < miner.startDay + miner.promiseDays + 7
            if (day < miner.startDay + miner.promiseDays + 8) {
                // TODO V2: WAIT, if there is a 100% chance, then why do we call
                // the probability function?  The only reason I can think of is
                // so that the function gives a higher chance of giving a mythic
                // or something like that.  End users can game this system, so
                // therefore, we should also discuss removing the GENFT ability.
                //
                // Alternative idea: maybe give a special "exodus" token? xD
                if (mintNft) {
                    _v2nftController.mintNft(PackedMintNft({
                        recipient: msg.sender,
                        chances: uint96(PHI_PRECISION),
                        mode: MODE_GENIUS,
                        weight: uint88(miner.genius),
                        salt: uint40(200000 + i)
                    }));
                }
            }
            else if (mintNft)
            {
                _v2nftController.mintNft(PackedMintNft({
                    recipient: msg.sender,
                    chances: uint96(PHI_DIV_10),
                    mode: MODE_GENIUS,
                    weight: uint88(miner.genius),
                    salt: uint40(200000 + i)
                }));
            }

            miner.exodus = true;
// TODO: fix the line, below!  It was altered so that the code will compile.
// The previous line is the commented one that follows.
//            _minerStore[msg.sender][i].exodus = true;
            exodusMiners[counter] = miner;
            ++counter;
            ++i;
        } while(i < length);
//        for (uint256 i = 0; i < length; i++) {
        } // end unchecked

        // TODO V2:
        // There will be some "blank" miners due to exodus, auctioning, ending,
        // etc.  Here are items that need to be discussed:
        //      1: Should we just exodus these anyways...?  Probably not...
        //         they are likely to not serve new utility in an ended state.
        //      2: The Exodus receiver needs to be aware that some miner structs
        //         COULD BE BLANK and should be disregarded.
        //      3: Or, do we remove the blank entries?  They should be removed
        //         if their removal will ultimately save the end user on gas.

        // TODO V2:
        // the spaces need to be removed, because this "callback" contract is
        // unable to be executed.
        (bool success,) = callbackContract.call(
            abi.encodeWithSignature(
// TODO V2: Also enforce that the ExodusReceiver contract has implemented the
// the function "exodusReceiver".
                // TODO V2: Spaces removed after the commas
                "exodus(address,uint256,Miners.Miner[])",
                msg.sender, balance, exodusMiners
            )
        );
        if (!success) {
            revert EInvalidExodusContract();
        }
        // TODO V2: instead of using '.length', just create a counter?
        emit ProofOfExodus(callbackContract, msg.sender, balance, exodusMiners.length);
    }

    /**
     * @dev  proof of benevolence with permit.
     * @param  tokenAmount  the amount of tokens from the user's wallet that
     *         will be used benevolently.
     * @param  callbackContract  callback contract, pass address(0) if there is
     *         no callback.
     * @param  params  extra parameters that the caller wants to send to the
     *         callback contract--the receiver.
     * @param  mintNft  If true, the end user has a chance of minting an NFT.
     */
// TODO: no permits :)  because the Genius contracts should be permitted anyways!
// NOTE: make a separate "permit for Grantor" function...

// This way, the grantor can pay the extra gas to make sure they're permitted to run functions,
// as in, the function can be a wrapper to allow access to an internal, privileged access ;)


//    function proofOfBenevolenceWithPermit( uint256 tokenAmount, // TODO V2: removed settleCollateral //address settleCollateral, address callbackContract, uint256 params,
//        bool mintNft,
//        uint8 v,
//        bytes32 r,
//        bytes32 s
//    ) external nonReentrant {
//        IERC20Permit(address(_v2genius)).permit(msg.sender, address(this), tokenAmount, DEADLINE, v, r, s);
//// TODO V2: removed settleCollateral
//        _proofOfBenevolence(tokenAmount, mintNft);//settleCollateral, mintNft);
//        if (callbackContract == address(0)) {
//            return;
//        }
//
//        // TODO V2: the implementation will be changed to the above contract.
//        // See the TODO note above this function's declaration.
//        (bool success,) = callbackContract.call(
//            abi.encodeWithSignature(
//// TODO V2: removed settleCollateral (address) and inserted params
//                "benevolence(address,uint256,uint256,uint256)",
//// TODO V2: removed settleCollateral
//                msg.sender, tokenAmount,
//                _v2premium.minerWeight(tokenAmount), params
//            )
//        );
//        if (!success) {
//            revert EInvalidBenevolenceContract();
//        }
//    }

    /**
     * @notice Replaces the account's registered user -- the Miner's RU will
     * use this function to resign and specify a new RU.
     * @dev TODO: the new RU should run a transaction (before this function is
     * authorized) to approve their appointment as the new RU.
     * @param accountOwner owner of the mining account
     * @param accountUser registered user for the mining account
     */
    function accountUserReplace(address accountOwner, address accountUser) external {
        // STEP 1: the account user cannot be changed to the NULL account
        if (accountUser == address(0)) {
            revert ENullAddress();
        }

        // STEP 2: the account's registered user cannot be the same "user" as
        // the account owner themselves.
        if (accountUser == accountOwner) {
            revert EUnauthorized();
        }

        // STEP 3: the message sender must be the current registered user.  Note
        // that if accountOwner == address(0), then message sender will not be
        // the default address of an empty record :)  (address 0)
        MinerAccountStorage storage ma = minerAccount[accountOwner];
        if (msg.sender != ma.registeredUser) {
            revert EUnauthorized();
        }

        // all checks pass, set new registered user and emit the event
        ma.registeredUser = accountUser;
        emit AccountUserReplaced(accountOwner, accountUser);
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    function shareSummary()
        public view returns(LibGenius.ShareSummary memory shares)
    {
// TODO: gas efficiency
// Doesn't it do better on gas to load g_share and g_basicShare (or one of them) to memory?
        shares = LibGenius.ShareSummary({
// TODO: isn't 'advanced' the DIFFERENCE ?  I do not think it is...
            advanced: g_share.amount,
            advancedPending: g_share.pending,
            basic: g_basicShare.amount,
            basicPending: g_basicShare.pending,
            basicMining: g_basicShare.mining
        });
    }

// TODO V2: shouldn't pure functions just be inside of an include?  Why not?
// What would be wrong with doing that?  This could save significant contract
// space :)
//
// Ask team: put all 'pure' functions (and some views?) inside of the library
// or will this possibly make the library too big, causing all other contracts
// too be too big? :(

    /**
     * @notice Assigns a user who is registered to transfer ownership of an
     * owner's Miner at any time.
     * @dev TODO shouldn't this also be used to replace an RU? ;x  or allow the
     * RU to resign?
     * @param accountUser registered user for this miner
     */
    function accountUserRegistration(address accountUser) external {
        if (accountUser == address(0)) {
            revert ENullAddress();
        }

        MinerAccountStorage storage ma = minerAccount[msg.sender];
        if (ma.registeredUser == address(0)) {
            ma.registeredUser = accountUser;
            emit AccountUserRegistration(msg.sender, accountUser);
        }
        else {
            // The account owner is not authorized to replace the current
            // registered user.  Only the registered user can replace them-
            // selves as the Miner account's registered user.
            // See: {accountUserReplace}
            revert EUnauthorized();
        }
    }

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev Determines by New Genius Miner parameters if this Miner will have
     * any form of co-access to Mining funds.  "Co"-access is a little mis-
     * leading because the Registered User (RU) and Co-Access account is able
     * to remove the access from the Miner's current owner.
     * @param minerFlags is the 16-bit packing of the Miner's State and Share
     * flags.  Miner State = bits 0-7, Miner Share = bits 8-15.
     * @return whether or not we need to setup additional Miner Account access
     */
    function _coAccess(uint16 minerFlags) internal pure returns(bool) {
        return
            minerFlags & MINER_STATE_RUACCESS != 0 ||
            minerFlags & MINER_SHARE_PACK16_BENEFICIARY != 0 ||
            minerFlags & MINER_SHARE_PACK16_COACCESS != 0;
    }

    /**
     * @dev Setup the Miner's shared account access for the NEXT Miner.  This
     * should only be called while creating a new Genius Miner.
     *
     * @param flags is the Miner's State and Share flags packed into 16 bits
     * @param user is the account address that will have co-access, whether it
     * is a new (and only) Registered User or a per-miner user with access to
     * take control of the Miner.
     * @param bene is short for the Beneficiary of the Miner's rewards
     */
    function _setupAccountAccess(
// TODO: review: have we Emitted the proper sub-account items?
// This way accounts know what accounts they have access to... ;x
        LibGenius.MinerAccount memory account,
        address owner,
        uint16 flags,
        address user,
        address bene
    ) internal {
        if (owner == user || owner == bene) {
            revert EInvalidSubAccount();
        }

        // If the setup will be for a Registered User, and no Registered User is
        // set yet... then set it!
        if (
            flags & MINER_STATE_RUACCESS != 0 &&
            user != address(0) &&
            account.registeredUser == address(0)
        ) {
// TODO: this could just call an internal function ... and suppress any revert? ;x
            // NOTE: the parent function that called this function will be
            // responsible for updating the `registeredUser` value in storage.
            account.registeredUser = user;
        }

        // Else if we will setup access by a secondary user just for this Miner
        else if (flags & MINER_SHARE_PACK16_COACCESS != 0 && user != address(0)) {
            // Hopefully the user/interface intended to set the Co-Access user!
            minerCoAccess[owner][account.nextMinerKey] = user;
        }

        // Will this Miner have a beneficiary to the Mining rewards?
        if (flags & MINER_SHARE_PACK16_BENEFICIARY != 0 && bene != address(0)) {
            minerBeneficiary[owner][account.nextMinerKey] = bene;
        }
    }

    /**
     * @dev Removes all Miner-related data
     * @param _decreasePopulation is set to True when it is desirable to have
     * this function call the Calendar to decrease the Miner's population.
     * @param _owner account of the Miner
     * @param _key of the Miner
     * @param miner storage data
     */
// TODO: remove the Miner Name from storage <3
    function _removeMinerStorage(
        bool _decreasePopulation,
        address _owner,
        uint256 _key,
        LibGenius.MinerStorage memory miner
    ) internal {
        // STEP 1: update the account's Miner summary information

        // Overflow not possible: `minerCount` is incremented upon creating a
        // miner, and it is only decremented when the miner ends and is deleted.
        unchecked {
            --minerAccount[_owner].minerCount;
        }
// TODO: discuss:
//
// Is there a way we can update the oldest miner key? ;(  Is there a way that we
// can keep track of the "oldest" miner?  This seems like it would be a common
// computer science algorithm...
//
// Alternatively, this may just be something that the UI does...
//            if (_key == ma.oldestMinerKey) {
//                ++ma.oldestMinerKey;
//            }

        // STEP 2: clean up all storage data and get that gas rebate!

        // Remove Beneficiary
        if (miner.share & MINER_SHARE_BENEFICIARY != 0) {
//            miner.beneficiary = minerBeneficiary[_owner][_key];
            delete minerBeneficiary[_owner][_key];
        }

        // Remove Co-Access data
        if (miner.share & MINER_SHARE_COACCESS != 0) {
            delete minerCoAccess[_owner][_key];
        }

        // Remove Reserved data.  Note that if there was an RS Premium paid out
        // to someone who Released Shares, then there will also be Reserve Data
        // whether or not the user gives permission for Reserved Data to be
        // used.
        if (miner.state & MINER_STATE_RESERVED != 0 ||
            // Reserve storage contains the Release Shares day when the Miner
            // is NOT an ERA Miner and a RS Premium has been paid.
            (miner.share & MINER_STATE_RSPREMIUM != 0 && miner.eraStart == 0)
        ) {
// TODO: discuss:
// Since Reserved Data may be used by GENFT contracts, should we report this to
// the NFT Controller?
            delete _reservedStorage[_owner][_key];
        }

// TODO: implement the removal of the credit info!!!  It has to be implemented
// somewhere...we just do not know the best spot, yet.
//        // Remove Credit data
//        if (miner.share & MINER_SHARE_CREDIT != 0) {
//        }

        // STEP 3: decrease the Miner population
// TODO: for Credit Miners, the Vault must ensure that the Miner population is
// being decremented there as well.

// TODO: CCC policy
// We can definitely avoid some CCC's here.  Look into doing this with the
// Calendar's End Miner functionality...
        if (_decreasePopulation) {
            _v2calendar.decPopulation(miner.share & MINER_SHARE_MASK_AMOUNT);
        }

        // FINALLY: Remove the Miner data!  Bye :(
        delete minerStorage[_owner][_key];
    }

// TODO: for any of these functions that are no-longer used, get rid of them!
    function _cacheBasicShare() internal view returns(BasicShare memory s) {
        BasicShareStorage memory basic = g_basicShare;
        s = BasicShare({
            amount: basic.amount,
            pending: basic.pending,
            mining: basic.mining
        });
    }

    function _saveBasicShare(BasicShare memory s) internal {
        g_basicShare = BasicShareStorage({
            amount: uint88(s.amount),
            pending: uint80(s.pending),
            mining: uint88(s.mining)
        });
    }

    function _cacheAdvShare() internal view returns(AdvShare memory s) {
        AdvShareStorage memory adv = g_share;
        s = AdvShare({
            amount: adv.amount,
            pending: adv.pending,
            rate: adv.rate
        });
    }

// TODO: note that this has NOT BEEN USED YET.  So we will delete it if it does not get used by end of project.
    function _saveAdvShare(AdvShare memory s) internal {
        g_share = AdvShareStorage({
            amount: uint96(s.amount),
            pending: uint96(s.pending),
            rate: uint64(s.rate)
        });
    }

    /**
     * @dev Initiates a new genius miner
     * @param _owner the owner of this miner
     * @param _genius amount of GENI allocated to this miner
     * @param _promiseDays amount of time pledged to mine
     * @param _minerKey the next Miner Key that is available
     * @param _flags initial State and Share flags; share flags are bits[15, 8]
     */
// TODO: the initial "miner state" will be packed, getting rid of bools
//        bool _miningPolicy,
// TODO: gunna need to add these parameters...
//        uint8 state (flags)
//        uint8 share (flags)
// TODO: these will be done in the external New Genius functionality.  A Separate internal function
// should be made for contract functionality that needs to set the txAccess and the Beneficiary.
//
// Yea, this stuff should be done NOT within this internal function:
//
//        address txAccess (the person who has extra access, depending on the flags...)
//        address beneficiary (maybe this should be done OUTSIDE of _newGeniusMiner...)
    function _newGeniusMiner(
        address _owner,
        uint256 _minerKey,
        uint256 _genius,
        uint256 _promiseDays,
        // state flags = bits[7, 0], share flags = bits[15, 8]
        // Note: the flag to Mint a Genius NFT is embedded in bit 8 of flags
// TODO: why wouldn't we set this as uint8 ?  is it because it'll be packed at 1 slot anyways?
        uint256 _flags
    ) internal returns(uint88 rewardShares) {
        // STEP 1: validate all Miner creation parameters
        if (_promiseDays > 4444 || _promiseDays == 0) {
            revert EPromiseDays();
        }

// TODO: review the status of all flags and implement every flag combination
// that a new miner is *not* allowed to begin with.

        // Check that the flags are valid for initializing a miner.  Miners may
        // not start with the following flags:
        //  - Exodus must be false
        //  - LEM Claim must be false
        //  - Auction must be false
        //  - Shares Released must be false
        //
        // The SHARE flag constants begin at bits[87-79].  The constants will
        // need to be shifted so they properly align with _flags bit positions
        // bits[15-8].
        //
        // TODO: discuss
        // It's ok for ERA to be 1.  Sure, ERA Mining did not start,
        // however, this flag being set can show everyone this miner's early
        // intent to do ERA Mining.
        if (_flags & MINER_STATE_EXODUS != 0 ||
            _flags & MINER_STATE_RSPREMIUM != 0 ||
            _flags & MINER_STATE_AUCTION != 0 ||
            _flags & MINER_SHARE_PACK16_RELEASED != 0
        ) {
            revert EInvalidMinerFlags();
        }

        // If an advanced miner was set for less than 90 promise days...
        if (_flags & MINER_SHARE_PACK16_POLICY != 0 && _promiseDays < 90) {
            revert EPromiseDays();
        }

        // Although Miners may be created with zero shares, they are not
        // permitted to be created without Genius.
        if (_genius == 0) {
            revert EInvalidGeniusMiner();
        }
        // NOTE: ERC1618 handles the maximum amount of Miner Genius allowed

// SHEIT!  We do need the mintNft thing

// TODO: pass the Miner's contract stuff here... like the 'shares'
// (this will be better CCC management!)
// TODO: program miningCalculations so that setting 0 will do all available days.
// ...also, update this so that the CCC only does (if possible) 1 call to Genius.
// meaning that we should've done the call earlier, right? :D <3
//        _v2genius.miningCalculations(1, 10, false);
//        _v2calendar.miningCalculations

// TODO:
// CCC opportunity: do we simply store the share data into the Calendar?  This
// may lower the number of CCCs...

        // STEP 2A: Grant the account owner new Genius Shares.  If this is a
        // Basic Miner, we must make sure the total amount of (basic) shares
        // does not go over the system limit.

// ...which returns the "effective" Genius :D
//        AdvShare memory globalShares = _cacheAdvShare();

        unchecked {
// TODO: !!!  Here's a precision issue.  Need to multiply the effective Genius
// Reward Shares UP before dividing by the Initial Share Rate.  This is an
// important lesson to learn for all Genius calculations.
//
// After "multiplying up", we must guarantee that the numbers will not overflow!
// Before all "unchecked" scopes, we should explain why it's not possible and
// show the math.
//
// TODO: whenever dividing to scale down a number, we should consider to
// "multiply" that value upwards before dividing by the precision number.  This
// will guarantee us a more accurate result instead of many extra zeros.

            // Overflow not possible:
            // max value = (2^64 - 1) * 10^18 (max 129.795 bits) / share rate
            rewardShares = uint88(
                calculateEffectiveGenius(_genius, _promiseDays)
                    * SHARE_PRECISION
// TODO: gas optimization: reading g_share.rate will be ~2100 gas; however, we
// do need to read this slot anyways for the share information... but we only
// need the share information if we will summarize a day :|  We have options to
// what type of data we will load, logically.  For example,
//
//  1. load the Genius Calendar information -- this tells us if we need to even
//      read all share information from Miner's storage.
//  2. Well, we have to call the Genius Calendar twice to have this info...
//  3. We need to call the Genius Calendar to get the premium level.  So we must
//      load the Genius Calendar information anyways.
                    / g_share.rate
            );
        } // end unchecked

        // STEP 3: Modify (and collect) external contract states
        //  - Genius days must move forward if prior calculations aren't done
        //  - The Miner population must be increased

/*******************************************************************************
*
* CCC Strategy: since we have to call the Calendar anyways, use this as an
* opportunity to pass all necessary information to the Calendar and retrieve,
* in return, the premium level to use for the Miner.
*
*******************************************************************************/

// TODO: gas optimization: do we need to load all of this?  For example
// TODO: gas optimization: accessing g_share.rate will cost 100 gas since the
// read from storage will be a "warm read" instead of a cold read.
        LibGenius.ShareSummary memory ss = shareSummary();
// TODO: gas optimization:
// pass to the calendar the mining/entire supply (both uint88)
// This will save us 1 CCC :)
        CalendarResults memory results = _v2calendar.newMiner(
            _owner,
            rewardShares,
            ss,
            _flags & MINER_SHARE_PACK16_MINT_NFT != 0
        );
// TODO: we could always have da miner like, earn extra GENI principal from summarizing the days this way? ;x
// That locks that shiz up longer ;)

// TODO V2: do not call contract unless absolutely necessary.  Is it better to
// read the last summarized day to check if this must be called?  Or is it more
// expensive to just call this function?

// TODO V2: shouldn't the miner population information remain in the Miners
// contract?  This saves gas when creating miners and NEM-ing.  The premium
// contract, however, will need this information passed to it (or it will have
// to do a cross-contract call) to get information to properly calculate the
// miner's weight and such.
        //_v2premium.incMinerPopulation(_genius);

// TODO: wrap this into the first Calendar CCC
//        _incMinerPopulation(_genius, rewardShares);
//        _v2calendar.incMinerPopulation(rewardShares);

        // STEP 4: update contract state data to reflect the new miner
        // Note that if any periods were summarized, then the Share Rate will
        // need to be increased.
// TODO: if numPeriods == 0, then let's slip in here a way to emit AR_CALENDAR_SUMMARY
        if (results.numPeriods != 0) {
            // If periods were summarized, then we must update
            // ^-- if new days were summarized, then we need to run...
            _updateShares(results.shareRateInc);
        }

// TODO: gas optimization
// Is it better to == 0 and handle basic miners first?
// MOST USERS WILL SELECT ADVANCED MINERS.
        if (_flags & MINER_SHARE_PACK16_POLICY != 0) {
            // This miner uses the Advanced Mining policy
            unchecked {
                // pending = 96 bit
                g_share.pending += uint96(rewardShares);
            }
        }
        else {
// TODO: check if we are even saving gas by using the cached structure
// (use the gas policy sheet for Miner Struct)
            BasicShare memory bs = _cacheBasicShare();
            unchecked {
                // Enforce limitation on the number of Basic Shares allowed
                // within the Genius economy.
                if (MAX_TOTAL_BASIC_SHARES <
                    bs.mining + bs.pending + rewardShares)
                {
                    // communicate how many shares over the limit this was...
                    revert EOverBasicSharesLimit(
                        bs.mining + bs.pending + rewardShares
                        - MAX_TOTAL_BASIC_SHARES
                    );
                }

                bs.pending += uint88(rewardShares);
                bs.mining += _genius;
            }
            _saveBasicShare(bs);
        }

// EXTRA ITEMS TO SET WITH MINERS V2:
//  --> State: Allow Reserve?
//  --> State: Non-Transferable?
//  --> State: RU Access?
//  --> State: Guaranteed?
//  --> Share: Beneficiary?
//  --> Share: CO Access?
//  --> Share: Credit?
//  --> Share: Policy?

// THESE ITEMS HAVE BEEN DEPRECATED (OR ARE NOT SET) WHEN CREATING A MINER:
//  --> LEM Claim Day
//  --> Debt Issue Rate
//  --> Ended
//  --> Non-Transferable

        // FINALLY: Create the new Mining record
        unchecked {
        minerStorage[_owner][_minerKey] = LibGenius.MinerStorage({
            state: uint8(_flags),
            genius: uint64(_genius),
            promiseDays: uint16(_promiseDays),
            share: uint88(uint8(_flags >> 8) << 80 | rewardShares),
            startDay: uint24(currentGeniusDay() + 1),
            eraStart: 0,
// TODO: since we are already calling the _v2calendar, have that function return the premiumLevel ;)
// This abides by our CCC policy to have as little CCC's as possible.
            premiumStart: results.premiumLevel
        });
        } // end unchecked

// TODO: Emit an ActiveReward for this Miner key? ;x
    }

// TODO: refactor and re-plan Exodus :(

//    /**
//     * @dev A Bonus Miner that users receive for migrating :D  They only receive
//     * the bonus once.  People with the special GENFT receive it twice =X
//     * ...and the 2nd one is for 2 years (instead of 1 year).
//     */
//// TODO: implement!  Instead of Hexodus, this will be an internal way to mint shiz...
//    function _exodusMinerBonus(address owner, uint256 bonus) internal {
//        // STEP 1: ensure all days are caught up
//// TODO: find a way to avoid another cross-contract-call
//        _v2calendar.localSummarizeGeniusDay(0, msg.sender, false);
//
//// TODO: IMPLEMENT!
////        Miner memory miner = Miner({
////            rsPremiumDay: 0,
////            policy: true,
////            principal: uint64(bonus),
////            promiseDays: 365,
////            startDay: uint16(currentGeniusDay() + 1),
////// TODO: get this value without another CCC.
////            penaltyDelta: uint96(0), // TODO: replace with calendar's equivalent of: _v2premium.counter()),
////            rewardShares: uint88(_calculateRewardShares(bonus, 365)),
////            debtIssueRate: 0,
////            auctioned: false,
////            exodus: false,
////            ended: 0,
////            nonTransferable: false
////        });
////        _minerStore[msg.sender].push(miner);
//
//// TODO: Shares will be stored in the Miners contract.  it should be that way :)
//// TODO: implement new storage!
////        _v2calendar.incAdvSharesNext(_calculateRewardShares(bonus, 365));
//
//// TODO: locking is now done with the erc <3
////        _v2genius.incAdvLockedSupply(bonus);
////        _v2genius.mintLock(bonus);
//        _v2genius.mintMining(bonus);
//
//// TODO: Miner Population MIGHT be better to store in the miners contract...
//// TODO: implement increase of population with the Calendar contract
////        _v2premium.incMinerPopulation(bonus);
//
//// TODO: SINCE THIS IS NOT A BASIC MINER, we will not increase the basic mining supply.
//// With other "new miner" functionality, we'll need to increase the basic mining supply
//// so that any 'view' can determine how much supply is locked for basic and advanced miners
//// YAY! since accounting can be "packed" for just 1 read/write, we can store all of this
//// here without CCCs <3
////        basicLocked += bonus;
//
//// TODO: log that they got da bonus!  Let that mawfawkuh know they got the bonus
////        emit MintHexodusMiner(msg.sender);//, miner);
//    }

    /**
     * @notice Miner Account cache information
     */
// TODO: Consider removing these...they're expensive and are bloating up the contract to its upper
// deployment size limit!
    function _cacheMinerAccount(address owner) internal view returns(LibGenius.MinerAccount memory account) {
        MinerAccountStorage memory mas = minerAccount[owner];
        account = LibGenius.MinerAccount({
            registeredUser: mas.registeredUser,
            nextMinerKey: mas.nextMinerKey,
            oldestMinerKey: mas.oldestMinerKey,
            minerCount: mas.minerCount,
            unused: mas.unused
        });
    }

// TODO: remove all of these save / cache / etc functions.
// We are no-longer using the bloated "cached" Miner data, *and* we need remove for more
// Sub-account things.  Sub-Account stuff should be in another contract that Miners inherits!!!
// Furthermore, to save more contract space, the Core.sol should be trimmer ;x
// ...and PHI doesn't need to be in there...

    function _saveMinerAccount(address owner, LibGenius.MinerAccount memory account)
        internal
    {
        if (account.nextMinerKey == MAX_MINER_KEY) {
            // Eek!  This account is not permitted to add any more miners.
            // Dayum, they created >16.7 million Miners???
            revert EInvalidMinerKey();
        }

        minerAccount[owner] = MinerAccountStorage({
            registeredUser: account.registeredUser,
            nextMinerKey: uint24(account.nextMinerKey),
            oldestMinerKey: uint24(account.oldestMinerKey),
            minerCount: uint24(account.minerCount),
            unused: uint24(account.unused)
        });
    }

    function _packState(LibGenius.MinerState memory state) private pure returns(uint8 packed) {
// TODO: there's gotta be a better way to encode / implement this... any ideas?
// TODO: yup, there's a better way!  but for now, program what works.  Refactor later.
        if (state.era) {
            packed |= MINER_STATE_ERA;
        }
        if (state.exodus) {
            packed |= MINER_STATE_EXODUS;
        }
        if (state.allowReserved) {
            packed |= MINER_STATE_RESERVED;
        }
        if (state.lemClaimed) {
            packed |= MINER_STATE_RSPREMIUM;
        }
        if (state.nonTransferable) {
            packed |= MINER_STATE_NOTX;
        }
        if (state.ruAccess) {
            packed |= MINER_STATE_RUACCESS;
        }
        if (state.auction) {
            packed |= MINER_STATE_AUCTION;
        }
        if (state.guaranteed || state.era) {
            packed |= MINER_STATE_GUARANTEED;
        }
    }

    function _packShare(LibGenius.MinerShare memory s) private pure returns(uint88 packed) {
        // bits 0-82 is share.amount
        // bit 83 is share.beneficiary
        // bit 84 is share.coAccess
        // bit 85 is share.released
        // bit 86 is share.credit
        // bit 87 is share.policy

        // Compress the Share amount to the first 82 bits
        //                              0x1         2         3         4         5         6         1234
        //                              0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
        //                                1234         6         5         4         3         2         1
//        packed |= uint88(s.amount & 0x00000000000000000000000000000000000000000003ffffffffffffffffffff);
        packed |= uint88(s.amount & MINER_SHARE_MASK_AMOUNT);

// TODO: does solidity calculate these large numbers in byte code?  or does solidity always do the calculations when
// this function runs?  if the latter, then it's better to simply use a constant, right?
        if (s.beneficiary) {
            packed |= MINER_SHARE_BENEFICIARY;
        }
        if (s.coAccess) {
            packed |= MINER_SHARE_COACCESS;
        }
        if (s.released) {
            packed |= MINER_SHARE_RELEASED;
        }
        if (s.credit) {
            packed |= MINER_SHARE_CREDIT;
        }
        if (s.policy) {
            packed |= MINER_SHARE_POLICY;
        }
    }

    /**
     * @dev Unpacks only the "share flags" from the LibGenius.MinerStorage `share`.
     */
    function _unpackShareFlags(uint256 s) internal pure returns(uint8 shareFlags) {
        shareFlags = uint8(s >> 80);
    }

    /**
     * @dev Unpacks only the `amount` from the LibGenius.MinerStorage `s`.
     */
    function _unpackShareAmount(uint256 s) internal pure returns(uint88 amount) {
        amount = uint88(s & MINER_SHARE_MASK_FLAGS);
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
}
