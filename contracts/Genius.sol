pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";


contract Genius is ERC20 {



    struct NewAuction {
        uint128 minerId;
        uint40 startingBid;
        uint40 SPNR;
        uint40 highestBid;
        address highestBidder;
        uint40 timeStart;
        uint40 timeEnd;

    } 

    NewAuction[] public auctionStore;

    event Bid(
        address indexed bidder, 
        address indexed prevBidder, 
        uint value, 
        uint returnValue,
        uint addedValue, 
        uint auction
    );


    bool public underAuction;
    bool public transferAuctionStatus;


    mapping(address => uint) public pendingReturns;
    uint public totalReturns;


    // Origin Address Wallet
    address originAccountPrivileged;
    address originAddress;

    // OA Role
    constructor(address _originAccountPrivileged, address _originAddress) ERC20("Genius", "GENI") {
        originAccountPrivileged = (_originAccountPrivileged);
        originAddress = (_originAddress);
    }

    modifier onlyIfTransferAuctionActive {
        _;
    }

    // Change current Oa address / Must be the current OA to run this function
    function changeOa(address _originAddress) public {
        require(msg.sender == originAccountPrivileged, "The sender is not approved to change origin account");
        originAddress = _originAddress;
    }

    function isAuctionActive(uint _auctionId) public view returns (bool) {
        return auctionStore[_auctionId].timeStart <= block.timestamp && block.timestamp <= auctionStore[_auctionId].timeEnd;

    }
    function setUnderAuction(bool _set) public {
        underAuction = _set;
    }

    // Change Oa Account / Grants OA_ROLE to run changeOa function
    function changeOaAccount(address _originAccountPrivileged) public {
        originAccountPrivileged = _originAccountPrivileged;
    }    

    // Transfer Auction /  Start the transfer auction 
    function beginTransferAuction(uint128 _minerId, uint40 _minerPrinciples, uint40 _rewards, uint40 _startingBid, uint40 _startTime, uint40 _duration) public {
        require(underAuction, "Transfer Auction is not active");
        uint40 SPNR = _minerPrinciples + _rewards;
        // add auction to auctionStore & fill data for auction
        auctionStore.push(NewAuction(_minerId, _startingBid, SPNR, 0, address(0), 0, _startTime + _duration));
    }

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

    // Bid Auction
    function bidAuction(uint _auctionId) public onlyIfTransferAuctionActive {

        // Previous bidder should be the highest bidder
        address prevBidder = auctionStore[_auctionId].highestBidder;
        // Return the bid to the bidder
        uint returnValue = auctionStore[_auctionId].highestBid;

        require(auctionStore[_auctionId].timeEnd <= block.timestamp + 1 days, "The auction has not ended yet");
        


    }

    // Returns the Active Oa
    function activeOaAccountPrivileged() public view returns(address) {
        return originAccountPrivileged;
    }

    function activeOa() public view returns(address) {
        return originAddress;
    }

}

    


