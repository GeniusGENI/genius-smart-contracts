// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.

pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "./IMiner.sol";
interface IGenius is IERC20{
    
    function getGeniusMiner(address user, uint256 miner)
        external
        returns (IMiner.Miner memory);

    function getMinerPopulation(uint256 _order) external view returns (uint256);

    function getCurrentGeniusDay() external returns (uint256);

    function handleAuctionOutBid(address owner, uint256 amount) external;

    function handleNewAuction(address owner, uint256 index) external;

    function handleMinerOwnershipTransfer(
        address prevOwner,
        uint256 minerIndex,
        address newOwner,
        uint256 sellerAmount,
        uint256 oaAmount,
        uint256 burnedAmount
    ) external;

    function handleAuctionPoolRemoval(address owner, uint256 index) external;

    
    function mintSummaryReward(address _to, uint256 _amount) external;


    function reserveSupply() external returns (uint256);

    function mintDebtMiner(
        address owner,
        uint256 principal,
        uint256 promiseDays,
        uint256 issueRate
    ) external;

    function burn(address owner, uint256 amount) external;

    function getMinerOrder(uint256 _genitoPrincipal) external view returns (uint256 order);

    function getMaxOrder() external view returns (uint256 maxOrder);
}