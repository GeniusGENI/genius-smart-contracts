// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
import "./GeniusCore.sol";

contract CollateralAuction is GeniusCore {

    error ErrorInvalidCollateral();
    error ErrorUnauthorized();

    address[] public collateralList;

    mapping(address => bool) public approvedCollateral;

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

    function startCollateralAuction(uint256 minerIndex, address collateral) public nonReentrant {
        if (!approvedCollateral[collateral]) revert ErrorInvalidCollateral();
    }
  
}
