// SPDX-License-Identifier: MIT
pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

interface IGenius {
    function getGeniusMiner(address user, uint256 miner)
        external
        returns (IMiner.Miner memory);

    function getCurrentGeniusDay() external returns (uint256);

    function handleAuctionOutBid(address owner, uint256 amount) external;

    function handleNewAuction(address owner, uint256 index) external;

    function handleMinerOwnershipTransfer(
        address prevOwner,
        uint256 minerIndex,
        address newOwner,
        uint256 sellerAmount,
        uint256 penaltyAmount,
        uint256 oaAmount,
        uint256 burnedAmount
    ) external;
}

interface IMiner {
    struct Miner {
        uint256 principal; // in genitos (10^9)
        uint256 promiseDays;
        uint256 shareRate;
        uint256 rewardShares;
        uint256 startDay;
        uint256 lemClaimDay;
        //for Policy below, true == advanced, false (default) == simple
        bool policy;
        bool auctioned;
    }
}

contract GeniusAuctionHouse {
    uint256 internal constant PHI_NPOW_5 = 90169943749474240000;
    uint256 internal constant PHI_NPOW_2 = 381966011250105150000;
    uint256 internal constant PHI_NPOW_3 = 236067977499789700000;
    uint256 internal constant PHI_NPOW_4 = 145898033750315460000;
    uint256 internal constant PHI_NPOW_1 = 618033988749894900000;

    uint256 internal constant PHI_PRECISION = 1000000000000000000000;

    address public constant DEAD = 0x000000000000000000000000000000000000dEaD;

    // contract owner
    address immutable _owner;

    // genius interface
    IGenius _geniusContract;

    bool public _underAuction;
    bool public _transferAuctionStatus;

    mapping(address => Auction[]) _auctionUserStore;

    Auction[] _auctionPool;

    struct Auction {
        bool active;
        address owner;
        uint256 firstBid;
        uint256 highestBid;
        address highestBidder;
        uint256 end;
        uint256 minerIndex;
    }

    event Bid(
        address indexed bidder,
        address indexed prevBidder,
        uint256 value,
        uint256 returnValue,
        uint256 addedValue,
        uint256 auction
    );

    constructor(address geniusContract) {
        _owner = geniusContract;
        _geniusContract = IGenius(geniusContract);
    }

    /**
        @dev initializes an auction
        @param minerIndex user's miner to be put up for auction
     */
    function startGeniusAuction(uint256 minerIndex) external {
        // load miner info from genius
        IMiner.Miner memory miner = _geniusContract.getGeniusMiner(
            msg.sender,
            minerIndex
        );
        uint256 currentDay = _geniusContract.getCurrentGeniusDay();
        /**
         * miner must be active
         * miner must not already be in auction
         * miner must not end today
         */
        require(miner.startDay > 0, "Miner inactive");
        require(
            miner.startDay + miner.promiseDays > currentDay,
            "Miner has ended"
        );
        require(!miner.auctioned, "Already auctioned");

        // TODO math check?
        uint256 firstBid = (miner.principal * PHI_NPOW_5) / PHI_PRECISION;

        // instantiate auction
        Auction memory auction = Auction({
            active: true,
            owner: msg.sender,
            firstBid: firstBid,
            highestBid: firstBid,
            highestBidder: msg.sender,
            end: block.timestamp + 1 days,
            minerIndex: minerIndex
        });

        _auctionUserStore[msg.sender].push(auction);
        _auctionPool.push(auction);

        // set miner auction bool to true
        _geniusContract.handleNewAuction(msg.sender, minerIndex);
    }

    function auctionBid(
        address owner,
        uint256 auctionIndex,
        uint256 bid
    ) external {
        Auction storage auction = _auctionUserStore[owner][auctionIndex];
        require(auction.end > block.timestamp, "Auction ended");
        require(bid > auction.highestBid, "Bid too low");
        require(auction.owner != msg.sender, "Bid against self");

        // burn senders genitos
        IERC20(_owner).transferFrom(msg.sender, DEAD, bid);
        // previous highest bidder is returned their genitos (burned supply -> total supply)
        // TODO implement in genius contract
        _geniusContract.handleAuctionOutBid(auction.owner, auction.highestBid);
        // auction: set highest bid and highest bidder as this functions bid parameter & msg.sender
        auction.highestBid = bid;
        auction.highestBidder = msg.sender;

        if (auction.end - block.timestamp <= 5 minutes)
            auction.end = block.timestamp + 5 minutes;
    }

    function claimAuction(address owner, uint256 auctionIndex) external {
        Auction storage auction = _auctionUserStore[owner][auctionIndex];
        require(auction.end < block.timestamp, "Auction ongoing");
        IMiner.Miner memory miner = _geniusContract.getGeniusMiner(
            owner,
            auction.minerIndex
        );
        require(miner.auctioned, "Not auctioned");

        uint256 remainder = auction.highestBid - auction.firstBid;

        uint256 sellerBasis = remainder > miner.principal
            ? miner.principal
            : remainder;

        uint256 sellerAmount = (sellerBasis * PHI_NPOW_2) / PHI_PRECISION;
        uint256 excess = remainder - sellerAmount;
        uint256 penaltyAmount = (excess * PHI_NPOW_3) / PHI_PRECISION;
        uint256 burnedAmount = ((excess * PHI_NPOW_1) / PHI_PRECISION);
        uint256 oaAmount = excess - (penaltyAmount + burnedAmount);

        // TODO implement
        _geniusContract.handleMinerOwnershipTransfer(
            owner,
            auction.minerIndex,
            auction.highestBidder,
            sellerAmount,
            penaltyAmount,
            oaAmount,
            burnedAmount
        );
    }

    function getGeniusAuction(address owner, uint256 index)
        external
        view
        returns (Auction memory)
    {
        return _auctionUserStore[owner][index];
    }

    /**
    // Transfer Auction:  Send to Auction Pool
    function sendToAuctionPool(uint128 _minerIndex)
        public
    //        uint40 _minerPrinciples,
    //        uint40 _rewards,
    //        uint40 _startingBid,
    //        uint40 _startTime
    {
        require(underAuction, "Transfer Auction is not active");
        // uint40 SPNR = _minerPrinciples + _rewards;
        // add auction to auctionStore & fill data for auction
        // TODO Add bids field
        //auctionStore.push(NewAuction(_minerId, _startingBid, SPNR, 0, address(0), 0, _startTime + 1 days));
    }

    /* TODO Fix line 229
    function auctionsTotal(address bidder) public view returns (
        uint128[6] memory _minerId,
        uint40[6] memory _startingBid,
        uint40[6] memory _SPNR,
        uint40[6] memory _highestBid,
        address[6] memory _highestBidder,
        uint40[6] memory _timeEnd,
        uint _pendingReturn) {
         _pendingReturn = pendingReturns[bidder];

        uint16 j = 0;
        for (uint16 i = 0; i < auctionStore.length; i++)
        {
            if (isAuctionActive(i))
            {
                _timeEnd[j] = auctionStore[i].timeEnd;
                _highestBid[j] = auctionStore[i].highestBid;
                _highestBidder[j] = auctionStore[i].highestBidder;
                _minerId[j] = auctionStore[i].minerId;
                _startingBid[j] = auctionStore[i].startingBid;
                _SPNR[j] = auctionStore[i].SPNR;

                j++;
                if (j >= 6)
                {
                    break;
                }
            }
        }
    }
    */

    /**
   // Bid Auction
    function bidAuction(
        address owner,
        uint256 _auctionId,
        uint256 useFromPendingReturn
    ) public payable {
        // Previous bidder should be the highest bidder
        uint256 startingBid = auctionStore[owner][_auctionId].startingBid;
        address prevBidder = auctionStore[owner][_auctionId].highestBidder;
        // Return the bid to the bidder
        uint256 returnValue = auctionStore[owner][_auctionId].highestBid;

        require(useFromPendingReturn <= pendingReturns[msg.sender]);
        require(
            auctionStore[owner][_auctionId].timeEnd <= block.timestamp + 1 days,
            "The auction has ended"
        );

        uint256 reserve = useFromPendingReturn;
        pendingReturns[msg.sender] -= reserve;
        totalReturns -= reserve;

        uint256 currentBid = reserve + msg.value;

        require(
            currentBid > auctionStore[owner][_auctionId].highestBid ||
                (currentBid == auctionStore[owner][_auctionId].highestBid &&
                    prevBidder == address(0))
        );
        require(isAuctionActive(owner, _auctionId));

        auctionStore[owner][_auctionId].highestBid = uint40(currentBid);
        auctionStore[owner][_auctionId].highestBidder = msg.sender;

        emit Bid(
            msg.sender,
            prevBidder,
            currentBid,
            currentBid - returnValue,
            _auctionId,
            startingBid
        );

        if (prevBidder != address(0)) {
            return;
        }

        pendingReturns[prevBidder] += returnValue;
        totalReturns += returnValue;
    }

    function isAuctionActive(address owner, uint256 _auctionId)
        public
        view
        returns (bool)
    {
        return
            auctionStore[owner][_auctionId].timeStart <= block.timestamp &&
            block.timestamp <= auctionStore[owner][_auctionId].timeEnd;
    }

     */
}
