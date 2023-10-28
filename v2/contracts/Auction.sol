// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;

import "./GeniusCore.sol";
import "./GeniusLib.sol";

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

    IGeniusPublic public immutable _v2genius;
    IMinersPublic public immutable _v2miners;
    ICalendarPublic public immutable _v2calendar;
    ICollateralVaultPublic public immutable _v2collateralVault;
    IPenaltyPublic public immutable _v2penalty;
    IGnftPublic public immutable _v2genft;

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

    event MinerAuctionOffered(
        address powner,
        uint24 minerKey
    );

    event MinerAuctionCancel(
        address owner,
        uint24 minerKey
    );

    event AuctionFirstBid(
        address indexed owner,
        uint24 minerKey,
        address indexed bidder,
        uint64 amount,
        uint40 expiration
    );

    event AuctionBid(
        address indexed owner,
        uint24 minerKey,
        address indexed priorBidder,
        address indexed bidder,
        uint80 amount,
        uint40 newExpiration
    );

    event MiningAuctionTransfer(
        address indexed powner,
        uint24 minerKey,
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

    struct MinerAuctionStorage {
        uint32 totalBids;
        uint64 firstBid;
        address highestBidder;
        uint16 minerKey;
        uint80 highestBid;
        address owner;
        bool active;
        uint40 end;
        uint24 reserved;
    }

    struct MinerAuction {
        uint256 totalBids;
        uint256 firstBid;
        address highestBidder;
        uint256 minerKey;
        uint256 highestBid;
        address owner;
        bool active;
        uint256 end;
        uint256 reserved;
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

    mapping(address => uint256[]) internal _auctionUserStorage;
    // mapping from owner and miner index -> auction id;
    mapping(address => mapping(uint256 => uint256)) internal _auctionFromUserMinerStorage;
    MinerAuctionStorage[] public auctionStorage;

    /**
     * @notice  set up Genius NFT controller
     * @dev     only allowed to be called by the Genius contract.
     * @param   _gnftAddress  address of genius NFT controller
     */
    function setGnftContract(address _gnftAddress) external {
        if (_gnftAddress == address(0)) revert ErrorNullAddress();
        if (msg.sender != geniusAddress) revert ErrorUnauthorized();
        _gnftContract = IGnft(_gnftAddress);
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/
    function startGeniusAuction(uint256 minerKey) external nonReentrant {
        // load miner info from genius
        GeniusLib.Miner memory miner = _v2miners.minerStore(
            msg.sender,
            minerKey
        );

        // Is this a valid (or compatible w/ Auction Pool) miner index?
        if (miner.promiseDays == 0 || minerKey > MAX_AUCTION_MINER_INDEX) {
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

            uint256 auctionId = auctionStorage.length;
            auctionStorage.push(MinerAuctionStorage({
                active: true,
                owner: msg.sender,
                firstBid: uint64(firstBid),
                highestBid: 0,
                highestBidder: address(0),
                end: 0,
                minerKey: uint16(minerKey),
                totalBids: 0
            }));
            _auctionFromUserMinerStorage[msg.sender][minerKey] = auctionId;
            _auctionUserStorage[msg.sender].push(auctionId);
        }

        // set miner auction bool to true
        _v2miners.setMinerStoreAuctioned(msg.sender, minerKey, true);
        emit MinerAuctionOffered(msg.sender, minerKey);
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
    function _auctionBid(
        uint256 auctionIndex,
        uint256 bid
    ) internal {
        MinerAuction memory auction;
        _loadAuction(auctionStorage[auctionIndex + 1], auction);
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
                _saveAuction(auctionStorage[auctionIndex + 1], auction);
                emit AuctionFirstBid(auction.owner, auction.minerKey, msg.sender, bid, auction.end);
                return;
            }

            address priorBidder = auction.highestBidder;
            auction.highestBid = bid;
            auction.highestBidder = msg.sender;
            auction.totalBids++;
            _saveAuction(auctionStorage[auctionIndex + 1], auction);
            emit AuctionBid(auction.owner, auction.minerKey, priorBidder, msg.sender, bid, auction.end);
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
        MinerAuction memory auction;
        _loadAuction(auctionStorage[auctionIndex + 1], auction);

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
                auction.minerKey,
                auction.highestBidder,
                sellerLiquidity,
                toOa,
                toAdvancedMiners
            );

            if (mintNft &&
                GeniusLib.probability(msg.sender, PHI / 100, PHI_PRECISION, auction.highestBid, 0, _v2penalty.minerWeight(auction.highestBid)))
            {
                _v2genft.mintNft(msg.sender, 1);
            }
            _removeAuctionFromStorage(auctionIndex);
            delete _auctionFromUserMinerStorage[auction.owner][auction.minerKey];

            uint256[] memory auctionIds = _auctionUserStorage[auction.owner];

            for (uint i; i < auctionIds.length; i++) {
                if (auctionIds[i] == auctionIndex + 1) {
                    _auctionUserStorage[auction.owner][i] = _auctionUserStorage[auction.owner][auctionIds.length - 1];
                    _auctionUserStorage[auction.owner].pop();
                    break;
                }
            }

            emit MiningAuctionTransfer(auction.owner, auction.minerKey, auction.highestBidder, auction.minerKey,
                auction.highestBid, sellerLiquidity, excess);
        }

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
            userAuctions[i] = (auctionStorage[auctionIds[i]]);
        }

        return userAuctions;
    }

    /**
     * @dev PUBLIC FACING, only callable by owner of auction or genius, cancels auction
     * @param owner owner of auction
     * @param minerKey index of the miner
     */
    function cancelAuction(address owner, uint256 minerKey)
    external nonReentrant
    {
        if (msg.sender != owner && msg.sender != address(_v2genius)) {
            revert ErrorUnauthorized();
        }

        uint256 auctionId = _auctionFromUserMinerStorage[owner][minerKey];
        if (auctionId == 0) {
            revert ErrorAuctionIdInvalid();
        }

        MinerAuction memory auction;
        _loadAuction(auctionStorage[auctionId], auction);
        // require auction has no bids
        if (auction.totalBids > 0) {
            revert ErrorAuctionHasBid();
        }

        _v2miners.setMinerStoreAuctioned(owner, minerKey, false);

        _removeAuctionFromStorage(auctionId);
        delete _auctionFromUserMinerStorage[owner][minerKey];

        uint256[] memory auctionIds = _auctionUserStorage[owner];
        for (uint i; i < auctionIds.length;) {
            if (auctionIds[i] == auctionId) {
                _auctionUserStorage[owner][i] = _auctionUserStorage[owner][auctionIds.length - 1];
                _auctionUserStorage[owner].pop();
                break;
            }
            unchecked {i++;}
        }

        emit MinerAuctionCancel(msg.sender, minerKey);
    }

    /**
     * @dev PUBLIC VIEW, get specified auction by miner index
     * @param owner owner of auction
     * @param minerKey miner index
     */
    function getGeniusAuctionState(address owner, uint256 minerKey)
    external
    view
    returns (MinerAuction memory)
    {
        uint256 auctionId = _auctionFromUserMinerStorage[owner][minerKey];
        if (auctionId == 0) {
            revert ErrorAuctionIdInvalid();
        }
        return auctionStorage[auctionId];
    }

    /**
     * @dev PUBLIC VIEW, return number of indexes in auction pool
     */
    function auctionPoolCount() external view returns (uint256) {
        return auctionStorage.length;
    }

    /**
     * @dev PUBLIC VIEW, return auctions specified by offset and number
     */
    function getGeniusAuctionPool(uint256 offset, uint256 numRecords)
    external
    view
    returns (MinerAuction[] memory)
    {
        if (numRecords == 0 || offset + numRecords > auctionStorage.length) {
            revert ErrorOutOfRange();
        }

        MinerAuction[] memory auctions = new MinerAuction[](numRecords);
        return auctions;
    }

    /**
     * @dev PUBLIC VIEW, called by genius.  See: Genius#releaseShares.
     */
    function verifyAuctionNoBid(address owner, uint256 minerKey)
    external
    view
    returns (bool)
    {
        uint256 auctionId = _auctionFromUserMinerStorage[owner][minerKey];
        if (auctionId == 0) {
            revert ErrorAuctionIdInvalid();
        }
        MinerAuction memory auction = auctionStorage[auctionId];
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
     * @param minerKey index of the miner to transfer
     * @param newOwner new owner address
     * @param sellerAmount auction sale portion of the original owner
     * @param oaAmount amount to mint to OA
     */
    function _handleMinerOwnershipTransfer(
        address prevOwner,
        uint256 minerKey,
        address newOwner,
        uint256 sellerAmount,
        uint256 oaAmount,
        uint256 toAdvancedMiners
    ) internal {
        // For the Previous Owner: once transferred, this prior owner cannot
        // transfer their Miner again--because it was already transferred and
        // not within their control!!
        _v2miners.setMinerStoreTransferred(prevOwner, minerKey, true);

        // For the New Owner: auctioned and transferred are both FALSE
        GeniusLib.Miner memory miner = _v2miners.minerStore(prevOwner, minerKey);
        miner.state.auction = false;
        miner.state.nonTransferable = false;

        _v2miners.addMiner(newOwner, miner);

        unchecked {
        // Handle the transfer of the collateral record (if one exists)
            if (miner.debtIssueRate > 0) {
                _v2collateralVault.newMinerCollateralToken(
                    newOwner,
                    _v2collateralVault.getMinerColAddress(prevOwner, minerKey),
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

    function _loadAuction(MinerAuctionStorage storage minerAuctionStorage, MinerAuction memory minerAuction)
    internal view {
        minerAuction.active = minerAuctionStorage.active;
        minerAuction.end = minerAuctionStorage.end;
        minerAuction.firstBid = minerAuctionStorage.firstBid;
        minerAuction.highestBid = minerAuctionStorage.highestBid;
        minerAuction.highestBidder = minerAuctionStorage.highestBidder;
        minerAuction.minerKey = minerAuctionStorage.minerKey;
        minerAuction.totalBids = minerAuctionStorage.totalBids;
        minerAuction.owner = minerAuctionStorage.owner;
    }

    function _saveAuction(MinerAuctionStorage storage minerAuctionStorage, MinerAuction memory minerAuction)
    internal {
        minerAuctionStorage.active = minerAuction.active;
        minerAuctionStorage.end = uint40(minerAuction.end);
        minerAuctionStorage.firstBid = uint64(minerAuction.firstBid);
        minerAuctionStorage.highestBid = uint80(minerAuction.highestBid);
        minerAuctionStorage.highestBidder = minerAuction.highestBidder;
        minerAuctionStorage.minerKey = uint16(minerAuction.minerKey);
        minerAuctionStorage.totalBids = uint32(minerAuction.totalBids);
        minerAuctionStorage.owner = minerAuction.owner;
    }

    function _removeAuctionFromStorage(uint256 auctionIndex) internal {
        require(auctionIndex + 1 < auctionStorage.length, "Invalid index");
        auctionStorage[auctionIndex + 1] = auctionStorage[auctionStorage.length - 1];
        auctionStorage.pop();
    }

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
