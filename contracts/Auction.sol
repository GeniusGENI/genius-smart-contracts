// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

interface IGenius {
    function getCurrentGeniusDay() external returns (uint256);

    function handleAuctionOutBid(address owner, uint256 amount) external;

    function handleNewAuction(address owner, uint256 index) external;

    function handleMinerOwnershipTransfer(
        address prevOwner,
        uint256 minerIndex,
        address newOwner,
        uint256 sellerLiquidity,
        uint256 oaAmount,
        uint256 toAdvancedMiners
    ) external;

    function burn(address owner, uint256 amount) external;
    function permit(address owner, address spender, uint256 value, uint256 deadline, uint8 v, bytes32 r, bytes32 s) external;
}

interface ICalendar {
    function increaseBurnedSupply(uint256 _amount) external;
}

interface IMiner {
    struct Miner {
        uint256 principal; // in genitos (10^9)
        uint256 promiseDays;
        uint256 rewardShares;
        uint256 startDay;
        uint256 lemClaimDay;
        uint256 penaltyDelta;
        uint256 debtIssueRate;
        //for Policy below, true == advanced, false (default) == basic
        bool policy;
        bool auctioned;
        bool exodus;
        //has the miner been ended?
        bool ended;
        // has this miner been transferred to another user?
        bool transferred;
    }
}

interface IPenaltyCounter {
    function increasePenaltyCounter(uint256 principal) external;
}

interface IMiners {
    function minerStore(address owner, uint256 minerIndex) external view returns(IMiner.Miner memory miner);
    function setMinerStoreAuctioned(address owner, uint256 minerIndex, bool auctioned) external;
}

contract GeniusAuctionHouse is ReentrancyGuard{
    uint256 internal constant PHI_NPOW_1 = 618033988749894848204586834;
    uint256 internal constant PHI_NPOW_2 = 381966011250105151795413165;
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409173668;
    uint256 internal constant PHI_NPOW_4 = 145898033750315455386239496;
    uint256 internal constant PHI_NPOW_5 = 90169943749474241022934171;

    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;

    // deadline for permit
    uint256 deadline = 0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

    // contract owner
    address public immutable geniusAddress;

    address public calendar;
    address public penaltyAddress;
    address public minersAddress;

    // genius interface
    IGenius _geniusContract;
    IMiners _minersContract;

    bool public _underAuction;
    bool public _transferAuctionStatus;

    mapping(address => uint256[]) _auctionUserStore;

    Auction[] public _auctionPool;

    struct Auction {
        bool active;
        address owner;
        uint256 firstBid;
        uint256 highestBid;
        address highestBidder;
        uint256 end;
        uint256 minerIndex;
        uint256 totalBids;
    }

    event Bid(
        uint256 totalBids,
        address indexed bidder,
        address indexed prevBidder,
        uint256 amount
    );

    event AuctionStarted(
        address indexed owner,
        uint256 minerIndex
    );
    event AuctionCancelled(
        address indexed owner,
        uint256 minerIndex
    );
    event ClaimAuction(
        address indexed winner,
        address indexed prevOwner,
        uint256 winningBid
    );

    event CancelAuction(
        address indexed owner,
        uint256 minerIndex
    );

    /**
     * @param geniusContract address of genius contract
     */
    constructor(address geniusContract) {
        geniusAddress = geniusContract;
        _geniusContract = IGenius(geniusContract);
    }

    /**
     * @dev only callable by genius, sets calendar contract address (only callable once)
     */
    function setCalendarContract(address _calendar) external {
        require(msg.sender == geniusAddress, "u");
        require(calendar == address(0), "u");
        calendar = _calendar;
    }

    /**
     * @dev only callable by genius, sets penalty address (only callable once)
     */
    function setPenaltyAddress(address _penalty) public {
        require(msg.sender == geniusAddress, "u");
        penaltyAddress = _penalty;
    }

    /**
     * @dev only callable by genius, sets miners address (only callable once)
     */
    function setMinersContract(address _minersAddress) public {
        require(msg.sender == geniusAddress, "u");
        minersAddress = _minersAddress;
        _minersContract = IMiners(_minersAddress);
    }

    /**
        @dev initializes an auction
        @param minerIndex user's miner to be put up for auction
     */
    function startGeniusAuction(uint256 minerIndex) external nonReentrant {
        // load miner info from genius
        IMiner.Miner memory miner = _minersContract.minerStore(
            msg.sender,
            minerIndex
        );
        uint256 currentDay = _geniusContract.getCurrentGeniusDay();
        /**
         * miner must be active (ended=false, current day < start+promised)
         * miner must not already be in auction
         * miner must not end today
         */
        require(!miner.transferred, "g");
        require(
            miner.startDay + miner.promiseDays > currentDay,
            "h"
        );
        require(!miner.auctioned, "G");

        uint256 firstBid = miner.principal * PHI_NPOW_5 / PHI_PRECISION;

        Auction memory auction = Auction({
            active: true,
            owner: msg.sender,
            firstBid: firstBid,
            highestBid: 0,
            highestBidder: address(0),
            end: 0,
            minerIndex: minerIndex,
            totalBids: 0
        });

        _auctionPool.push(auction);
        _auctionUserStore[msg.sender].push(_auctionPool.length - 1);

        // set miner auction bool to true
        _minersContract.setMinerStoreAuctioned(msg.sender, minerIndex, true);
        emit AuctionStarted(msg.sender, minerIndex);
    }

    /**
     * @dev permit token approval and bid on an auction
     * @param owner address of the auction owner
     * @param auctionIndex index of the auction
     * @param bid bid amount
     * @param v signature value
     * @param r signature value
     * @param s signature value
     */
    function auctionBidWithPermit(
        address owner,
        uint256 auctionIndex,
        uint256 bid,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant {
        _geniusContract.permit(msg.sender, address(this), bid, deadline, v, r, s);
        _auctionBid(owner, auctionIndex, bid);
    }

    /**
     * @dev bid on an auction
     * @param owner address of the auction owner
     * @param auctionIndex index of the auction
     * @param bid bid amount
     */
    function auctionBid(
        address owner,
        uint256 auctionIndex,
        uint256 bid
    ) external nonReentrant {
        _auctionBid(owner, auctionIndex, bid);
    }

    /**
     * @dev bid on an auction
     * @param owner address of the auction owner
     * @param auctionIndex index of the auction
     * @param bid bid amount
     */
    function _auctionBid(
        address owner,
        uint256 auctionIndex,
        uint256 bid
    ) internal {
        Auction storage auction = _auctionPool[auctionIndex];
        require(
            bid > auction.highestBid && bid >= auction.firstBid,
            "H"
        );

        /** @notice non first bid */
        if (auction.end != 0) {
            require(auction.end > block.timestamp, "j");

            _geniusContract.handleAuctionOutBid(
                auction.highestBidder,
                auction.highestBid
            );

            _geniusContract.burn(msg.sender, bid);
            ICalendar(calendar).increaseBurnedSupply(bid);

            uint256 timeLeft = auction.end - block.timestamp;
            if (timeLeft < 5 minutes) {
                auction.end = block.timestamp + 5 minutes;
            }
        /** @notice first bid */
        } else {
            require(auction.owner != msg.sender, "J");
            IMiner.Miner memory miner = _minersContract.minerStore(
                owner,
                auction.minerIndex
            );
            IPenaltyCounter(penaltyAddress).increasePenaltyCounter(miner.principal);
            auction.highestBid = auction.firstBid;
            auction.highestBidder = msg.sender;
            auction.totalBids += 1;
            auction.end = block.timestamp + 1 days;
            _geniusContract.burn(msg.sender, auction.firstBid);
            ICalendar(calendar).increaseBurnedSupply(auction.firstBid);
            return;
        }

        // auction: set highest bid and highest bidder as this functions bid parameter & msg.sender
        auction.highestBid = bid;
        auction.highestBidder = msg.sender;
        auction.totalBids += 1;
        emit Bid(auction.totalBids, msg.sender, auction.highestBidder, bid);
    }

    /**
     * @dev claim miner won by auction winner
     * @param owner previous owner of the auction
     * @param auctionIndex index of the auction
     */
    function claimAuction(address owner, uint256 auctionIndex) external nonReentrant {
        Auction memory auction = _auctionPool[auctionIndex];

        require(
            auction.end < block.timestamp && auction.end > 0,
            "k"
        );
        IMiner.Miner memory miner = _minersContract.minerStore(
            owner,
            auction.minerIndex
        );
        // TODO: make a test case to prove that once an auction has been
        // claimed, that it cannot be claimed again! :D
        //
        // WAIT!!!
        //
        // TODO: discuss!!
        //
        // do we even need to check "miner.auctioned"?  because it is
        // impossible for a miner to be in the _auctionPool if the "auction"
        // property is false, right?  if that is the case, then we also do not
        // need to require !miner.transffered; it's like we only needed to
        // require that auctionIndex is within the _auctionPool :)
        //
        // or maybe we DO need to check because owner's minerIndex (0 due to
        // the auction not being in the _auctionPool) returns a blank miner? :(
        require(miner.auctioned && !miner.transferred, "K");

        uint256 rtd = auction.highestBid - auction.firstBid;

        uint256 sellerLiquidity = (miner.principal < rtd ? miner.principal : rtd) * PHI_NPOW_2 / PHI_PRECISION;
        uint256 excess = rtd - sellerLiquidity;
        uint256 toAdvancedMiners = excess * PHI_NPOW_3 / PHI_PRECISION;
        uint256 toOa = excess - (excess * PHI_NPOW_1 / PHI_PRECISION) - toAdvancedMiners;

        _geniusContract.handleMinerOwnershipTransfer(
            owner,
            auction.minerIndex,
            auction.highestBidder,
            sellerLiquidity,
            toOa,
            toAdvancedMiners
        );

        _auctionPool[auctionIndex] = _auctionPool[_auctionPool.length - 1];
        _auctionPool.pop();
        for(uint i; i < _auctionUserStore[owner].length; i++) {
            if(_auctionUserStore[owner][i] == auctionIndex) {
                _auctionUserStore[owner][i] = _auctionUserStore[owner][_auctionUserStore[owner].length - 1];
                _auctionUserStore[owner].pop();
            }
        }

        emit ClaimAuction(auction.highestBidder, owner, auction.highestBid);
    }
    
    /**
     * @dev PUBLIC VIEW, get single auction of specified index
     */
    function getGeniusAuction(uint256 auctionIndex)
        external
        view
        returns (Auction memory)
    {
        return _auctionPool[auctionIndex];
    }

    /**
     * @dev PUBLIC VIEW, get all auctions owned by specified owner address
     */
    function getUserGeniusAuctions(address owner)
        external
        view
        returns (Auction[] memory)
    {
        uint len = _auctionUserStore[owner].length;
        require(len != 0, "q");
        Auction[] memory userAuctions = new Auction[](len);
        for(uint256 i; i < len; i++) {
            userAuctions[i] = (_auctionPool[_auctionUserStore[owner][i]]);
        }

        return userAuctions;
    }

    /**
     * @dev PUBLIC FACING, only callable by owner of auction or genius, cancels auction
     * @param owner owner of auction
     * @param minerIndex index of the miner
     */
    function cancelAuction(address owner, uint256 minerIndex) external nonReentrant {
        require(msg.sender == owner || msg.sender == geniusAddress, "u");

        uint256 auctionIndex;

        for(uint256 i; i < _auctionUserStore[owner].length; i++) {
            if(_auctionPool[_auctionUserStore[owner][i]].minerIndex == minerIndex) {
                auctionIndex = _auctionUserStore[owner][i];
            }
        }

        // this check handles the edge case where no auction is found in the for loop above, meaning that auctionIndex would be 0 by default
        require(
            _auctionPool[auctionIndex].minerIndex == minerIndex &&
                _auctionPool[auctionIndex].owner == owner,
            "Q"
        );

        // require auction has no bids
        require(_auctionPool[auctionIndex].highestBid == 0, "w");

        _minersContract.setMinerStoreAuctioned(owner, minerIndex, false);
        _auctionPool[auctionIndex] = _auctionPool[_auctionPool.length - 1];
        _auctionPool.pop();
        for(uint i; i < _auctionUserStore[owner].length; i++) {
            if(_auctionUserStore[owner][i] == auctionIndex) {
                _auctionUserStore[owner][i] = _auctionUserStore[owner][_auctionUserStore[owner].length - 1];
                _auctionUserStore[owner].pop();
            }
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
        returns (Auction memory)
    {
        uint256[] storage indexes = _auctionUserStore[owner];

        for (uint256 i; i < indexes.length; i++) {
            if(_auctionPool[indexes[i]].minerIndex == minerIndex) {
                return _auctionPool[i];
            }
        }

        return
            Auction({
                active: false,
                owner: address(0),
                firstBid: 0,
                highestBid: 0,
                highestBidder: address(0),
                end: 0,
                minerIndex: 0,
                totalBids: 0
            });
    }

    /**
     * @dev PUBLIC VIEW, return number of indexes in auction pool
     */
    function auctionPoolCount() external view returns (uint256) {
        return _auctionPool.length;
    }

    /**
     * @dev PUBLIC VIEW, return auctions specified by offset and number
     */
    function getGeniusAuctionPool(uint256 offset, uint256 numRecords)
        external
        view
        returns (Auction[] memory)
    {
        Auction[] memory auctions = new Auction[](numRecords);
        uint256 counter;

        for (uint256 i = offset; i < offset + numRecords; i++) {
            auctions[counter++] = _auctionPool[i];
        }
        return auctions;
    }

    /**
     * @dev PUBLIC VIEW, called by genius (see Genius::releaseShares())
     */
    function verifyAuctionNoBid(address owner, uint256 minerIndex)
        public
        view
        returns (bool)
    {
        uint256[] storage indexes = _auctionUserStore[owner];

        for (uint256 i; i < indexes.length; i++) {
            if(_auctionPool[indexes[i]].minerIndex == minerIndex) {
                return _auctionPool[indexes[i]].active && _auctionPool[indexes[i]].highestBid == 0;
            }
        }
    }
}
