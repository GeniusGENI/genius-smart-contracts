// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

interface IGenius {
    function reservedSupply() external returns (uint256);
}

contract Treasury {
    using SafeERC20 for IERC20;

    // NOTE: genius contract interface
    IGenius immutable geni;

    // NOTE: owner = genius contract
    address public immutable owner;
    // NOTE: same oa beneficiary as the genius contract
    address public immutable oa;

    /** CONSTANTS */
    uint256 public ISSUE_PUMP = 1618033988749894848205;
    uint256 public DAILY_DECAY = 90169943749474241022;
    // NOTE: this assumes PHI^-1 = 1/PHI
    uint256 public SETTLEMENT_DECAY = 618033988749894848204;
    uint256 public PHI_PRECISION = 1000000000000000000000;

    /** variables */
    uint256 public lastBorrowRate;
    uint256 public lastSettleRate;

    mapping(address => Collateral) public collateral;
    mapping(address => bool) public activeCollaterals;

    /** Data Structure */
    struct Collateral {
        uint256 lastUpdate;
        uint256 dec;
        bool active;
        uint256 total;
        uint256 issuedGenitos;
        uint256 settledGenitos;
        uint256 completedGenitos;
        uint256 latestIssueBidRate;
    }

    constructor(address genius, address beneficiary) {
        owner = genius;
        geni = IGenius(genius);

        oa = beneficiary;
    }

    /** @notice OA functions */

    function endCollateral(address token) external {
        require(msg.sender == oa, "Unauthorized");

        collateral[token].active = false;
    }

    function resumeCollateral(address token) external {
        require(msg.sender == oa, "Unauthorized");

        collateral[token].active = true;
    }

    function beginCollateral(address token, uint256 initRate, uint256 decimals) external {
        require(msg.sender == oa, "Unauthorized");
        require(!activeCollaterals[token], "Active");

        collateral[token] = Collateral({
            active: true,
            dec: decimals,
            lastUpdate: block.timestamp,
            total: 0,
            issuedGenitos: 0,
            settledGenitos: 0,
            completedGenitos: 0,
            latestIssueBidRate: initRate
        });

        activeCollaterals[token] = true;
    }

    /** @notice PUBLIC FACING 
        * @return val current issue rate
        * @return dec current issue decimals
    */
    function issueRate(address token) public view returns (uint256 val, uint256 dec) {
        (val, dec) = _issueRate(token);
    }
 
    function _issueRate(address token) internal view returns (uint256 val, uint256 dec) {
        require(activeCollaterals[token], "Inactive");

        Collateral memory col = collateral[token];

        uint256 daysSinceLastIssue = (block.timestamp - col.lastUpdate) / 1 days;

        if (daysSinceLastIssue == 0) return (0, 0);

        return (
            // if daysSinceLastIssue = 1, it would just return itself, wouldnt it?
            col.latestIssueBidRate * ((PHI_PRECISION - DAILY_DECAY) ** (daysSinceLastIssue)) * col.dec / PHI_PRECISION , col.dec
        );
    }

    function settleMentRate(address token) internal view returns (uint256 val, uint256 dec) {
        (val, dec) = _settlementRate(token);
    }


    function _settlementRate(address token) internal view returns (uint256 val, uint256 dec) {
        require(activeCollaterals[token], "Inactive");

        Collateral memory col = collateral[token];

        if (col.settledGenitos >= col.issuedGenitos) return (0,0);

        return (col.total / (col.issuedGenitos - col.settledGenitos), col.dec);
    }
}
