// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "./Core.sol";
import "./helpers/Console.sol";

/*******************************************************************************
 *
 * Auctions
 *
 * A means for Auctioning Genius Miners for Genius.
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

contract Auctions is GeniusCore {

    constructor() {
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);

        // NOTE: the first auction is prohibited for use!  It is only added to
        // save end users gas when offering a miner to auction.
        MinerAuctionStorage memory prohibitedAuction;
        prohibitedAuction.owner = msg.sender;
        auctionStorage.push(prohibitedAuction);
    }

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
    ICalendarAccess internal immutable _v2calendar;
//    IVaultAccess internal immutable _v2vault;

    /***************************************************************************
     *
     *
     * Event Logging
     *
     *
     **************************************************************************/

    event MinerAuctionOffered(
        address powner,
        uint24 minerKey
    );

    event MinerAuctionCancel(
        address owner,
        uint24 minerKey
    );

    event AuctionFirstBid(
// TODO: do we really need to index this?  any why?
        address indexed owner,
        uint24 minerKey,
// TODO: do we really need to index this?  any why?
        address indexed bidder,
        uint80 amount,                                  // TODO: UPDATE PUBLIC DOC
        uint40 expiration
    );

    event AuctionBid(
// TODO: do we really need to index this?  any why?
        address indexed owner,
        uint24 minerKey,
// TODO: maybe we do care about the prior Bidder?  can show auctions that
// someone was a part of...
        address indexed priorBidder,
        address bidder,
// TODO: discuss: isn't it possible for the amount to be 81 or 82 bits? ;x
// probably not...  These auctions should probably not be auctioned xD
        uint80 amount,                                  // TODO: UPDATE PUBLIC DOC
        uint40 newExpiration
    );

// TODO: this may make more sense to be in the Miners contract
    event MiningAuctionTransfer(
// TODO: do we really need to index this?  any why?
        address indexed powner,
        uint24 minerKey,
// TODO: do we really need to index this?  any why?
        address indexed newOwner,
        uint24 newMinerKey,
        uint80 winningBid,
        uint80 pownerTokens,
        uint80 extraRevenue
    );

    event AuctionPermitRequested(
        address indexed powner,
        uint24 key
    );

    event AuctionPermitGranted(
        address indexed powner,
        address trustee,
        uint24 key
    );

    event AuctionPermitRescinded(
        address indexed powner,
        address trustee,
        uint24 key
    );

    event EarlyCollect(
        address indexed owner,
        uint256 indexed minerKey,
        uint256 amount,
        uint256 auctionIndex
    );

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

// Genius v2 structs

// TODO: update this in docs
    struct MinerAuctionStorage {
        // Slot 1: generally written only once and are often read
        address owner;
        uint24 minerKey;
        // Frequently updated when there's 5 minutes left for the auction
        uint40 endingOn;
        uint32 earlyCollect;

        // Slot 2: These are always read/updated with first/last bids
        address highestBidder;
        // NOTE: when the Miner's auction is offered, this is initially set to
        // the amount of the "first bid".  We know that the bid was not yet
        // placed because `highestBidder` will be the null account.
        uint80 highestBid;
        // if ~65,000 bids is not enough, this variable will purposely overflow
        uint16 totalBids;
    }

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

    // All of the currently active auctions
    MinerAuctionStorage[] public auctionStorage;
// TODO: can the abstract set this value in the constructor? =X
// TODO: Since we have to send funds to the treasury anyways, use the Genius
// function specifically made for this CCC :)
    address public cacheTreasury;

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

//    mapping(address => uint256[]) internal _auctionUserStorage;
//    // mapping from owner and miner index -> auction id;
//    mapping(address => mapping(uint256 => uint256)) internal _auctionFromUserMinerStorage;

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

// TODO: implement
// Cannot we put this in a more centralized location?  Or combine the Auction
// and Collateral Auction contracts?
    // trusteePermit[minerOwner][minerKey] = timestamp of when that trustee's
    // permission expires.
    mapping(address => mapping(uint256 => uint256)) public trusteePermit;
    mapping(address => mapping(uint256 => uint256)) public earlyCollectStorage;
    mapping(address => mapping(uint256 => uint256)) public earlyCollectBid;

    /**
     * @notice Miners that need the trustee's permission may request it via logs
     * @dev This will not check whether or not the Miner has a trustee!
     * @param _key is the Miner's key that will receive the Permit
// TODO: is this function even necessary?
     */
    function requestPermit(uint256 _key) external {
// TODO: discuss
// Should we allow this function to call an external contract?  Will it be useful
// for the ecosystem?
//    function requestPermit(LibGenius.MinerOwnerKey calldata param) external {
//     * @param param is NOT the Miner owner/key; instead, it is the Trustee
//     * CONTRACT to hook into (trigger) along with emitting the event for all
//     * app visibility.
//        // There's nothing else the user can do other than call the Trustee over
//        // the phone and be like, "HEY!  Do this!"  However, if the end user is
//        // using a special contract, then hook into that contract! :)
//        if (param.owner != address(0)) {
//            IGeniusTrustAbstract(param.owner).requestPermit(
//                LibGenius.MinerOwnerKey({
//                    owner: msg.sender,
//                    key: param.key
//                })
//            );
//        }

//        emit AuctionPermitRequested(msg.sender, param.key);
        emit AuctionPermitRequested(msg.sender, uint24(_key));
    }

    /**
     * @notice Permits the Miner to be offered for auction; expires in 24 hours
     * @param param for the Miner's owner/key.  The `reserved` property is used
     * to save gas by allowing the UI to pass a preference on verifying the
     * Trustee as the Co Access user instead of the Registered User.
     */
    function createPermit(LibGenius.MinerOwnerKey calldata param) external {
// TODO: CCC Policy
// Only call the Miners contract ONCE if we have enough space in the Miners
// contract to do this!
        // STEP 1: verify that Miner even has a trust
        LibGenius.MinerStorage memory miner
            = _v2miners.minerStorage(param.owner, param.key);
        _verifyTrustee(param, miner);

        // STEP 2: create the Permit
        trusteePermit[param.owner][param.key] = block.timestamp + 24 hours;
        emit AuctionPermitGranted(param.owner, msg.sender, param.key);
    }

    /**
     * @notice Removes Miner's permit to be offered for auction
     * @param param for the Miner's owner/key.  The `reserved` property is used
     * to save gas by allowing the UI to pass a preference on verifying the
     * Trustee as the Co Access user instead of the Registered User.
     */
    function rescindPermit(LibGenius.MinerOwnerKey calldata param) external {
// TODO: CCC Policy
// Only call the Miners contract ONCE if we have enough space in the Miners
// contract to do this!
        // STEP 1: verify that Miner even has a trust
        LibGenius.MinerStorage memory miner
            = _v2miners.minerStorage(param.owner, param.key);
        _verifyTrustee(param, miner);

        // STEP 2: rescind the Permit
        delete trusteePermit[param.owner][param.key];
        emit AuctionPermitRescinded(param.owner, msg.sender, param.key);
    }

    /**
     * @dev Passes if the Trustee is verified, otherwise this will revert
     * @param param for the Miner's owner/key.  The `reserved` property is used
     * to save gas by allowing the UI to pass a preference on verifying the
     * Trustee as the Co Access user instead of the Registered User.
     * @param miner data
     */
    function _verifyTrustee(
        LibGenius.MinerOwnerKey calldata param,
        LibGenius.MinerStorage memory miner
    ) internal {
        // STEP 2: verify that this user is an authorized trustee
        if (miner.state & MINER_STATE_RUACCESS == 0 &&
            miner.share & MINER_SHARE_COACCESS == 0)
        {
            revert EUnauthorized();
        }

        // STEP 3: verify that this user is the authorized trustee
        if (param.reserved == 0) {
            // Check that this is the Registered Trustee
            LibGenius.MinerOwnershipStorage memory ownership
                = _v2miners.minerOwnership(param.owner);
            if (ownership.trust.status != MINER_TRUSTEE_ACCEPTED ||
                msg.sender != ownership.trust.trustee)
            {
                revert EUnauthorized();
            }
        }
        else {
            // Check that this is the Co-Access user
            LibGenius.TrustStorage memory trust
                = _v2miners.minerTrust(param.owner, param.key);
            if (trust.status != MINER_TRUSTEE_ACCEPTED ||
                msg.sender != trust.trustee)
            {
                revert EUnauthorized();
            }
        }
    }

    /**
     * @dev offers the msg.sender's miner for auction to the public
     * @param _minerKey the Miner's Key
     * @param _fetchPermit set to True if the Miner has a Trustee, otherwise the
     * call will fail.
     */
    function offerMiner(
        uint256 _minerKey,
        uint256 _fetchPermit,
        uint256 _genftId
    ) external nonReentrant {
// TODO: pack parameters?
// TODO: gas optimization
// Non-Reentrant probably not necessary
        MinerAuctionStorage memory auction;
        auction.owner = msg.sender;
        auction.minerKey = uint24(_minerKey);

        // If the Miner's owner will need the Trustee's permission to auction
        // their Miner, then load that information because it will be necessary
        // to prevent the Miners contract from reverting!
        uint256 permitExpiration;
        if (_fetchPermit > 0) {
            permitExpiration = trusteePermit[msg.sender][_minerKey];
            // Get that gas refund!
            delete trusteePermit[msg.sender][_minerKey];
        }

// TODO: is it better on gas for the CCC function to return uint80?
        auction.highestBid = uint80(_v2miners.auctionOfferMiner(PackedAuctionOfferMiner({
            owner: msg.sender,
            key: uint24(_minerKey),
            permitExpiration: uint72(permitExpiration),
            token: GENIUS_CONTRACT_TOKEN
        })));
// TODO: pack the parameters? ;x
//            msg.sender,
//            _minerKey,
//            GENIUS_CONTRACT_TOKEN,
//            permitExpiration
//        ));
        auctionStorage.push(auction);
        
        _v2nftController.burnGenft(msg.sender, _genftId);

        emit MinerAuctionOffered(msg.sender, auction.minerKey);
    }
    /**
     * @notice Cancels the auction -- must have zero bids!  If this is a
     * privileged Genius contract, then we may cancel the auction if there are
     * no bids, regardless of the miner's owner.  By providing both the `owner`
     * and the `minerKey`, we avoid a potential race condition where someone
     * cancels the auction, resulting in the index being replaced by a different
     * auction.
     *
     * @param index should be provided by the UI prior to calling this function
     * @param owner of the miner being auctioned
     * @param minerKey of the miner being auctioned
     * @return true when the auction was successfully canceled
     */
    function cancel(uint256 index, address owner, uint256 minerKey)
// TODO: pack these parameters!  (And do it in the Collateral Auction contract,
// too!)
// TODO: is it better on gas to return bool or uint256? ;(
        external nonReentrant prohibitFirstIndex(index) returns(uint256)
    {
// TODO: is there an easier way for the UI to cancel a miner's auction?  From
// directly the UI where the UI is focused on the Miner details?  (Not from the
// UI that lists all auctions...)

// TODO: is this better as memory?  or a storage pointer?
        MinerAuctionStorage storage auction = auctionStorage[index];
        if (auction.minerKey != minerKey || auction.owner != owner) {
            if (msg.sender == GENIUS_CONTRACT_REWARDS) {
                // Inform the dev that their Auction specifications are WRONG
                revert DevInvalidAuctionSpecs();
            }
            revert EUnauthorized();
        }

// TODO: it looks like another contract needs the ability to cancel an auction...
// ...it's probably the Rewards contract, or any contract that will remove a bidless
// auction from the pool if the user wants to do an action that prohibits the miner
// from being in the auction pool...  SUCH AS...
//
//  - Release Shares
//  - Shutdown Miner
//  - Force Shutdown?
//  - ERA force shutdown?  Look at all functions that modify a miner and think about
// this one:)
//
// TODO: ^-- do that!  Look at all functions that modify a miner!  Then determine
// if it NEEDS to be able to cancel an auction that hasn't been bid on...

// TODO: race condition where miner cancels their own auction?
// can this happen if the owner has 2 miners?

        // STEP 1: implement restrictions.  The Auction cannot be canceled if...
        //
        // - The auction has bidders (`endingOn` will be greater than 0)
        //      NOTE: only `endingOn` and `owner` are read so that only 1 data
        //      slot is read.  This saves gas versus reading both data slots :)
        //
        // OR...
        //
        // - The message sender is not the auction's owner or a permitted Genius
        //      contract.

        // But if the message sender is the Rewards contract and the auction
        // already has bids, end this function without reverting.  The Rewards
        // contract will be managing a Miner's Release Shares, and it should
        // know what it is doing :)
        if (msg.sender == GENIUS_CONTRACT_REWARDS && auction.endingOn != 0) {
            // No auction will be canceled
            return 0;
        }

        // Else if the auction already started *OR* the one requesting to cancel
        // is not the owner of the Miner...
        else if (auction.endingOn != 0 || msg.sender != auction.owner) {
            revert EUnauthorized();
        }
// TODO: unit tests: ^-- verify that these conditions are satisfactory

        // STEP 2: remove the 'auction' flag from the Miner
// TODO: at this point (and for the next section of this function) does it cost
// less gas to access auction.owner instead of msg.sender?
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            // When the Rewards contract calls this function, the Rewards
            // contract will handle the Miners data with the Miners contract.
            _v2miners.auctionCancel(msg.sender, auction.minerKey);
        }

        // FINALLY: remove the auction data from storage
        _removeAuction(index, auctionStorage.length);
        emit MinerAuctionCancel(msg.sender, auction.minerKey);
        return 1;
    }

    /**
     * @dev Place the first bid on an auction.
     * @param index of the Auction
     * @param _bid to place ONLY IF the Auction's first bid amount could not be
     *        calculated when creating the auction.
     */
    function firstBid(uint256 index, uint256 _bid)
        external prohibitFirstIndex(index)
    {
// TODO: does this need to be non reentrant?  can crazy shiz happen, like
// someone place the first bid on every single user...?

// TODO: POSSIBLE RACE CONDITION!  What do we do if this is NOT the auction?  Is
// it possible that the pending transaction before this pending transaction was
// a transaction to "cancel auction" index 1, and the next transaction (this
// one) is a user that wanted to place the first bid on the auction?
//
// Or did someone beat this user to the "first bid", and now this user must set
// the next bid?
//
// If a race condition is possible, which it sounds like it is, then thwart it
// and handle it properly.

        // STEP 1: verify that this is the first bidder
// TODO: is it better on gas to do a storage pointer?
        MinerAuctionStorage memory auction = auctionStorage[index];
        if (auction.highestBidder != address(0)) {
            revert EMustBid();
        }

        // STEP 2: and verify that the bid is valid
        // NOTE: with Genius v2, the owner of an auction is allowed to be the
        // first bidder.  Only because no issue has been discovered with this,
        // or is there an issue?
// TODO: --^
//        if (auction.highestBidder == address(0) && msg.sender == auction.owner) {
//            revert Auction...
//        }

// TODO: this may not be useful anymore now that highestBid starts AT LEAST 1 NOW.
// (verify this before removing the code from here and Collateral Auctions)
//        if (auction.highestBid == 0) {
//            if (_bid == 0) {
//                revert EInvalidBid();
//            }
//            auction.highestBid = uint80(_bid);
//        }

        if (_bid == 0) {
            revert EInvalidBid();
        }

        // STEP 3: accept the first bid amount!  There is no need to set the
        // highest bid because it was already set by the Miners contract when
        // the owner initially offered the Miner for auction.
        auction.highestBidder = msg.sender;
        unchecked {
            auction.endingOn = uint40(block.timestamp + 1 days);
        }
        auction.totalBids = 1;
// TODO: gas optimization: is there a better way to write this?  technically we will
// only be writing at most 1 slot (instead of 2) , sooooo?
        auctionStorage[index] = auction;

        // STEP 4: exile user's GENI tokens
        _v2genius.exile(msg.sender, auction.highestBid);

        emit AuctionFirstBid(auction.owner, auction.minerKey, msg.sender,
            auction.highestBid, auction.endingOn);
    }

// TODO: do we save gas by using a Packed struct for the parameters??
    function newBid(uint256 index, uint256 _bid)
        external nonReentrant prohibitFirstIndex(index)
    {
// TODO: implement the maximum bid!!  It's 80 bits...  what do we do when the
// bidder reaches this number?  Is it even possible?
        if (_bid > type(uint80).max) {
// TODO: Johnathan, do we even need this error?  Or to even check for the error?
            revert EInvalidBid();
        }

// TODO: upgrade this to use _cacheAuctionStorage :)
        MinerAuctionStorage memory auction = auctionStorage[index];

// TODO: explore race conditions here!  Is it possible someone is trying to bid
// on an auction that the miner owner is attempting to cancel?  Are these legit
// concerns?

        // STEP 1: bidding validations
        // - Must not be the first bidder
        if (auction.highestBidder == address(0)) {
            revert EMustTxFirstBid();
        }

        // - The auction may not have already gone past the auction end time
        if (block.timestamp > auction.endingOn) {
            revert EAuctionEnded();
        }

        // overflow not possible
        // (2^80-1) * (2^90-1) + (2^90-1) = 170 bits  
        uint256 minBid;
        unchecked {
            minBid = auction.highestBid * AUCTION_MIN_INC_MULTIPLE / PHI_PRECISION;
        }

        // STEP 2A: if someone placed the maximum possible bid, then allow them
        // to automatically win the auction.  This is done by setting the end
        // time of the auction to now.
        unchecked {
            if (_bid == type(uint80).max) {
                // 1 second is subtracted from the timestamp to prevent any bots
                // (similar to MEV bots) from sniping the auction after this
                // user places the bid, which would result in the user losing
                // their bid funds :(
                auction.endingOn = uint40(block.timestamp - 1);
            }

            // STEP 2B: otherwise, extend the time remaining if there are less
            // than 5 minutes remaining for the auction.
            if (auction.endingOn - block.timestamp < 5 minutes) {
                auction.endingOn = uint40(block.timestamp + 5 minutes);
            }
        }

        if (_bid < minBid) {
            unchecked {
                _bid = minBid;
            }
        }

        // STEP 3: update the auction's highest bid(der)
// TODO: with all of these variables that we are reading... caching is probably
// a good idea :(
        address priorBidder = auction.highestBidder;
        uint256 receiving;

        unchecked {
            // We add 1 so that the amount received is at least 1.  Without
            // this addition, it is possible for the user to receive 0 GENI.
            receiving = auction.highestBid * 9999 / 10000 + 1;
        }

        IERC1618.AccountingEntry[] memory journal
            = new IGeniusAccess.AccountingEntry[](2);
        IERC1618.TransferEvent[] memory txs
            = new IGeniusAccess.TransferEvent[](2);
// TODO: yea we could do ERC1618.batchTx :D <3

        journal[0] = IERC1618.AccountingEntry({
            account: priorBidder,
            normal: int88(int(receiving)),
            mining: 0,
            exiled: -int88(int(receiving)),
            none: 0
        });
        txs[0] = IERC1618.TransferEvent({
            from: EXILED_ACCOUNT,
            to: priorBidder,
            value: receiving
        });

        journal[1] = IERC1618.AccountingEntry({
            account: msg.sender,
            normal: -int88(int(_bid)),
            mining: 0,
            exiled: int88(int(_bid)),
            none: 0
        });
        txs[1] = IERC1618.TransferEvent({
            from: msg.sender,
            to: EXILED_ACCOUNT,
            value: _bid
        });

        // STEP 4: handle accounting to return the prior bidder's funds,
        // minus the fee that will remain in the Exiled Supply, and exile
        // the tokens for the new bid.
        _v2genius.batch(journal, txs);

        // FINALLY: update the Auction data
        auction.highestBidder = msg.sender;
        auction.highestBid = uint80(_bid);
        unchecked {
            ++auction.totalBids;
        }
        auctionStorage[index] = auction;
        // NOTE: `auction` is a storage pointer, and therefore, we do not
        // need to save the auction to storage.

        emit AuctionBid(auction.owner, auction.minerKey, priorBidder,
            msg.sender, uint80(_bid), auction.endingOn);
    }

    /**
     * @dev When there are bidders and the Auction's time has run out, the Miner
     * can be transferred to the winner.
     *
     * @param index of the auction
     * @param ruAccess if true, this Miner will use the Registered User.  If the
     *        user has not registered one yet, then `acct` is that address.
     * @param acct is the Registered User or the account with Mining Co-Access
     * @param beneficiary is the account to be registered to receive the Miner's
     *        GENI rewards.
     * @param treasury we give the UI the opportunity to pass the Genius
     *        treasury account to this function.  If
     * @param mintNft will attempt to mint a Genius NFT if this is true.
     */
// TODO: change parameters to be Packed if the gas is better.  Must submit a report
// on gas usage and A/B testing.
//
// TODO: security...how does the user know that the UI didn't do some malicious
// azz thing like input their own RU / ACCT / BENE?  Do a signature similar to
// the whole 'permit' thing?
    function transfer(
        uint256 index,
        bool ruAccess,
        address acct,
// TODO: not using `beneficiary` yet...implement it!
        address beneficiary,
// TODO: cache the treasury
// During caching, perhaps the default value can be a constant? =X how much gas
// cost will be the first logical check that we indefinitely do for Genius's life
// just go give better gas fees in the beginning of Genius's life? xD
        address treasury,
// TODO: REMOVE TREASURY!!!
// and TODO: pack this shiz
        bool mintNft
    ) external nonReentrant prohibitFirstIndex(index) {
// TODO V2:
// Maybe someone gets a free GENFT if they are not the owner or prior owner of
// the Miner?
        MinerAuctionStorage memory auction = auctionStorage[index];

        // STEP 0: ensure that the auction index EXISTS has started.  If the
        // auction has not yet started, then `endingOn` will be 0.
        if (auction.endingOn == 0 || auction.owner == address(0)) {
            revert EInvalidAuction();
        }

        // STEP 1: can the Auction be transferred?
        // - Auction must exist: if it does not, then the out-of-bounds `index`
        //   will revert.
        // - Auction must be in progress with active bids (`endingOn` is not 0)
        // - Auction must have ended
        if (auction.endingOn != 0 && block.timestamp < auction.endingOn) {
            revert EAuctionInProgress();
        }

        // STEP 2: who can end the auction right now?  For the first 24 hours,
        // only the original owner of the Miner may transfer -- this allows them
        // to set any transfer variables now instead of later :D
        if (block.timestamp < auction.endingOn + 1 days) {
            if (msg.sender != auction.owner) {
                revert EUnauthorized();
            }

            // TODO:
            // Add the Registered User in the first CCC!

// Transfer Option 1: set the Registered User to have access
// Transfer Option 2: set a Rewards Beneficiary
// Transfer Option 3: set a Co-Access account for the Miner
        }

        IERC1618.AccountingEntry[] memory journal
            = new IGeniusAccess.AccountingEntry[](3);
        IERC1618.TransferEvent[] memory txs
            = new IGeniusAccess.TransferEvent[](3);
        address cachet = _treasuryCache(treasury);

        if (auction.earlyCollect == 1) {
            uint256 earlyClaimedBid = earlyCollectBid[auction.owner][auction.minerKey];
            uint256 finalBid = auction.highestBid;

            if (finalBid <= earlyClaimedBid) {
                revert ("EInvalidEarlyClaimState()");
            }

            uint256 diff = finalBid - earlyClaimedBid;

            uint256 minersShare;
            uint256 treasuryShare;

            unchecked {
                minersShare   = diff * PHI_NPOW_1 / PHI_PRECISION;
                treasuryShare = diff * PHI_NPOW_2 / PHI_PRECISION;
                uint256 remainder = diff - (minersShare + treasuryShare);
                minersShare += remainder;
            }

            journal[0] = IERC1618.AccountingEntry({
                account: cachet,
                normal:   int88(int256(treasuryShare)),
                mining:   0,
                exiled:  -int88(int256(treasuryShare)),
                none:     0
            });
            txs[0] = IERC1618.TransferEvent({
                from:  EXILED_ACCOUNT,
                to:    cachet,
                value: treasuryShare
            });
            _v2genius.batch(journal, txs);
            _v2calendar.increaseRevenue(minersShare);

            delete earlyCollectBid[auction.owner][auction.minerKey];
            delete earlyCollectStorage[auction.owner][auction.minerKey];

            _removeAuction(index, auctionStorage.length);

            if (mintNft && msg.sender != auction.owner) {
                _v2nftController.mintNft(PackedMintNft({
                    recipient: auction.highestBidder,
                    chances:   uint96(PHI_NPOW_5),
                    mode:      MODE_GENIUS,
                    weight:    auction.highestBid,
                    salt:      1
                }));
            }

            emit MiningAuctionTransfer(
                auction.owner,
                auction.minerKey,
                auction.highestBidder,
                _v2miners.auctionMiningTransfer(
                    auction.owner,
                    auction.minerKey,
                    auction.highestBidder
                ),
                auction.highestBid,
                uint80(0),               // ownerPaid = 0
                uint80(minersShare)      // extra revenue for miners
            );
            return;
        }

        // STEP 3: calculate and distribute the auction's winnings
        OwnerCappedDistGenius memory dist
            = _ownerCappedDistGenius(auction.highestBid);
// TODO: this is the net amount to be removed from the exiled supply

        // NOTE: Since the supply is coming *from* the Exiled Supply, the net
        // amount may be different.  Now that we know the amount that is to
        // remain in the Exiled Supply.

// NOTE: we may be able to just ignore this...
//        dist.exile = dist.owner + dist.treasury - dist.exile;

        // STEP 3A: Release tokens to the prior owner

        journal[0] = IERC1618.AccountingEntry({
            account: auction.owner,
            normal: int88(int(dist.owner)),
            mining: 0,
            exiled: -int88(int(dist.owner)),
            none: 0
        });

        txs[0] = IERC1618.TransferEvent({
            from: EXILED_ACCOUNT,
            to: auction.owner,
            value: dist.owner
        });

        // STEP 3B: Release tokens to the treasury
        journal[1] = IERC1618.AccountingEntry({
            account: cachet,
            normal: int88(int(dist.treasury)),
            mining: 0,
            exiled: -int88(int(dist.treasury)),
            none: 0
        });

        txs[1] = IERC1618.TransferEvent({
            from: EXILED_ACCOUNT,
            to: cachet,
            value: dist.treasury
        });

        // STEP 3C: Batch the transactions
        _v2genius.batch(journal, txs);

        // STEP 3D: Increment the Genius economy's extra revenue for the day :)
// TODO: we may change the location of the daily revenue to help gas costs...
        _v2calendar.increaseRevenue(dist.revenue);

        // STEP 4: remove this Miner from the auctions listing
        _removeAuction(index, auctionStorage.length);

        // STEP 5: if `mintNft` was enabled and this function was called by
        // an EOA other than the miner's prior owner...
        if (mintNft && msg.sender != auction.owner) {
            _v2nftController.mintNft(PackedMintNft({
                recipient: msg.sender,
                chances: uint96(PHI_NPOW_5),
                mode: MODE_GENIUS,
                weight: auction.highestBid,
                salt: 1
            }));
        }

        emit MiningAuctionTransfer(
            auction.owner,
            auction.minerKey,
            auction.highestBidder,

            // FINALLY: handle ownership transfer; returns the Next Miner Key
            _v2miners.auctionMiningTransfer(
                auction.owner,
                auction.minerKey,
                auction.highestBidder
            ),

            auction.highestBid,
            uint80(dist.owner),
            uint80(dist.revenue)
        );
    }

    function earlyLiquidity(uint256 index, uint256 genftId, address treasury) external {
        MinerAuctionStorage storage auction = auctionStorage[index];

        if (auction.endingOn == 0 || auction.owner == address(0)) {
            revert EInvalidAuction();
        }

        if (msg.sender != auction.owner) {
            revert EUnauthorized();
        }
        
        if (auction.earlyCollect & 1 == 1) {
            revert Auctions__OwnerAlreadyClaimed();
        }

        OwnerCappedDistGenius memory dist = 
            _ownerCappedDistGenius(auction.highestBid);

        earlyCollectStorage[auction.owner][auction.minerKey] = dist.owner;
        earlyCollectBid[auction.owner][auction.minerKey] = auction.highestBid;

        auction.earlyCollect = 1; 

        _v2nftController.burnGenft(msg.sender, genftId);

        IERC1618.AccountingEntry[] memory journal = new IERC1618.AccountingEntry[](2);
        IERC1618.TransferEvent[] memory txs = new IERC1618.TransferEvent[](2);

        /**
         * @dev bug in _batch for supply accounting
         * 
         * The current implementation of the _batch function in the Genius contract
         * has a known issue with handling negative values for the `exiled` field:
         * 
         * 1. The _batch function always ADDS the absolute value of `j.exiled` to
         *    the exiled supply, regardless of whether the value is positive or negative
         *    in the journal entry:
         * 
         *    if (j.exiled != 0) {
         *        s.exiled += _positive(j.exiled);  // Always adds absolute value
         *    }
         * 
         * 2. on call the _batch will:
         *    - Positive `exiled` value -> Should Increases exiled supply (correct) But reverts with ERC1618EntryNotBalanced
         *    - Negative `exiled` value -> Also increases exiled supply (incorrect)
         * 
         * 3. This forces us to implement a workaround in the earlyLiquidity test:
         *    - Final Exiled Supply = Initial Exiled Supply + (dist.owner + dist.treasury)
         * 
         * 4. The proper Genius protocol behavior should be:
         *    - When distributing tokens from exile to normal circulation:
         *        exiled_supply -= dist.owner + dist.treasury
         *        normal_supply += dist.owner + dist.treasury
         * 
         * 5. However, due to the current _batch implementation, we are forced to:
         *    - Use negative values in journal entries (which get converted to positive)
         *    - Resulting in:
         *        exiled_supply += dist.owner + dist.treasury (incorrect)
         *        normal_supply += dist.owner + dist.treasury  (correct)
         * 
         * 6. This creates an accounting anomaly where:
         *    - Tokens are essentially "duplicated" - both supplies increase
         *    - Total supply increases by distributed_amount (violating conservation)
         * 
         * 7. Until this is fixed:
         *    - Our tests must expect exiled supply to increase by the distributed amount
         *    - This is economically incorrect but matches current implementation
         *    - We've documented this temporary workaround in tests
         * 
         * 8. URGENCY: This should be prioritized as it:
         *    - Creates artificial inflation in total supply
         *    - Distorts GENI token economics
         */

        journal[0] = IERC1618.AccountingEntry({
            account: auction.owner,
            normal: int88(int256(dist.owner)),
            mining: 0,
            exiled: -int88(int256(dist.owner)),
            none: 0
        });

        txs[0] = IERC1618.TransferEvent({
            from: EXILED_ACCOUNT,
            to: auction.owner,
            value: dist.owner
        });

        address treasuryAddress = _treasuryCache(treasury);
        journal[1] = IERC1618.AccountingEntry({
            account: treasuryAddress,
            normal: int88(int256(dist.treasury)),
            mining: 0,
            exiled: -int88(int256(dist.treasury)),
            none: 0
        });
        txs[1] = IERC1618.TransferEvent({
            from: EXILED_ACCOUNT,
            to: treasuryAddress,
            value: dist.treasury
        });

        _v2genius.batch(journal, txs);
        _v2calendar.increaseRevenue(dist.revenue);

        emit EarlyCollect(
            auction.owner,
            auction.minerKey,
            dist.owner,
            index
        );
    }

    function auctionStorageLength() external view returns(uint256) {
        return auctionStorage.length;
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /**
     * @dev Free for anyone to call :)  Probably a better idea for the other
     * contracts to call this ;)  For example, if the Grantor and Treasury
     * accounts to call this function, they can save the entire Genius ecosystem
     * a TON of gas costs.  If the Grantor or Treasury do not update this call,
     * then they risk the possibility of the prior account having the ability to
     * call a function or receive a payment!
     */
// TODO: consider created Cache contracts such as Grantor Cache, Treasury Cache...
// TODO: remove and use the Genius function built specifically for this :D
    function updateTreasuryCache(address _treasury) public returns(address treasury) {
        // if this call is coming from the main Genius token contract, then we
        // allow the address to be changed to any address specified.
        if (msg.sender == GENIUS_CONTRACT_TOKEN) {
            treasury = _treasury;
        }
        else {
            // else call the Genius contract to receive the new treasury
            treasury = _v2genius.treasury();
            // save the new treasury to storage
            cacheTreasury = treasury;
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
     * @dev Breaks the amount into smaller parts for distribution within the
     * Genius economy.
     */
// TODO: move to Lib Genius
    function _ownerCappedDistGenius(uint256 amount)
        public pure returns(OwnerCappedDistGenius memory dist)
    {
//        uint256 rtd = auction.highestBid - auction.firstBid;
//        uint256 sellerLiquidity = rtd * PHI_NPOW_2 / PHI_PRECISION;
//        uint256 excess = rtd - sellerLiquidity;
//        uint256 toAdvancedMiners = excess * PHI_NPOW_3 / PHI_PRECISION;
//        uint256 toOa = excess - (excess * PHI_NPOW_1 / PHI_PRECISION) - toAdvancedMiners;
        // ^-- distribution calculations have changed

        // Overflow not possible since amount is capped in the calling function
        // (maxvalue = 2^104-1 * 10^27 = ~193 bits
        unchecked {
            uint256 phiNpow1 = amount * PHI_NPOW_1;
            uint256 phiNpow4 = amount * PHI_NPOW_4;

// TODO: gas optimization
// Convert this to the the OWNER receiving the bias atomic unit (currently, Revenue
// receives any extra unit).
            dist = OwnerCappedDistGenius({
                owner: phiNpow1 / PHI_PRECISION,
                exile: phiNpow1 / PHI_PRECISION,
                treasury: phiNpow4 / PHI_PRECISION,
                // Prioritize `revenue` by giving it the remainder, which will
                // be a number slightly larger than its proper share, due to
                // non-floating numbers in solidity.
                revenue: amount - ((phiNpow1 << 1) + phiNpow4) / PHI_PRECISION
            });
        }
    }

    /**
     * @dev remove Miner from auction.  Cleanup and get the gas rebate!
     */
    function _removeAuction(uint256 index, uint256 length) internal {
        unchecked {
            if (index < length - 1) {
                // If this index comes before the last auction, then we must
                // copy the last element so its data is not lost.  Otherwise,
                // the index *is* the very last index, and we do not have to do
                // anything other than pop this element :)
                auctionStorage[index] = auctionStorage[length - 1];
            }
            auctionStorage.pop();
        }
    }

    /**
     * @dev Checks the treasury account in cache.
     */
// TODO: remove this -- we don't wanna rely on it
    function _treasuryCache(address _treasury) internal returns(address treasury) {
        if (_treasury == cacheTreasury) {
            treasury = _treasury;
        }
        else {
            treasury = updateTreasuryCache(_treasury);
        }
    }

// TODO: remove all of the ones from the bottom.  They're probably deprecated.

//    /**
//     * @dev only callable by auction, handles miner transfer logic after auction is a success
//     * @param prevOwner previous owner address
//     * @param minerKey index of the miner to transfer
//     * @param newOwner new owner address
//     * @param sellerAmount auction sale portion of the original owner
//     * @param oaAmount amount to mint to OA
//     */
//    function _handleMinerOwnershipTransfer(
//        address prevOwner,
//        uint256 minerKey,
//        address newOwner,
//        uint256 sellerAmount,
//        uint256 oaAmount,
//        uint256 toAdvancedMiners
//    ) internal {
//        // For the Previous Owner: once transferred, this prior owner cannot
//        // transfer their Miner again--because it was already transferred and
//        // not within their control!!
//        _v2miners.setMinerStoreTransferred(prevOwner, minerKey, true);
//
//        // For the New Owner: auctioned and transferred are both FALSE
//        LibGenius.LegacyMiner memory miner = _v2miners.minerStore(prevOwner, minerKey);
//        miner.state.auction = false;
//        miner.state.nonTransferable = false;
//
//        _v2miners.addMiner(newOwner, miner);
//
//        unchecked {
//        // Handle the transfer of the collateral record (if one exists)
//            if (miner.debtIssueRate > 0) {
//                _v2vault.newMinerCollateralToken(
//                    newOwner,
//                    _v2vault.getMinerColAddress(prevOwner, minerKey),
//                    _v2miners.minerStoreLength(newOwner) - 1
//                );
//            }
//
//            if (oaAmount > 0) {
//                _v2genius.mint(_v2genius.oaBeneficiary(), oaAmount);
//            }
//
//            if (sellerAmount > 0) {
//                _v2genius.mint(prevOwner, sellerAmount);
//            }
//
//            if (toAdvancedMiners > 0) {
//                // TODO V2: would be nice to rename this to something less ambiguous,
//                // like Increase Extra Revenue :(  (these "penalties" are extra revenue
//                // for the Advanced Miners).
//                _v2calendar.incDailyPenalties(toAdvancedMiners);
//            }
//
//            _v2calendar.decreaseBurnedSupply(sellerAmount + oaAmount);
//        }
//    }

//    function _loadAuction(MinerAuctionStorage storage minerAuctionStorage, MinerAuction memory minerAuction)
//    internal view {
//        minerAuction.active = minerAuctionStorage.active;
//        minerAuction.end = minerAuctionStorage.end;
//        minerAuction.firstBid = minerAuctionStorage.firstBid;
//        minerAuction.highestBid = minerAuctionStorage.highestBid;
//        minerAuction.highestBidder = minerAuctionStorage.highestBidder;
//        minerAuction.minerKey = minerAuctionStorage.minerKey;
//        minerAuction.totalBids = minerAuctionStorage.totalBids;
//        minerAuction.owner = minerAuctionStorage.owner;
//    }
//
//    function _saveAuction(MinerAuctionStorage storage minerAuctionStorage, MinerAuction memory minerAuction)
//    internal {
//        minerAuctionStorage.active = minerAuction.active;
//        minerAuctionStorage.end = uint40(minerAuction.end);
//        minerAuctionStorage.firstBid = uint64(minerAuction.firstBid);
//        minerAuctionStorage.highestBid = uint80(minerAuction.highestBid);
//        minerAuctionStorage.highestBidder = minerAuction.highestBidder;
//        minerAuctionStorage.minerKey = uint16(minerAuction.minerKey);
//        minerAuctionStorage.totalBids = uint32(minerAuction.totalBids);
//        minerAuctionStorage.owner = minerAuction.owner;
//    }
//
//    function _removeAuctionFromStorage(uint256 auctionIndex) internal {
//        require(auctionIndex + 1 < auctionStorage.length, "Invalid index");
//        auctionStorage[auctionIndex + 1] = auctionStorage[auctionStorage.length - 1];
//        auctionStorage.pop();
//    }

//    function _saveAuction(AuctionStore storage auctionStore, AuctionCache memory auction)
//        internal {
//            auctionStore.active = auction.active;
//            auctionStore.end = uint40(auction.end);
//            auctionStore.firstBid = uint64(auction.firstBid);
//            auctionStore.highestBid = uint80(auction.highestBid);
//            auctionStore.highestBidder = auction.highestBidder;
//            auctionStore.minerIndex = uint16(auction.minerIndex);
//            auctionStore.totalBids = uint32(auction.totalBids);
//            auctionStore.owner = auction.owner;
//    }
}
