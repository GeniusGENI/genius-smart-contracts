// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

interface IGenius {
    function _reservedSupply() external returns (uint256);

    function mintDebtMiner(
        address owner,
        uint256 principal,
        uint256 promiseDays,
        uint256 issueRate,
        address collateralToken
    ) external;

    function burn(address owner, uint256 amount) external;

    function getGeniusMiner(address user, uint256 miner)
        external
        returns (IMiner.Miner memory);

    function getCurrentGeniusDay() external returns (uint256);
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
        uint256 debtIssueRate;
        //for Policy below, true == advanced, false (default) == simple
        bool policy;
        bool auctioned;
    }
}

contract StabilityPool {
    using SafeERC20 for IERC20;

    // NOTE: genius contract interface
    IGenius immutable geni;
    address public immutable geniusContractAddress;

    // NOTE: same oa grantor as the genius contract
    address public oaGrantor;
    address public oaBeneficiary;

    /** CONSTANTS */

    // PHI^(1/3)
    uint256 public constant PHI_ISSUE_PUMP = 1173984996705328499513278000;
    // PHI^-5
    uint256 public constant PHI_DAILY_DECAY = 90169943749474241022934171;
    // PHI^1.275
    uint256 public constant PHI_SETTLEMENT_PERC_FEE = 1846967448267348537935309369;
    uint256 public constant PHI_NPOW_3 = 236067977499789696409173668;
    uint256 public constant PHI_NPOW_2 = 381966011250105151795413165;

    uint256 public constant PHI_PRECISION = 1000000000000000000000000000;

    // Maximum possible debt
    uint256 public constant MAX_ISSUED_GENITOS = 2**256 - 1;

    // GENIUS PRECISION
    uint256 public constant GENIUS_PRECISION = 10**9;


    /** variables */
    mapping(address => Collateral) public collateral;
    mapping(address => bool) public activeCollaterals;
    mapping(address => mapping(uint256 => address)) public collateralMiner;
    mapping(address => mapping(uint256 => uint256)) public collateralMinerTracker;

    address[] public collateralPool;

    // this counter tracks every time a collateral's issued amount of genitos is reset, in order to prevent overflow
    uint256 public issuedGenitosTracker;

    /** Data Structure */

    struct Collateral {
        uint256 lastIssuance;
        uint256 dec;
        uint256 issuedGenitos;
        uint256 settledGenitos;
        uint256 completedGenitos;
        uint256 latestIssueBidRate;
    }

    

    // NOTE: REMOVE FOR PRODUCTION
    bool BETA_MODE = true;

    constructor(address genius, address _oaGrantor, address beneficiary) {
        geniusContractAddress = genius;
        geni = IGenius(genius);
        oaGrantor = _oaGrantor;
        oaBeneficiary = beneficiary;
    }

    /** @notice OA functions */

    function setOaBeneficiary(address beneficiary) external {
        require(msg.sender == geniusContractAddress, "Unauthorized");
        oaBeneficiary = beneficiary;
    }

    function setOaGrantor(address grantor) external {
        require(msg.sender == geniusContractAddress, "Unauthorized");
        oaGrantor = grantor;
    }

    function endCollateral(address collateralToken) external {
        require(msg.sender == oaGrantor, "Unauthorized");
        require(activeCollaterals[collateralToken], "Inactive");

        activeCollaterals[collateralToken] = false;
    }

    function resumeCollateral(address collateralToken) external {
        require(msg.sender == oaGrantor, "Unauthorized");
        require(!activeCollaterals[collateralToken], "Inactive");

        activeCollaterals[collateralToken] = true;
    }

    function beginCollateral(
        address collateralToken,
        uint256 initRate,
        uint256 decimals
    ) external {
        require(msg.sender == oaGrantor, "Unauthorized");
        require(!activeCollaterals[collateralToken], "Active");

        collateral[collateralToken] = Collateral({
            dec: decimals,
            lastIssuance: block.timestamp,
            issuedGenitos: 0,
            settledGenitos: 0,
            completedGenitos: 0,
            latestIssueBidRate: initRate
        });

        activeCollaterals[collateralToken] = true;
        collateralPool.push(collateralToken);
    }

    /** @notice PUBLIC FACING
     * @return val current issue rate
     */
    function issueRate(address collateralToken) public view returns (uint256) {
        return _issueRate(collateralToken);
    }

    function _issueRate(address collateralToken) internal view returns (uint256 val) {
        require(activeCollaterals[collateralToken], "Inactive");

        Collateral memory col = collateral[collateralToken];

        uint256 daysSinceLastIssue;
        
        // TODO REMOVE TEST LOGIC FOR PRODUCTION
        if(BETA_MODE) {
            daysSinceLastIssue = (block.timestamp - col.lastIssuance) / 1 minutes;
        } else {
            daysSinceLastIssue = (block.timestamp - col.lastIssuance) / 1 days;
        }

        if (daysSinceLastIssue == 0) return (0);

        return
            // if daysSinceLastIssue = 1, it would just return itself, wouldnt it?
            (col.latestIssueBidRate *
                ((PHI_PRECISION - PHI_DAILY_DECAY)**(daysSinceLastIssue)) *
                col.dec) / PHI_PRECISION;
    }

    function settlementRate(address collateralToken) public view returns (uint256) {
        return _settlementRate(collateralToken);
    }

    function _settlementRate(address collateralToken) internal view returns (uint256) {
        require(activeCollaterals[collateralToken], "Inactive");

        Collateral memory col = collateral[collateralToken];

        if (col.settledGenitos >= col.issuedGenitos) return (0);

        return (IERC20(collateralToken).balanceOf(address(this)) /
            (((col.issuedGenitos - col.settledGenitos) * col.dec) / GENIUS_PRECISION));
    }

    function issueGeniusDebt(
        address collateralToken,
        uint256 geniusDebtAmount,
        uint256 promiseDays
    ) external {
        require(activeCollaterals[collateralToken], "Inactive");

        uint256 rSupply = geni._reservedSupply();

        // maxiumum transaction debt
        require(geniusDebtAmount <= _maxTxDebt(rSupply));

        Collateral storage col = collateral[collateralToken];

        require(col.issuedGenitos < MAX_ISSUED_GENITOS, "Maximum debt reached");

        uint256 totalUnsettledDebt;
        for (uint256 i; i < collateralPool.length; i++) {
            Collateral memory c = collateral[collateralPool[i]];
            if (activeCollaterals[collateralPool[i]]) totalUnsettledDebt += c.issuedGenitos - c.settledGenitos;
        }

        require(_maxSystemDebt(rSupply) > totalUnsettledDebt, "Request smaller amount");

        uint256 availableDebt = _maxSystemDebt(rSupply) -
            totalUnsettledDebt;

        uint256 newIssuedGenitos = availableDebt <= geniusDebtAmount
            ? availableDebt
            : geniusDebtAmount;

        newIssuedGenitos = newIssuedGenitos <= _maxTxDebt(rSupply)
            ? newIssuedGenitos
            : _maxTxDebt(rSupply);

        newIssuedGenitos = newIssuedGenitos + newIssuedGenitos >= MAX_ISSUED_GENITOS ? (newIssuedGenitos + newIssuedGenitos - MAX_ISSUED_GENITOS) : newIssuedGenitos;

        uint256 rate = _issueRate(collateralToken);

        col.issuedGenitos += newIssuedGenitos;
        col.latestIssueBidRate =
            (col.latestIssueBidRate * PHI_ISSUE_PUMP) /
            PHI_PRECISION;

        geni.mintDebtMiner(msg.sender, newIssuedGenitos, promiseDays, rate, collateralToken);

        IERC20(collateralToken).safeTransferFrom(msg.sender, address(this), newIssuedGenitos * rate * col.dec / GENIUS_PRECISION);
    }

    function settleGeniusDebt(address collateralToken, uint256 amount, uint256 _settlementFeeDays) public {
        require(activeCollaterals[collateralToken], "Inactive");

        Collateral storage col = collateral[collateralToken];
        uint256 unsettledDebt = col.issuedGenitos - col.settledGenitos;
        uint256 settlementAmount = amount <= unsettledDebt
            ? amount
            : unsettledDebt;

        // _settlementFeeDays could potentially be zero...
        uint256 settlementFee = _settlementFeeDays <= 359 ? PHI_SETTLEMENT_PERC_FEE / 100 : (PHI_SETTLEMENT_PERC_FEE * _settlementFeeDays / 180) / 100;

        uint256 rate = _settlementRate(collateralToken);

        uint256 colAmount = settlementAmount * rate * col.dec / GENIUS_PRECISION;

        uint256 toBeneficiary = colAmount * settlementFee / PHI_PRECISION;

        // TODO check math
        // toSender = colAmount * (1 - PHI^1.275/100) <--equivalence-->  toSender = colAmount * 100 - PHI^1.275 * colAmount
        uint256 toSender = colAmount - toBeneficiary;
            
        IERC20 IToken = IERC20(collateralToken);

        IToken.safeTransfer(msg.sender, toSender);
        if(oaBeneficiary != address(this)) {
            IToken.safeTransfer(oaBeneficiary, toBeneficiary);
        }

        geni.burn(msg.sender, settlementAmount);
        col.settledGenitos -= settlementAmount;
    }

    function clearGeniusDebt(
        address collateralToken,
        address minerOwner,
        uint256 minerIndex
    ) external {
        IMiner.Miner memory miner = geni.getGeniusMiner(minerOwner, minerIndex);
        uint256 currentGeniusDay = geni.getCurrentGeniusDay();

        uint256 promiseEndDay = miner.startDay + miner.promiseDays;
        uint256 daysServed = promiseEndDay;

        daysServed = daysServed < currentGeniusDay
            ? daysServed
            : currentGeniusDay;

        daysServed = daysServed - miner.startDay;

        require(daysServed >= miner.promiseDays, "Error::EEM");

        Collateral storage col = collateral[collateralToken];

        uint256 debtPaid;

        if (col.issuedGenitos > col.completedGenitos) {
            debtPaid =
                miner.principal /
                (col.issuedGenitos - col.completedGenitos);
        }

        if (col.settledGenitos > col.completedGenitos) {
            debtPaid = debtPaid * (col.settledGenitos - col.completedGenitos);
        }

        uint256 owed = miner.principal - debtPaid;

        uint256 rate = _settlementRate(collateralToken);

        uint256 settleRate;

        if (rate <= miner.debtIssueRate) {
            settleRate = rate;
        } else {
            settleRate = miner.debtIssueRate;
        }

        owed = owed * settleRate;
        // toSender = colAmount * (1 - PHI/100) <--equivalence-->  toSender = colAmount * 100 - PHI * colAmount
        uint256 toSender = owed * 100 - ((PHI_ISSUE_PUMP * owed) / PHI_PRECISION);

        IERC20 IToken = IERC20(collateralToken);

        IToken.safeTransfer(msg.sender, toSender);
        IToken.safeTransfer(oaBeneficiary, owed - toSender);

        col.settledGenitos -= owed;
        col.completedGenitos -= miner.principal;

        if (
            col.issuedGenitos == 0 &&
            col.issuedGenitos == col.settledGenitos &&
            col.issuedGenitos == col.completedGenitos
        ) {
            // reset
            col.issuedGenitos = 0;
            col.completedGenitos = 0;
            col.settledGenitos = 0;
            issuedGenitosTracker++;
        }
    }

    function newCollateralMiner(address owner, address token, uint256 minerIndex) external {
        require(msg.sender == geniusContractAddress, "Unauthorized");

        collateralMiner[owner][minerIndex] = token;
        collateralMinerTracker[owner][minerIndex] = issuedGenitosTracker;
    }

    function getMinerColAddress(address owner, uint256 minerIndex) external view returns (address) {
        return collateralMiner[owner][minerIndex];
    }

    /** Public functions */

    function _availableDebtTotal(uint256 reservedSupply) internal view returns(uint256) {

        uint256 totalUnsettledDebt;
        for (uint256 i; i < collateralPool.length; i++) {
            Collateral memory c = collateral[collateralPool[i]];
            if (activeCollaterals[collateralPool[i]]) totalUnsettledDebt += c.issuedGenitos - c.settledGenitos;
        }

        return (reservedSupply * PHI_NPOW_3 / PHI_PRECISION) - totalUnsettledDebt;
    }

    function availableDebtTotal(uint256 reservedSupply) external view returns(uint256) {
        return _availableDebtTotal(reservedSupply);
    }

    function availableDebtPerCollateralToken(address token) external view returns(uint256) {
        if (activeCollaterals[token]) {
            Collateral memory c = collateral[token];
            return c.issuedGenitos - c.settledGenitos;
        } else {
            return 0;
        }
    }

    function _maxSystemDebt(uint256 reservedSupply) internal view returns(uint256) {
        return reservedSupply * PHI_NPOW_3 / PHI_PRECISION;

    }

    function maxSystemDebt(uint256 reservedSupply) external view returns (uint256) {
        return _maxSystemDebt(reservedSupply);
    }

    function _maxTxDebt(uint256 reservedSupply) internal view returns(uint256) {
        return reservedSupply * PHI_NPOW_2 / (100 * PHI_PRECISION);
    }

    function maxTxDebt(uint256 reservedSupply) external view returns(uint256) {
        return _maxTxDebt(reservedSupply);
    }

    function _getNewIssuedGenitos(uint256 reservedSupply,address collateralToken, uint256 geniusDebtAmount) internal view returns(uint256 newIssuedGenitos) {
       // maxiumum transaction debt
        require(geniusDebtAmount <= _maxTxDebt(reservedSupply));

        Collateral storage col = collateral[collateralToken];

        require(col.issuedGenitos < MAX_ISSUED_GENITOS, "Maximum debt reached");

        uint256 totalUnsettledDebt;
        for (uint256 i; i < collateralPool.length; i++) {
            Collateral memory c = collateral[collateralPool[i]];
            if (activeCollaterals[collateralPool[i]]) totalUnsettledDebt += c.issuedGenitos - c.settledGenitos;
        }

        require(_maxSystemDebt(reservedSupply) > totalUnsettledDebt, "Request smaller amount");

      uint256 availableDebt = _maxSystemDebt(reservedSupply) -
            totalUnsettledDebt;

        newIssuedGenitos = availableDebt <= geniusDebtAmount
            ? availableDebt
            : geniusDebtAmount;

        newIssuedGenitos = newIssuedGenitos <= _maxTxDebt(reservedSupply)
            ? newIssuedGenitos
            : _maxTxDebt(reservedSupply);

        newIssuedGenitos = newIssuedGenitos + newIssuedGenitos >= MAX_ISSUED_GENITOS ? (newIssuedGenitos + newIssuedGenitos - MAX_ISSUED_GENITOS) : newIssuedGenitos;
    }

    function getNewIssuedGenitos(uint256 reservedSupply,address collateralToken, uint256 geniusDebtAmount) external view returns(uint256) {
        return _getNewIssuedGenitos(reservedSupply, collateralToken, geniusDebtAmount);
    }
}
