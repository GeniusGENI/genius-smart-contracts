// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Counters.sol";

interface IGenius {
    function mint(address owner, uint256 amount) external;
    function burn(address owner, uint256 amount) external;
    function permit(address owner, address spender, uint256 value, uint256 deadline, uint8 v, bytes32 r, bytes32 s) external;
    function oaGrantor() external view returns(address);
    function oaBeneficiary() external view returns(address);
}

interface ICalendar {
    function getCurrentGeniusDay() external returns (uint256);
    function increaseBurnedSupply(uint256 _amount) external;
    function decreaseBurnedSupply(uint256 _amount) external;
    function incDailyPenalties(uint256 _amount) external;
}

interface IMiner {
    struct MinerCache {
        bool policy;
        bool auctioned;
        bool exodus;
        uint256 startDay;
        uint256 promiseDays;
        uint256 lemClaimDay;
        uint256 rewardShares;
        uint256 penaltyDelta;
        bool nonTransferable;
        uint256 ended;
        uint256 principal; // in genitos (10^9)
        uint256 debtIssueRate;
    }

}

interface IPenalty {
    function minerWeight(uint256 principal) external view returns (uint256);
}

interface IMiners {
    function minerStore(address owner, uint256 minerIndex) external view returns(IMiner.MinerCache memory miner);
    function setMinerStoreAuctioned(address owner, uint256 minerIndex, bool auctioned) external;
    function setMinerStoreTransferred(address prevOwner, uint256 minerIndex, bool transferred) external;
    function addMiner(address newOwner, IMiner.MinerCache memory miner) external;
    function minerStoreLength(address owner) external view returns (uint256 length);
}

interface IStability {
    function getMinerColAddress(address owner, uint256 minerIndex) external view returns (address);
    function newMinerCollateralToken(address owner, address token, uint256 minerIndex) external;
}

interface IGnft {
    function mintNft(address recipient, uint256 nextSalt) external;
}

contract CollateralAuction is ReentrancyGuard {

    using Counters for Counters.Counter;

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
    error ErrorAuctionInprogress();
    error ErrorNoAuction();
    error ErrorAuctionHasBid();
    error ErrorAuctionIdInvalid();
    error ErrorOutOfRange();

    // PHI = 1.618033988749894848205
    uint256 public constant PHI = 1618033988749894848204586834;
    uint256 internal constant PHI_NPOW_1 = 618033988749894848204586834;
    uint256 internal constant PHI_NPOW_2 = 381966011250105151795413165;
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409173668;
    uint256 internal constant PHI_NPOW_4 = 145898033750315455386239496;
    uint256 internal constant PHI_NPOW_5 = 90169943749474241022934171;

    // PHI Precision = 10 ** 27
    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;
    // Penalty Counter Precision: 10 ** 12
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;

    // auctions only support minerIndex 0-65535 (uint16)
    uint256 internal constant MAX_AUCTION_MINER_INDEX = 2**16 - 1;

    // deadline for permit
    uint256 deadline = 0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

    // contract owner
    address public immutable geniusAddress;

    address public calendarAddress;
    address public penaltyAddress;
    address public minersAddress;
    address public stabilityAddress;
    address[] public approvedCollateral;

    // genius interface
    IGenius _geniusContract;
    IMiners _minersContract;
    ICalendar _calendarContract;
    IStability _stabilityContract;
    IPenalty _penaltyContract;
    IGnft _gnftContract;

    mapping(address => uint256[]) _auctionUserStore;
//    AuctionStore[] public _auctionPool;
    mapping(uint256 => AuctionStore) _auctionPool;
    // mapping from owner and miner index -> auction id;
    mapping(address => mapping(uint256 => uint256)) _auctionFromUserMiner;
    Counters.Counter private _auctionPoolSize;

    struct AuctionStore {
        // Slot 1: 256 bits
// TODO V2: remember, Genius's supply can get super high.  Therefore, uint72 firstBid.
// And also, realistically, how many total bids can there be within a 24-hour period?
//  -> if we say a max of 2^16, then that's 1.31 bids per second in 1 day.  Therefore,
//     24 bits is more than enough :)
        uint24 totalBids;
        uint72 firstBid;
        address highestBidder;

        // Slot 2: 256 bits
// TODO V2:
// minerIndex was changed to uint24 (right? verify!), and therefore, it must be larger.
// We can take 8 of those bits from the highestBid, because realistically, if the largest
// size of a miner is 2^64 and the most inflation PER YEAR (in the future) is 2^72, then
// it's safe to say that a miner's bid will not surpass uint72 :)
        uint24 minerIndex;
        uint72 highestBid;
        address pOwner;

        // Slot 3: 48 bits.  (208 remaining)
// TODO V2: we can tell if this auction is in the pool simply by checking the value of
// "owner" -- if it's null, then this auction isn't active.  Also, hmmm, can we put this
// "end" variable somewhere else so there aren't 3 slots? :(
        bool active;
        uint40 end;
// TODO V2: will need to fit in here...
//      address collateral -- +160 bits (48 remaining)
// TODO V2: to support Collateral Auctions, a new contract may be created.
// TODO V2: storage optimizations needed (slot organization)
        address newOwner;
        address priorBidder;
        uint24 newMinerIndex;
        uint72 amount;
        uint40 expiration;
        uint40 newExpiration;
        uint72 winningBid;
        uint72 pOwnerTokens;
        uint72 extraRevenue;
        uint160 collateral;
//TODO V2:total bytes 1432
    }

    struct AuctionCache {
        uint256 totalBids;
        uint256 firstBid;
        address highestBidder;
        uint256 minerIndex;
        uint256 highestBid;
        address pOwner;
        bool active;
        uint256 end;
        address newOwner;
        address priorBidder;
        uint256 newMinerIndex;
        uint256 amount;
        uint256 expiration;
        uint256 newExpiration;
        uint256 winningBid;
        uint256 pOwnerTokens;
        uint256 extraRevenue;
        uint256 collateral;
    }

// TODO V2: new First Bid event, described in the specifications

// TODO V2: include new data for this event, described in the specs.
    event Bid(
        uint256 totalBids,
        address bidder,
        uint256 amount,
        uint256 minerIndex,
        address indexed owner
    );

// TODO V2:
// The "auction started" event will be named differently and contain different
// data.

    event AuctionStarted(
        address owner,
        uint256 minerIndex
    );

// TODO V2: keep this one :) -- it was renamed and stuff.
    event AuctionCancelled(
        address owner,
        uint256 minerIndex
    );

    /**
     * @param  prevOwner     the owner who auctioned their miner
     * @param  minerIndex    the previous owner's miner index that was auctioned
     * @param  newOwner      the new owner receiving the miner
     * @param  winningBid    the highest bid before the auction ended.
     * @param  sellerAmount  amount of Genitos the seller receives
     * @param  toAdvMiners   Genitos redistributed to adv miners
     *
     * Pro Tip:
     * Multiply toAdvMiners by PHI^2 to get the excess that will remain burned
     * indefinitely.
     */
    event OwnershipTransfer(
        address indexed prevOwner,
        uint256 minerIndex,
        address indexed newOwner,
        uint256 winningBid,
        uint256 sellerAmount,
        uint256 toAdvMiners
    );

    /**
     * @param geniusContract address of genius contract
     */
    constructor(address geniusContract) {
        if (geniusContract == address(0)) revert ErrorNullAddress();
        geniusAddress = geniusContract;
        _geniusContract = IGenius(geniusContract);
    }

    /**
     * @dev only callable by genius, sets calendar contract address (only callable once)
     */
    function setCalendarContract(address _calendar) external {
        if (_calendar == address(0)) revert ErrorNullAddress();
        if (msg.sender != geniusAddress) revert ErrorUnauthorized();
        calendarAddress = _calendar;
        _calendarContract = ICalendar(_calendar);
    }

    /**
     * @dev only callable by genius, sets penalty address (only callable once)
     */
    function setPenaltyAddress(address _penalty) external {
        if (_penalty == address(0)) revert ErrorNullAddress();
        if (msg.sender != geniusAddress) revert ErrorUnauthorized();
        penaltyAddress = _penalty;
        _penaltyContract = IPenalty(_penalty);
    }

    /**
     * @dev only callable by genius, sets miners address (only callable once)
     */
    function setMinersContract(address _minersAddress) external {
        if (_minersAddress == address(0)) revert ErrorNullAddress();
        if (msg.sender != geniusAddress) revert ErrorUnauthorized();
        minersAddress = _minersAddress;
        _minersContract = IMiners(_minersAddress);
    }

    /**
     * @dev only callable by the OA Grantor, sets the Stability Pool contract
     *      address (only callable once).
     */
    function setStabilityContract(address _stabilityAddress) external {
        if (_stabilityAddress == address(0)) revert ErrorNullAddress();
        if (stabilityAddress != address(0)) {
            revert ErrorUnauthorized();
        }
        stabilityAddress = _stabilityAddress;
        _stabilityContract = IStability(_stabilityAddress);
    }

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

    /**
     *  @dev initializes an auction
     *  @param minerIndex user's miner to be put up for auction
     */
// TODO V2:
// Allow COLLATERAL AUCTIONS TO START!!!!!
//      -> These auctions require multiple GENFTs (2?  3?  4?  5?)
//      -> Of the entire collateral amount, 14.6% (phi^-4) will be...
//          -> If Phase 3 and Collateral still acceptable: Transferred to the CV
//          -> Else: left within the Auction contract, and 14.6% of the Miner's
//              GENI amount will be accounted as "GENI Credit" in the Auction
//              Pool.  People can POB their GENI to receive the collateral at
//              the Collateral/Credit value, and the Collateral Vault's default
//              fee remains in there...only to be grabbed by the last person.
    function startGeniusAuction(uint256 minerIndex, address collateral) external nonReentrant {
        // load miner info from genius
        IMiner.MinerCache memory miner = _minersContract.minerStore(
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

            //TODO update logic to accomodate MINERV2
            // miner must be active (current day < start+promised)
            uint256 currentDay = _calendarContract.getCurrentGeniusDay();
            if (miner.startDay + miner.promiseDays <= currentDay) {
                revert ErrorMinerNotActive();
            }

            uint256 firstBid = miner.principal * PHI_NPOW_5 / PHI_PRECISION;
            
            // NOTE: auction Id can't be zero in this version.
            _auctionPoolSize.increment();
            uint256 auctionId = _auctionPoolSize.current();
            _auctionPool[auctionId] = 
                AuctionStore({
                    active: true,
                    pOwner: msg.sender,
                    firstBid: uint64(firstBid),
                    highestBid: 0,
                    highestBidder: address(0),
                    end: 0,
                    minerIndex: uint16(minerIndex),
                    totalBids: 0,
                    newOwner: address(0),
                    priorBidder: address(0),
                    newMinerIndex: 0,
                    amount: 0,
                    expiration: 0,
                    newExpiration: 0,
                    winningBid: 0,
                    pOwnerTokens: 0,
                    extraRevenue: 0,
                    collateral: uint160(collateral)
                });
            _auctionFromUserMiner[msg.sender][minerIndex] = auctionId;
            _auctionUserStore[msg.sender].push(auctionId);
        }

        // set miner auction bool to true
        _minersContract.setMinerStoreAuctioned(msg.sender, minerIndex, true);
        emit AuctionStarted(msg.sender, minerIndex);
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
        _geniusContract.permit(msg.sender, address(this), bid, deadline, v, r, s);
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
        AuctionCache memory auction;
        _loadAuction(_auctionPool[auctionIndex + 1], auction);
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

                _geniusContract.burn(msg.sender, bid);
                _calendarContract.increaseBurnedSupply(bid);

                // if (auction.end - block.timestamp) (time left) is less than 5 min
                if (auction.end - block.timestamp < 5 minutes) {
                    auction.end = block.timestamp + 5 minutes;
                }
            /** @notice first bid */
            } else {
                if (auction.pOwner == msg.sender) revert ErrorOwnerCannotBidFirst();
                auction.highestBid = auction.firstBid;
                auction.highestBidder = msg.sender;
                auction.totalBids++;

                auction.end = block.timestamp + 1 days;
                _geniusContract.burn(msg.sender, auction.firstBid);
                _calendarContract.increaseBurnedSupply(auction.firstBid);
                _saveAuction(_auctionPool[auctionIndex + 1], auction);
                emit Bid(1, msg.sender, auction.firstBid, auction.minerIndex, auction.pOwner);
                return;
            }

            auction.highestBid = bid;
            auction.highestBidder = msg.sender;
            auction.totalBids++;
            _saveAuction(_auctionPool[auctionIndex + 1], auction);
            emit Bid(auction.totalBids, msg.sender, bid, auction.minerIndex, auction.pOwner);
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
        AuctionCache memory auction;
        _loadAuction(_auctionPool[auctionIndex + 1], auction);

        // NOTE: if the auction index is invalid, auction.end will yield a 0
        // value, and thus, the system will incorrectly believe that the auction
        // is in progress.  This is OK, because what we want to do is revert
        // since the supplied Auction Index was invalid.
        if (
            auction.end > block.timestamp ||
            auction.end == 0
        ) {
            revert ErrorAuctionInprogress();
        }

        unchecked {
            uint256 rtd = auction.highestBid - auction.firstBid;
            uint256 sellerLiquidity = rtd * PHI_NPOW_2 / PHI_PRECISION;
            uint256 excess = rtd - sellerLiquidity;
            uint256 toAdvancedMiners = excess * PHI_NPOW_3 / PHI_PRECISION;
            uint256 toOa = excess - (excess * PHI_NPOW_1 / PHI_PRECISION) - toAdvancedMiners;

            _handleMinerOwnershipTransfer(
                auction.pOwner,
                auction.minerIndex,
                auction.highestBidder,
                sellerLiquidity,
                toOa,
                toAdvancedMiners
            );

            if (mintNft &&
                _probability(msg.sender, PHI / 100, PHI_PRECISION, auction.highestBid, 0))
            {
                _gnftContract.mintNft(msg.sender, 1);
            }
            delete _auctionPool[auctionIndex + 1];
            delete _auctionFromUserMiner[auction.pOwner][auction.minerIndex];

            uint256[] memory auctionIds = _auctionUserStore[auction.pOwner];

            for (uint i; i < auctionIds.length; i++) {
                if (auctionIds[i] == auctionIndex + 1) {
                    _auctionUserStore[auction.pOwner][i] = _auctionUserStore[auction.pOwner][auctionIds.length - 1];
                    _auctionUserStore[auction.pOwner].pop();
                    break;
                }
            }
            emit OwnershipTransfer(auction.pOwner, auction.minerIndex, auction.highestBidder,
                auction.highestBid, sellerLiquidity, toAdvancedMiners);
        }

    }
    
    /**
     * @dev PUBLIC VIEW, get single auction of specified index
     */
    function getGeniusAuction(uint256 auctionIndex)
        external
        view
        returns (AuctionCache memory)
    {
// TODO V2: do we even need this function?  What is the difference if the
// auction array is public?  (Does it cost a lot of gas?)
        AuctionCache memory auction;
        _loadAuction(_auctionPool[auctionIndex + 1], auction);
        return auction;
    }

    /**
     * @dev PUBLIC VIEW, get all auctions owned by specified owner address
     */
    function getUserGeniusAuctions(address owner)
        external
        view
        returns (AuctionStore[] memory)
    {
        uint256[] memory auctionIds = _auctionUserStore[owner];
        uint len = auctionIds.length;
        if (len == 0) revert ErrorNoAuction();
        AuctionStore[] memory userAuctions = new AuctionStore[](len);
        for(uint256 i; i < len; i++) {
            userAuctions[i] = (_auctionPool[auctionIds[i]]);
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
        if (msg.sender != owner && msg.sender != geniusAddress) {
            revert ErrorUnauthorized();
        }

        uint256 auctionId = _auctionFromUserMiner[owner][minerIndex];
        if (auctionId == 0) {
            revert ErrorAuctionIdInvalid();
        }

        AuctionCache memory auction;
        _loadAuction(_auctionPool[auctionId], auction);
        // require auction has no bids
        if (auction.totalBids > 0) {
            revert ErrorAuctionHasBid();
        }

        _minersContract.setMinerStoreAuctioned(owner, minerIndex, false);

        delete _auctionPool[auctionId];
        delete _auctionFromUserMiner[owner][minerIndex];

        uint256[] memory auctionIds = _auctionUserStore[owner];
        for(uint i; i < auctionIds.length;) {
            if (auctionIds[i] == auctionId) {
                _auctionUserStore[owner][i] = _auctionUserStore[owner][auctionIds.length - 1];
                _auctionUserStore[owner].pop();
                break;
            }
            unchecked { i++; }
        }

        emit AuctionCancelled(msg.sender, minerIndex);
    }

    /**
     * @dev PUBLIC VIEW, get specified auction by miner index
     * @param owner owner of auction
     * @param minerIndex miner index
     */
    function getGeniusAuctionState(address owner, uint256 minerIndex)
        external
        view
        returns (AuctionStore memory)
    {
        uint256 auctionId = _auctionFromUserMiner[owner][minerIndex];
        if (auctionId == 0) {
            revert ErrorAuctionIdInvalid();
        }
        return _auctionPool[auctionId];
    }

    /**
     * @dev PUBLIC VIEW, return number of indexes in auction pool
     */
    function auctionPoolCount() external view returns (uint256) {
        return _auctionPoolSize.current();
    }

    /**
     * @dev PUBLIC VIEW, return auctions specified by offset and number
     */
    function getGeniusAuctionPool(uint256 offset, uint256 numRecords)
        external
        view
        returns (AuctionStore[] memory)
    {
        if (numRecords == 0 || offset + numRecords > _auctionPoolSize.current()) {
            revert ErrorOutOfRange();
        }

        AuctionStore[] memory auctions = new AuctionStore[](numRecords);
        uint256 counter;
        for (uint256 i = offset + 1; i < offset + 1 + numRecords; i++) {
            auctions[counter++] = _auctionPool[i];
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
        uint256 auctionId = _auctionFromUserMiner[owner][minerIndex];
        if (auctionId == 0) {
            revert ErrorAuctionIdInvalid();
        }
        AuctionStore memory auction = _auctionPool[auctionId];
        return auction.active && auction.totalBids == 0;
    }

    /**
     * @dev only callable by auction, mints bid amount of genius minus an outbid fee back to specified owner
     * @param owner owner of the bid
     * @param amount amount of original bid
     */
    function _handleAuctionOutBid(address owner, uint256 amount) internal {
        unchecked {
            uint256 realAmount = amount * 9999 / 10000;
            _geniusContract.mint(owner, realAmount);
            _calendarContract.decreaseBurnedSupply(realAmount);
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
        _minersContract.setMinerStoreTransferred(prevOwner, minerIndex, true);

        // For the New Owner: auctioned and transferred are both FALSE
        IMiner.MinerCache memory miner = _minersContract.minerStore(prevOwner, minerIndex);
        miner.auctioned = false;
// TODO V2: everything that is "nonTransferable" will need to be updated to the
// new miner struct.
        miner.nonTransferable = false;
        _minersContract.addMiner(newOwner, miner);

        unchecked {
            // Handle the transfer of the collateral record (if one exists)
            if (miner.debtIssueRate > 0) {
                _stabilityContract.newMinerCollateralToken(
                    newOwner,
                    _stabilityContract.getMinerColAddress(prevOwner, minerIndex),
                    _minersContract.minerStoreLength(newOwner) - 1
                );
            }

            if (oaAmount > 0) {
                _geniusContract.mint(_geniusContract.oaBeneficiary(), oaAmount);
            }

            if (sellerAmount > 0) {
                _geniusContract.mint(prevOwner, sellerAmount);
            }

            if (toAdvancedMiners > 0) {
                // TODO V2: would be nice to rename this to something less ambiguous,
                // like Increase Extra Revenue :(  (these "penalties" are extra revenue
                // for the Advanced Miners).
                _calendarContract.incDailyPenalties(toAdvancedMiners);
            }

            _calendarContract.decreaseBurnedSupply(sellerAmount + oaAmount);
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
                chances = chances * _penaltyContract.minerWeight(weight)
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

    function _loadAuction(AuctionStore storage auctionStore, AuctionCache memory auction)
        internal view {
            auction.active = auctionStore.active;
            auction.end = auctionStore.end;
            auction.firstBid = auctionStore.firstBid;
            auction.highestBid = auctionStore.highestBid;
            auction.highestBidder = auctionStore.highestBidder;
            auction.minerIndex = auctionStore.minerIndex;
            auction.totalBids = auctionStore.totalBids;
            auction.pOwner = auctionStore.pOwner;
            auction.newOwner = auctionStore.newOwner;
            auction.priorBidder = auctionStore.priorBidder;
            auction.newMinerIndex = auctionStore.newMinerIndex;
            auction.amount = auctionStore.amount;
            auction.expiration = auctionStore.expiration;
            auction.newExpiration = auctionStore.newExpiration;
            auction.winningBid = auctionStore.winningBid;
            auction.pOwnerTokens = auctionStore.pOwnerTokens;
            auction.extraRevenue = auctionStore.extraRevenue;
            auction.collateral = auctionStore.collateral;
    }

    function _saveAuction(AuctionStore storage auctionStore, AuctionCache memory auction)
        internal {
            auctionStore.active = auction.active;
            auctionStore.end = uint40(auction.end);
            auctionStore.firstBid = uint64(auction.firstBid);
            auctionStore.highestBid = uint72(auction.highestBid);
            auctionStore.highestBidder = auction.highestBidder;
            auctionStore.minerIndex = uint16(auction.minerIndex);
            auctionStore.totalBids = uint24(auction.totalBids);
            auctionStore.pOwner = auction.pOwner;
            auctionStore.newOwner = auction.newOwner;
            auctionStore.priorBidder = auction.priorBidder;
            auctionStore.newMinerIndex = uint24(auction.newMinerIndex);
            auctionStore.amount = uint72(auction.amount);
            auctionStore.expiration = uint40(auction.expiration);
            auctionStore.newExpiration = uint40(auction.newExpiration);
            auctionStore.winningBid = uint72(auction.winningBid);
            auctionStore.pOwnerTokens = uint72(auction.pOwnerTokens);
            auctionStore.extraRevenue = uint72(auction.extraRevenue);
            auctionStore.collateral = uint160(auction.collateral);
    }
}
