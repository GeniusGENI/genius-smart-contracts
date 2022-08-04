// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

interface IGenius {
    function reservedSupply() external returns (uint256);

    function mintDebtMiner(
        address owner,
        uint256 principal,
        uint256 promiseDays,
        uint256 issueRate
    ) external returns (uint256);

    function burn(address owner, uint256 amount) external;

    function getGeniusMiner(address user, uint256 miner)
        external
        returns (IMiner.Miner memory);
}

interface IMiner {
    struct Miner {
        uint256 principal; // in genitos (10^9)
        uint256 promiseDays;
        uint256 shareRate;
        uint256 rewardShares;
        uint256 startDay;
        uint256 lemClaimDay;
        uint256 penaltyDelta;
        //for Policy below, true == advanced, false (default) == simple
        bool policy;
        bool auctioned;
    }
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
    uint256 public maxSystemDebt;

    mapping(address => Collateral) public collateral;
    mapping(address => bool) public activeCollaterals;
    mapping(address => CollateralizedMiner[]) collateralizedMiners;

    address[] public collateralPool;

    /** Data Structure */
    struct Collateral {
        uint256 lastIssuance;
        uint256 dec;
        bool active;
        uint256 issuedGenitos;
        uint256 settledGenitos;
        uint256 completedGenitos;
        uint256 latestIssueBidRate;
    }

    struct CollateralizedMiner {
        bool active;
        address owner;
        address collateralAddress;
        uint256 minerIndex;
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

    function beginCollateral(
        address token,
        uint256 initRate,
        uint256 decimals
    ) external {
        require(msg.sender == oa, "Unauthorized");
        require(!activeCollaterals[token], "Active");

        collateral[token] = Collateral({
            active: true,
            dec: decimals,
            lastIssuance: block.timestamp,
            issuedGenitos: 0,
            settledGenitos: 0,
            completedGenitos: 0,
            latestIssueBidRate: initRate
        });

        activeCollaterals[token] = true;
        collateralPool.push(token);
    }

    /** @notice PUBLIC FACING
     * @return val current issue rate
     * @return dec current issue decimals
     */
    function issueRate(address token)
        public
        view
        returns (uint256 val, uint256 dec)
    {
        (val, dec) = _issueRate(token);
    }

    function _issueRate(address token)
        internal
        view
        returns (uint256 val, uint256 dec)
    {
        require(activeCollaterals[token], "Inactive");

        Collateral memory col = collateral[token];

        uint256 daysSinceLastIssue = (block.timestamp - col.lastIssuance) /
            1 days;

        if (daysSinceLastIssue == 0) return (0, 0);

        return (
            // if daysSinceLastIssue = 1, it would just return itself, wouldnt it?
            (col.latestIssueBidRate *
                ((PHI_PRECISION - DAILY_DECAY)**(daysSinceLastIssue)) *
                col.dec) / PHI_PRECISION,
            col.dec
        );
    }

    function settleMentRate(address token)
        internal
        view
        returns (uint256 val, uint256 dec)
    {
        (val, dec) = _settlementRate(token);
    }

    function _settlementRate(address token)
        internal
        view
        returns (uint256 val, uint256 dec)
    {
        require(activeCollaterals[token], "Inactive");

        Collateral memory col = collateral[token];

        if (col.settledGenitos >= col.issuedGenitos) return (0, 0);

        return (
            IERC20(token).balanceOf(address(this)) /
                (((col.issuedGenitos - col.settledGenitos) * col.dec) / 10**9),
            col.dec
        );
    }

    function issueGeniusDebt(
        address token,
        uint256 amount,
        uint256 promiseDays
    ) external {
        require(activeCollaterals[token], "Inactive");

        uint256 rSupply = geni.reservedSupply();

        require(amount <= rSupply / 100);

        Collateral storage col = collateral[token];

        uint256 totalUnsettledDebt;
        for (uint256 i; i < collateralPool.length; i++) {
            Collateral memory c = collateral[collateralPool[i]];
            totalUnsettledDebt += c.issuedGenitos - c.settledGenitos;
        }

        uint256 availableDebt = ((rSupply * PHI_PRECISION) / ISSUE_PUMP) -
            totalUnsettledDebt;

        uint256 newIssuedGenitos = availableDebt <= amount
            ? availableDebt
            : amount;

        newIssuedGenitos = newIssuedGenitos <= rSupply / 100
            ? newIssuedGenitos
            : rSupply / 100;

        (uint256 rate, uint256 dec) = _issueRate(token);

        CollateralizedMiner memory miner = CollateralizedMiner({
            owner: msg.sender,
            active: true,
            minerIndex: geni.mintDebtMiner(
                msg.sender,
                newIssuedGenitos,
                promiseDays,
                rate
            ),
            collateralAddress: token
        });

        collateralizedMiners[msg.sender].push(miner);

        uint256 colAmount;

        if (dec == 9) colAmount = newIssuedGenitos * rate;
        else colAmount = (newIssuedGenitos * rate * col.dec) / 10**9;

        IERC20(token).safeTransferFrom(msg.sender, address(this), colAmount);

        col.issuedGenitos += newIssuedGenitos;
        col.latestIssueBidRate =
            (col.latestIssueBidRate * ISSUE_PUMP) /
            PHI_PRECISION;
    }

    function settleGeniusDebt(address token, uint256 amount) public {
        require(activeCollaterals[token], "Inactive");

        Collateral storage col = collateral[token];
        uint256 unsettledDebt = col.issuedGenitos - col.settledGenitos;
        uint256 settlementAmount = amount <= unsettledDebt
            ? amount
            : unsettledDebt;

        (uint256 rate, uint256 dec) = _settlementRate(token);

        uint256 colAmount;

        if (dec == 9) colAmount = settlementAmount * rate;
        else colAmount = (settlementAmount * rate * col.dec) / 10**9;

        // TODO check math
        // toSender = colAmount * (1 - PHI/100) <--equivalence-->  toSender = colAmount * 100 - PHI * colAmount
        uint256 toSender = colAmount *
            100 -
            ((ISSUE_PUMP * colAmount) / PHI_PRECISION);
        uint256 toBeneficiary = colAmount - toSender;

        IERC20 iToken = IERC20(token);

        iToken.safeTransfer(msg.sender, toSender);
        iToken.safeTransfer(oa, toBeneficiary);
        geni.burn(msg.sender, settlementAmount);
        col.settledGenitos -= settlementAmount;
    }
}
