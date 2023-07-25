// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-IERC20Permit.sol";
// TODO: remove these -- no need for console output
//import "@openzeppelin/contracts/utils/Strings.sol";
//import "hardhat/console.sol";

error ErrorNullAddress();
error ErrorNativeTokenTransfer(address to, uint256 amount);
error ErrorInsufficientDeposit();
// TODO V2: remove this unused thing
error ErrorInvalidRefund();
error RefundNotExpiredYet();
error ErrorUnauthorized();
error ErrorNoActiveCollateral();
error ErrorCollateralInvalid();
error ErrorMaxIssuedGenitos();
error ErrorIssuedGenitosInvalid();
error ErrorLastIssuanceInvalid();
error ErrorCollateralAmountInvalid();
error ErrorPromiseDaysInvalid();
error ErrorExistingCollateral();

interface IGenius {
    function reserveSupply() external returns (uint256);
    function burn(address owner, uint256 amount) external;
    function permit(address owner, address spender, uint256 value, uint256 deadline, uint8 v, bytes32 r, bytes32 s) external;
}

interface IPenalty {
    function minerWeight(uint256 principal) external view returns (uint256);
// TODO V2: deprecated
//    function getCounterDelta(uint256 principal) external returns (uint256);
}

interface IMiners {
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

    function mintDebtMiner(
        address owner,
        uint256 principal,
        uint256 promiseDays,
        uint256 issueRate,
        address collateralToken,
        bool _nonTransferable,
        bool _mintNft
    ) external;
}

interface IGnft {
    function mintNft(address recipient, uint256 nextSalt) external;
}

// TODO V2: since this contract is not payable, end users are unable to send
// the native token to the stability pool.  And because of this, the PSR is
// unable to be pumped by GENFTs or any other special-purpose items.
contract StabilityPool is ReentrancyGuard {
    using SafeERC20 for IERC20;

    /** CONSTANTS */
    // 4.444 Billion GENI.  We do not add 1 Genito here because we will use
    // the simple > operator instead of >=.
    uint256 public constant MAX_GENITO_PRINCIPAL = 4444000000000000000;

    // PHI^1.275
    uint256 public constant PHI_POW_1_275 = 1846967448267348537935309369;
    uint256 public constant PHI_NPOW_2 = 381966011250105151795413165;
    uint256 public constant PHI_NPOW_3 = 236067977499789696409173668;
    uint256 public constant PHI_NPOW_4 = 145898033750315455386239496;
    uint256 public constant PHI_NPOW_6 = 55728090000841214363305325;
    // PHI = 1.618033988749894848205
    uint256 public constant PHI = 1618033988749894848204586834;

    // Phi precision: 10 ** 27
    uint256 public constant PHI_PRECISION = 1000000000000000000000000000;

    // deadline for permit
    uint256 deadline = 0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

    // Penalty Counter Precision: 10 ** 12
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;

    // Maximum possible debt per Debt Round Epoch; the collateral's
    // issuedGenitos property counter cannot be larger than this number until
    // all Genius debt is settled.
    uint256 public constant MAX_ISSUED_GENITOS = 2**254 - 1;

    // GENIUS PRECISION
    uint256 public constant GENIUS_PRECISION = 10**9;

    /** variables */
    mapping(address => Collateral) public collateral;
    mapping(address => bool) public existingCollaterals;
    mapping(address => bool) public activeCollaterals;
    mapping(address => mapping(uint256 => address)) public minerCollateralToken;

    // Refunds Tracker:
    //
    // The individual (mapping) amount of native token due to each account as
    // a refund.
    mapping(address => NativeTokenRefund) public nativeTokenRefund;
    address[] public collateralPool;
    address public immutable geniusContractAddress;
    address public minersContractAddress;
    address public auctionContractAddress;
    // NOTE: genius contract interface
    IGenius immutable geniContract;
    IMiners minersContract;
    IPenalty penaltyContract;
    IGnft _gnftContract;

    // NOTE: same oa grantor as the genius contract
    address public oaBeneficiary;
    address public oaGrantor;

    // the total refunds across all users.
    uint256 public totalNativeTokenRefunds;
    uint256 public totalIssuedGenitos;
    uint256 public totalSettledGenitos;
    uint256 public totalClearedGenitos;

    // TODO V2:
    // Below, the phith day decay rate is PHI^-5 (~9%) per day.  There have been
    // questions on whether this is too aggressive, where the lack of open-
    // market interest could pull the Genius price down too quickly.  For
    // example, if a whale buys at the beginning of the decay, which can be as
    // much as ~9% under the open-market rate,
    //
    // Therefore, after a phith day has past and no debt has been issued, the
    // issue rate will be less ~9% (PHI^-5).  Perhaps the phith-day should not
    // decay so quickly.  This is currently being evaluated in the "New Problem-
    // Solution Calculations" spreadsheet.  By the current results, it appears
    // that a decay of PHI^-6 (~5.6%) will be more beneficial to the economy as
    // a whole.

    // 10**27
    uint256[] public PHI_DECAY_DAY = [
        1000000000000000000000000000,
        909830056250525758977065828,
        827790731256834866701855766,
        753148887583069918376400851,
        685237494754725405172797636,
        623449668397661165105959909,
        567233246867615689476704825,
        516085856904731147031603730,
        469550424217732327167095415,
        427211088878477635824599365,
        388689489025153666881742183,
        353641379663743675392055356,
        321753556351977444397555624,
        292741056274526347855614188,
        266344611697090633749872589,
        242328333042388412336587584,
        220477600883052389127040108,
        200597148013408522949057992,
        182509314460734517940312701,
        166052459842054980784427200
    ];

    /** Data Structure */

    struct Collateral {
        uint40 lastIssuance;
        uint96 latestIssueBidRate;
        uint256 issuedGenitos;
        uint256 settledGenitos;
        uint256 clearedGenitos;
    }

    struct CollateralCache {
        uint256 lastIssuance;
        uint256 latestIssueBidRate;
        uint256 issuedGenitos;
        uint256 settledGenitos;
        uint256 clearedGenitos;
    }

    struct NativeTokenRefund {
        uint96 amount;
        uint40 expiration;
    }

    struct NativeTokenRefundCache {
        uint256 amount;
        uint256 expiration;
    }

    event DebtSettled(address indexed collateralToken, uint256 colAmount,
        address indexed beneficiary, uint256 genitoAmount,
        uint256 latestSettlementRate);
    event DebtCleared(address indexed collateralToken, uint256 colAmount,
        uint256 colRemainsInPool, address beneficiary,
        uint256 settleRate, uint256 amountSettled, uint256 principalCleared,
        uint256 latestSettlementRate);
    event DebtIssued(address indexed collateralToken, uint256 colDepositAmount,
        address depositor, uint256 issueRate, uint256 newRate,
        uint256 latestSettlementRate);
    event ExpireRefund(address account, uint256 expireAmount);

    constructor(address genius, address _oaBeneficiary, address _oaGrantor) {
        if (
            genius == address(0) ||
            _oaBeneficiary == address(0) ||
            _oaGrantor == address(0)
        ) {
            revert ErrorNullAddress();
        }

        geniusContractAddress = genius;
        geniContract = IGenius(genius);
        oaBeneficiary = _oaBeneficiary;
        oaGrantor = _oaGrantor;
        // NOTE: the OA must call the public version of this, separately, once
        // all Genius contracts have been deployed.
        //_beginCollateral(genius, GENIUS_PRECISION);
    }

    /**
     * @dev loads values from a collateral store into a collateral cache
     * @param colStore "Collateral" object to be loaded
     * @param colCache "CollateralCache" object to be populated with storage data
     */
    function _loadCollateral(
        Collateral storage colStore,
        CollateralCache memory colCache
    ) internal view {
        colCache.clearedGenitos = colStore.clearedGenitos;
        colCache.issuedGenitos = colStore.issuedGenitos;
        colCache.lastIssuance = colStore.lastIssuance;
        colCache.settledGenitos = colStore.settledGenitos;
        colCache.latestIssueBidRate = colStore.latestIssueBidRate;
    }

    /**
     * @dev saves values from a collateral cache into a collateral
     * @param colStore "Collateral" object to be loaded
     * @param colCache "CollateralCache" object to be populated with storage data
     */
    function _saveCollateral(
        Collateral storage colStore,
        CollateralCache memory colCache
    ) internal {
        colStore.clearedGenitos = colCache.clearedGenitos;
        colStore.issuedGenitos = colCache.issuedGenitos;
        colStore.lastIssuance = uint40(colCache.lastIssuance);
        colStore.settledGenitos = colCache.settledGenitos;
        colStore.latestIssueBidRate = uint96(colCache.latestIssueBidRate);
    }

    /**
     * @dev loads values from a NativeTokenRefund into a NativeTokenRefund cache
     * @param refundStore "NativeTokenRefund" object to be loaded
     * @param refundCache "NativeTokenRefundCache" object to be populated with storage data
     */
    function _loadNativeTokenRefund(
        NativeTokenRefund storage refundStore,
        NativeTokenRefundCache memory refundCache
    ) internal view {
        refundCache.amount = refundStore.amount;
        refundCache.expiration = refundStore.expiration;
    }

    // /**
    //  * @dev saves values from a NativeTokenRefundCache into a NativeTokenRefund
    //  * @param refundStore "NativeTokenRefund" object to be loaded
    //  * @param refundCache "NativeTokenRefundCache" object to be populated with storage data
    //  */
    // function _saveNativeTokenRefund(
    //     NativeTokenRefund storage refundStore,
    //     NativeTokenRefundCache memory refundCache
    // ) internal {
    //     refundStore.amount = uint96(refundCache.amount);
    //     refundStore.expiration = uint40(refundCache.expiration);
    // }

    function setMinersContract(address _mcAddress) external {
        if (msg.sender != geniusContractAddress) revert ErrorUnauthorized();
        minersContract = IMiners(_mcAddress);
        minersContractAddress = _mcAddress;
    }

    function setPenaltyContract(address _pcAddress) external {
        if (msg.sender != geniusContractAddress) revert ErrorUnauthorized();
        penaltyContract = IPenalty(_pcAddress);
    }

    function setAuctionContract(address _acAddress) external {
        if (msg.sender != geniusContractAddress) revert ErrorUnauthorized();
        if (auctionContractAddress != address(0)) revert ErrorUnauthorized();
        auctionContractAddress = _acAddress;
    }

    /**
     * @notice set up Genius NFT controller to Stability Pool
     * @dev allowed only by Genius
     * @param _gnftAddress address of genius NFT controller
     */
    function setGnftContract(address _gnftAddress) external {
        if (msg.sender != geniusContractAddress) revert ErrorUnauthorized();
        _gnftContract = IGnft(_gnftAddress);
    }

    /** @notice OA functions */
    function setOaBeneficiary(address _oaBeneficiary) external {
        if (msg.sender != geniusContractAddress) revert ErrorUnauthorized();
        oaBeneficiary = _oaBeneficiary;
    }

    function setOaGrantor(address grantorAddress) external {
        if (msg.sender != geniusContractAddress) revert ErrorUnauthorized();
        oaGrantor = grantorAddress;
    }

    function endCollateral(address collateralToken) external {
        if (
            msg.sender != oaGrantor ||
            collateralToken == geniusContractAddress ||
            collateralToken == address(0)
        ) {
            revert ErrorUnauthorized();
        }
        if (!activeCollaterals[collateralToken]) revert ErrorNoActiveCollateral();

        activeCollaterals[collateralToken] = false;
    }

    function resumeCollateral(address collateralToken) external {
        if (msg.sender != oaGrantor || collateralToken == geniusContractAddress) {
            revert ErrorUnauthorized();
        }
        if (!existingCollaterals[collateralToken] || activeCollaterals[collateralToken]) {
            revert ErrorCollateralInvalid();
        }

        activeCollaterals[collateralToken] = true;
        collateral[collateralToken].lastIssuance = uint40(block.timestamp);
    }

    /**
     * @dev begin a new collateral mapping
     * @param collateralToken address of the collateral token to add to the mapping
     * @param initRate the initial rate at which genitos will be issued per unit of collateral token
     */
    function beginCollateral(
        address collateralToken,
        uint256 initRate
    ) external {
        _beginCollateral(collateralToken, initRate);
    }

    /**
     * @notice begin a new collateral mapping
     * @dev internal function to begin a new callateral
     * @param collateralToken address of the collateral token to add to the mapping
     * @param initRate the initial rate at which genitos will be issued per unit of collateral token
     */
    function _beginCollateral(
        address collateralToken,
        uint256 initRate
    ) internal {
        if (msg.sender != oaGrantor) revert ErrorUnauthorized();
        if (existingCollaterals[collateralToken]) revert ErrorExistingCollateral();

        collateral[collateralToken] = Collateral({
            lastIssuance: uint40(block.timestamp),
            latestIssueBidRate: uint96(initRate),
            issuedGenitos: 0,
            settledGenitos: 0,
            clearedGenitos: 0
        });

        existingCollaterals[collateralToken] = true;
        activeCollaterals[collateralToken] = true;
        collateralPool.push(collateralToken);
    }

    /** @notice PUBLIC FACING
     * @return val current issue rate
     */
    function issueRate(address collateralToken) external view returns (uint256) {
        return _issueRate(collateralToken);
    }

    /**
     * @dev  calculates and returns the latest collateral issue rate for
     *       issuing debt into a collateral miner.  This "issueRate" calculator
     *       must enforce a rule that if the Miner's Weight is a weighted value
     *       within the 25-30th percentile, then 36 units for a precision 6
     *       ERC-20 token's issue rate will effectively increase the issue rate
     *       when it is pumped by the "_issueGeniusDebt" function.
     *
     *  This value must
     *          not be less than a certain value, or else it will become
     *          impossible for the Debt Issue Rate to be pumped by math.  This
     *          value is effectively a "Market Value" for receiving GENI Credit.
     *
     * @param   collateralToken  the token to calculate the issue rate for
     * @return  val  The Debt Issue Rate for the collateral token.
     */
    function _issueRate(address collateralToken)
        internal view returns (uint256 val)
    {
        // TODO V2: consider removing GENIUS as a possible item in the
        // stability pool. Its use is for a "special purpose" (DAO) that may
        // be better used with a POB function that specifies a 'proxy' EOA
        // that will be responsible for having the GENI balance...
        //
        // UPDATED: BETTER IDEA!!!
        //
        // Since it is useful to use GENI as Collateral for Genius Credit,
        // REMOVE the accounting for issued Genius Credit with GENI collateral,
        // instead.  Will this work?  Research it!  To do this, I believe all we
        // need to do is not update totalIssued/Settled/ClearedGenitos when the
        // collateral is GENI and not write/read the totals for the GENI token's
        // Collateral struct.

        // if the collateral is GENI itself, return "1 GENI"
        if (collateralToken == geniusContractAddress) {
            return GENIUS_PRECISION;
        }

        if (!activeCollaterals[collateralToken]) {
            return collateral[collateralToken].latestIssueBidRate;
        }

        CollateralCache memory col;
        _loadCollateral(collateral[collateralToken], col);
        unchecked {
        uint256 daysSinceLastIssue = (block.timestamp - col.lastIssuance) * PHI / (1 days * PHI_PRECISION);

        if (daysSinceLastIssue == 0) {
            return col.latestIssueBidRate;
        }

        // TODO V2: consider implementing an "emergency explode" feature, which
        // will multiply the result by 1000.  These would be the fundamental
        // mechanics:
        //
        //      emergencyExplode value: only the Grantor/DAO may set this.
        //      Contract views: apply emergency explode to return value of this
        //          function.
        //      Contract 'write' functions: applies the emergency explode value
        //          to the return of this function and then sets the emergency
        //          explode flag back to false.

        // TODO V2: if the max debt amount has been reached, DO NOT DECAY the
        // issue rate.  return the latestIssueBidRate.

        // @dev this is the correct calculation verified
        if (daysSinceLastIssue < 94) {
            uint256 phiDecayDay = PHI_DECAY_DAY[daysSinceLastIssue < 20 ? daysSinceLastIssue : 19]
                / (daysSinceLastIssue < 20 ? 1 : 2 ** (daysSinceLastIssue - 19));
            uint256 latestIssueRate = col.latestIssueBidRate * phiDecayDay / PHI_PRECISION;
            return latestIssueRate == 0 ? 1 : latestIssueRate;
        } else {
            // TODO V2: the minimum issue rate should not be 1, because it will
            // then become impossible to pump it's value (the Debt Issue Rate)
            // once it goes below a certain point.
            return 1;
        }
        } // end unchecked
    }

     /** @notice PUBLIC FACING
     * @return val current settlement rate for collateral see _settlementRate
     */
    function settlementRate(address collateralToken) external view returns (uint256) {
        return _settlementRate(collateralToken);
    }

    /**
     * @dev calculates and returns the number of collateral units the user will receive per genius settled
     * @param collateralToken the collateral token to calculate the rate for
     */
    function _settlementRate(address collateralToken) internal view returns (uint256) {
        // if the collateral is GENI itself, return "1 GENI"
        if (collateralToken == geniusContractAddress) {
            return GENIUS_PRECISION;
        }

        CollateralCache memory col;
        _loadCollateral(collateral[collateralToken], col);
        unchecked {
        if (col.issuedGenitos > col.settledGenitos) {
            return collateralToken == address(0)
            ?
            (address(this).balance - totalNativeTokenRefunds) *
            GENIUS_PRECISION / (col.issuedGenitos - col.settledGenitos)
            :
            IERC20(collateralToken).balanceOf(address(this)) *
            GENIUS_PRECISION / (col.issuedGenitos - col.settledGenitos);
        }
        } // end unchecked
        return 0;
    }

    /**
     * @dev calculate and issue genius debt to a new debt miner
     * @param collateralToken the collateral to calculate the debt for
     * @param collateralAmount the amount of the collateral to issue debt for
     * @param promiseDays the amount of promise days for the new miner
     */
    function issueGeniusDebtNonTransferable(
        address collateralToken,
        uint256 collateralAmount,
        uint256 promiseDays,
        bool mintNft
    ) external nonReentrant payable {
        _issueGeniusDebt(collateralToken, collateralAmount, promiseDays, true,
            mintNft);
    }

    /**
     * @dev calculate and issue genius debt to a new debt miner with transferable
     * nonTransferable = false so that it can be auctioned
     * @param collateralToken the collateral to calculate the debt for
     * @param collateralAmount the amount of the collateral to issue debt for
     * @param promiseDays the amount of promise days for the new miner
     */
    function issueGeniusDebt(
        address collateralToken,
        uint256 collateralAmount,
        uint256 promiseDays,
        bool mintNft
    ) external nonReentrant payable {
        _issueGeniusDebt(collateralToken, collateralAmount, promiseDays, false, mintNft);
    }

    /**
     * @dev   permit token approval and settle genius debt for the specified collateral
     * @param collateralToken the collateral to calculate the debt for
     * @param collateralAmount the amount of the collateral to issue debt for
     * @param promiseDays the amount of promise days for the new miner
     * @param v signature value
     * @param r signature value
     * @param s signature value
     */
    function issueGeniusDebtWithPermitNonTransferable(
        address collateralToken,
        uint256 collateralAmount,
        uint256 promiseDays,
        bool _mintNft,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant payable {
        if (collateralToken != address(0)) {
            IERC20Permit(collateralToken).permit(msg.sender, address(this), collateralAmount, deadline, v, r, s);
        }
        _issueGeniusDebt(collateralToken, collateralAmount, promiseDays, true, _mintNft);
    }

    // TODO V2: ^-- version of this function that will do this with the non-
    // standard DAI permit.

    /**
     * @dev   permit token approval and settle genius debt for the specified collateral
     * with nonTransferable = false so that it can be auctioned
     * @param collateralToken the collateral to calculate the debt for
     * @param collateralAmount the amount of the collateral to issue debt for
     * @param promiseDays the amount of promise days for the new miner
     * @param v signature value
     * @param r signature value
     * @param s signature value
     */
    function issueGeniusDebtWithPermit(
        address collateralToken,
        uint256 collateralAmount,
        uint256 promiseDays,
        bool _mintNft,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant payable {
        if (collateralToken != address(0)) {
            IERC20Permit(collateralToken).permit(msg.sender, address(this), collateralAmount, deadline, v, r, s);
        }
        _issueGeniusDebt(collateralToken, collateralAmount, promiseDays, false, _mintNft);
    }

    // TODO V2: ^-- version of this function that will do this with the non-
    // standard DAI permit.

    /**
     * @dev calculate and issue genius debt to a new debt miner
     * @param collateralToken the collateral to calculate the debt for
     * @param collateralAmount the amount of the collateral to issue debt for
     * @param promiseDays the amount of promise days for the new miner
     * @param _nonTransferable flag for transferred status
     */
    function _issueGeniusDebt(
        address collateralToken,
        uint256 collateralAmount,
        uint256 promiseDays,
        bool _nonTransferable,
        bool mintNft
    ) internal {
        //console.log("Inside _issueGeniusDebt");
        uint256 rSupply = geniContract.reserveSupply();
        uint256 localMaxSystemDebt = _maxSystemDebt(rSupply);

        if (!activeCollaterals[collateralToken]) revert ErrorNoActiveCollateral();
        if (collateralAmount == 0) revert ErrorCollateralAmountInvalid();
        if (promiseDays > 4444 || promiseDays < 90) revert ErrorPromiseDaysInvalid();

        CollateralCache memory col;
        _loadCollateral(collateral[collateralToken], col);
        if (col.issuedGenitos >= MAX_ISSUED_GENITOS) revert ErrorMaxIssuedGenitos();

        // Step 1: calculate the Genitos to issue as new debt
        //console.log("getting the rate");
        uint256 rate = _issueRate(collateralToken);
        //console.log("DIR for", collateralToken, "is:", Strings.toString(rate));

// TODO V2: very important to consider this!  Maybe the 'unchecked' amount needs
// to go AFTER the Genius Debt Amount calculation, because... what if the Debt
// amount overflows? =X  It would only overflow, tho, if the amount of the token
// is 68 decimal places, including the precision decimal places!
        unchecked {
        // Step 2: calculate Genius Debt Amount
        uint256 geniusDebtAmount = collateralAmount * GENIUS_PRECISION / rate;
        //console.log("genius debt amount will be:", Strings.toString(geniusDebtAmount));

        // Step 3: adjust the Genius Deb Amount if .... localMaxTxDebt was removed due to stack too deep
        uint256 newIssuedGenitos = geniusDebtAmount > _maxTxDebt(rSupply) ? _maxTxDebt(rSupply) : geniusDebtAmount;
        if (totalIssuedGenitos + newIssuedGenitos > localMaxSystemDebt) {
            newIssuedGenitos = localMaxSystemDebt - totalIssuedGenitos;
        }

// TODO V2:
// REMOVE THIS CODE...new code appears to work nice <3
        // be sure the new issued is not greater than the Miner max principal.
//        if (totalIssuedGenitos + newIssuedGenitos > MAX_GENITO_PRINCIPAL) {
//            newIssuedGenitos = MAX_GENITO_PRINCIPAL - totalIssuedGenitos;
//        }

        // TODO V2:
        // The above condition should be changed.  How it exists, now, will
        // prevent the total issued debt from going beyond the MAX_ GENITO_
        // PRINCIPAL until all Collateral Miners have ended.  Here is the new
        // code that shall replace the above code...
        if (newIssuedGenitos > MAX_GENITO_PRINCIPAL) {
            newIssuedGenitos -= MAX_GENITO_PRINCIPAL;
        }
        //console.log("new issued Genitos:", Strings.toString(newIssuedGenitos));
// ^-- TODO V2: testing new code :)

        if (totalIssuedGenitos + newIssuedGenitos > MAX_ISSUED_GENITOS) {
            newIssuedGenitos = MAX_ISSUED_GENITOS - totalIssuedGenitos;
// TODO V2:
//
// Once this point is reached, we need a solution to stop all collaterals from
// decaying in price. Collateral can then resume decaying once this flag is
// reset.
//
// Here's a possible solution:
//  - 1. During this scope, set: "public pauseCollateralDecay = true"
//  - 2. Write the current "debt issue rate" values to the collateral struct.
//
// Next, when the latest Genius Day is calculated via the Calendar's summary,
// if the Pause Collateral Decay flag is true, then we must 'un-pause' all
// collateral decaying.  That will happen like so:
//  - 1. Set Pause Collateral Decay to false.
//  - 2. For all collaterals, set the "last issuance" property to the "now"
//       unix time-stamp.
//
// Therefore, there will be a side-effect: the rate will not be able to decay
// until ~15 hours after the new Genius Day has been summarized.
        }
        if (newIssuedGenitos == 0) revert ErrorIssuedGenitosInvalid();

        // Final Step: if the Genius Debt Amount changed, then we we need to
        // alter the Collateral Amount.
        if (newIssuedGenitos != geniusDebtAmount) {
            //console.log("new issued genitos <> original genius debt amount");
            collateralAmount = newIssuedGenitos * rate / GENIUS_PRECISION;
            if (collateralAmount == 0) revert ErrorCollateralAmountInvalid();
        }
// TODO V2: remove these extra variables to solve the Stack Too Deep without
// using so much gas :)
//        uint256 lRate = rate;
//        address lCollateralToken = collateralToken;
//        bool lNonTransferable = _nonTransferable;
//        bool lMintNft = mintNft;
//        uint256 lPromiseDays = promiseDays;
//        uint256 lCollateralAmount = collateralAmount;
// S: +6, 16
// ^-- TODO V2: end code

        // NOTE: as mentioned in the "_issueRate" function in this contract,
        // if the issue bid rate is < 36 units, then the issue bid rate will
        // not be increased.  The DAO or Grantor must be aware of this rate
        // limitation in regards to the Collateral Token's precision.
        //
        // For example, let's take an ERC-20 that requires less than 36 units
        // to represent the market value (or debt issue rate) of a single Genito
        // unit (0.000000001 GENI / 1 Genito).  In order to pump the issue rate
        // within this Collateral Vault (StabilityPool contract), the Miner's
        // Percentile (See: Penalty.sol) must be greater than 25%.  For any
        // lower percentile, the issue rate will never pump.
        //
        // Therefore, if the market rate for GENI is less than 36 units of
        // another token, that token becomes a dangerous option for the Genius
        // DAO or Grantor to activate in the Stability Pool.  Here's an example
        // of a token that would be dangerous to use should its market value be
        // less than 36 units:
        //
        // 1 GENI = 0.000036 USDC
        //
        // USDC from Circle has a precision of 6, meaning that 0.000036 * 10^6
        // = 36 units.
        //
        // Any Debt Issue Rate under 36 units requires significant collateral to
        // mint enough Genius Credit (debt) in order to increase the DIR (Debt
        // Issue Rate) to be able to grow higher than 36 units.

        // TODO V2:
        // Is there a solution to resolve the possibility of the Native Token
        // becoming less than 36 units?  For example, is there a condition we
        // can find to give the DAO / Grantor the ability to change the Native
        // Token's Issue Rate?
        //
        // Alternatively, the DAPP UI can always wrap the Native Token, give it
        // a standard "permit" for spending, and then scale up the precision of
        // the ERC-20 so that super low prices of GENI (versus the Native Token)
        // are compatible with the CV.  Still, the Genius contract would suffer
        // the reality that the Native Token itself depends on a DAO.
        //
        // Recommendation: find a way to describe the "special condition" that
        // allows the DAO / Grantor to access a function to "reset" the Native
        // Token's value.
        //console.log("calculating the (new) latest issue bid rate");

        // Stack Management -- new scope
        {
// TODO V2: don't use 'getCounterDelta' -- it's too ambiguous.  Use something
// else that's NOT DEPRECATED and is not verbally ambiguous :)
            uint256 minerWeight = penaltyContract.minerWeight(newIssuedGenitos);
            col.latestIssueBidRate = rate *
                (PHI_NPOW_6 * minerWeight +
// TODO V2: we do not need these extra parenthesis -.- ...right?
// Remember the lesson, "if it is not broke, don't fix it" -- that might apply here :)
                PENALTY_COUNTER_PRECISION * PHI_PRECISION) /
            (PENALTY_COUNTER_PRECISION * PHI_PRECISION);
// ^-- TODO V2: at what point does this overflow?  Fix it!

            //console.log("miner weight:", Strings.toString(minerWeight));
// TODO V2: if a weight of 1.5 is not significant enough to change the latest
// issue bid rate, then perform the "emergency pump".
            // If Miner Weight > 1.5
            if (minerWeight > 1500000000000 && col.latestIssueBidRate == rate) {
                col.latestIssueBidRate *= 100;
                //console.log("rate wasn't changed so we gone PUMP!!!");
            }
            //console.log("new rate:", Strings.toString(col.latestIssueBidRate));

            totalIssuedGenitos += newIssuedGenitos;
            col.issuedGenitos += newIssuedGenitos;
            col.lastIssuance = block.timestamp;
            _saveCollateral(collateral[collateralToken], col);
            //console.log("saved the collateral info");
        } // scope

        // TODO V2: save on gas by removing the stability pool function from the
        // mintDebtMiner call and simply setting the stability pool collateral
        // token from within this contract, itself.  Hopefully, we do not run
        // into the Stack Too Deep issue :)  We probably will just from the
        // looks of this function... :(
        //
        // Idea: save ourselves from "stack too deep" by splitting this function
        // into 2 functions: _issueGeniusDebt, and _regulateGeniusDebt.  The
        // regulation function can handle issuance limitations, end user payment
        // transfers, and event emission.
//        minerCollateralToken[owner][minerIndex] = token;
        //console.log("MINERS: mint debt miner");
        //console.log("miners contract addy:", address(minersContract));

        // Stack Management: these variables exist to preventthe stack from
        // getting too deep beyond the EVM's limitations.
        address ct = collateralToken;
        bool nt = _nonTransferable;
        bool mnft = mintNft;
        minersContract.mintDebtMiner(msg.sender, newIssuedGenitos, promiseDays,
            rate, ct, nt, mnft);
        //console.log("done! :)");

        if (collateralToken == address(0)) {
            if (msg.value < collateralAmount) {
                revert ErrorInsufficientDeposit();
            }

            if (newIssuedGenitos != geniusDebtAmount) {
                //console.log("gunna create dat refund");
                // Register a refund for the end user :)  Refunds can be
                // claimed by using the claimRefund function.
                nativeTokenRefund[msg.sender].amount += uint96(msg.value - collateralAmount);
                //console.log("Native token refund [", msg.sender, "], amount:", Strings.toString(nativeTokenRefund[msg.sender].amount));
                nativeTokenRefund[msg.sender].expiration = uint40(block.timestamp + 30 days);
                //console.log("Native token refund [", msg.sender, "], expiration:", Strings.toString(nativeTokenRefund[msg.sender].expiration));
                //console.log("total NT refunds (before):");
                //console.log(Strings.toString(totalNativeTokenRefunds));
                totalNativeTokenRefunds += (msg.value - collateralAmount);
                //console.log("total NT refunds (after):", Strings.toString(totalNativeTokenRefunds));
                //console.log("created the native token refund");
            }
        }
        else {
            //console.log("time to do dat mawfawkin' safe transfer");
            //console.log("collateral token:", ct);
            //console.log("collateral amount:", collateralAmount);
            IERC20(ct).safeTransferFrom(msg.sender, address(this),
                collateralAmount);
        }

        emit DebtIssued(collateralToken, collateralAmount,
            msg.sender, rate, col.latestIssueBidRate, _settlementRate(ct));
        } // end unchecked
    }

    /**
     * @dev When EOA's deposit native token collateral (e.g. Ether) to Issue
     * Genius Debt, it's possible that they will have over-spent the
     * native token and will be issued a refund.  This function allows
     * them to claim that refund.  The claim comes back primarily as
     * GENI if there is unsettled debt in the pool, and secondarily as
     * the native token when no debt can be settled.
     */
    function claimRefund() external nonReentrant {
        NativeTokenRefundCache memory refund;
        _loadNativeTokenRefund(nativeTokenRefund[msg.sender], refund);
        // nullify this account's refund tracking
        delete nativeTokenRefund[msg.sender];
        unchecked { totalNativeTokenRefunds -= refund.amount; }

        (bool success, ) = payable(msg.sender).call{value: refund.amount}("");
        if (!success) {
            revert ErrorNativeTokenTransfer({to: msg.sender, amount: refund.amount});
        }
    }

    /**
     * @dev set a collateral token mapping to a miner (only applies to collateral miners)
     * @param owner the owner of the mienr
     * @param token address of the collateral token
     * @param minerIndex index of the miner
     */
    function newMinerCollateralToken(address owner, address token, uint256 minerIndex) external {
        // TODO V2: remember that the Auction contract needs this function.
        if (msg.sender != minersContractAddress && msg.sender != auctionContractAddress) {
            revert ErrorUnauthorized();
        }

        minerCollateralToken[owner][minerIndex] = token;
    }

    /**
     * @dev   permit token approval and settle genius debt for the specified collateral
     * @param  beneficiary the beneficiary to receive the collateral
     * @param  colToken the collateral to settle debt for
     * @param  settleAmount the amount of genius debt to settle
     * @param  settleFeeDays the amoutn of settlement fee days
     * @param  mintNft if true, the end user has a chance of minting an NFT.
     * @param  approvalAmount approval amount.
     * @param  v signature value
     * @param  r signature value
     * @param  s signature value
     * @return minerSettlementAmount the total amount settled
     */
    function settleGeniusDebtWithPermit(
        address beneficiary,
        address colToken,
        uint256 settleAmount,
        uint256 settleFeeDays,
        bool mintNft,
        uint256 approvalAmount,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant returns (uint256) {
        geniContract.permit(msg.sender, address(this), approvalAmount, deadline, v, r, s);
        return _settleGeniusDebt(beneficiary, colToken, settleAmount,
            settleFeeDays, mintNft);
    }

    /**
     * @dev    settle genius debt for the specified collateral
     * @param  beneficiary the beneficiary to receive the collateral
     * @param  colToken the collateral to settle debt for
     * @param  settleAmount the amount of genius debt to settle
     * @param  settleFeeDays the amoutn of settlement fee days
     * @param  mintNft if true, the end user has a chance of minting an NFT.
     * @return minerSettlementAmount the total amount settled
     */
    function settleGeniusDebt(
        address beneficiary,
        address colToken,
        uint256 settleAmount,
        uint256 settleFeeDays,
        bool mintNft
    ) external nonReentrant returns (uint256) {
        return _settleGeniusDebt(beneficiary, colToken, settleAmount,
            settleFeeDays, mintNft);
    }

    /**
     * @dev    Proof of Benevolence way to Settle Genius Debt.
     * @param  colToken the collateral to settle debt for
     * @param  settleAmount the amount of genius debt to settle
     * @return minerSettlementAmount the total amount settled
     */
    function pobSettleGeniusDebt(
        address colToken,
        uint256 settleAmount
    ) external nonReentrant returns (uint256) {
        if (msg.sender != minersContractAddress) revert ErrorUnauthorized();
        return _settleGeniusDebt(address(0), colToken, settleAmount, 0, false);
    }

    /**
     * @dev    settle genius debt for the specified collateral
     * @param  beneficiary the beneficiary to receive the collateral
     * @param  colToken the collateral to settle debt for
     * @param  settleAmount the amount of genius debt to settle
     * @param  settleFeeDays the amoutn of settlement fee days
     * @param  mintNft if true, the end user has a chance of minting an NFT.
     * @return minerSettlementAmount the total amount settled
     */
    function _settleGeniusDebt(
        address beneficiary,
        address colToken,
        uint256 settleAmount,
        uint256 settleFeeDays,
        bool mintNft
    ) internal returns (uint256 minerSettlementAmount) {
        if (settleFeeDays > 4445) {
            settleFeeDays = 4445;
        }
        CollateralCache memory col;
        _loadCollateral(collateral[colToken], col);
        // for an initialized collateral, lastIssuance will always be greater than zero.
        if (col.lastIssuance == 0) revert ErrorLastIssuanceInvalid();
        unchecked {
        uint256 unsettledDebt = col.issuedGenitos - col.settledGenitos;

        // NOTE: since this is an internal function that can be used from
        // multiple external wrappers, let us not fail if the amount of
        // unsettled debt is 0.  Instead, return 0 as the miner settlement
        // amount because nothing had (could have) been settled.
        //require(unsettledDebt > 0, "U");
        if (unsettledDebt == 0) {
            return 0;
        }

        // Settlement Amount = MIN(Param:settlementAmount, collateral.issuedGenitos - collateral.settledGenitos)
        minerSettlementAmount = settleAmount < unsettledDebt ? settleAmount : unsettledDebt;

        uint256 colUnlocked = minerSettlementAmount * _settlementRate(colToken) / GENIUS_PRECISION;

        // Settlement Fee =
        // Settlement Fee Days < 360 ? φ^1.275 / 100
        // ELSE: φ^1.275 * FLOOR(Settlement Fee Days / 180, 1) / 100
        uint256 settleFee = settleFeeDays < 360 ? PHI_POW_1_275 / 100 : PHI_POW_1_275 * (settleFeeDays / 180) / 100;

        uint256 remainsInPool = colUnlocked * settleFee / PHI_PRECISION;
        uint256 colTransferAmount = colUnlocked - remainsInPool;
        totalSettledGenitos += minerSettlementAmount;
        col.settledGenitos += minerSettlementAmount;
        _saveCollateral(collateral[colToken], col);
        // Do not burn the GENI if this settlement is a result of the EOA
        // calling Release Shares.  When Release Shares is called on a miner
        // that was created by a collateral deposit, the miner's principal--
        // which is what the Release Shares reward is based upon--is removed
        // from supply ENTIRELY and not added to the Burned Supply amount.
        //
        // Therefore, the only time we "burn" the supply is when someone is
        // repaying debt from their freely available GENI that is within the
        // ERC20 "Total Supply" and *not* locked up in a miner.
        if (msg.sender != geniusContractAddress &&
            msg.sender != minersContractAddress)
        {
            geniContract.burn(msg.sender, minerSettlementAmount);
        }

        if (colToken == address(0)) {
            // TODO V2: if the beneficiary is address(0), then keep the released
            // collateral in the Collateral Pool (this contract) instead of
            // burning the collateral.  Therefore, to keep the released tokens
            // in this contract, wrap the payable transfer and the if (!success)
            // with...
            //      if (beneficiary != address(0)) {
            //      }
            (bool success, ) = payable(beneficiary).call{value: colTransferAmount}("");
            if (!success) {
                revert ErrorNativeTokenTransfer({to: beneficiary, amount: colTransferAmount});
            }
        } else {
            // NOTE: if the end user does settle w/ the beneficiary as the NULL
            // address, then that will be considered an unaccounted tokenomic
            // burn.  The GENI must still be transferred out of the Stability
            // Pool.

            // TODO V2: keep the collateral in the pool--it will pump the PSR.
            // The code, as it is, will revert if beneficiary == address(0) :(
            // to keep the collateral in the pool, do not do a transfer.
            IERC20(colToken).safeTransfer(beneficiary, colTransferAmount);

            if (colToken == geniusContractAddress) {
                // Prevent GENI's Stability Pool value from "pumping" so that it
                // remains 1-to-1 with GENI collateral and GENI debt.
                uint256 bal = IERC20(colToken).balanceOf(address(this));
                remainsInPool = remainsInPool > bal ? bal : remainsInPool;
                IERC20(colToken).safeTransfer(oaBeneficiary, remainsInPool);
            }
        }

        if (mintNft) {
            uint256 weight = penaltyContract.minerWeight(minerSettlementAmount);

            if (weight > PENALTY_COUNTER_PRECISION / 2) {
                // if the miner weight is >0.5
                if (_probability(beneficiary, PHI_NPOW_3, PHI_PRECISION, weight, 50000)) {
                    _gnftContract.mintNft(beneficiary, 50001);
                }
            }
            else {
                // else if the weight is <= 0.5
                if (_probability(beneficiary, PHI_NPOW_4, PHI_PRECISION, weight, 50000)) {
                    _gnftContract.mintNft(beneficiary, 50001);
                }
            }
        }

        address colToken2 = colToken;
        emit DebtSettled(colToken2, colTransferAmount, beneficiary,
            minerSettlementAmount, _settlementRate(colToken2));
        return minerSettlementAmount;
        } // end unchecked
    }

    /** @notice PUBLIC FACING
     * @return minerSettlementAmount the amount required to clear in genitos
     */
    function genitosRequiredToClear(address colToken, uint256 minerPrincipal)
        external view returns(uint256 minerSettlementAmount)
    {
        minerSettlementAmount = _genitosRequiredToClear(colToken, minerPrincipal);
    }

    /**
     * @dev calculate the amount of genitos required to clear a debt for a collateral miner
     * @param colToken the collateral token
     * @param minerPrincipal the principal of the miner
     * @return minerSettlementAmount the amount required to clear in genitos
     */
    function _genitosRequiredToClear(address colToken, uint256 minerPrincipal)
        internal view returns (uint256 minerSettlementAmount)
    {
        CollateralCache memory col;
        _loadCollateral(collateral[colToken], col);
        if (col.issuedGenitos == col.clearedGenitos) {
            return 0;
        }
        if (col.settledGenitos == col.clearedGenitos) {
            return minerPrincipal;
        }
        unchecked {
        uint256 debtAlreadyPaid = minerPrincipal * (col.settledGenitos - col.clearedGenitos)
            / (col.issuedGenitos - col.clearedGenitos);

        minerSettlementAmount = minerPrincipal - debtAlreadyPaid;
        } // end unchecked
    }

    /**
     * @dev clears the entire debt miner converting the genito principal to the
     *      collateral token.
     *      Note: this functionality can only happen when an Advanced Genius
     *      Miner is ended.  Also, this function assumes the owner is calling
     *      from end miner or shutdown miner
     * @param miner miner data struct
     * @param minerOwner owner of the miner
     * @param minerIndex index of the debt miner
     * @param beneficiary the address of the receiver of the converted genitos
     * @param currentGeniusDay used to calculate the settle amount
     */
    function clearGeniusDebt(
        IMiners.MinerCache calldata miner,
        address minerOwner,
        uint256 minerIndex,
        address beneficiary,
        uint256 currentGeniusDay,
        bool benevolent
    ) external nonReentrant returns (uint256 minerSettlementAmount) {
        if (msg.sender != geniusContractAddress) revert ErrorUnauthorized();
        address colToken = minerCollateralToken[minerOwner][minerIndex];
        // TODO V2:
        // Test that ending a Credit Miner (where collateral is GENI) results
        // in the expected return amount of GENI :)

        minerSettlementAmount = _genitosRequiredToClear(colToken, miner.principal);
        uint256 settleRate = miner.debtIssueRate < _settlementRate(colToken) ? miner.debtIssueRate : _settlementRate(colToken);

        unchecked {
        // NOTE if settlementRate is 0, following variables such as colUnlocked and remainsInPool will be 0
        // So here is a chance to save gas fee by checking the settlementRate.
        // If the probability for settlement fee to be zero is very rare, we don't need to take care of the gas fee
        // REVIEW: minerSettlementAmount is GENI, settleRate is ERC20 Precision.
        // Therefore its current unit is "GENI-ERC20"
        uint256 colUnlocked = minerSettlementAmount * settleRate;

        // Clearance Fee Days = Current Genius Day - miner.startDay
        uint256 clearanceFeeDays = currentGeniusDay - miner.startDay;

        /**
         *  Clearance Fee = Clearance Fee Days < 360 ? φ^1.275 / 100 : φ^1.275 * FLOOR(Settlement Fee Days / 180, 1) / 100
         */
// TODO V2: erm, this should be exponential -- compounding interest per year.
//  -> keep an array of the calculations per 180-day period?
//  -> hmm, the 'public settlements' should also be exponential per 180-day period?
//  -> if this is the case, then it seems that it's going to be VERY valuable for
//      the RRC to 'settle genius debt'; however, this settling shouldn't happen
//      because it's better to benevolently issue more debt instead of settling,
//      right?  That pushes the actual price-weighted average to be effectively
//      higher.  On the other hand with the price pump of settling debt, the
//      pump is only done by leaving a portion of the fee within the pool, which
//      is easily grabbed by the public with their liquid supply.  Since issuing
//      more debt is more beneficial than settling, we will allow "Benevolent"
//      behavior to do the best:
//
//      Which is better: benevolently settling?  or benevolently issuing and
//      benevolently ending the miner?  Even if it takes more time, the latter
//      is significantly better!!
        uint256 clearanceFee = clearanceFeeDays < 360 ? PHI_POW_1_275 / 100 : PHI_POW_1_275 * (clearanceFeeDays / 180) / 100;

        // Amount To Pool Beneficiary = Collateral Unlocked * Clearance Fee
        uint256 remainsInPool = colUnlocked * clearanceFee / PHI_PRECISION;
        // TODO V2:
        // If this is a nonTransferable miner with GENI as the collateral
        // deposit, is there a way to find the Embassy (or Sovereign) for where
        // to redistribute the GENI to 1) Advanced Miners, 2) Burned
        // Indefinitely, and 3) the Embassy?  If no Embassy, Treasury?
        //
        // Will need to check the Grantor if there's a function that will find
        // and return the embassy address for us...

        uint256 minerPrincipal = miner.principal;
        CollateralCache memory col;
        _loadCollateral(collateral[colToken], col);
        col.settledGenitos += minerSettlementAmount;
        col.clearedGenitos += miner.principal;
        totalSettledGenitos += minerSettlementAmount;
        totalClearedGenitos += miner.principal;
        uint256 colTransferAmount = (colUnlocked - remainsInPool) / GENIUS_PRECISION;

        uint256 minerSettlementAmount2 = minerSettlementAmount;
        address colToken2 = colToken;
        if (!benevolent) {
            if (colToken == address(0)) {
                // TODO V2:
                // Only pay if the colTransferAmount is greater than 0 :)
                (bool success, ) = payable(beneficiary).call{value: colTransferAmount}("");
                if (!success) {
                    revert ErrorNativeTokenTransfer({to: beneficiary, amount: colTransferAmount});
                }
            } else {
                // TODO V2:
                // Only pay if the colTransferAmount is greater than 0 :)
                IERC20(colToken).safeTransfer(beneficiary, colTransferAmount);
            }
            address beneficiary2 = beneficiary;
            emit DebtCleared(colToken2, colTransferAmount, remainsInPool / GENIUS_PRECISION,
                beneficiary2, settleRate, minerSettlementAmount2, minerPrincipal,
                _settlementRate(colToken2));
        } else {
            emit DebtCleared(colToken2, 0, colUnlocked / GENIUS_PRECISION,
                address(0), settleRate, minerSettlementAmount2, minerPrincipal,
                _settlementRate(colToken2));
        }

        // is this the great reset?
        if (col.settledGenitos == col.clearedGenitos &&
            col.issuedGenitos == col.settledGenitos)
        {
            totalIssuedGenitos -= col.issuedGenitos;
            totalSettledGenitos -= col.settledGenitos;
            totalClearedGenitos -= col.clearedGenitos;

            col.issuedGenitos = 0;
            col.clearedGenitos = 0;
            col.settledGenitos = 0;
            _saveCollateral(collateral[colToken], col);

            // also reset Stability Pool global accounting.
            // NOTE: (GAS OPTIMIZATION) start "AND" logic with the least-
            // statistically likely scenario.  It will prevent useless
            // logical operations :)
            if (totalSettledGenitos == totalClearedGenitos &&
                totalIssuedGenitos > 0 &&
                totalIssuedGenitos == totalSettledGenitos)
            {
                totalIssuedGenitos = 0;
                totalSettledGenitos = 0;
                totalClearedGenitos = 0;
            }

            if (colToken == address(0)) {
                uint256 amount = address(this).balance - totalNativeTokenRefunds;
                (bool success, ) = payable(oaBeneficiary).call{ value: amount}("");
                if (!success) revert ErrorNativeTokenTransfer({to: oaBeneficiary, amount: amount});
            } else {
                IERC20(colToken).safeTransfer(
                    oaBeneficiary,
                    IERC20(colToken).balanceOf(address(this))
                );
            }
        }
        else {
            // TODO V2: how about "clearedGenitos" is always zero?
            //      1. we could get rid of the need to store "cleared Genitos",
            //      2. this would simplify math where ever clearedGenitos (or
            //         totalClearedGenitos) is used.
            //
            // We could have an "else if
            //      (col.issuedGenitos == col.settledGenitos)",
            //
            // I think it would happen like this:
            //      When clearing:
            //          Subtract principal from Issued Genitos,
            //          Subtract (principal - minerSettlementAmount) from Settled Genitos
            //              i.e. subtract the 'already settled' amount of Miner from Settled Genitos.
            _saveCollateral(collateral[colToken], col);
        }
        } // end unchecked
    }

    function getMinerColAddress(address owner, uint256 minerIndex) external view returns (address) {
        return minerCollateralToken[owner][minerIndex];
    }

    /** Public functions */

    function unsettledDebtPerCollateralToken(address token) external view returns(uint256) {
        if (existingCollaterals[token]) {
            CollateralCache memory c;
            _loadCollateral(collateral[token], c);
            unchecked { return c.issuedGenitos - c.settledGenitos; } // end unchecked
        } else {
            return 0;
        }
    }

    function _maxSystemDebt(uint256 _reserveSupply) internal view returns(uint256) {
        unchecked {
        return (_reserveSupply - totalIssuedGenitos + totalClearedGenitos) * PHI_NPOW_3 / PHI_PRECISION;
        } // end unchecked
    }

    function maxSystemDebt(uint256 _reserveSupply) external view returns (uint256) {
        return _maxSystemDebt(_reserveSupply);
    }

    function _maxTxDebt(uint256 _reserveSupply) internal view returns(uint256) {
        return (_reserveSupply - totalIssuedGenitos + totalClearedGenitos) * PHI_NPOW_2 / (100 * PHI_PRECISION);
    }

    function maxTxDebt(uint256 _reserveSupply) external view returns(uint256) {
        return _maxTxDebt(_reserveSupply);
    }

    /**
     * @dev  removes an expired refund, thus pumping the redeem rate.
     */
    function expireRefund(address account) external nonReentrant {
        NativeTokenRefundCache memory refund;
        _loadNativeTokenRefund(nativeTokenRefund[account], refund);
        // if the time is LESS than the expiration time, OR
        // the refund record does not exist (because expiration == 0)
        if (block.timestamp < refund.expiration || refund.expiration == 0) {
            revert RefundNotExpiredYet();
        }
        totalNativeTokenRefunds -= refund.amount;
        delete nativeTokenRefund[account];
        emit ExpireRefund(account, refund.amount);
    }

    // TODO V2: allow an account to expire their own refund -- such as the RRC
    // logic (or any other contract's logic) allowing the refund to pump the
    // Collateral Vault when totalSupply() < Total Unsettled Debt.
    /**
     * @dev external function for anyone to immediately expire their own refund.
     */
    function expireOwnRefund() external nonReentrant {
        NativeTokenRefundCache memory refund;
        _loadNativeTokenRefund(nativeTokenRefund[msg.sender], refund);
        totalNativeTokenRefunds -= refund.amount;
        delete nativeTokenRefund[msg.sender];
        // TODO V2: instead -- do not emit?  how much gas to emit?
        emit ExpireRefund(msg.sender, refund.amount);
    }
// ^-- TODO V2: testing new code :)

    /**
     * @dev     You tell the function the "probability" that something will
     *          happen, and this function tells you if it happened :)
     * @param   account address used for the calculation
     * @param   chances How many chances of successes will there be out of the entire...
     * @param   totals ...range of precision totals?
     * @param   weight will the weight be based on?  Use "0" for no weight.
     * @param   nonce "nonce" so that if this function is called multiple times
     *          within a transaction, the random number will be different each
     *          time this function is invoked.
     * @return  Whether the probability test was succcessful :)
     */
    function _probability(address account, uint256 chances, uint256 totals, uint256 weight, uint256 nonce)
        internal view returns (bool)
    {
        unchecked {
        // STEP 1: increase the weight of the chances if necessary.
        if (weight > 0) {
            chances = chances * penaltyContract.minerWeight(weight)
                / PENALTY_COUNTER_PRECISION;
        }

        if (chances >= totals) {
            return true;
        }

        // NOTE: beyond this point, chances < totals, and therefore, it is not
        // possible for chances to be equal to or greater than totals, resulting
        // in an overflow.

        // STEP 2: Find a random number between 0 and the totals.
        uint256 random = _random(account, nonce) % totals;

        // STEP 3: Is the random number within the probability range of chance?
        // The minimum that (totals - chances) will be is 1, so therefore, if
        // the random number is 0, then the return value will be false.  In the
        // situation where this is a "1 in X" chance, "random" must be 0 in
        // order for the logical expression (below) to be true.
        return random >= totals - chances;
        } // end unchecked
    }

    /**
     * @dev    Calculates a secure-ish random 256-bit number.
     * @param account address used to generate a random number
     * @param salt  when multiple random numbers are necessary, this is used
     *                to add some randomness.  This is important because within
     *                a single transaction, the random number will be exactly
     *                the same without this _salt.
     */
    function _random(address account, uint256 salt) internal view returns (uint256) {
        unchecked {
        return uint256(
            keccak256(
                abi.encodePacked(
                    salt + block.timestamp,
                    blockhash(block.number),
                    account
                )
            )
        );
        } // end unchecked
    }
}
