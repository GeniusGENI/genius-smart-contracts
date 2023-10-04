// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;

import "./GeniusCore.sol";
import "./GeniusLib.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
/*******************************************************************************
 *
 * GeniusAuctionHouse V2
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

    error ErrorNullAddress();
    error ErrorUnauthorized();
    error ErrorCannotAuctionMinerIndex();
    error ErrorAlreadyAuctioned();
    error ErrorAlreadyEnded();
    error ErrorAlreadyExodused();
    error ErrorCannotTransfer();
    error ErrorMinerNotActive();
    error ErrorBidInvalid();
    error ErrorAuctionEnded();
    error ErrorOwnerInvalid();
    error ErrorOwnerCannotBidFirst();
    error ErrorAuctionInProgress();
    error ErrorNoAuction();
    error ErrorAuctionHasBid();
    error ErrorAuctionIdInvalid();
    error ErrorOutOfRange();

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

contract GeniusAuctionHouse is GeniusCore {

    constructor() {
        _v2genius = IGeniusPublic(GENIUS_TOKEN_CONTRACT);
        _v2miners = IMinersPublic(GENIUS_MINERS_CONTRACT);
        _v2calendar = ICalendarPublic(GENIUS_CALENDAR_CONTRACT);
        _v2collateralVault = ICollateralVaultPublic(GENIUS_COLLATERAL_VAULT_CONTRACT);
        _v2penalty = IPenaltyPublic(GENIUS_PENALTY_CONTRACT);
        _v2genft = IGnftPublic(GENIUS_GENFT_CONTRACT);
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.

    IGeniusPublic internal immutable _v2genius;
    IMinersPublic internal immutable _v2miners;
    ICalendarPublic internal immutable _v2calendar;
    ICollateralVaultPublic internal immutable _v2collateralVault;
    IPenaltyPublic internal immutable _v2penalty;
    IGnftPublic internal immutable _v2genft;

    /***************************************************************************
     *
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs?
     *
     **************************************************************************/

    event AuctionOffered(
        address powner,
        uint24 minerIndex
    );

    event AuctionCancel(
        address owner,
        uint24 minerIndex
    );

    event AuctionFirstBid(
        address indexed owner,
        uint24 minerIndex,
        address indexed bidder,
        uint72 amount,
        uint40 expiration
    );

    event AuctionBid(
        address indexed owner,
        uint24 minerIndex,
        address priorBidder,
        address indexed bidder,
        uint72 amount,
        uint40 newExpiration
    );

    event MiningAuctionTransfer(
        address indexed powner,
        uint24 minerIndex,
        address indexed newOwner,
        uint24 newMinerIndex,
        uint72 winningBid,
        uint72 pownerTokens,
        uint72 extraRevenue
    );

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

    struct MinerAuction {
        uint32 totalBids;
        uint64 firstBid;
        address highestBidder;
        uint16 minerIndex;
        uint80 highestBid;
        address owner;
        bool active;
        uint40 end;
    }

    struct MinerAuctionCache {
        uint256 totalBids;
        uint256 firstBid;
        address highestBidder;
        uint256 minerIndex;
        uint256 highestBid;
        address owner;
        bool active;
        uint256 end;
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
    using Counters for Counters.Counter;

    mapping(address => uint256[]) internal _auctionUserStorage;
    // mapping from owner and miner index -> auction id;
    mapping(address => mapping(uint256 => uint256)) internal _auctionFromUserMinerStorage;
    MinerAuction[] internal _auctionStorage;
    Counters.Counter internal _auctionStorageSize;

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/
    function startGeniusAuction(uint256 minerIndex) external nonReentrant {
        // load miner info from genius
        GeniusLib.Miner memory miner = _v2miners.minerStore(
            msg.sender,
            minerIndex
        );

        // Is this a valid (or compatible w/ Auction Pool) miner index?
        if (miner.promiseDays == 0 || minerIndex > MAX_AUCTION_MINER_INDEX) {
            revert ErrorCannotAuctionMinerIndex();
        }

        /**
         * miner must not already be in auction
         * miner must not have ended
         * miner must not have been exodused from the system
         * miner must be transferable
         */
        if (miner.auctioned) revert ErrorAlreadyAuctioned();
        if (miner.ended > 0) revert ErrorAlreadyEnded();
        if (miner.exodus) revert ErrorAlreadyExodused();
        if (miner.nonTransferable) revert ErrorCannotTransfer();

        unchecked {
        // miner must be active (current day < start+promised)
            uint256 currentDay = _v2calendar.getCurrentGeniusDay();

            if (miner.startDay + miner.promiseDays <= currentDay) {
                revert ErrorMinerNotActive();
            }

            uint256 firstBid = miner.principal * PHI_NPOW_5 / PHI_PRECISION;

        // NOTE: auction Id can't be zero in this version.
            _auctionStorageSize.increment();
            uint256 auctionId = _auctionStorageSize.current();
            _auctionStorage.push(MinerAuction({
                active: true,
                owner: msg.sender,
                firstBid: uint64(firstBid),
                highestBid: 0,
                highestBidder: address(0),
                end: 0,
                minerIndex: uint16(minerIndex),
                totalBids: 0
            }));
            _auctionFromUserMinerStorage[msg.sender][minerIndex] = auctionId;
            _auctionUserStorage[msg.sender].push(auctionId);
        }

        // set miner auction bool to true
        _v2miners.setMinerStoreAuctioned(msg.sender, minerIndex, true);
        emit AuctionOffered(msg.sender, minerIndex);
    }

    /**
     * @dev permit token approval and bid on an auction
     * @param auctionIndex index of the auction
     * @param bid bid amount
     * @param v signature value
     * @param r signature value
     * @param s signature value
     */
    function auctionBidWithPermit(
        uint256 auctionIndex,
        uint256 bid,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant {
        _v2genius.permit(msg.sender, address(this), bid, deadline, v, r, s);
        _auctionBid(auctionIndex, bid);
    }

    /**
     * @dev bid on an auction
     * @param auctionIndex index of the auction
     * @param bid bid amount
     */
    function auctionBid(
        uint256 auctionIndex,
        uint256 bid
    ) external nonReentrant {
        _auctionBid(auctionIndex, bid);
    }

    /**
     * @dev bid on an auction
     * @param auctionIndex index of the auction
     * @param bid bid amount
     */
// TODO V2:
// Bidding needs to be upgraded to support Collateral bids.
    function _auctionBid(
        uint256 auctionIndex,
        uint256 bid
    ) internal {
        MinerAuctionCache memory auction;
        _loadAuction(_auctionStorage[auctionIndex + 1], auction);
        if (
            !auction.active || bid <= auction.highestBid || bid < auction.firstBid
        ) {
            revert ErrorBidInvalid();
        }

        unchecked {
        /** @notice non first bid */
            if (auction.end != 0) {
                // people are permitted to get in a bid within a second of auction
                // the end time...thus extending the auction.
                if (auction.end < block.timestamp) revert ErrorAuctionEnded();

                _handleAuctionOutBid(
                    auction.highestBidder,
                    auction.highestBid
                );

                _v2genius.burn(msg.sender, bid);
                _v2calendar.increaseBurnedSupply(bid);

                // if (auction.end - block.timestamp) (time left) is less than 5 min
                if (auction.end - block.timestamp < 5 minutes) {
                    auction.end = block.timestamp + 5 minutes;
                }
                /** @notice first bid */
            } else {
                if (auction.owner == msg.sender) revert ErrorOwnerCannotBidFirst();
                auction.highestBid = auction.firstBid;
                auction.highestBidder = msg.sender;
                auction.totalBids++;

                auction.end = block.timestamp + 1 days;
                _v2genius.burn(msg.sender, auction.firstBid);
                _v2calendar.increaseBurnedSupply(auction.firstBid);
                _saveAuction(_auctionStorage[auctionIndex + 1], auction);
                emit AuctionFirstBid(auction.owner, auction.minerIndex, msg.sender, bid, auction.end);
                return;
            }

            address priorBidder = auction.highestBidder;
            auction.highestBid = bid;
            auction.highestBidder = msg.sender;
            auction.totalBids++;
            _saveAuction(_auctionStorage[auctionIndex + 1], auction);
            emit AuctionBid(auction.owner, auction.minerIndex, priorBidder, msg.sender, bid, auction.end);
        }
    }

    /**
     * @dev claim miner won by auction winner
     * @param auctionIndex index of the auction
     * @param mintNft If true, the end user has a chance of minting an NFT.
     */
// TODO V2:
// Maybe someone gets a free GENFT if they are not the owner or prior owner of
// the Miner?
    function claimAuction(uint256 auctionIndex, bool mintNft)
    external nonReentrant
    {
        MinerAuctionCache memory auction;
        _loadAuction(_auctionStorage[auctionIndex + 1], auction);

        // NOTE: if the auction index is invalid, auction.end will yield a 0
        // value, and thus, the system will incorrectly believe that the auction
        // is in progress.  This is OK, because what we want to do is revert
        // since the supplied Auction Index was invalid.
        if (
            auction.end > block.timestamp ||
            auction.end == 0
        ) {
            revert ErrorAuctionInProgress();
        }

        unchecked {
            uint256 rtd = auction.highestBid - auction.firstBid;
            uint256 sellerLiquidity = rtd * PHI_NPOW_2 / PHI_PRECISION;
            uint256 excess = rtd - sellerLiquidity;
            uint256 toAdvancedMiners = excess * PHI_NPOW_3 / PHI_PRECISION;
            uint256 toOa = excess - (excess * PHI_NPOW_1 / PHI_PRECISION) - toAdvancedMiners;

            _handleMinerOwnershipTransfer(
                auction.owner,
                auction.minerIndex,
                auction.highestBidder,
                sellerLiquidity,
                toOa,
                toAdvancedMiners
            );

            if (mintNft &&
                _probability(msg.sender, PHI / 100, PHI_PRECISION, auction.highestBid, 0))
            {
                _v2genft.mintNft(msg.sender, 1);
            }
            _removeAuctionFromStorage(auctionIndex);
            delete _auctionFromUserMinerStorage[auction.owner][auction.minerIndex];

            uint256[] memory auctionIds = _auctionUserStorage[auction.owner];

            for (uint i; i < auctionIds.length; i++) {
                if (auctionIds[i] == auctionIndex + 1) {
                    _auctionUserStorage[auction.owner][i] = _auctionUserStorage[auction.owner][auctionIds.length - 1];
                    _auctionUserStorage[auction.owner].pop();
                    break;
                }
            }
            // TODO JW
            emit MiningAuctionTransfer(auction.owner, auction.minerIndex, auction.highestBidder, auction.minerIndex,
                auction.highestBid, sellerLiquidity, toAdvancedMiners);
        }

    }


    /**
     * @dev PUBLIC VIEW, get single auction of specified index
     */
    function getGeniusAuction(uint256 auctionIndex)
    external
    view
    returns (MinerAuctionCache memory)
    {
// TODO V2: do we even need this function?  What is the difference if the
// auction array is public?  (Does it cost a lot of gas?)
        MinerAuctionCache memory auction;

        _loadAuction(_auctionStorage[auctionIndex + 1], auction);
        return auction;
    }

    /**
     * @dev PUBLIC VIEW, get all auctions owned by specified owner address
     */
    function getUserGeniusAuctions(address owner)
    external
    view
    returns (MinerAuction[] memory)
    {
        uint256[] memory auctionIds = _auctionUserStorage[owner];
        uint len = auctionIds.length;
        if (len == 0) revert ErrorNoAuction();
        MinerAuction[] memory userAuctions = new MinerAuction[](len);
        for (uint256 i; i < len; i++) {
            userAuctions[i] = (_auctionStorage[auctionIds[i]]);
        }

        return userAuctions;
    }

    /**
     * @dev PUBLIC FACING, only callable by owner of auction or genius, cancels auction
     * @param owner owner of auction
     * @param minerIndex index of the miner
     */
    function cancelAuction(address owner, uint256 minerIndex)
    external nonReentrant
    {
        if (msg.sender != owner && msg.sender != address(_v2genius)) {
            revert ErrorUnauthorized();
        }

        uint256 auctionId = _auctionFromUserMinerStorage[owner][minerIndex];
        if (auctionId == 0) {
            revert ErrorAuctionIdInvalid();
        }

        MinerAuctionCache memory auction;
        _loadAuction(_auctionStorage[auctionId], auction);
        // require auction has no bids
        if (auction.totalBids > 0) {
            revert ErrorAuctionHasBid();
        }

        _v2miners.setMinerStoreAuctioned(owner, minerIndex, false);

        _removeAuctionFromStorage(auctionId);
        delete _auctionFromUserMinerStorage[owner][minerIndex];

        uint256[] memory auctionIds = _auctionUserStorage[owner];
        for (uint i; i < auctionIds.length;) {
            if (auctionIds[i] == auctionId) {
                _auctionUserStorage[owner][i] = _auctionUserStorage[owner][auctionIds.length - 1];
                _auctionUserStorage[owner].pop();
                break;
            }
            unchecked {i++;}
        }

        emit AuctionCancel(msg.sender, minerIndex);
    }

    /**
     * @dev PUBLIC VIEW, get specified auction by miner index
     * @param owner owner of auction
     * @param minerIndex miner index
     */
    function getGeniusAuctionState(address owner, uint256 minerIndex)
    external
    view
    returns (MinerAuction memory)
    {
        uint256 auctionId = _auctionFromUserMinerStorage[owner][minerIndex];
        if (auctionId == 0) {
            revert ErrorAuctionIdInvalid();
        }
        return _auctionStorage[auctionId];
    }

    /**
     * @dev PUBLIC VIEW, return number of indexes in auction pool
     */
    function auctionPoolCount() external view returns (uint256) {
        return _auctionStorageSize.current();
    }

    /**
     * @dev PUBLIC VIEW, return auctions specified by offset and number
     */
    function getGeniusAuctionPool(uint256 offset, uint256 numRecords)
    external
    view
    returns (MinerAuction[] memory)
    {
        if (numRecords == 0 || offset + numRecords > _auctionStorageSize.current()) {
            revert ErrorOutOfRange();
        }

        MinerAuction[] memory auctions = new MinerAuction[](numRecords);
        uint256 counter;
        for (uint256 i = offset + 1; i < offset + 1 + numRecords; i++) {
            auctions[counter++] = _auctionStorage[i];
        }
        return auctions;
    }

    /**
     * @dev PUBLIC VIEW, called by genius.  See: Genius#releaseShares.
     */
    function verifyAuctionNoBid(address owner, uint256 minerIndex)
    external
    view
    returns (bool)
    {
        uint256 auctionId = _auctionFromUserMinerStorage[owner][minerIndex];
        if (auctionId == 0) {
            revert ErrorAuctionIdInvalid();
        }
        MinerAuction memory auction = _auctionStorage[auctionId];
        return auction.active && auction.totalBids == 0;
    }

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev only callable by auction, mints bid amount of genius minus an outbid fee back to specified owner
     * @param owner owner of the bid
     * @param amount amount of original bid
     */
    function _handleAuctionOutBid(address owner, uint256 amount) internal {
        unchecked {
            uint256 realAmount = amount * 9999 / 10000;
            _v2genius.mint(owner, realAmount);
            _v2calendar.decreaseBurnedSupply(realAmount);
        }
    }

    /**
     * @dev only callable by auction, handles miner transfer logic after auction is a success
     * @param prevOwner previous owner address
     * @param minerIndex index of the miner to transfer
     * @param newOwner new owner address
     * @param sellerAmount auction sale portion of the original owner
     * @param oaAmount amount to mint to OA
     */
    function _handleMinerOwnershipTransfer(
        address prevOwner,
        uint256 minerIndex,
        address newOwner,
        uint256 sellerAmount,
        uint256 oaAmount,
        uint256 toAdvancedMiners
    ) internal {
        // For the Previous Owner: once transferred, this prior owner cannot
        // transfer their Miner again--because it was already transferred and
        // not within their control!!
        _v2miners.setMinerStoreTransferred(prevOwner, minerIndex, true);

        // For the New Owner: auctioned and transferred are both FALSE
        GeniusLib.Miner memory miner = _v2miners.minerStore(prevOwner, minerIndex);
        // TODO JW
        miner.state.auction = false;
        // TODO V2: everything that is "nonTransferable" will need to be updated to the
        // new miner struct.
        miner.state.nonTransferable = false;
        _v2miners.addMiner(newOwner, miner);

        unchecked {
        // Handle the transfer of the collateral record (if one exists)
            if (miner.debtIssueRate > 0) {
                _v2collateralVault.newMinerCollateralToken(
                    newOwner,
                    _v2collateralVault.getMinerColAddress(prevOwner, minerIndex),
                    _v2miners.minerStoreLength(newOwner) - 1
                );
            }

            if (oaAmount > 0) {
                _v2genius.mint(_v2genius.oaBeneficiary(), oaAmount);
            }

            if (sellerAmount > 0) {
                _v2genius.mint(prevOwner, sellerAmount);
            }

            if (toAdvancedMiners > 0) {
                // TODO V2: would be nice to rename this to something less ambiguous,
                // like Increase Extra Revenue :(  (these "penalties" are extra revenue
                // for the Advanced Miners).
                _v2calendar.incDailyPenalties(toAdvancedMiners);
            }

            _v2calendar.decreaseBurnedSupply(sellerAmount + oaAmount);
        }
    }

    // TODO V2: have all of the random and probability functions be declared
    // outside of the contract.  That'll save on deploy size...?  Maybe?  Maybe not?
    /**
     * @dev    Calculates a secure-ish random 256-bit number.
     * @param account address used to generate a random number
     * @param salt  when multiple random numbers are necessary, this is used
     *                to add some randomness.  This is important because within
     *                a single transaction, the random number will be exactly
     *                the same without this _salt.
     */
    function _random(address account, uint256 salt) internal view returns (uint256) {
        unchecked {
            return uint256(
                keccak256(
                // TODO V2: the _random function (where ever it ends up being located) should
                // only pass a uint256 value to keccak256.  Strings become INSANELY EXPENSIVE
                // on gas!
                    abi.encodePacked(
                        salt + block.timestamp,
                        blockhash(block.number),
                        account
                    )
                )
            );
        }
    }

    /**
     * @dev     You tell the function the "probability" that something will
     *          happen, and this function tells you if it happened :)
     * @param   account address used for the calculation
     * @param   chances How many chances of successes will there be out of the entire...
     * @param   totals ...range of precision totals?
     * @param   weight will the weight be based on?  Use "0" for no weight.
     * @param   nonce A "nonce" so that if this function is called multiple times
     *          within a transaction, the random number will be different each
     *          time this function is invoked.
     * @return  Whether the probability test was succcessful :)
     */
    function _probability(address account, uint256 chances, uint256 totals, uint256 weight, uint256 nonce)
    internal view returns (bool)
    {
        unchecked {
        // STEP 1: increase the weight of the chances if necessary.
            if (weight > 0) {
                chances = chances * _v2penalty.minerWeight(weight)
                    / PENALTY_COUNTER_PRECISION;
            }

            if (chances >= totals) {
                return true;
            }

        // NOTE: beyond this point, chances < totals, and therefore, it is not
        // possible for chances to be equal to or greater than totals, resulting
        // in an overflow.

        // STEP 2: Find a random number between 0 and the totals.
            uint256 random = _random(account, nonce) % totals;

        // STEP 3: Is the random number within the probability range of chance?
        // The minimum that (totals - chances) will be is 1, so therefore, if
        // the random number is 0, then the return value will be false.  In the
        // situation where this is a "1 in X" chance, "random" must be 0 in
        // order for the logical expression (below) to be true.
            return random >= totals - chances;
        }
    }

    function _loadAuction(MinerAuction storage MinerAuction, MinerAuctionCache memory auction)
    internal view {
        auction.active = MinerAuction.active;
        auction.end = MinerAuction.end;
        auction.firstBid = MinerAuction.firstBid;
        auction.highestBid = MinerAuction.highestBid;
        auction.highestBidder = MinerAuction.highestBidder;
        auction.minerIndex = MinerAuction.minerIndex;
        auction.totalBids = MinerAuction.totalBids;
        auction.owner = MinerAuction.owner;
    }

    function _saveAuction(MinerAuction storage MinerAuction, MinerAuctionCache memory auction)
    internal {
        MinerAuction.active = auction.active;
        MinerAuction.end = uint40(auction.end);
        MinerAuction.firstBid = uint64(auction.firstBid);
        MinerAuction.highestBid = uint80(auction.highestBid);
        MinerAuction.highestBidder = auction.highestBidder;
        MinerAuction.minerIndex = uint16(auction.minerIndex);
        MinerAuction.totalBids = uint32(auction.totalBids);
        MinerAuction.owner = auction.owner;
    }

    function _removeAuctionFromStorage(uint256 auctionIndex) internal {
        require(auctionIndex + 1 < _auctionStorage.length, "Invalid index");
        _auctionStorage[auctionIndex + 1] = _auctionStorage[_auctionStorage.length - 1];
        _auctionStorage.pop();
    }

}
