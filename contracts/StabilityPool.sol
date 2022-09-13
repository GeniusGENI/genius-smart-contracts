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

    function deltaPenaltyCounter(uint256 principal) external returns (uint256);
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

    /** CONSTANTS */

    // PHI^(1/3)
    uint256 public constant PHI_POW_0_333 = 1173984996705328499513278000;
    // PHI^-5
    uint256 public constant PHI_DAILY_DECAY = 90169943749474241022934171;
    // PHI^1.275
    uint256 public constant PHI_POW_1_275 = 1846967448267348537935309369;
    uint256 public constant PHI_NPOW_3 = 236067977499789696409173668;
    uint256 public constant PHI_NPOW_2 = 381966011250105151795413165;

    // Phi precision: 10 ** 27
    uint256 public constant PHI_PRECISION = 1000000000000000000000000000;
    
    // Penalty Counter Precision: 10 ** 12
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;

    // Maximum possible debt per Debt Round Epoch; the collateral's
    // issuedGenitos property counter cannot be larger than this number until
    // all Genius debt is settled.
    uint256 public constant MAX_ISSUED_GENITOS = 2**254 - 1;

    // GENIUS PRECISION
    uint256 public constant GENIUS_PRECISION = 10**9;

    uint256[] public PHI_DECAY_DAY = [
        1_000_000_000_000_000_000_000_000_000,
        909_830_056_250_526_000_000_000_000,
        827_790_731_256_835_000_000_000_000,
        753_148_887_583_070_000_000_000_000,
        685_237_494_754_726_000_000_000_000,
        623_449_668_397_661_000_000_000_000,
        567_233_246_867_616_000_000_000_000,
        516_085_856_904_731_000_000_000_000,
        469_550_424_217_732_000_000_000_000,
        427_211_088_878_478_000_000_000_000,
        388_689_489_025_154_000_000_000_000,
        353_641_379_663_744_000_000_000_000,
        321_753_556_351_978_000_000_000_000,
        292_741_056_274_527_000_000_000_000,
        266_344_611_697_091_000_000_000_000,
        242_328_333_042_389_000_000_000_000,
        220_477_600_883_053_000_000_000_000,
        200_597_148_013_409_000_000_000_000,
        182_509_314_460_735_000_000_000_000,
        166_052_459_842_055_000_000_000_000
    ];

    /** variables */

    uint256 public totalIssuedGenitos;
    uint256 public totalSettledGenitos;
    uint256 public totalClearedGenitos;

    mapping(address => Collateral) public collateral;
    mapping(address => bool) public activeCollaterals;
    mapping(address => mapping(uint256 => address)) public minerCollateralToken;
    // mapping(address => mapping(uint256 => uint256)) public minerCollateralTracker;

    address[] public collateralPool;

    // this counter tracks every time a collateral's issued amount of genitos is reset, in order to prevent overflow
    uint256 public issuedGenitosTracker;

    /** Data Structure */

    struct Collateral {
        uint256 lastIssuance;
        uint256 dec;
        uint256 issuedGenitos;
        uint256 settledGenitos;
        uint256 clearedGenitos;
        uint256 latestIssueBidRate;
    }

    // NOTE: REMOVE FOR PRODUCTION
    bool BETA_MODE = false;

    constructor(address genius, address _oaGrantor) {
        geniusContractAddress = genius;
        geni = IGenius(genius);
        oaGrantor = _oaGrantor;
    }

    /** @notice OA functions */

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
        collateral[collateralToken].lastIssuance = block.timestamp;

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
            clearedGenitos: 0,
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

        uint256 phiDecayDay = PHI_DECAY_DAY[daysSinceLastIssue < 20 ? daysSinceLastIssue : 19] / (daysSinceLastIssue < 20 ? 1 : 2 ** (daysSinceLastIssue - 19));
        uint256 latestIssueRate = col.latestIssueBidRate * phiDecayDay / PHI_PRECISION;
        return latestIssueRate == 0 ? 1 : latestIssueRate;
    }

    function settlementRate(address collateralToken) public view returns (uint256) {
        return _settlementRate(collateralToken);
    }

    function _settlementRate(address collateralToken) internal view returns (uint256) {
        Collateral memory col = collateral[collateralToken];

        if(IERC20(collateralToken).balanceOf(address(this)) > 0) {
            return IERC20(collateralToken).balanceOf(address(this)) /
            ((col.issuedGenitos - col.settledGenitos) * col.dec / GENIUS_PRECISION);
        }
       
    }

    function issueGeniusDebt(
        address collateralToken,
        uint256 collateralAmount,
        uint256 promiseDays
    ) external {

    //******************************************************************/
        //*** Dai Code ***/
         uint256 rSupply = geni._reservedSupply();
        uint256 maximumTxDebt = _maxTxDebt(rSupply);
        uint256 availableDebt = _maxSystemDebt(rSupply);
     
        require(activeCollaterals[collateralToken], "Inactive");        
        require(collateralAmount > 0, "T");
        require(promiseDays <= 4444 && promiseDays >= 90, "d");
        
        Collateral storage col = collateral[collateralToken];
        require(col.issuedGenitos < MAX_ISSUED_GENITOS, "Maximum debt reached");
        
        uint256 rate = _issueRate(collateralToken);
        uint256 geniusDebtAmount = collateralAmount * GENIUS_PRECISION / rate;

        uint256 newIssuedGenitos = geniusDebtAmount > maximumTxDebt ? maximumTxDebt : geniusDebtAmount;
        newIssuedGenitos = totalIssuedGenitos + newIssuedGenitos > availableDebt ? availableDebt : availableDebt - totalIssuedGenitos;
        newIssuedGenitos = totalSettledGenitos + newIssuedGenitos > MAX_ISSUED_GENITOS ? MAX_ISSUED_GENITOS - totalIssuedGenitos : newIssuedGenitos;

        col.issuedGenitos += newIssuedGenitos;
        col.latestIssueBidRate = PHI_POW_0_333 * geni.deltaPenaltyCounter(newIssuedGenitos) * col.dec / (PHI_PRECISION * PENALTY_COUNTER_PRECISION);

        geni.mintDebtMiner(msg.sender, newIssuedGenitos, promiseDays, rate, collateralToken);

        uint256 amount = newIssuedGenitos * rate / GENIUS_PRECISION;
        require(geniusDebtAmount <= maximumTxDebt);
        require(amount > 0, "StabilityPool: can't be zero");
        IERC20(collateralToken).transferFrom(msg.sender, address(this), amount);
    }

    function newMinerCollateralToken(address owner, address token, uint256 minerIndex) external {
        require(msg.sender == geniusContractAddress, "Unauthorized");

        minerCollateralToken[owner][minerIndex] = token;
    }

    // TODO verify math
    function settleGeniusDebt(address colToken, address owner, uint256 settleAmount, uint256 settleFeeDays) 
        external returns (uint256 minerSettlementAmount)
    {
        // REQUIRE: Unsettled Genius debt (for this Collateral) is >= 0.
        Collateral storage col = collateral[colToken];
        // for an initialized collateral, lastIssuance will always be greater than zero.
        require(col.lastIssuance > 0, "Uninitialized Collateral");
        uint256 availableDebt = col.issuedGenitos - col.settledGenitos;
        require(availableDebt > 0, "No Unsettled Debt");

        // Settlement Amount = MIN(Param:settlementAmount, collateral.issuedGenitos - collateral.settledGenitos)
        minerSettlementAmount = settleAmount <= availableDebt ? settleAmount : availableDebt;

        uint256 colUnlocked = minerSettlementAmount * _settlementRate(colToken);

        // Settlement Fee = Settlement Fee Days <= 359 ? φ^1.275 / 100 : φ^1.275 * FLOOR(Settlement Fee Days / 180, 1) / 100
        uint256 settleFee = settleFeeDays <= 359 ? PHI_POW_1_275 / 100 : PHI_POW_1_275 * (settleFeeDays / 180) / 100;

        uint256 poolFee = colUnlocked * settleFee / PHI_PRECISION;

        col.settledGenitos -= minerSettlementAmount;
        IERC20(address(geni)).safeTransfer(owner, minerSettlementAmount);
        IERC20(colToken).safeTransfer(owner, colUnlocked - poolFee);


        return minerSettlementAmount;

    }

    // TODO verify math
    function _genitosRequiredToClear(address colToken, uint256 principal) 
        internal view returns (uint256 minerSettlementAmount) 
    { 
        Collateral storage col = collateral[colToken];

        uint256 debtShare = ((principal * GENIUS_PRECISION) / (col.issuedGenitos - col.settledGenitos)) / GENIUS_PRECISION;

        uint256 debtAlreadyPaid = debtShare * (col.issuedGenitos - col.clearedGenitos);

        minerSettlementAmount = principal - debtAlreadyPaid;
    }

    // Note: this functionality can only happen when an Advanced Genius Miner is ended.
    // Note: this function assumes the owner is calling from end miner or shutdown miner
    function clearGeniusDebt(
        IMiner.Miner calldata miner,
        uint256 principalAvailable,
        uint256 minerIndex,
        address owner,
        uint256 currentGeniusDay
    ) external returns (uint256 minerSettlementAmount) {
        require(msg.sender == geniusContractAddress, "Unauthorized");

        address colToken = minerCollateralToken[owner][minerIndex];

        minerSettlementAmount = _genitosRequiredToClear(colToken, principalAvailable);

        uint256 settleRate = miner.debtIssueRate <= _settlementRate(colToken) ? miner.debtIssueRate : _settlementRate(colToken);

        // Collateral Unlocked = Miner Settlement Amount * Settlement Rate
        uint256 colUnlocked = minerSettlementAmount * settleRate;

        // Clearance Fee Days = Current Genius Day - miner.startDay
        uint256 clearanceFeeDays = currentGeniusDay - miner.startDay;

        /**
            Clearance Fee = Clearance Fee Days <= 359 ? φ^1.275 / 100 : φ^1.275 * FLOOR(Settlement Fee Days / 180, 1) / 100
            TODO: verify math
         */
        uint256 clearanceFee = clearanceFeeDays <= 359 ? PHI_POW_1_275 / 100 : PHI_POW_1_275 * (clearanceFeeDays / 180) / 100;

        // Amount To Pool Beneficiary = Collateral Unlocked * Clearance Fee
        uint256 poolFee = colUnlocked * clearanceFee / PHI_PRECISION;

        Collateral storage col = collateral[colToken];

        col.settledGenitos -= minerSettlementAmount;
        col.clearedGenitos -= miner.principal;

        /* ATTENTION ROBERT
            if (
                col.issuedGenitos == 0 &&
                col.issuedGenitos == col.settledGenitos &&
                col.issuedGenitos == col.clearedGenitos
            ) {
                // reset
                col.issuedGenitos = 0;
                col.clearedGenitos = 0;
                col.settledGenitos = 0;
                issuedGenitosTracker++;
            }
        */

        IERC20(colToken).safeTransfer(owner, colUnlocked - poolFee);
    }

    function getMinerColAddress(address owner, uint256 minerIndex) external view returns (address) {
        return minerCollateralToken[owner][minerIndex];
    }

    /** Public functions */

    function _unsettledDebtTotal(uint256 reservedSupply) internal view returns(uint256) {

        uint256 totalUnsettledDebt;
        for (uint256 i; i < collateralPool.length; i++) {
            Collateral memory c = collateral[collateralPool[i]];
            if (activeCollaterals[collateralPool[i]]) totalUnsettledDebt += c.issuedGenitos - c.settledGenitos;
        }

        return (reservedSupply * PHI_NPOW_3 / PHI_PRECISION) - totalUnsettledDebt;
    }

    function unsettledDebtTotal(uint256 reservedSupply) external view returns(uint256) {
        return _unsettledDebtTotal(reservedSupply);
    }

    function unsettledDebtPerCollateralToken(address token) external view returns(uint256) {
        if (activeCollaterals[token]) {
            Collateral memory c = collateral[token];
            return c.issuedGenitos - c.settledGenitos;
        } else {
            return 0;
        }
    }

    function _maxSystemDebt(uint256 reservedSupply) internal pure returns(uint256) {
        return reservedSupply * PHI_NPOW_3 / PHI_PRECISION;

    }

    function maxSystemDebt(uint256 reservedSupply) external pure returns (uint256) {
        return _maxSystemDebt(reservedSupply);
    }

    function _maxTxDebt(uint256 reservedSupply) internal pure returns(uint256) {
        return reservedSupply * PHI_NPOW_2 / (100 * PHI_PRECISION);
    }

    function maxTxDebt(uint256 reservedSupply) external pure returns(uint256) {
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

        // TODO: look further into this.  why are we adding newIssuedGenitos twice instead of *2?
        newIssuedGenitos = newIssuedGenitos + newIssuedGenitos >= MAX_ISSUED_GENITOS ? (newIssuedGenitos + newIssuedGenitos - MAX_ISSUED_GENITOS) : newIssuedGenitos;
    }

    function getNewIssuedGenitos(uint256 reservedSupply,address collateralToken, uint256 geniusDebtAmount) external view returns(uint256) {
        return _getNewIssuedGenitos(reservedSupply, collateralToken, geniusDebtAmount);
    }
}
