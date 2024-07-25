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

contract AuctionsAbstract is GeniusCore {

    constructor() {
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

        // STEP 3: add the Auction to storage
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

        _offerMinerAfter(auction, genftId);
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
// TODO: is this better as memory? or a storage pointer?

        if (index > collateralAuction.length - 1){
            revert ErrorNoAuction();
        }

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

       _cancelAfter(auction);

        return 1;
    }

// TODO: need firstBid that is a PERMIT!
// ...and the DAI permit :)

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
        if (index > collateralAuction.length - 1){
            revert ErrorNoAuction();
        }

        // STEP 1: verify that this is the first bidder
//TODO: gas optimization: use storage pointer instead?
        MinerCollateralAuctionStorage memory auction = collateralAuction[index];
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
// TODO: gas optimization: is there a better way to write this?  technically we will
// only be writing at most 2 slots (instead of 3) , sooooo?
        collateralAuction[index] = auction;

        emit CollateralAuctionFirstBid(
            auction.collateral,
            auction.owner,
            auction.minerKey,
            msg.sender,
            auction.highestBid,
            auction.endingOn
        );

        _firstBidAfter(auction);
    }

// TODO: need firstBid that is a PERMIT!
// ...and the DAI permit :)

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
        if (_bid > type(uint104).max) {
            revert EInvalidBid();
        }

        if (index > collateralAuction.length - 1){
            revert ErrorNoAuction();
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

        // STEP 3: update the auction's highest bid(der)

        if (_bid <= auction.highestBid) {
            revert EMustBidHigher();
        }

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
            // ~0.1% will go to the Collateral Vault
            receiving = auction.highestBid * 999 / 1000 + 1;

            // Keep track of the total amount of collateral that is not
            // returned to the prior bidder.  This will be transferred to
            // the Vault (or the Royalty Receiver) when the auction is won
            // and the collateral is distributed.
            auction.biddingFees += uint96(auction.highestBid - receiving);
        }


// TODO: is there a way to call the contract ONCE (instead of multiple CCCs) to
// do batch transfers?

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

        _bidAfter(priorBidder, receiving, _bid, auction.collateral);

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

        if (index > collateralAuction.length - 1){
            revert ErrorNoAuction();
        }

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
        (uint256 pownerTokens, uint256 extraRevenue) =
            _transferAfter(auction, treasury, mintNft);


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

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev Default implementation of _offerMinerAfter does nothing.
     * Can be overridden by derived contracts if needed.
     * @param auction The MinerCollateralAuctionStorage struct containing the auction details.
     * @param genftId The ID of the GENFT token.
     */
    function _offerMinerAfter(MinerCollateralAuctionStorage memory auction, uint256 genftId) internal virtual {
        // Default implementation: do nothing
    }

    /**
     * @dev Default implementation of _cancelAfter does nothing.
     * Can be overridden by derived contracts if needed.
     * @param auction The MinerCollateralAuctionStorage struct containing the auction details.
     */
    function _cancelAfter(MinerCollateralAuctionStorage memory auction)
        internal virtual {
        // Default implementation: do nothing
    }

    /**
     * @dev Default implementation of _firstBidAfter does nothing.
     * Can be overridden by derived contracts if needed.
     * @param auction The MinerCollateralAuctionStorage struct containing the auction details.
     */
    function _firstBidAfter(MinerCollateralAuctionStorage memory auction)
        internal virtual {
        // Default implementation: do nothing
    }

    /**
     * @dev Default implementation of _bidAfter does nothing.
     * Can be overridden by derived contracts if needed.
     * @param _priorBidder The previous highestBidder
     * @param _amountForPriorBidder The amount of tokens to send priorBidder.
     * @param _newBid The amount of tokens to transfer from the new
     *         highestBidder (msg.sender).
     */
    function _bidAfter(address _priorBidder, uint256 _amountForPriorBidder,
        uint256 _newBid, address _collateral) internal virtual {
        // Default implementation: do nothing
    }

    /**
     * @dev Default implementation of _transferAfter does nothing and returns default values.
     * Can be overridden by derived contracts if needed.
     * @param auction The MinerCollateralAuctionStorage struct containing the auction details.
     * @param treasury The address of the treasury.
     * @param mintNft Boolean indicating whether to mint an NFT.
     * @return pownerTokens The amount of power tokens distributed.
     * @return extraRevenue The amount of extra revenue generated.
     */
    function _transferAfter(
        MinerCollateralAuctionStorage memory auction,
        address treasury,
        bool mintNft
    ) internal virtual returns (uint256 pownerTokens, uint256 extraRevenue) {
        // Default implementation: return default values
        return (0, 0);
    }

    // non abstract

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
