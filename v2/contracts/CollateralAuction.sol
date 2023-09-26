// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/utils/Counters.sol";
import "./GeniusCore.sol";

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

contract CollateralAuction is GeniusCore {

    error ErrorInvalidCollateral();
    error ErrorUnauthorized();


    address[] public collateralList;

    mapping(address => bool) public approvedCollateral;

    struct AuctionStore{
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
        address indexed pOwner,
        uint256 indexed minerIndex
    );

    event MinerAuctionCancel(
        address indexed pOwner,
        uint256 indexed minerIndex
    );

    event AuctionFirstBid(
        address indexed pOwner,
        uint256 indexed minerIndex,
        address indexed bidder,
        uint256 amount,
        uint256 expiration
    );

    event AuctionBid(
        address indexed pOwner,
        uint256 indexed minerIndex,
        address pBidder,
        address indexed bidder,
        uint256 amount,
        uint256 newExpiration
    );

    event MiningAuctionTransfer(
        address indexed pOwner,
        uint256 indexed minerIndex,
        address indexed newOwner,
        uint256 newMinerIndex,
        uint256 winningBid,
        uint256 pOwnerTokens,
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
