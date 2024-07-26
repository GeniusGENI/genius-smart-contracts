// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023-2024. All Rights Reserved.
pragma solidity 0.8.26;
// TODO: do we really want to use their interface? :(
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
// TODO: consider adding the IERC1618
import "./Core.sol";

/*******************************************************************************
 *
 * Auctions Abstract
 *
 * Genius auction abstract contract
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

contract AuctionsUnified is GeniusCore {

    constructor() {
// TODO -- 20 gas saved when we remove _v2calendar and use ICalendarAccess(GENIUS_CONTRACT_CALENDAR) directly
// Will be true for other state variables (_v2vault) and in other contracts
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);

        // First auction is prohibited for use, and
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

//  To filter events in Ethers.js, if the `collateral`
//  parameter is indexed, you can directly specify its
//  address in the filter to efficiently listen for events.
//  However, if `collateral` is not indexed, you need to
//  retrieve all relevant events and manually filter them
//  in your code. This involves creating a general filter
//  for the event and then checking the `collateral` value
//  in the event listener, which is less efficient but
//  necessary for non-indexed parameters.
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
// TODO -- review if we want cacheTreasury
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

    /**
     * @dev Offers the msg.sender's miner for auction bidding for any token
     * currently allowed in the Genius Vault.
     * @param minerKey The unique identifier for the miner.
     * @param token The address of the token to be used for bidding.
     * @param genftId The ID of the GENFT token.
     *
     * Requirements:
     * - Only tokens that are actively issuing credit in the Genius Vault can be used as collateral.
     * - The auctionOfferMiner function in the Miners contract will be called to set the initial highest bid.
     *
     * Emits a {MinerCollateralAuctionOffered} event.
     */
    function offerMiner(uint256 minerKey, address token, uint256 genftId)
        external nonReentrant
    {
        // Also, is the collateral allowed to be used?  The only collaterals
        // acceptable are the ones that are actively issuing credit.
        //
        // NOTE: later in this function, the Miners contract's {auctionOfferMiner} will call the Vault's
        // {minerCollateralAuction}, which will revert if the collatera's flag
        // is *not* VAULT_ACTIVE.

        // STEP 1: add the Auction to storage
// Gas Note -- refactoring the assignment to within the push costs more gas!
        MinerCollateralAuctionStorage memory auction;
        auction.owner = msg.sender;
        auction.minerKey = uint24(minerKey);
        // Remember: {auctionOfferMiner} will revert if the collateral vault is
        // not actively issuing credit for the collateral token.
        auction.highestBid = uint104(_v2miners.auctionOfferMiner(msg.sender,
            minerKey, token));
        auction.collateral = token;
        collateralAuction.push(auction);

        emit MinerCollateralAuctionOffered(token, msg.sender, uint24(minerKey));

        // Step 2: individual requirements of genius, non-genius
        if (auction.collateral==GENIUS_CONTRACT_TOKEN) {

        }
        else {
// TODO: consider incinerating 3.  Their default tier is 38.1% of the winning bid.
// Look at the OwnerCappedDistCredit for more information
            // STEP 2A: burn the GENFT as "payment" for this special feature :D
            _v2nftController.burnGenft(msg.sender, genftId);
        }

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
// TODO: pack these parameters!  (And do it in the Collateral Auction contract,
        external nonReentrant prohibitFirstIndex(index) returns(uint256)
    {

        if (index > collateralAuction.length - 1) {
            revert ErrorNoAuction();
        }

        // STEP 0: Ensure no race condition occurred where we are canceling an
        // auction that was already canceled.

        // Changing auction to storage caused gas increase of of 32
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
// TODO: unit tests: vv-- verify that these conditions are satisfactory
// < reply> Satisfactory for what?
        else if (auction.endingOn != 0 || msg.sender != auction.owner) {
            revert EUnauthorized();
        }

        // STEP 2: remove the 'auction' flag from the Miner
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            // When the Rewards contract calls this function, the Rewards
            // contract will handle the Miners data with the Miners contract.
            _v2miners.auctionCancel(msg.sender, auction.minerKey);
        }

        _removeAuction(index, collateralAuction.length);

        emit MinerCollateralAuctionCancel(auction.collateral, msg.sender,
            auction.minerKey);

        // no unique code for genius, non-genius

        return 1;
    }

// TODO: need firstBid that is a PERMIT!
// ...and the DAI permit :)
// <reply> What is the DAI permit?

    /**
     * @notice Places the first bid on a specific miner collateral auction.
     * @dev This function allows the first bidder to place a bid on a miner collateral auction.
     * It verifies that there are no previous bids and updates the auction's state accordingly.
     * The collateral tokens are transferred from the bidder to this contract.
     * The function emits the `CollateralAuctionFirstBid` event upon successful bidding.
     * @param index The index of the auction in the `collateralAuction` array.
     * Requirements:
     * - The auction must not have any previous bids.
     * - The collateral token transfer from the bidder to this contract must succeed.
     * Emits a {CollateralAuctionFirstBid} event.
     * Reverts:
     * - If the auction already has a bidder.
     * - If the collateral token transfer fails.
     */
    function firstBid(uint256 index)
        external prohibitFirstIndex(index)
    {
        if (index > collateralAuction.length - 1) {
            revert ErrorNoAuction();
        }

        // STEP 1: verify that this is the first bidder
    // Using a storage pointer here saved 1300 gas!
        MinerCollateralAuctionStorage storage auction = collateralAuction[index];
        if (auction.highestBidder != address(0)) {
            revert EMustBid();
        }

        // STEP 3: accept the first bid amount!  There is no need to set the
        // highest bid because it was already set by the Miners contract when
        // the owner initially offered the Miner for auction.
        auction.highestBidder = msg.sender;
        unchecked {
            auction.endingOn = uint40(block.timestamp + 1 days);
        }
        auction.totalBids = 1;

        emit CollateralAuctionFirstBid(
            auction.collateral,
            auction.owner,
            auction.minerKey,
            msg.sender,
            auction.highestBid,
            auction.endingOn
        );

        if (auction.collateral == GENIUS_CONTRACT_TOKEN) {
            _v2genius.exile(msg.sender, auction.highestBid);
        } else {
            if (!IERC20(auction.collateral)
                .transferFrom(msg.sender, address(this), auction.highestBid))
            {
                revert ETransfer(address(this), auction.highestBid);
            }
        }
    }

    /**
     * @notice Places a bid on a specific miner collateral auction.
     * @dev This function allows users to place bids on an active miner collateral auction.
     * It verifies that the auction is ongoing and the bid amount is valid.
     * The collateral tokens are transferred from the bidder to this contract.
     * The function emits the `CollateralAuctionBid` event upon successful bidding.
     * @param index The index of the auction in the `collateralAuction` array.
     * @param _bid The bid amount to be placed.
     * Requirements:
     * - The bid amount must not exceed the maximum allowed value for `uint104`.
     * - The auction must already have a first bidder.
     * - The auction must not have ended.
     * - The new bid must be higher than the current highest bid.
     * - The collateral token transfer from the bidder to this contract must succeed.
     * Emits a {CollateralAuctionBid} event.
     * Reverts:
     * - If the bid amount exceeds the maximum allowed value.
     * - If the auction does not have a first bidder.
     * - If the auction has ended.
     * - If the new bid is not higher than the current highest bid.
     * - If the collateral token transfer fails.
     */
    function bid(uint256 index, uint256 _bid)
        external nonReentrant prohibitFirstIndex(index)
    {
// TODO: implement the max bid!  Is a bid amount of the max of 104 bits for any
// ERC20 18-digit precision token even possible?
// <reply> what is meant by "implement the max bid"?

        // STEP 1: validate bid

        if (_bid > type(uint104).max) {
            revert EInvalidBid();
        }

        if (index > collateralAuction.length - 1) {
            revert ErrorNoAuction();
        }

        // 1000 gas savings for using storage vs memory
        MinerCollateralAuctionStorage storage auction = collateralAuction[index];

        // must not be the first bidder
        if (auction.highestBidder == address(0)) {
            revert EMustTxFirstBid();
        }

        if (_bid <= auction.highestBid) {
            revert EMustBidHigher();
        }

        // - The auction may not have already gone past the auction end time
        // 3 gas cheaper to invoke block.timestamp 4 times than to save in variable and recall
        if (block.timestamp > auction.endingOn) {
            revert EAuctionEnded();
        }

        // Step 2: Adjust ending on if:
        // max bid placed
        // auction ending in under 5 minutes

        unchecked {
            // STEP 2A: if someone placed the maximum possible bid, then allow them
            // to automatically win the auction.  This is done by setting the end
            // time of the auction to now.
            if (_bid == type(uint104).max) {
                // 1 second is subtracted from the timestamp to prevent any bots
                // (similar to MEV bots) from sniping the auction after this
                // user places the bid, which would result in the user losing
                // their bid funds :(
                auction.endingOn = uint40(block.timestamp - 1);
            }

            // STEP 2B: otherwise, extend the time remaining if there are less
            // than 5 minutes remaining for the auction.
            else if (auction.endingOn - block.timestamp < 5 minutes) {
                auction.endingOn = uint40(block.timestamp + 5 minutes);
            }
        }

        // STEP 3: update the auction's highest bid(der)

// TODO: with all of these variables that we are reading... caching is probably
// a good idea versus reading packed variables :(
        address priorBidder = auction.highestBidder;
        uint256 amountForPriorBidder;

// TODO: inspect the accounting for this!  It's possible that an amount of ERC20
// will remain in the Collateral Auctions contract -- and how do we get that
// balance to move if there are no more auctions for this Collateral? :(

        unchecked {
            // We add 1 so that the amount received is at least 1.  Without
            // this addition, it's possible that the user receives 0 tokens.
            // ~0.1% will go to the Collateral Vault
            amountForPriorBidder = auction.highestBid * 999 / 1000 + 1;

            // Keep track of the total amount of collateral that is not
            // returned to the prior bidder.  This will be transferred to
            // the Vault (or the Royalty Receiver) when the auction is won
            // and the collateral is distributed.
            auction.biddingFees += uint96(auction.highestBid - amountForPriorBidder);
        }

        // FINALLY: update the Auction data
        auction.highestBidder = msg.sender;
        auction.highestBid = uint104(_bid);
        unchecked {
            ++auction.totalBids;
        }

        emit CollateralAuctionBid(
            auction.collateral,
            auction.owner,
            auction.minerKey,
            priorBidder,
            msg.sender,
            uint104(_bid),
            auction.endingOn
        );

        if (auction.collateral==GENIUS_CONTRACT_TOKEN) {

            IERC1618.AccountingEntry[] memory journal
                = new IGeniusAccess.AccountingEntry[](2);
            IERC1618.TransferEvent[] memory txs
                = new IGeniusAccess.TransferEvent[](2);

            journal[0] = IERC1618.AccountingEntry({
                account: priorBidder,
                normal: int88(int(amountForPriorBidder)),
                mining: 0,
                exiled: -int88(int(amountForPriorBidder)),
                none: 0
            });
            txs[0] = IERC1618.TransferEvent({
                from: EXILED_ACCOUNT,
                to: priorBidder,
                value: amountForPriorBidder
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

            // handle accounting to return the prior bidder's funds,
            // minus the fee that will remain in the Exiled Supply, and exile
            // the tokens for the new bid.
            _v2genius.batch(journal, txs);

        }
        else {

            // PART A: receive the auction bid from the new bidder
// TODO: implement: if the collateral is the Native Token, handle that instead!
// <reply> this is implemented in another branch
            if (!IERC20(auction.collateral)
                .transferFrom(msg.sender, address(this), _bid))
            {
                revert ETransfer(address(this), _bid);
            }

            // PART B: return 99.9% of the prior bid back to the prior bidder
// TODO: implement: if the _collateral is the Native Token, handle that instead!
// <reply> this is implemented in another branch
            if (!IERC20(auction.collateral).transfer(priorBidder, amountForPriorBidder)) {
                revert ETransfer(priorBidder, amountForPriorBidder);
            }
        }
    }

    /**
     * @notice Transfers ownership of a miner after the auction has ended.
     * @dev This function allows the transfer of ownership of a miner to the highest bidder
     * after the auction has ended. It ensures the auction has ended and the caller is authorized
     * to transfer the miner. It emits a `MinerCollateralAuctionTransfer` event upon successful transfer.
     * @param index The index of the auction in the `collateralAuction` array.
     * @param ruAccess A boolean indicating if the Registered User (RU) has access.
     * @param acct The account associated with the miner.
     * @param beneficiary The address of the beneficiary to receive the auction proceeds.
     * @param mintNft A boolean indicating whether to mint an NFT for the new owner.
     * Requirements:
     * - The auction must have started and the index must be valid.
     * - The auction must have ended before the transfer can occur.
     * - Only the original owner can transfer within the first 24 hours after the auction ends.
     * Emits a {MinerCollateralAuctionTransfer} event.
     * Reverts:
     * - If the auction has not started or the index is invalid.
     * - If the auction is still in progress.
     * - If the caller is unauthorized to transfer within the first 24 hours after auction end.
     */
    function transfer(
// TODO: pack this shiz
        uint256 index,
        bool ruAccess,
        address acct,
        address beneficiary,
        bool mintNft
    ) external nonReentrant prohibitFirstIndex(index) {

        if (index > collateralAuction.length - 1) {
            revert ErrorNoAuction();
        }

        // using storage auction resulted in a 700 gas increase over memory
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

        // STEP 2: who can end the auction right now?  For the first 24 hours
        // after the auction has ended,
        // only the auction winner may transfer the miner -- this allows them
        // to set any transfer variables now instead of later :D
        // After those 24 hours, ANYONE can transfer
        if (msg.sender != auction.highestBidder
            && (block.timestamp < auction.endingOn + 1 days) ) {
                revert EUnauthorized();
        }

        // STEP 4: remove this Miner from the auctions listing
        _removeAuction(index, collateralAuction.length);

// TODO -- decide what to do with treasury
// We can likely not send "treasury" via this function
// since it seems to only be for auctions.sol
// if so, we could simply store and update it there
// However, I am not sure how it works.
        address treasury = msg.sender;
//        (uint256 pownerTokens, uint256 extraRevenue) =
//            _transferAfter(auction, treasury, mintNft);

        uint256 pownerTokens;
        uint256 extraRevenue;

        if (auction.collateral==GENIUS_CONTRACT_TOKEN) {
// TODO:
// Add the Registered User in the first CCC!

// Transfer Option 1: set the Registered User to have access
// Transfer Option 2: set a Rewards Beneficiary
// Transfer Option 3: set a Co-Access account for the Miner
// Since we are beyond the first day, anyone is allowed to transfer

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
            IERC1618.AccountingEntry[] memory journal
                = new IGeniusAccess.AccountingEntry[](2);
            IERC1618.TransferEvent[] memory txs
                = new IGeniusAccess.TransferEvent[](2);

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
            address cachet = _treasuryCache(treasury);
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

            // STEP 5: if `mintNft` was enabled and this function was called by
            // an EOA other than the miner's prior owner...
            if (mintNft && msg.sender != auction.owner) {
                _v2nftController.mintNft(PackedMintNft({
                    recipient: msg.sender,
                    chances: uint96(PHI_NPOW_5),
                    mode: MODE_GENIUS,
// TODO -- this is potentially problematic. Before highestBid was restricted to 88 bits
// review if weight should be increased or if we should trust weight to be max 88 bits
                    weight: uint88(auction.highestBid),
                    salt: 1
                }));
            }

            pownerTokens = dist.owner;
            extraRevenue = dist.revenue;
        }
        else {

// TODO:
// Add the Registered User in the first CCC!

// Transfer Option 1: set the Registered User to have access
// Transfer Option 2: set a Rewards Beneficiary
// Transfer Option 3: set a Co-Access account for the Miner
// Transfer Option 4: GENFT to amplify the amountForPriorBidder collateral >D
// Transfer Option 5: GENFT to amplify the amountForPriorBidder collateral EVEN MORE >D
// Transfer Option 6: GENFT to directly issue a CV Miner for 90 Days!
//      --> This can be for people that don't want that shiz immediately ;x
// Since we are beyond the first day, anyone is allowed to transfer

            // STEP 3: calculate and distribute the auction's winnings
// TODO: needs to accept the distribution cap for higher tiers.  See the comment
// in Core.sol (by the data structure declaration) for more information.
            OwnerCappedDistCredit memory dist
                = _ownerCappedDistCredit(auction.highestBid);

    // NOTE: we may be able to just ignore this...
    //        dist.exile = dist.owner + dist.treasury - dist.exile;

            // STEP 3A: Release tokens to the prior owner
// TODO: implement: if the collateral is the Native Token, handle that instead!
// <reply> this is implemented in another branch
            if (!IERC20(auction.collateral).transfer(auction.owner, dist.owner)) {
                revert ETransfer(auction.owner, dist.owner);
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
                if (!IERC20(auction.collateral).transfer(
// TODO: implement: if the collateral is the Native Token, handle that instead!
// <reply> this is implemented in another branch
// TODO: unit test: to verify that sending NATIVE TOKEN to either of these 2
// contracts works and does not fail.
                    _v2genius.phase3()
                        ? GENIUS_CONTRACT_VAULT
                        : GENIUS_CONTRACT_NFT_ROYALTIES,
                    dist.vault + auction.biddingFees
                )) {
                    revert ETransfer(
                        GENIUS_CONTRACT_VAULT,
                        dist.vault + auction.biddingFees
                    );
                }
            }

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

            pownerTokens = dist.owner;
            extraRevenue = dist.vault;
        }

        emit MinerCollateralAuctionTransfer(
            auction.collateral,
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
            uint104(pownerTokens),
            uint104(extraRevenue)
        );
    }

    /**
     * @notice Returns the length of the collateral auction storage array.
     * @dev This function provides the current number of auctions stored in the `collateralAuction` array.
     * @return The number of auctions in the `collateralAuction` array.
     */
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
// TODO -- consider checking for     cacheTreasury == _treasury
// and reverting if so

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
     * Genius economy. Used for non-genius collateral.
     */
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


    /**
     * @dev Breaks the amount into smaller parts for distribution within the
     * Genius economy. Used for genius collateral.
     */
// TODO: move to Lib Genius
    function _ownerCappedDistGenius(uint256 amount)
        internal pure returns(OwnerCappedDistGenius memory dist)
    {
        // Overflow not possible since amount is capped in the calling function
        // (maxvalue = 2^104-1 * 10^27 = ~193 bits
        unchecked {
// TODO -- REVIEW THIS, as phiNpow2  was previously phiNpow1
            uint256 phiNpow2 = amount * PHI_NPOW_2;
            uint256 phiNpow4 = amount * PHI_NPOW_4;

// TODO: gas optimization
// Convert this to the the OWNER receiving the bias atomic unit (currently, Revenue
// receives any extra unit).
            dist = OwnerCappedDistGenius({
                owner: phiNpow2 / PHI_PRECISION,
                exile: phiNpow2 / PHI_PRECISION,
                treasury: phiNpow4 / PHI_PRECISION,
                // Prioritize `revenue` by giving it the remainder, which will
                // be a number slightly larger than its proper share, due to
                // non-floating numbers in solidity.
                revenue: amount - ((phiNpow2 << 1) + phiNpow4) / PHI_PRECISION
            });
        }
    }

// vv----- this version of _ownerCappedDistGenius is 6 gas cheaper,
// but may come with slight loss of precision
// due to: revenueCalc = amount - ((divPhiPrecision << 1) + treasury);
//    /**
//     * @dev Breaks the amount into smaller parts for distribution within the
//     * Genius economy. Used for genius collateral.
//     */
//    function _ownerCappedDistGenius(uint256 amount)
//        internal pure returns(OwnerCappedDistGenius memory dist)
//    {
//        unchecked {
//            uint256 phiNpow2 = amount * PHI_NPOW_2;
//            uint256 phiNpow4 = amount * PHI_NPOW_4;
//
//            uint256 divPhiPrecision = phiNpow2 / PHI_PRECISION;
//            uint256 treasury = phiNpow4 / PHI_PRECISION;
//
//            // Calculate revenue more directly, ensuring the owner receives the bias atomic unit
//            uint256 revenueCalc = amount - ((divPhiPrecision << 1) + treasury);
//
//            dist = OwnerCappedDistGenius({
//                owner: divPhiPrecision,
//                exile: divPhiPrecision,
//                treasury: treasury,
//                revenue: revenueCalc
//            });
//        }
//    }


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


    /**
     * @notice Removes an auction from the `collateralAuction` array.
     * @dev This function removes an auction from the `collateralAuction` array by replacing the auction
     * at the specified `index` with the last auction in the array and then popping the last element.
     * The function uses unchecked operations to optimize gas usage.
     * @param index The index of the auction to be removed.
     * @param length The current length of the `collateralAuction` array.
     * Requirements:
     * - The `index` must be less than the length of the array.
     * Emits no events.
     */
    function _removeAuction(uint256 index, uint256 length) internal {
        unchecked {
            if (index < length - 1) {
                collateralAuction[index] = collateralAuction[length - 1];
            }
            collateralAuction.pop();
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
