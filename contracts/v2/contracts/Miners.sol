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

error EOverLegacyMaximum();
error ENeedBasicShares();
error EInvalidExodusContract();
//error EInvalidBenevolenceContract();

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
uint256 constant LGENI_GENI_DIFF_PRECISION = 1000000000;
// 10 ** 18
//    uint256 internal constant SHARE_PRECISION = 1000000000000000000;

// 4.444 Million LGENI (10^18 precision)
uint256 constant MINER_MAX_LEGACY = 4444000000000000000000000;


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
        _v2auctions = IAuctionsAccess(GENIUS_CONTRACT_AUCTIONS);
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);
        _v2trust = ITrustManagerAccess(GENIUS_CONTRACT_TRUST);

        // Migration Genius v1 contract state
        g_share.rate = uint64(ICalendarV1(V1_GENIUS_CONTRACT_CALENDAR).shareRate());
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
    IAuctionsAccess internal immutable _v2auctions;
    ICalendarAccess internal immutable _v2calendar;
    IVaultAccess internal immutable _v2vault;
    ITrustManagerAccess internal immutable _v2trust;
//    IGiftPublic internal immutable _v2gift;

    /***************************************************************************
     *
     * Event Logging
     *
     *
     **************************************************************************/


    // V2 Genius
    event MiningTransfer(
        address indexed powner,
        uint24 minerKey,
        address indexed newOwner,
        uint24 newMinerKey
    );
    event MinerNew(
        address indexed powner,
        uint24 minerKey,
        uint24 startDay,
        uint16 promiseDays,
        uint64 genius,
        uint8 shareFlags,
        uint88 shares
    );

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
    struct MinerReservedStorage {
        uint24 rsPremiumDay;
        // Can be set only during Miner creation
        uint160 creation;
        // Can only be set *after* Miner creation
        uint72 reserved;
    }


    /***************************************************************************
     *
     *
     * Memory Data Structures
     *
     *
     **************************************************************************/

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

    LibGenius.AdvShareStorage public g_share;
    LibGenius.BasicShareStorage public g_basicShare;

    mapping(address => mapping(uint256 => LibGenius.MinerStorage))
        public minerStorage;

    mapping(address => mapping(uint256 => bytes32)) public minerComment;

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
     * @dev Offers a Miner to be Auctioned
     */
    function auctionOfferMiner(
        PackedAuctionOfferMiner calldata param
    ) external returns(uint256 firstBid) {
        if (
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_COLLATERAL_AUCTIONS
        ) {
            revert EUnauthorized();
        }

        // STEP 1: verify that this Miner may be offered for auction
        LibGenius.MinerStorage memory miner
            = minerStorage[param.owner][param.key];

        if (500 > _v2calendar.shareWeight(miner.share & MINER_SHARE_MASK_AMOUNT)) {
            revert ENotEnoughWeight();
        }

        // STEP 2: if there is a Trustee, then we need to ask that Trustee for
        // permission to Auction this Miner!  Their permission is only valid for
        // 24 hours.
        if (miner.state & MINER_STATE_RUACCESS > 0) {
            LibGenius.MinerOwnershipStorage memory ownership
                = _v2trust.minerOwnership(param.owner);
            if (ownership.trust.status == MINER_TRUSTEE_ACCEPTED &&
                block.timestamp > param.permitExpiration)
            {
                // The user is not allowed to auction this Miner until
                // they are given permission :(
                revert EMinerNotPermitted();
            }
        }

        if (miner.share & MINER_SHARE_COACCESS > 0) {
            LibGenius.TrustStorage memory trust
                = _v2trust.minerTrust(param.owner, param.key);
            if (trust.status == MINER_TRUSTEE_ACCEPTED &&
                block.timestamp > param.permitExpiration)
            {
                // The user is not allowed to auction this Miner until
                // they are given permission :(
                revert EMinerNotPermitted();
            }
        }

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
            miner.state & COMBO_STATE_WAIT_TRUST_AUCTION_GUARANTEED > 0 ||
//            miner.state & MINER_STATE_WAIT_TRUST != 0 ||
//            miner.state & MINER_STATE_AUCTION != 0 ||
//            miner.state & MINER_STATE_GUARANTEED != 0 ||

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

        // STEP 3: update the Miner's data to signal an auction is offered
        minerStorage[param.owner][param.key].state |= MINER_STATE_AUCTION;

        // STEP 4: all the contract needs to know is the amount of Genius to use
        // as the first bid.  A Collateral Auction should convert the Genius to
        // the approximate collateral amount on the first bid, and if the amount
        // cannot be determined, than allow the suggestion from the bidder.
        if (param.token == GENIUS_CONTRACT_TOKEN) {
            // Overflow is not possible since the maximum Miner Genius is 4.444
            // Billion GENI.
            // | 1 to force minimum of 1
            firstBid = (miner.genius * PHI_NPOW_5 / PHI_PRECISION) | 1;
        }
        else {
            // Collateral Auctions - this will revert if the auction is not
            // accepted by the Vault.
            // | 1 to force minimum of 1
            firstBid = miner.genius
                * _v2vault.minerCollateralAuction(param.token)
                * PHI_NPOW_5
                / PHI_PRECISION;
            firstBid |= 1;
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

// Auction flag.  (All other flags in the `state` are preserved.)
        // NOTE: This does not set the flag to zero; rather, it negatives that
        // flag.  This assumes that the Auctions contract knows what it's doing.
        minerStorage[_owner][_key].state ^= MINER_STATE_AUCTION;
    }

    function auctionMiningTransfer(address owner, uint256 key, address receiver)
        external returns(uint24 nextMinerKey)
    {
        if (
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_COLLATERAL_AUCTIONS
        ) {
            revert EUnauthorized();
        }

        LibGenius.MinerStorage memory miner = minerStorage[owner][key];
        // clear the auction flag
        miner.state &= ~MINER_STATE_AUCTION;
//        uint256 nextMinerKey = minerAccount[receiver].nextMinerKey;

        // STEP X: update Miner Account

//        uint256 nextMinerKey;
        nextMinerKey = _v2trust.auctionMiningTransfer(
            LibGenius.MinerOwnerKey({
                owner: owner,
                key: uint24(key),
                reserved: uint72(miner.share >> 72)
//                reserved: _receiverShare >> 56 | miner.share >> 72
            }),
            receiver
        );

        // STEP 1: First, copy the Miner's "extra" information to the control of
        // the new owner.  Also, clear up data to grab those gas rebates.
        //
        // - Reserved Data
        // - Collateral Vault Credit
        // - Shares Beneficiary
        // - Shares Co-Access

        if (miner.state & MINER_STATE_EXTRA_DATA != 0) {
            _reservedStorage[receiver][nextMinerKey]
                = _reservedStorage[owner][key];
            delete _reservedStorage[owner][key];
        }

        if (miner.share & MINER_SHARE_CREDIT != 0) {
            _v2vault.minerTransferCredit(receiver, nextMinerKey, owner, key);
        }


        // FINALLY: delete the owner's miner using local (internal) function:)
        minerStorage[receiver][nextMinerKey] = miner;
        delete minerStorage[owner][key];

        // Return to the Auction contract, which will emit the log :)
    }


    /**
     * @dev GENFT Ability to extend the length of a Miner's promise.  Note that
     * the end user will not be allowed to extend their Miner's promise if their
     * shares were released ;(
     * @param param is the Ability parameters
     */
    function extendMiner(
        LibGenius.PackedAbilityExtendMiner calldata param
    ) external genftAbility returns(
        LibGenius.MinerStorage memory miner,
        uint256 originalPromise
    ) {
        // STEP 1: load the miner
        miner = minerStorage[param.owner][param.key];
        originalPromise = miner.promiseDays;

        // STEP 2: alter the necessary miner data :)
        minerStorage[param.owner][param.key].promiseDays = param.newDays;
    }
    /**
     * @dev Cancel Miner (if user made a mistake) -- requires burning 2 GENFTs
     * @param packed Miner owner and key
     * @return m is the Miner Storage structure
     */
    function cancelMiner(LibGenius.MinerOwnerKey calldata packed)
        external genftAbility returns(LibGenius.MinerStorage memory m)
    {
        // STEP 1: load the pertinent data from the Miner's storage.
        m = minerStorage[packed.owner][packed.key];

        // STEP 2: delete the miner -- call a function to delete the Miner.
        _removeMinerStorage(true, packed.owner, packed.key, m);
    }


    /**
     * @dev Upgrades a Basic Miner to an Advanced Miner
     * @param packed Miner owner and key
     * @return m is the Miner Storage struct
     */
    function upgradeToAdvanced(
        LibGenius.MinerOwnerKey calldata packed
    ) external genftAbility returns(LibGenius.MinerStorage memory m) {

        // STEP 1: load the pertinent data from the Miner's storage.
        m = minerStorage[packed.owner][packed.key];

        // If the policy is NOT Basic Mining, then we may as well stop here.
        if (m.share & MINER_SHARE_POLICY != 0) {
            revert ENeedBasicShares();
        }

        // STEP 2: update miner's policy to Advanced and ensure that the minimum
        // Promise Days are set.
        m.share |= MINER_SHARE_POLICY;
        if (m.promiseDays < 90) {
            m.promiseDays = 90;
        }
        minerStorage[packed.owner][packed.key] = m;

        // STEP 3: adjust accounting accordingly!
        uint256 shareAmount = m.share & MINER_SHARE_MASK_AMOUNT;
        unchecked {
            LibGenius.BasicShareStorage memory bs = g_basicShare;

            // No need to incredment the amount of Advanced Miner Genius that is
            // locked up because we derive it by subtracting the value of the
            // Basic Miner Genius that's locked.
            bs.mining -= m.genius;
            bs.pending -= uint80(shareAmount);
            g_basicShare = bs;
            // Increase the system's newest Advanced Shares by the share amount
            g_share.pending += uint96(shareAmount);
        }
    }

    /**
     * @notice sets the Miner's comment
     * @param packed Miner owner and key
     * @param comment can be null to "erase" the comment
     */
    function setComment(
        LibGenius.MinerOwnerKey calldata packed,
        bytes32 comment
    ) external genftAbility {
        LibGenius.MinerStorage memory miner
            = minerStorage[packed.owner][packed.key];

        // STEP 1: ensure that this Miner is operational
        if (miner.promiseDays == 0) {
            revert EInvalidGeniusMiner();
        }

        // STEP 2: turn on the 'comment' flag if it is already off
        if (miner.state & MINER_STATE_COMMENT == 0) {
            miner.state |= MINER_STATE_COMMENT;
            minerStorage[packed.owner][packed.key] = miner;
        }

        minerComment[packed.owner][packed.key] = comment;
    }

    /**
     * @dev Sets the Miner's Guaranteed state flag, which means that the miner
     * is guaranteed to...
     *      1. Not end until all promise days are served
     *      2. Remain under the same, original owner (never transferred)
     *      3. NOT BE CANCELED
     * @param param with the Miner's owner and key
     * @return miner storage data
     */
    function setGuaranteed(LibGenius.MinerOwnerKey calldata param)
        external genftAbility returns(LibGenius.MinerStorage memory miner)
    {
        // STEP 1: alter miner's Guaranteed flag
        miner = minerStorage[param.owner][param.key];
        miner.state |= MINER_STATE_GUARANTEED;
        minerStorage[param.owner][param.key] = miner;

        // Done!  The NFT Controller will perform all logic
    }

    /**
     * @notice Sets the Miner Trustee information for a Miner with state flag
     * WAIT_TRUST enabled.
     * @param param holds the Miner's Trustee information
     */
    function setMinerTrustee(LibGenius.PackedAbilitySetTrust calldata param)
        internal genftAbility
    {
        LibGenius.MinerStorage memory miner
            = minerStorage[param.owner][param.key];

        // STEP 1: only Miners with WAIT_TRUST are allowed
        if (miner.state & MINER_STATE_WAIT_TRUST == 0) {
            revert EMinerNotEligible();
        }

        // Remove the WAIT_TRUST flag
        miner.state ^= MINER_STATE_WAIT_TRUST;

        // Set all necessary flags
//        if (param.ruAccess > 0) {
//            miner.state |= MINER_STATE_RUACCESS;
//        }
//        if (param.trustee != address(0)) {
//            miner.share |= MINER_SHARE_COACCESS;
//        }
//        if (param.beneficiary != address(0)) {
//            miner.share |= MINER_SHARE_BENEFICIARY;
//        }

        // STEP 2: set all of the Trustees' information
        _v2trust.setTrustees(miner, param);

        // FINALLY: update the Miner ('s flags)
        minerStorage[param.owner][param.key] = miner;
    }

// Contract Byte Size Savings -- New Policies for "emergency byte size reduction"
//
//      (1) Do not allow external views to be in the contract -- this can go into a UI helper contract.
//      (2) Combine external functions to be an "updateXXXXX" function, where the UI can dictate how
//          things are updated.  Of course, the app developer must know how to properly "update", so this
//          can be done with the UI having special functionality like "setGuaranteed", but the Contract
//          call is "updateMinerFlag(owner, key, FLAG_PACK16_NAME).

    /***************************************************************************
     *
     *
     * GENIUS MINING
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev Initiates a new Genius Miner
     * @param params are packed into the LibGenius.PackedNewGeniusMiner struct
     * @param meta is extra information on the owner, Genius Credit, etc.
     * @return minerKey is the new Miner Key used for this miner.
     */
    function newGeniusMiner(
        LibGenius.PackedNewGeniusMiner calldata params,
        LibGenius.PackedNewGeniusMinerMeta memory meta,
        bytes32 comment
    ) external nonReentrant returns(uint256 minerKey) {
        // STEP 1: Manage token accounting and token-specific requirement checks
        LibGenius.MinerStorage memory miner;
        miner.state = uint8(params.flags) & MINER_STATE_PARAM_ALLOW_CREATE_MASK;
        miner.share = params.flags & MINER_SHARE_PARAM_ALLOW_CREATE_MASK << 72;

        miner.promiseDays = params.promiseDays;
//        uint256 genius;


        // CREDIT MINER
        // Miner created by the Collateral Vault with a collateral deposit
        if (msg.sender == GENIUS_CONTRACT_VAULT) {
            // we will not override `owner` parameter when it is set by the CV
            miner.genius = uint64(meta.credit);
            miner.share |= MINER_SHARE_CREDIT;

            // Flags must be set: credit and policy (advanced)
            if (params.flags & MINER_SHARE_PACK16_POLICY == 0) {
                revert DevMustBeAdvancedCredit();
            }
            _v2genius.mintMining(miner.genius);
        }

        // Which token is used to create the Genius Miner?  Start with the next
        // most probable token: native GENI.
        else if (params.token == GENIUS_CONTRACT_TOKEN) {
            meta.owner = msg.sender;
            miner.genius = uint64(params.amount);
            _v2genius.transferFrom(meta.owner, address(this), miner.genius);
        }

        // User burns their GIFT token for actual, active IQ Shares
        else if (params.token == GENIUS_CONTRACT_GIFT_TOKEN) {
            // If this is a Basic Miner, the Developer needs to update their
            // parameters to set it as an Advanced Miner.
            if (params.flags & MINER_SHARE_PACK16_POLICY == 0) {
                revert DevMustBeAdvanced();
            }

            meta.owner = msg.sender;


            miner.genius = uint64(IGiftAccess(GENIUS_CONTRACT_GIFT_TOKEN)
                .redeem(
                    PackedGiftRedeem({
                        owner: meta.owner,
                        amount: uint96(params.amount),
                        shareRate: g_share.rate
                }))
            );

            _v2genius.mintShareToken(miner.genius);
        }

        // The Legacy Token (Genius "pre"-token)
        else if (params.token == GENIUS_CONTRACT_LEGACY) {
            if (params.amount > MINER_MAX_LEGACY) {
                revert EOverLegacyMaximum();
            }

            if (params.flags & MINER_SHARE_PACK16_POLICY == 0) {
                revert DevMustBeAdvanced();
            }
            meta.owner = msg.sender;
            // New GENI will be minted into the Mining Supply.  At this point
            // (with Genius v2 launch) the Legacy Miner burn bonus cannot be
            // greater than 16.9x the LGENI amount.
            miner.genius = uint64(
                params.amount * 169 / LGENI_GENI_DIFF_PRECISION / 10);


            IERC20(GENIUS_CONTRACT_LEGACY).transferFrom(meta.owner, address(0),
                params.amount);
            _v2genius.mintMining(miner.genius);
        }

        // The token is some other unauthorized token
        else {
            revert EInvalidGeniusMiner();
        }

        // STEP 2: Load the Miners account and manage Registered/Co-Access user
//        LibGenius.MinerOwnershipStorage memory ma
//            = _v2trust.newMiner(meta.owner);

        LibGenius.MinerOwnerKey memory newMeta;
        newMeta.owner = meta.owner;

        LibGenius.PackedAbilitySetTrust memory setTrustParams;
        setTrustParams.owner = meta.owner;

        // Set the remainder of the Trust Params if the end user wants to setup
        // a Genius Trust for this Miner.
        if (params.flags & MINER_STATE_RUACCESS > 0 ||
            params.coAccess != address(0) ||
            params.beneficiary != address(0))
        {
            setTrustParams.ruAccess
                = uint8(params.flags & MINER_STATE_RUACCESS);
            setTrustParams.autoAccept
                = params.flags & MINER_SHARE_PACK16_AUTO_TRUST;
            setTrustParams.trustee = params.coAccess;
            setTrustParams.beneficiary = params.beneficiary;
        }

        minerKey = _v2trust.newMiner(setTrustParams, miner);
        newMeta.key = uint24(minerKey);

        // STEP 3: Miner Creation
        // Finalize the reward shares accounting, trusts, ERC1618 accounting,
        // storage, etc.
        uint88 rewardShares = _newGeniusMiner(newMeta, miner);

        unchecked {
            emit MinerNew(
                meta.owner,
                newMeta.key,
                uint24(currentGeniusDay() + 1),
                params.promiseDays,
                miner.genius,
                // Note that the 3 least-significant bits MAY CONTAIN FLAGGED
                // BITS.  These have no meaning and are only part of the value
                // of the number of Reward Shares held by the Miner.  These bits
                // are not removed so to save the end user gas :)
//
// https://docs.soliditylang.org/en/latest/cheatsheet.html
                uint8(miner.share >> 80),
                rewardShares
            );
        } // end unchecked

        // STEP 4: if the Miner has a comment, store it!
        if (params.flags & MINER_STATE_COMMENT > 0 && comment != bytes32(0)) {
            minerComment[meta.owner][minerKey] = comment;
        }

        // FINALLY: give the owner a chance to mint a Genius NFT
        if (params.flags & MINER_SHARE_PACK16_MINT_NFT > 0) {

            // Default Advanced Miner parameters
            uint256 chances;
            if (params.flags & MINER_SHARE_PACK16_POLICY == 0) {
                // If this is a Basic Miner, then the token can only be the raw
                // GENI v2 token.
                chances = params.promiseDays == 4444
                    ? PHI_NPOW_2
                    : PHI_NPOW_6;
            }

            // This is an Advanced Miner.  But what kind?
            else {
                // Genius token...
                if (params.token == GENIUS_CONTRACT_TOKEN) {
                    chances = params.promiseDays == 4444
                        ? PHI_NPOW_1
                        : PHI_DIV_10;
                }

                // NOTE: if a Credit Miner is created with Genius token as the
                // collateral, than this condition will not execute--AND THIS IS
                // THE INTENDED FUNCTIONALITY!  Genius Miners that are issued by
                // Genius collateral for Genius Credit will not receive the
                // higher probability of minting a Genius NFT.

                // Credit Miner...
                else if (msg.sender == GENIUS_CONTRACT_VAULT) {
                    chances = params.promiseDays < 181
                        ? PHI_PRECISION
                        : PHI_NPOW_2;
                }

                // GIFT token...
                else if (params.token == GENIUS_CONTRACT_GIFT_TOKEN) {
                    chances = params.promiseDays == 4444
                        ? PHI_NPOW_1
                        : PHI_NPOW_3;
                }

                // Else this can only be the Legacy GENI token
                else {
                    chances = params.promiseDays == 4444
                        ? PHI_NPOW_1
                        : PHI_NPOW_3;
                }
            } // end if (basic miner) else (advanced miner)

            _v2nftController.mintNft(PackedMintNft({
                recipient: meta.owner,
                chances: uint96(chances),
                mode: MODE_SHARES,
                weight: uint88(rewardShares),
                salt: 1
            }));
        } // end if Mint NFT flagged
    }




    function releaseSharesData(LibGenius.PackedRewardsReleaseShares calldata packed)
        external returns(LibGenius.MinerStorage memory miner)
    {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }


// ===================================================================================================
// NEW CODE:

        // STEP 1: Require the caller (`activeOwner`) to have an active miner.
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
            auctionCanceled = _v2auctions.cancel(
                packed.auctionIndex, packed.owner, packed.minerKey);

//            if (packed.auctionType == AuctionType.Genius) {
//                auctionCanceled = _v2auctions.cancel(
//                    packed.auctionIndex, packed.owner, packed.minerKey);
//            }
//            // Else the Auction Type must be Collateral
//            else {
//                auctionCanceled = _v2collateralAuctions.cancel(
//                    packed.auctionIndex, packed.owner, packed.minerKey);
//            }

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
                currentShareRate = _releaseSharesAccounting(
                    miner.share & MINER_SHARE_POLICY,
                    miner.share & MINER_SHARE_MASK_AMOUNT,
                    miner.genius
                );

                // Miner data: need to turn this on for the Rewards contract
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

        // STEP 3: increase the share rate -- we need to know the new calculable
        // share rate in order to do this!
//        if (newShareRate > currentShareRate) {
//            _increaseShareRate(newSharRate, currentShareRate);
//        }

        // FINALLY: remove all of the Miner data -- we do not need this Miner
        // any more!  False is sent because the Calendar already handled
        // decreasing the Miner's population--CCC policy :)
        _removeMinerStorage(false, _owner, _key, miner);
    }

    /**
     * @dev Used with Early Rewards Access.  `caller` must be the msg.sender.
     * @param caller is the msg.sender, and therefore, the Rewards contract will
     * not set this value to address(0).
     * @param owner is the owner of the Miner
     * @param key is the Miner key identifier
     * @return miner storage data including relevant information for ERA mining
     */
    function eraData(address caller, address owner, uint256 key)
        external returns(MinerEraResults memory miner)
    {
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

        // STEP 1: grab the Miner's information
        miner.data = minerStorage[owner][key];

        // STEP 2: load any beneficiary to the Miner's Rewards
        if (miner.data.share & MINER_SHARE_BENEFICIARY != 0) {
            miner.beneficiary = _v2trust.minerBeneficiary(owner, key);
        }

        // STEP 3: is the caller (calling) account is NOT the owner of this
        // Genius Miner, we must check if it is an authorized Beneficiary of the
        // ERA Mining rewards.
        if (caller != owner && caller != miner.beneficiary) {
            revert EUnauthorized();
        }

        // Calculate and save the new `eraStart` day.  When the end user calls
        // the Rewards contract's {earlyRewardsAccess} function in the future,
        // this will be the next period that the Miner resumes collecting its
        // rewards.
        uint256 oldEraStart = miner.data.eraStart;
        unchecked {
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


    function endMiningData(address owner, uint256 minerKey)
        external returns(LibGenius.MinerEndResults memory miner)
    {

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
        if (miner.data.share & MINER_SHARE_BENEFICIARY > 0) {

            miner.beneficiary = _v2trust.minerBeneficiary(owner, minerKey);
        }

        // FINALLY: Remove the Miner's data!  False is set as a parameter
        // because this function should not handle removing the Miner from the
        // population.  Per the CCC policy, the Rewards contract will directly
        // call the Calendar, which will manage removing the Miner's shares from
        // the population.
        _removeMinerStorage(false, owner, minerKey, miner.data);
    }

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
        if (ms.promiseDays == 0) {
            revert EInvalidGeniusMiner();
        }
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
        // FINALLY: if there is a rewards beneficiary, then this is important
        // information to know!
        if (ms.state & MINER_SHARE_BENEFICIARY != 0) {
            miner.beneficiary = _v2trust.minerBeneficiary(owner, minerKey);
        }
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

        shares = LibGenius.ShareSummary({
            advanced: g_share.amount,
            advancedPending: g_share.pending,
            basic: g_basicShare.amount,
            basicPending: g_basicShare.pending,
            basicMining: g_basicShare.mining
        });
    }

//
// Ask team: put all 'pure' functions (and some views?) inside of the library
// or will this possibly make the library too big, causing all other contracts
// too be too big? :(

//    /**
//     * @notice Assigns a user who is registered to transfer ownership of an
//     * owner's Miner at any time.
//     * @param accountUser registered user for this miner
//     */
//    function accountUserRegistration(address accountUser) external {
//        if (accountUser == address(0)) {
//            revert ENullAddress();
//        }
//
//        MinerAccountStorage storage ma = minerAccount[msg.sender];
//        if (ma.registeredUser == address(0)) {
//            ma.registeredUser = accountUser;
//            emit AccountUserRegistration(msg.sender, accountUser);
//        }
//        else {
//            // The account owner is not authorized to replace the current
//            // registered user.  Only the registered user can replace them-
//            // selves as the Miner account's registered user.
//            // See: {accountUserReplace}
//            revert EUnauthorized();
//        }
//    }

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @notice Internal functionality to handle Release Shares accounting
     * @dev THIS DOES NOT ALTER GENIUS SUPPLY ACCOUNTING--Only Share Accounting!
     * @param policy is the Miner's Policy flag value
     * @param amount of shares to release
     * @param mining supply of Genius that preserved this amount of shares
     * @return csr is the current share rate
     */
    function _releaseSharesAccounting(uint256 policy, uint256 amount, uint256 mining)
        internal returns(uint64 csr)
    {
        // If Basic Mining
        if (policy == 0) {
            // Overflow not possible: these shares were only added to the Miner
            // from Miner creation, and Shares can only be removed from the
            // existing Miner once.
            unchecked {
                LibGenius.BasicShareStorage memory bs = g_basicShare;
                bs.amount -= uint88(amount);
                bs.mining -= uint88(mining);
                g_basicShare = bs;
            }

            csr = g_share.rate;
        }

        // Else: Advanced Mining
        else {
            LibGenius.AdvShareStorage memory shareData = g_share;
            csr = shareData.rate;
            // Overflow not possible: for the same reason above.
            unchecked {
                shareData.amount -= uint96(amount);
            }
            // Update the share data storage
            g_share = shareData;
        }
    }

    /**
     * @dev gas-optimized procedure to update the Shares accounting and increase
     * the rate of buying Genius Shares with GENI token.
     * @param _rateIncrease is the amount that the share rate will increase
     */
    function _updateShares(uint256 _rateIncrease) internal {
        // STEP 1A: update advanced share accounting
        LibGenius.AdvShareStorage memory shareData = g_share;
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
        LibGenius.BasicShareStorage memory basicData = g_basicShare;
        if (basicData.pending != 0) {
            unchecked {
                basicData.amount += basicData.pending;
            }
            basicData.amount = 0;
            // Save the BASIC data to storage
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

//    /**
//     * @dev Setup the Miner's shared account access for new Miners.  This should
//     * only be called while creating a new Genius Miner.
//     * @param flags is the Miner's State and Share flags packed into 16 bits
//     * @param user is the account address that will have co-access, whether it
//     * is a new (and only) Registered User or a per-miner user with access to
//     * take control of the Miner.
//     * @param bene is short for the Beneficiary of the Miner's rewards
//     */


    /**
     * @dev Removes all Miner-related data
     * @param _decreasePopulation is set to True when it is desirable to have
     * this function call the Calendar to decrease the Miner's population.
     * @param _owner account of the Miner
     * @param _key of the Miner
     * @param miner storage data
     */
    function _removeMinerStorage(
        bool _decreasePopulation,
        address _owner,
        uint256 _key,
        LibGenius.MinerStorage memory miner
    ) internal {
        // STEP 1: update the account's Miner count and get much rebate
        _v2trust.removeMiner(LibGenius.MinerOwnerKey({
            owner: _owner,
            key: uint24(_key),
            reserved: uint72(miner.share >> 72)
        }));

        // STEP 2: clean up all storage data and get that gas rebate!

// Shouldn't extra data be something where:
// mapped by app?  probably a bad idea...
//
// 1 - public info that the user can change at their own will at any time
// 2 - info that all GENFT apps/editions can read
// 3 - saved into the NFT Controller? :)
// 4 - cannot we do more with the actual _reservedStorage? :\  that should be
//      different than the extra data...

        // Remove Reserved data.  Note that if there was an RS Premium paid out
        // to someone who Released Shares, then there will also be Reserve Data
        // whether or not the user gives permission for Reserved Data to be
        // used.
        if (miner.state & MINER_STATE_EXTRA_DATA != 0 ||
            // Reserve storage contains the Release Shares day when the Miner
            // is NOT an ERA Miner and a RS Premium has been paid.
            (miner.state & MINER_STATE_RSPREMIUM != 0 && miner.eraStart == 0)
        ) {
            delete _reservedStorage[_owner][_key];
        }

        if (_decreasePopulation) {
            _v2calendar.decPopulation(miner.share & MINER_SHARE_MASK_AMOUNT);
        }

        // FINALLY: Remove the Miner data!  Bye :(
        delete minerStorage[_owner][_key];
    }

    /**
     * @dev Initiates a new genius miner
     * @param params of the MinerOwnerKey: `reserved` is used to communicate
     * the `flags` data structure property parameter of {newGeniusMiner}.
     * @param miner is the LibGenius.MinerStorage structure that we are building
     * within this function and will eventually send to storage.
     */
    function _newGeniusMiner(
        LibGenius.MinerOwnerKey memory params,
        LibGenius.MinerStorage memory miner
//        uint256 _genius,
//        uint256 _promiseDays,
//        // state flags = bits[7, 0], share flags = bits[15, 8]
//        // Note: the flag to Mint a Genius NFT is embedded in bit 8 of flags
//        uint256 _flags
    ) internal returns(uint88 rewardShares) {
        // STEP 1: validate all Miner creation parameters
        if (miner.promiseDays > 4444 || miner.promiseDays == 0) {
            revert EPromiseDays();
        }


        // If an advanced miner was set for less than 90 promise days...
        if (miner.promiseDays < 90 &&
            miner.share & MINER_SHARE_POLICY > 0)
        {
            revert EPromiseDays();
        }

        // Although Miners may be created with zero shares, they are not
        // permitted to be created without Genius.
        if (miner.genius == 0) {
            revert EInvalidGeniusMiner();
        }
        // NOTE: ERC1618 handles the maximum amount of Miner Genius allowed



        unchecked {

            // Overflow not possible:
            // max value = (2^64 - 1) * 10^18 (max 129.795 bits) / share rate
            rewardShares = uint88(
                calculateEffectiveGenius(miner.genius, miner.promiseDays)
                    * SHARE_PRECISION
                    / g_share.rate
            );

            // Pack the shares into the Miner data
            miner.share |= rewardShares;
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
        LibGenius.ShareSummary memory ss = shareSummary();
        CalendarResults memory results = _v2calendar.newMiner(
            params.owner,
            rewardShares,
            ss,
            params.reserved & MINER_SHARE_PACK16_MINT_NFT > 0
        );
        if (results.numPeriods > 0) {
            // If periods were summarized, then we must update
            // ^-- if new days were summarized, then we need to run...
            _updateShares(results.shareRateInc);
        }
        if (miner.share & MINER_SHARE_POLICY == 0) {
            LibGenius.BasicShareStorage memory bs = g_basicShare;
            unchecked {
                // Enforce limitation on the number of Basic Shares allowed
                // within the Genius economy.
                if (MAX_BASIC_SHARES <
                    bs.mining + bs.pending + rewardShares)
                {
                    // communicate how many shares over the limit this was...
                    revert EMaxBasicShares();
                }

                if (MAX_BASIC_SHARES_PENDING < bs.pending + rewardShares) {
                    revert EMaxBasicSharesPending();
                }

                if (MAX_BASIC_MINING < bs.mining + miner.genius) {
                    revert EMaxBasicMining();
                }

                bs.pending += uint80(rewardShares);
                bs.mining += uint88(miner.genius);
            }
            g_basicShare = bs;
        }
        else {
            // This miner uses the Advanced Mining policy
            unchecked {
                // pending = 96 bit
                g_share.pending += uint96(rewardShares);
            }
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
        miner.startDay = uint24(currentGeniusDay() + 1);
        miner.premiumStart = results.premiumLevel;
        minerStorage[params.owner][params.key] = miner;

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
