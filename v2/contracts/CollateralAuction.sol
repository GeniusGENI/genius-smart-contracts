// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
import "./GeniusCore.sol";

interface ICollateralVault {
    function price() external returns(uint256);
}

contract CollateralAuction is GeniusCore {

    using Counters for Counters.Counter;

    error ErrorInvalidCollateral();
    error ErrorUnauthorized();

    address public collateralVault;

    address[] public collateralList;

    mapping(address => bool) public approvedCollateral;

    mapping(address => uint256[]) _collateralAuctionUserStore;
    mapping(uint256 => CollateralAuctionStore) _collateralAuctionPool;

    uint256 private _auctionPoolSize;

    struct CollateralAuctionStore{
        uint160 owner;
        uint24 minerIndex;
        uint24 totalBids;
        uint40 end;
        uint8 overage;
        uint160 collateral;
        uint96 highestBid;
        uint160 highestBidder;
        uint96 reserved;
    }

    event MinerAuctionOffered(
        address indexed powner,
        uint256 indexed minerIndex
    );

    event MinerAuctionCancel(
        address indexed powner,
        uint256 indexed minerIndex
    );

    event CollateralAuctionFirstBid(
        address indexed powner,
        uint256 indexed minerIndex,
        address indexed bidder,
        uint256 amount,
        uint256 expiration
    );

    event CollateralAuctionBid(
        address indexed powner,
        uint256 indexed minerIndex,
        address priorBidder,
        address indexed bidder,
        uint256 amount,
        uint256 newExpiration
    );

    event MinerCollateralAuctionTransfer(
        address indexed powner,
        uint256 indexed minerIndex,
        address indexed newOwner,
        uint256 newMinerIndex,
        uint256 winningBid,
        uint256 pownerTokens,
        uint256 extraRevenue
    );

    function approveCollateral(address collateral) public {
        //TODO check if msg.sender is approved
        approvedCollateral[collateral] = true;
        collateralList.push(collateral);
    }

    function startCollateralAuction(uint256 minerIndex, address collateral) public {
        if (!approvedCollateral[collateral]) revert ErrorInvalidCollateral();
        
        uint256 auctionId = ++_auctionPoolSize;
        _collateralAuctionPool[auctionId] = CollateralAuctionStore({
            owner: uint160(msg.sender),
            minerIndex: uint24(minerIndex),
            totalBids: 0,
            end: 0,
            overage: 0,
            collateral: uint160(collateral),
            highestBid: 0,
            highestBidder: 0,
            reserved: 0
        });

        emit MinerAuctionOffered(msg.sender, auctionId);
    }

    function bidOnCollateralAuction(uint256 auctionId) public nonReentrant {

    }
  
}
