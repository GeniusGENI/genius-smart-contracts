// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023-2024. All Rights Reserved.
pragma solidity 0.8.26;
// TODO: do we really want to use their interface? :(
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
// TODO: consider adding the IERC1618
import "./Core.sol";

// TODO: implement
// Needs functionality for Auctioning Permit.  But before we think of that,
// let's consider merging both contracts.

/*******************************************************************************
 *
 * Collateral Auctions
 *
 * Genius collateral auction contract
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

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract CollateralAuctions is GeniusCore {

    constructor() {
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);
        _v2trust = ITrustManagerAccess(GENIUS_CONTRACT_TRUST);

        // Just like with Auctions, the first auction is prohibited for use, and
        // it is only added to save end users gas when offering a miner to be
        // auctioned with Vault collateral.
        MinerCollateralAuctionStorage memory prohibitedAuction;
        prohibitedAuction.owner = msg.sender;
        collateralAuction.push(prohibitedAuction);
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
    IVaultAccess internal immutable _v2vault;
    ITrustManagerAccess internal immutable _v2trust;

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

    event MinerCollateralAuctionOffered(
        address collateral,
// TODO: JOHNATHAN: what are your thoughts on this... since auctions are loaded
// by index, why not just emit the index?  Or how about include the index?
        address powner,
        uint24 minerKey
    );

    event MinerCollateralAuctionCancel(
        address collateral,
        address powner,
        uint24 minerKey
    );

    event CollateralAuctionFirstBid(
// TODO: do we really need to index this?  any why?
        address indexed collateral,
// TODO: do we really need to index this?  any why?
        address indexed powner,
        uint24 minerKey,
// TODO: do we really need to index this?  any why?
        address indexed bidder,
        uint104 amount,
        uint40 expiration
    );

    event CollateralAuctionBid(
// TODO: do we really need to index this?  any why?
        address indexed collateral,
// TODO: do we really need to index this?  any why?
        address indexed powner,
        uint24 minerKey,
// TODO: maybe we do care about the prior Bidder?  can show auctions that
// someone was a part of...
        address indexed priorBidder,
// TODO: update documentation on indexes
        address bidder,
        uint104 amount,
        uint40 newExpiration
    );

// TODO: this may make more sense to be in the Miners contract
    event MinerCollateralAuctionTransfer(
// TODO: do we really need to index this?  any why?
        address indexed collateral,
// TODO: do we really need to index this?  any why?
        address indexed powner,
        uint24 minerKey,
// TODO: do we really need to index this?  any why?
        address indexed newOwner,
        uint24 newMinerKey,
        uint104 winningBid,
        uint104 pownerTokens,
        uint104 extraRevenue
    );

    event Transfer(address indexed from, address indexed to, uint256 value);
    event GenftReady(address indexed account, uint256 index, uint40 readyBlock);
    event MinerNew(
        address indexed powner,
        uint24 minerKey,
        uint24 startDay,
        uint16 promiseDays,
        uint64 genius,
        uint8 shareFlags,
        uint88 shares
    );

    event CollateralAuctionPermitRequested(
        address indexed powner,
        uint24 key
    );

    event CollateralAuctionPermitGranted(
        address indexed powner,
        address trustee,
        uint24 key
    );

    event CollateralAuctionPermitRescinded(
        address indexed powner,
        address trustee,
        uint24 key
    );

    event EarlyLiquidityClaimed(
        address indexed collateral,
        address indexed owner,
        uint24 indexed minerKey,
        address highestBidder,
        uint104 highestBid,
        uint256 ownerAmount,
        uint256 vaultAmount
    );

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

// TODO: update public documentation!
    // NOTE: auction users will have to realize that if the collateral they
    // select cannot support the value of their Miner, then they'll have to deal
    // with the fact that someone will win the auction by placing it at the
    // highest value!
    struct MinerCollateralAuctionStorage {
        // Slot 1-2: constantly updating
        address highestBidder;
        // 18-digit precision tokens have a maximum of ~20.2 Quadrillion tokens
        // If this were uint96, the same token would max at ~79.2 Billion tokens
        // (fitting nicely into 1 slot!)
        uint104 highestBid;

        // Slot 2: constantly updating
        // First 16 bits are the ending part of highestBid
        uint96 biddingFees;
        uint24 totalBids;
        uint40 endingOn;
        uint24 minerKey;
        uint8 earlyClaimFlags;
        // Owner is the last 64 bits: Slot 2 bits 192 through Slot 3 bits 96

        // Slot 2-3: only ever read.
        address owner;
        address collateral;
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
     * PUBLIC ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    MinerCollateralAuctionStorage[] public collateralAuction;
    mapping(address => mapping(uint256 => uint256)) public trusteePermit;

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

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/
    // tracks the early claimed premium for the miner owner
    // used to calculate the distributions later in transfer function
    mapping(uint256 => uint256) public earlyClaimedPremium;

    function requestPermit(uint256 _key) external {
        emit CollateralAuctionPermitRequested(msg.sender, uint24(_key));
    }

    function createPermit(LibGenius.MinerOwnerKey calldata param) external {
        LibGenius.MinerStorage memory miner
            = _v2miners.minerStorage(param.owner, param.key);
        _verifyTrustee(param, miner);

        trusteePermit[param.owner][param.key] = block.timestamp + 24 hours;
        emit CollateralAuctionPermitGranted(param.owner, msg.sender, param.key);
    }

    function rescindPermit(LibGenius.MinerOwnerKey calldata param) external {
        // STEP 1: verify that Miner even has a trust
        LibGenius.MinerStorage memory miner
            = _v2miners.minerStorage(param.owner, param.key);
        _verifyTrustee(param, miner);

        // STEP 2: rescind the Permit
        delete trusteePermit[param.owner][param.key];
        emit CollateralAuctionPermitRescinded(param.owner, msg.sender, param.key);
    }

    /**
     * @dev Offers the msg.sender's miner for auction bidding for any token
     * currently allowed in the Genius Vault.
     */
    function offerMiner(uint256 minerKey, address token) external {
        // STEP 1: do not allow the Genius token to be used for Collateral.
        // The end user will have to use the normal Auctions contract to
        // auction for Genius.
        //
        // Also, is the collateral allowed to be used?  The only collaterals
        // acceptable are the ones that are actively issuing credit.
        //
        // NOTE: later in this function, the Miners contract's {auctionOfferMiner} will call the Vault's
        // {minerCollateralAuction}, which will revert if the collatera's flag
        // is *not* VAULT_ACTIVE.
        if (token == GENIUS_CONTRACT_TOKEN) {
// TODO: make a unit test that will verify that offering a miner for auction
// will revert if the token is not VAULT_ACTIVE in the collateral vault.
            revert EInvalidCollateral();
        }

// TODO: consider incinerating 3.  Their default tier is 38.1% of the winning bid.
// Look at the OwnerCappedDistCredit for more information

        // STEP 2: burn the GENFT as "payment" for this special feature :D
// It's no-longer necessary to burn a GENFT!  However, a payment of 1 GENFT
// should be required in the future to do an auction for GENI token.
//        _v2nftController.burnGenft(msg.sender, genftId);
// TODO: re-do step numbering :)

        // STEP 3: add the Auction to storage
        MinerCollateralAuctionStorage memory auction;
        auction.owner = msg.sender;
        auction.minerKey = uint24(minerKey);

        // Read (and consume) the trustee permit unconditionally: checking the
        // ruAccess / coAccess flags first would cost an extra CCC, and the
        // permit lookup alone is equivalent.
        uint256 permitExpiration = trusteePermit[msg.sender][minerKey];
        if (permitExpiration > 0) {
            delete trusteePermit[msg.sender][minerKey];
        }
        // Remember: {auctionOfferMiner} will revert if the collateral vault is
        // not actively issuing credit for the collateral token.
        auction.highestBid = uint104(_v2miners.auctionOfferMiner(PackedAuctionOfferMiner({
            owner: msg.sender,
            key: uint24(minerKey),
            permitExpiration: uint72(permitExpiration),
            token: token
        })));

//        msg.sender,
//            minerKey, token));
        auction.collateral = token;
        collateralAuction.push(auction);

        emit MinerCollateralAuctionOffered(token, msg.sender, uint24(minerKey));
    }

    /**
     * @notice Cancel a Genius Auction
     * @param index of the Auction in storage
     * @param owner must match the Miner's owner for the Auction located at the
     * storage index.
     * @param minerKey must match the Miner's Key for the Auction located at the
     * storage index.
     * @return true when the auction was successfully canceled
     */
    function cancel(uint256 index, address owner, uint256 minerKey)
        external nonReentrant prohibitFirstIndex(index) returns(uint256)
    {
// TODO: is this better as memory? or a storage pointer?

        // STEP 0: Ensure no race condition occurred where we are canceling an
        // auction that was already canceled.
        MinerCollateralAuctionStorage memory auction = collateralAuction[index];
        if (auction.minerKey != minerKey || auction.owner != owner) {
            if (msg.sender == GENIUS_CONTRACT_REWARDS) {
                // Inform the dev that their Auction specifications are WRONG
                revert DevInvalidAuctionSpecs();
            }
            revert EUnauthorized();
        }

        // STEP 1: implement other restrictions and prevention of any race
        // condition.

        // If the message sender is the Rewards contract and the auction already
        // has bids, end this function without reverting.  The Rewards contract
        // will be managing a Miner's Release Shares, and it should know what it
        // is doing :)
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
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            // When the Rewards contract calls this function, the Rewards
            // contract will handle the Miners data with the Miners contract.
            _v2miners.auctionCancel(msg.sender, auction.minerKey);
        }

        // FINALLY: remove the auction data from storage
        _removeAuction(index, collateralAuction.length);
        emit MinerCollateralAuctionCancel(auction.collateral, msg.sender,
            auction.minerKey);
        return 1;
    }

// TODO: need firstBid that is a PERMIT!
// ...and the DAI permit :)

    function firstBid(uint256 index, uint256 _bid)
        external prohibitFirstIndex(index)
    {
        // STEP 1: verify that this is the first bidder
//TODO: gas optimization: use storage pointer instead?
        MinerCollateralAuctionStorage memory auction = collateralAuction[index];
        if (auction.highestBidder != address(0)) {
            revert EMustBid();
        }

        // STEP 2: and verify that the bid is valid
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
// only be writing at most 2 slots (instead of 3) , sooooo?
        collateralAuction[index] = auction;

        // STEP 4: send the user's token collateral to this contract! :)
// TODO: implement: if the collateral is the Native Token, handle that instead!
        if (!IERC20(auction.collateral)
            .transferFrom(msg.sender, address(this), auction.highestBid))
        {
            revert ETransfer(address(this), auction.highestBid);
        }

        emit CollateralAuctionFirstBid(
            auction.collateral,
            auction.owner,
            auction.minerKey,
            msg.sender,
            auction.highestBid,
            auction.endingOn
        );
    }

// TODO: need firstBid that is a PERMIT!
// ...and the DAI permit :)

    function newBid(uint256 index, uint256 _bid)
        external nonReentrant prohibitFirstIndex(index)
    {
// TODO: implement the max bid!  Is a bid amount of the max of 104 bits for any
// ERC20 18-digit precision token even possible?
        if (_bid > type(uint104).max) {
            revert EInvalidBid();
        }

        // STEP 1: validate bid -- must not be the first bidder
        MinerCollateralAuctionStorage memory auction = collateralAuction[index];
        if (auction.highestBidder == address(0)) {
            revert EMustTxFirstBid();
        }

        // - The auction may not have already gone past the auction end time
// TODO: gas optimization: is it better to save block.timestamp to memory?  Or
// is it better to invoke it multiple times?
        if (block.timestamp > auction.endingOn) {
            revert EAuctionEnded();
        }

        // STEP 2A: if someone placed the maximum possible bid, then allow them
        // to automatically win the auction.  This is done by setting the end
        // time of the auction to now.
        unchecked {
            if (_bid == type(uint104).max) {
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

        // overflow not possible
        // (2^104-1) * (2^90-1) + (2^90-1) = 194 bits
        uint256 minBid;
        unchecked {
            minBid = auction.highestBid * AUCTION_MIN_INC_MULTIPLE / PHI_PRECISION;
        }

        if (_bid < minBid) {
            unchecked {
                _bid = minBid;
            }
        }
        // STEP 3: update the auction's highest bid(der)
// TODO: with all of these variables that we are reading... caching is probably
// a good idea versus reading packed variables :(
        address priorBidder = auction.highestBidder;
        uint256 receiving;

// TODO: inspect the accounting for this!  It's possible that an amount of ERC20
// will remain in the Collateral Auctions contract -- and how do we get that
// balance to move if there are no more auctions for this Collateral? :(

        unchecked {
            // We add 1 so that the amount received is at least 1.  Without
            // this addition, it's possible that the user receives 0 tokens.
            // ~0.01% will go to the Collateral Vault
            receiving = auction.highestBid * 9999 / 10000 + 1;

            // Keep track of the total amount of collateral that is not
            // returned to the prior bidder.  This will be transferred to
            // the Vault (or the Royalty Receiver) when the auction is won
            // and the collateral is distributed.
            auction.biddingFees += uint96(auction.highestBid - receiving);
        }

// TODO: is there a way to call the contract ONCE (instead of multiple CCCs) to
// do batch transfers?

        // PART A: receive the auction bid from the new bidder
// TODO: implement: if the collateral is the Native Token, handle that instead!
        if (!IERC20(auction.collateral)
            .transferFrom(msg.sender, address(this), _bid))
        {
            revert ETransfer(address(this), _bid);
        }

        // PART B: return 99.99% of the prior bid back to the prior bidder
// TODO: implement: if the collateral is the Native Token, handle that instead!
        if (!IERC20(auction.collateral).transfer(priorBidder, receiving)) {
            revert ETransfer(priorBidder, receiving);
        }

        // FINALLY: update the Auction data
        auction.highestBidder = msg.sender;
        auction.highestBid = uint104(_bid);
        unchecked {
            ++auction.totalBids;
        }
        collateralAuction[index] = auction;
        // NOTE: `auction` is a storage pointer, and therefore, we do not
        // need to save the auction to storage.

        emit CollateralAuctionBid(
            auction.collateral,
            auction.owner,
            auction.minerKey,
            priorBidder,
            msg.sender,
            uint104(_bid),
            auction.endingOn
        );
    }

    function transfer(
// TODO: pack this shiz
        uint256 index,
        bool ruAccess,
        address acct,
        address beneficiary,
        bool mintNft
    ) external nonReentrant prohibitFirstIndex(index) {
        MinerCollateralAuctionStorage memory auction = collateralAuction[index];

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
            // Within first 24 hours: only highest bidder can transfer
            if (msg.sender != auction.highestBidder) {
                revert EUnauthorized();
            }
        } 
        else {
            // After 24 hours: anyone except the owner can transfer
            if (msg.sender == auction.owner) {
                revert EUnauthorized();
            }
            // TODO:
            // Add the Registered User in the first CCC!

// Transfer Option 1: set the Registered User to have access
// Transfer Option 2: set a Rewards Beneficiary
// Transfer Option 3: set a Co-Access account for the Miner
// Transfer Option 4: GENFT to amplify the receiving collateral >D
// Transfer Option 5: GENFT to amplify the receiving collateral EVEN MORE >D
// Transfer Option 6: GENFT to directly issue a CV Miner for 90 Days!
//      --> This can be for people that don't want that shiz immediately ;x
        }
        // Since we are beyond the first day, anyone is allowed to transfer

        // STEP 3: calculate and distribute the auction's winnings
// TODO: needs to accept the distribution cap for higher tiers.  See the comment
// in Core.sol (by the data structure declaration) for more information.
        // OwnerCappedDistCredit memory dist
        //     = _ownerCappedDistCredit(auction.highestBid);
        uint256 ownerShare;
        uint256 vaultShare;
        uint256 totalPremium;
        OwnerCappedDistCredit memory dist;

        unchecked {
            if (auction.earlyClaimFlags & FLAG_EARLY_CLAIM > 0) {
                
                totalPremium = earlyClaimedPremium[index];
                delete earlyClaimedPremium[index]; // Clear storage
                
                ownerShare = 0;
                
                // overflow not possible: 
                // totalPremium (max 104 bits) + biddingFees (96 bits) = 105 bits < 256 bits
                vaultShare = totalPremium + auction.biddingFees;
            } 
            else {
                
                if (block.timestamp - auction.endingOn < 1 days) {
                    dist = _ownerCappedDistCredit(auction.highestBid);
                    ownerShare = dist.owner;
                                
                    // underflow not possible:
                    // premium = highestBid * (PHI_POW_2_5_DIV_100 / PHI_PRECISION)
                    // PHI_POW_2_5_DIV_100 / PHI_PRECISION ≈ 0.0333 (3.33%) < 1
                    // Therefore premium < highestBid → highestBid - premium > 0
                    vaultShare = dist.vault + auction.biddingFees;
                } 
                else {
                    // overflow not possible:
                    // highestBid (104 bits) * PHI_POW_2_5_DIV_100 (88 bits) = 192 bits < 256 bits
                    uint256 premium = (auction.highestBid * 
                        PHI_POW_2_5_DIV_100) / PHI_PRECISION;
                    
                    // overflow not possible:
                    // highestBid (104 bits) - premium (88 bits) = 192 bits < 256 bits
                    ownerShare = auction.highestBid - premium;
                    
                    // overflow not possible:
                    // premium (max 104 bits) + biddingFees (96 bits) = 105 bits < 256 bits
                    vaultShare = premium + auction.biddingFees;
                }
            }
        }

// NOTE: we may be able to just ignore this...
//        dist.exile = dist.owner + dist.treasury - dist.exile;

        // STEP 3A: Release tokens to the prior owner
// TODO: implement: if the collateral is the Native Token, handle that instead!
        if (ownerShare > 0) {
            if (!IERC20(auction.collateral).transfer(auction.owner, ownerShare)) {
                revert ETransfer(auction.owner, dist.owner);
            }
        }

        // STEP 3B: Release tokens to the Vault
        //
        // Here is what is better for the GENI ecosystem:
        //
        // 1. If Genius is in Phase 3, then it's better for these collateral
        //    tokens to go directly into the Vault.
        //
        // 2. If Genius is *NOT* in Phase 3, then it's better for these
        //    collateral tokens to go to the Royalty Receiver, where they will
        //    then be created as 90-day Miners that ultimately will be ended
        //    with benevolence.

        unchecked {
            // Furthermore, although the collateral was determined to be active
            // within the Vault ~24 hours ago, it may not be active any more :(
// TODO: discuss
// If the vault is no longer active, how should the Royalty Receiver Contract
// respond?  Should it just be able to forward the tokens to the vault?  Should
// it be able to convert the tokens to the native token with some DEX?
            if (vaultShare > 0) {
                if (!IERC20(auction.collateral).transfer(
    // TODO: implement: if the collateral is the Native Token, handle that instead!
    // TODO: unit test: to verify that sending NATIVE TOKEN to either of these 2
    // contracts works and does not fail.
                    _v2genius.phase3()
                        ? GENIUS_CONTRACT_VAULT
                        : GENIUS_CONTRACT_NFT_ROYALTIES,
                    vaultShare
                )) {
                    revert ETransfer(
                        GENIUS_CONTRACT_VAULT,
                        vaultShare
                    );
                }
            }
        }

        // STEP 4: remove this Miner from the auctions listing
        _removeAuction(index, collateralAuction.length);

        // STEP 5: if `mintNft` was enabled and this function was called by
        // an EOA other than the miner's prior owner...
// TODO: how (or WHY?!) do we determine that this function was called by someone
// other than the prior owner / highest bidder?
        if (mintNft && msg.sender != auction.owner) {
            _v2nftController.mintNft(PackedMintNft({
                recipient: msg.sender,
                chances: uint96(PHI_NPOW_5),
                mode: MODE_PRECALC,
                weight: 0,
                salt: 1
            }));
        }

        emit MinerCollateralAuctionTransfer(
            auction.collateral,
            auction.owner,
            auction.minerKey,
            auction.highestBidder,
            _v2miners.auctionMiningTransfer(
                auction.owner,
                auction.minerKey,
                auction.highestBidder
            ),
            auction.highestBid,
            uint104(ownerShare),
            uint104(vaultShare)
        );
    }

    function earlyLiquidity(
        uint256 index
    ) external nonReentrant prohibitFirstIndex(index) {
        MinerCollateralAuctionStorage memory auction = collateralAuction[index];

        if (auction.owner == address(0)) revert EInvalidAuction();
        if (msg.sender != auction.owner) revert EUnauthorized();
        if (auction.endingOn == 0) revert EInvalidAuction();
        if (block.timestamp >= auction.endingOn) revert EAuctionEnded();
        if (auction.highestBidder == address(0)) revert EMustTxFirstBid();
        if (auction.earlyClaimFlags & FLAG_EARLY_CLAIM > 0)
            revert EAlreadyClaimed();

        uint256 highestBid = auction.highestBid;

        unchecked {
            // overflow not possible: 104 bits * 88 bits = 192 bits < 256 bits
            uint256 premium = (highestBid * PHI_NPOW_3) / PHI_PRECISION;

            // underflow not possible: (PHI_NPOW_3 < PHI_PRECISION) -> (premium < highestBid)
            uint256 amountToOwner = highestBid - premium;

            earlyClaimedPremium[index] = premium;

            if (
                !IERC20(auction.collateral).transfer(auction.owner, amountToOwner)
            ) {
                revert ETransfer(auction.owner, amountToOwner);
            }

            auction.earlyClaimFlags |= FLAG_EARLY_CLAIM;
            collateralAuction[index] = auction;

            emit EarlyLiquidityClaimed(
                auction.collateral,
                auction.owner,
                auction.minerKey,
                auction.highestBidder,
                auction.highestBid,
                amountToOwner,
                premium
            );
        }
    }

    function auctionStorageLength() external view returns(uint256) {
        return collateralAuction.length;
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    function _ownerCappedDistCredit(uint256 amount)
        internal pure returns(OwnerCappedDistCredit memory dist)
    {
        // Overflow not possible since amount is capped in the calling function
        // (maxvalue = 2^104-1 * 10^27 = ~193 bits
        unchecked {
            uint256 phiNpow2 = amount * PHI_NPOW_2;

            dist = OwnerCappedDistCredit({
                owner: phiNpow2 / PHI_PRECISION,
                // Prioritize the `vault` revenue by giving it the remainder,
                // which is a value slightly larger than its proper share due to
                // the non-floating point math of Solidity.
                vault: amount - phiNpow2 / PHI_PRECISION
            });
        }
    }

    function _removeAuction(uint256 index, uint256 length) internal {
        unchecked {
            if (index < length - 1) {
                collateralAuction[index] = collateralAuction[length - 1];
            }
            collateralAuction.pop();
        }
    }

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
                = _v2trust.minerOwnership(param.owner);
            if (ownership.trust.status != MINER_TRUSTEE_ACCEPTED ||
                msg.sender != ownership.trust.trustee)
            {
                revert EUnauthorized();
            }
        }
        else {
            // Check that this is the Co-Access user
            LibGenius.TrustStorage memory trust
                = _v2trust.minerTrust(param.owner, param.key);
            if (trust.status != MINER_TRUSTEE_ACCEPTED ||
                msg.sender != trust.trustee)
            {
                revert EUnauthorized();
            }
        }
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
