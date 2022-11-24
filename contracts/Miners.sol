// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

interface IPenaltyCounter {
    function incMinerPopulation(uint256 genitos) external;
    function counter() external view returns (uint256);
}

interface ICalendar {
    function shareRate() external view returns (uint256);

    function localSummarizeGeniusDay(
        uint256 _summarizeLimit,
        address _summarizer
    ) external;

    function incAdvSharesNext(uint256 _amount) external;

    function incBasicSharesNext(uint256 _amount) external;
    function increaseBurnedSupply(uint256 _amount) external;
    function incDailyPenalties(uint256 _amount) external;
}

interface IGenius {
    function oaBeneficiary() external view returns(address);
    function burn(address owner, uint256 amount) external;
    function getCurrentGeniusDay() external view returns (uint256);
    function incBasicLockedSupply(uint256 amount) external;
    function incAdvLockedSupply(uint256 amount) external;
    function incOaMintableBalance(uint256 bonusLostForever) external;
    function balanceOf(address owner) external view returns (uint256);
    function permit(address owner, address spender, uint256 value, uint256 deadline, uint8 v, bytes32 r, bytes32 s) external;
}

interface IGeneral {
    /*
     * @param address  communicates the msg.sender so the receiving contract
     *                 knows who originated this function and is the beneficiary
     *                 for anything that results in the contract's exodus
     *                 function.
     * @param uint256  the amount of Genitos that were burned.
     * @param calldata array of all of the owner's (beneficiary's) miners
     *                 that were exodused, and thus, have exodus=true set.
     */
    function exodus(address beneficiary, uint256 amountGenitos,
        uint256 numOfMiners, Miners.Miner[] calldata miners) external;
}

interface IStabilityPool {
    function newMinerCollateralToken(address owner, address token, uint256 minerIndex) external;
    function pobSettleGeniusDebt(address colToken, uint256 settleAmount) external returns (uint256);
    function existingCollaterals(address colToken) external view returns (bool);
}

interface IHexodus {
    struct HexodusRequest {
        uint256 requestDate;
        uint256 requestId;
        int256 status;
        uint256 stakeId;
        uint256 stakedHearts;
        uint256 payout;
        uint256 totalHexNuked;
        address requestor;
        bytes32 txId;
    }

    function getRequest(address requestor, uint256 requestIndex)
        external view returns(IHexodus.HexodusRequest memory request);
    function setRequestMinted(address requestor, uint256 requestIndex,
        uint256 _geniPrincipal) external;
}

contract Miners is ReentrancyGuard {
    // could emit a lot more here, depends on what the people want.
    event NewGeniusMiner(address indexed owner, Miner miner);
    event MintGeniusMiner(address indexed owner, Miner principal);
    event MintSummaryRecord(MintSummary mintSummary, uint256 bonusLostForever);
    event MintDebtMiner(address indexed owner, Miner miner);
    event MintHexodusMiner(address indexed owner, Miner miner);
    event ProofOfBenevolence(address indexed owner, uint256 tokenAmount);
    event ProofOfExodus(address indexed callbackContract,
        address indexed beneficiary, uint256 amountGenitos, Miner[] miners);

    /* ~ CONSTANTS ~ */

    // PHI = 1.618033988749894848205
    uint256 internal constant PHI = 1618033988749894848204586834;
    // PHI^PHI = 2.1784575679375991473725457028712458518070433016933
    uint256 internal constant PHI_POW_PHI = 2178457567937599147372545702;
    // PHI^-3 = 0.23606797749978969640917366873127623544061835961153
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409173668;

    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;

    uint256 internal constant LGENI_GENI_DIFF_PRECISION = 1000000000;
    // 10 ** 18
    uint256 internal constant SHARE_PRECISION = 1000000000000000000;

    // 4.444 Billion GENI
    uint256 internal constant MAX_GENITO_PRINCIPAL = 4444000000000000001;

    // 4.444 Million LGENI (10^18 precision)
    uint256 internal constant MAX_LGENI_PRINCIPAL = 4444000000000000000000001;
    int256 internal constant HEXODUS_STATUS_GRANTED = 1;

    uint256 deadline = 0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

    struct Miner {
        uint256 principal; // in genitos (10^9)
        uint256 promiseDays;
        uint256 rewardShares;
        uint256 startDay;
        uint256 lemClaimDay;
        uint256 penaltyDelta;
        uint256 debtIssueRate;
        //for Policy below, true == advanced, false (default) == basic
        bool policy;
        bool auctioned;
        bool exodus;
        //timestamp when miner been ended
        uint256 ended;
        bool nonTransferable;
    }

    struct MintSummary {
        uint256 periodStart;
        uint256 periodEnd;
        uint256 maxBurnableLegacy;
        uint256 bonusMultiplier;
        uint256 actualBurned;
        uint256 bonusLostForever;
    }

    address public geniAddress;
    IGenius public geniContract;
    address public penaltyAddress;
    IPenaltyCounter public penaltyContract;
    address public calendarAddress;
    ICalendar public calendarContract;
    address public auctionAddress;
    address public stabilityPoolAddress;
    IStabilityPool public stabilityPoolContract;
    IHexodus public hexodusContract;
    IERC20 public legacyGeni;
    // HexodusReserve is 1.2 Billioni GENI (1.2 Billion * 10^9 units / Genitos)
    // this is AT MOST 0.5% of the Genius total supply.
    uint256 public hexodusReserve = 1200000000000000000;

    mapping(address => Miner[]) _minerStore;

    MintSummary public mintSummary =
        MintSummary({
            periodStart: 0,
            periodEnd: 3,
            maxBurnableLegacy: 35000000000000000000000000, // 35,000,000 * 10**18
            bonusMultiplier: 10000,
            actualBurned: 0,
            bonusLostForever: 0
        });

    constructor(address _geniAddress, address _penaltyAddress, address _calendarAddress,
        address _stabilityPoolAddress, address _auctionAddress, address _legacyGeni) {
        require(_geniAddress != address(0), "u");
        require(_penaltyAddress != address(0) && _calendarAddress != address(0)
                && _stabilityPoolAddress != address(0) && _legacyGeni != address(0), "u");
        geniAddress = _geniAddress;
        penaltyAddress = _penaltyAddress;
        calendarAddress = _calendarAddress;

        geniContract = IGenius(_geniAddress);
        penaltyContract = IPenaltyCounter(_penaltyAddress);
        calendarContract = ICalendar(_calendarAddress);

        stabilityPoolAddress = _stabilityPoolAddress;
        stabilityPoolContract = IStabilityPool(_stabilityPoolAddress);

        auctionAddress = _auctionAddress;

        legacyGeni = IERC20(_legacyGeni);
    }

    function setHexodusContract(address _hexodus) external {
        require(msg.sender == geniAddress, "u");
        hexodusContract = IHexodus(_hexodus);
    }

    /**
     * @dev Initiates a new genius miner
     * @param _geniPrincipal amount of GENI allocated to this miner
     * @param _miningPolicy 0 = basic, 1 = advanced
     * @param _promiseDays amount of time pledged to mine
     */
    function newGeniusMiner(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays
    ) external nonReentrant {
        _newGeniusMiner(_geniPrincipal, _miningPolicy, _promiseDays, false);
    }

    /**
     * @dev Permits token approval and initiates a new genius miner
     * @param _geniPrincipal amount of GENI allocated to this miner
     * @param _miningPolicy 0 = basic, 1 = advanced
     * @param _promiseDays amount of time pledged to mine
     * @param approvalAmount amount of GENI to approve
     * @param v signature value
     * @param r signature value
     * @param s signature value
     */
    function newGeniusMinerWithPermit(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays,
        uint256 approvalAmount,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant {
        geniContract.permit(msg.sender, address(this), approvalAmount, deadline, v, r, s);
        _newGeniusMiner(_geniPrincipal, _miningPolicy, _promiseDays, false);
    }

    /**
     * @dev Initiates a new non-transferable Genius miner
     * @param _geniPrincipal  amount of GENI allocated to this miner
     * @param _miningPolicy   false = basic, true = advanced
     * @param _promiseDays    amount of time pledged to mine
     */
    function nonTransferableMiner(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays
    ) external nonReentrant {
        _newGeniusMiner(_geniPrincipal, _miningPolicy, _promiseDays, true);
    }

    /**
     * @dev Permits token approval and initiates a new non-transferrable genius miner
     * @param _geniPrincipal amount of GENI allocated to this miner
     * @param _miningPolicy 0 = basic, 1 = advanced
     * @param _promiseDays amount of time pledged to mine
     * @param _approvalAmount amount of GENI to approve
     * @param v signature value
     * @param r signature value
     * @param s signature value
     */
    function nonTransferableMinerWithPermit(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays,
        uint256 _approvalAmount,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant {
        geniContract.permit(msg.sender, address(this), _approvalAmount, deadline, v, r, s);
        _newGeniusMiner(_geniPrincipal, _miningPolicy, _promiseDays, true);
    }

    /**
     * @dev Initiates a new genius miner
     * @param _geniPrincipal    amount of GENI allocated to this miner
     * @param _miningPolicy     false = basic, true = advanced
     * @param _promiseDays      amount of time pledged to mine
     * @param _nonTransferable  if it's transferable or not
     */
    function _newGeniusMiner(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays,
        bool _nonTransferable
    ) internal {
        require(_promiseDays <= 4444 && _promiseDays > 0, "d");

        if (_miningPolicy && _promiseDays < 90) revert("F");

        calendarContract.localSummarizeGeniusDay(0, msg.sender);

        uint256 rewardShares = _calculateRewardShares(
            _geniPrincipal,
            _promiseDays
        );
        require(_geniPrincipal > 0 && _geniPrincipal < MAX_GENITO_PRINCIPAL
            && rewardShares > 0, "T");

        uint256 start = geniContract.getCurrentGeniusDay() + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: _miningPolicy,
            principal: _geniPrincipal,
            promiseDays: start == 1 ? _promiseDays + 1 : _promiseDays,
            startDay: start == 1 ? 0 : start,
            penaltyDelta: penaltyContract.counter(),
            rewardShares: rewardShares,
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: 0,
            nonTransferable: _nonTransferable
        });

        _minerStore[msg.sender].push(miner);

        if (_miningPolicy) {
            calendarContract.incAdvSharesNext(rewardShares);
            geniContract.incAdvLockedSupply(_geniPrincipal);
        } else {
            calendarContract.incBasicSharesNext(rewardShares);
            geniContract.incBasicLockedSupply(_geniPrincipal);
        }
        penaltyContract.incMinerPopulation(_geniPrincipal);
        geniContract.burn(msg.sender, _geniPrincipal);
        emit NewGeniusMiner(msg.sender, miner);
    }

    /**
        @dev creates a new genius miner with legacy tokens
     */
    function mintGeniusMiner(uint256 _legacyGeni, uint256 _promiseDays)
        external nonReentrant
    {
        require(_promiseDays <= 4444 && _promiseDays >= 90, "d");

        calendarContract.localSummarizeGeniusDay(0, msg.sender);

        uint256 geniusDay = geniContract.getCurrentGeniusDay();
        uint256 geniusTotal = (
            _updateMintSummary(geniusDay, _legacyGeni)
        ) / 10;

        uint256 rewardShares = _calculateRewardShares(
            geniusTotal,
            _promiseDays
        );
        require(_legacyGeni < MAX_LGENI_PRINCIPAL && geniusTotal > 0
            && rewardShares > 0, "T");

        uint256 start = geniusDay + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: geniusTotal,
            promiseDays: start == 1 ? _promiseDays + 1 : _promiseDays,
            startDay: start == 1 ? 0 : start,
            penaltyDelta: penaltyContract.counter(),
            rewardShares: rewardShares,
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: 0,
            nonTransferable: false
        });

        _minerStore[msg.sender].push(miner);
        calendarContract.incAdvSharesNext(rewardShares);
        geniContract.incAdvLockedSupply(geniusTotal);
        penaltyContract.incMinerPopulation(geniusTotal);

        legacyGeni.transferFrom(msg.sender, address(0), _legacyGeni);
        emit MintGeniusMiner(msg.sender, miner);
    }

    /**
     * @dev only allowed to be called by stability pool contract, mints a debt miner
     * @param owner owner of the new miner
     * @param promiseDays promise days
     * @param issueRate the rate at which genitos get issued per collateral
     * @param collateralToken address of the collateral token
     */
    function mintDebtMiner(
        address owner,
        uint256 principal,
        uint256 promiseDays,
        uint256 issueRate,
        address collateralToken,
        bool _nonTransferable
    ) external nonReentrant {
        require(msg.sender == stabilityPoolAddress, "u");

        // NOTE: this requirement is performed in the Stability Pool
        //require(principal > 0, "T");

        // NOTE: this requirement is performed in the Stability Pool
        //require(promiseDays <= 4444 && promiseDays >= 90, "d");

        calendarContract.localSummarizeGeniusDay(0, owner);

        uint256 rewardShares = _calculateRewardShares(principal, promiseDays);

        require(rewardShares > 0, "T");

        uint256 start = geniContract.getCurrentGeniusDay() + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: principal,
            promiseDays: start == 1 ? promiseDays + 1 : promiseDays,
            startDay: start == 1 ? 0 : start,
            penaltyDelta: penaltyContract.counter(),
            rewardShares: rewardShares,
            debtIssueRate: issueRate,
            auctioned: false,
            exodus: false,
            ended: 0,
            nonTransferable: _nonTransferable
        });

        stabilityPoolContract.newMinerCollateralToken(owner, collateralToken, _minerStore[owner].length);
        _minerStore[owner].push(miner);
        calendarContract.incAdvSharesNext(rewardShares);
        geniContract.incAdvLockedSupply(principal);
        penaltyContract.incMinerPopulation(principal);

        emit MintDebtMiner(owner, miner);
    }

    /**
     * @dev unlike the other methods of creating a mienr, this one requires a
     *      Hexodus request that has been granted (accepted) by the OA Grantor.
     *
     * @param requestIndex  identifier for the Hexodus request.
     * @param _promiseDays promise days
     */
    function mintHexodusMiner(
        uint256 requestIndex,
        uint256 _promiseDays
    ) external nonReentrant {
        // STEP 1: calculate the new Genius principal
        IHexodus.HexodusRequest memory req = hexodusContract.getRequest(
            msg.sender, requestIndex);
        require(req.status == HEXODUS_STATUS_GRANTED, "u");

        // multiply by 10 to convert HEX precision to GENI precision.
        uint256 _geniPrincipal = req.totalHexNuked * PHI * 10 / PHI_PRECISION;

        // NOTE: OA Grantor will be trusted *NOT* to allow minting of 0 GENI
        // miners from Hexodus requests -- to save the end user on gas.
        if (_geniPrincipal >= MAX_GENITO_PRINCIPAL) {
            _geniPrincipal = MAX_GENITO_PRINCIPAL - 1;
        }

        require(_promiseDays <= 4444 && _promiseDays >= 90, "d");
        require(hexodusReserve > 0, "0");

        calendarContract.localSummarizeGeniusDay(0, msg.sender);

        uint256 rewardShares = _calculateRewardShares(
            _geniPrincipal,
            _promiseDays
        );
        // Hexodus miners will be pardoned for 0 rewardshare yielding miners

        uint256 start = geniContract.getCurrentGeniusDay() + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: _geniPrincipal,
            promiseDays: start == 1 ? _promiseDays + 1 : _promiseDays,
            startDay: start == 1 ? 0 : start,
            penaltyDelta: penaltyContract.counter(),
            rewardShares: rewardShares,
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: 0,
            nonTransferable: false
        });

        _minerStore[msg.sender].push(miner);
        calendarContract.incAdvSharesNext(rewardShares);
        geniContract.incAdvLockedSupply(_geniPrincipal);
        penaltyContract.incMinerPopulation(_geniPrincipal);

        if(_geniPrincipal < hexodusReserve) {
            hexodusReserve -= _geniPrincipal;
        } else {
            _geniPrincipal = hexodusReserve;
            hexodusReserve = 0;
        }

        hexodusContract.setRequestMinted(msg.sender, requestIndex, _geniPrincipal);
        emit MintHexodusMiner(msg.sender, miner);
    }

    /**
     * @return rewardShares (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / shareRate
     */
    function _calculateRewardShares(
        uint256 _genitoPrincipal,
        uint256 _promiseDays
    ) public view returns (uint256 rewardShares) {
        // @notice genitoPrincipal, promiseDayBonus, genitoSizebonus, AND shareRate are all in genitos precision WHILE share precision is 12.
        rewardShares =
            ((_genitoPrincipal +
                _promiseDayBonus(_genitoPrincipal, _promiseDays) +
                _genitoSizeBonus(_genitoPrincipal)) * SHARE_PRECISION) /
            (calendarContract.shareRate());
    }

    /**
        @notice this is an internal helper function to update the current mint summary
    */
    function _updateMintSummary(
        uint256 _currentDay,
        uint256 _legacyGenius
    ) internal returns (uint256) {
        MintSummary storage summary = mintSummary;

        // check max burnable out of bounds condition
        uint256 legacyGenius = _legacyGenius;
        if (_legacyGenius + summary.actualBurned > summary.maxBurnableLegacy) {
            // threshold exceeded, take the difference and set the above values
            legacyGenius = _legacyGenius + summary.actualBurned - summary.maxBurnableLegacy;
        }

        // at this point, the current day falls outside of the current periods range, so the mint summary store must be updated.
        uint256 nextMultiplier = _geniusBonusMultiplier(_currentDay);
        /**
         *  @notice bonusLostForever = oaMintableBalance for this period
         *  @dev bonusLostForever = Bonus Multiplier - Next Multiplier) * (Max Burnable - Actual Burned) / 10^9
         */
        uint256 bonusLostForever = ((summary.bonusMultiplier - nextMultiplier) *
            (summary.maxBurnableLegacy - summary.actualBurned)) /
            (LGENI_GENI_DIFF_PRECISION * 10);

        geniContract.incOaMintableBalance(bonusLostForever);

        /**
         *  @notice emit record of old summary
         */
        emit MintSummaryRecord(mintSummary, bonusLostForever);

        /**
         *  @dev construct new summary and set it to the current mint summary
         *       and update values
         */
        mintSummary = MintSummary({
            periodStart: summary.periodEnd + 1,
            periodEnd: summary.periodEnd + 4,
            maxBurnableLegacy: summary.maxBurnableLegacy - summary.actualBurned,
            bonusMultiplier: nextMultiplier,
            actualBurned: legacyGenius,
            bonusLostForever: bonusLostForever
        });

        return legacyGenius * nextMultiplier / LGENI_GENI_DIFF_PRECISION;
    }

    /**
     * @notice internal function that calculates the bonus multipler for the beginning period of genius
     */
    function _geniusBonusMultiplier(uint256 _currentDay)
        internal
        pure
        returns (uint256 multiplier)
    {
        uint256 floor = _currentDay / 4;
        multiplier = 10000 * (295 - _min(floor * 4 * 10, 290)) / 295;
    }


    /**
     *  @notice MIN(Genitos * φ^φ, Genitos * (Promise Days - 1) / 1456)
     */
    function _promiseDayBonus(uint256 _genitoPrincipal, uint256 _promiseDays)
        internal
        pure
        returns (uint256 cappedPromiseDayBonus)
    {
        uint256 genitosPhi = (_genitoPrincipal * PHI_POW_PHI) / (PHI_PRECISION);

        uint256 genitosDays = (_genitoPrincipal * (_promiseDays - 1)) / (1456);

        cappedPromiseDayBonus = genitosPhi <= genitosDays
            ? genitosPhi
            : genitosDays;
    }

    /** 
     *  @notice Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18
     */
    function _genitoSizeBonus(uint256 _genitoPrincipal)
        internal
        pure
        returns (uint256 cappedSizeBonus)
    {
        // we are upscaling genito principal to compare accurately with the raw PHI number
        // MIN(Genitos, φ/10 * 10^18)
        // genitoSizeBonus = Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18 / PHI_PRECISION (from previous upscaling)
        cappedSizeBonus = _genitoPrincipal * _min(_genitoPrincipal * PHI_PRECISION, PHI * 10**17) / 10**18 / PHI_PRECISION;
    }

    /**
     * @dev compare two numbers and return smaller one.
     * @param a number a
     * @param b number b
     * @return smaller value
     */
    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }

    /**
     * @notice only callable by genius and auction contracts, set auctioned status of a miner
     */
    function setMinerStoreAuctioned(address owner, uint256 minerIndex, bool auctioned) external {
        require(msg.sender == auctionAddress, "u");
        _minerStore[owner][minerIndex].auctioned = auctioned;
    }

    /**
     * @notice only callable by genius contract, set transferred status of a miner
     * 
     * When a miner is auctioned and then transferred to a new owner, the prior
     * owner keeps a copy of their miner data.  To prevent them from auctioning
     * the miner again -- or from ending or shutting down a miner that they have
     * auctioned, we prevent this from happening by making the Miner "Non-
     * Transferable".
     */
    function setMinerStoreTransferred(address owner, uint256 minerIndex, bool transferred) external {
        require(msg.sender == auctionAddress, "u");
        _minerStore[owner][minerIndex].nonTransferable = transferred;
    }

    /**
     * @notice only callable by genius contract, set ended status of a miner
     */
    function setMinerEnded(address owner, uint256 minerIndex, uint256 ended) external {
        require(msg.sender == geniAddress, "u");
        _minerStore[owner][minerIndex].ended = ended;
    }

    /**
     * @notice only callable by genius contract, set exodus status of a miner
     */
    function setMinerStoreExodus(address owner, uint256 minerIndex, bool exodus) external {
        require(msg.sender == geniAddress, "u");
        _minerStore[owner][minerIndex].exodus = exodus;
    }

    /**
     * @notice only callable by genius contract, set lemClaimDay value of a miner
     */
    function setMinerStoreLemClaimDay(address owner, uint256 minerIndex, uint256 lemClaimDay) external {
        require(msg.sender == geniAddress, "u");
        _minerStore[owner][minerIndex].lemClaimDay = lemClaimDay;
    }

    /**
     * @notice only callable by genius contract, push a new miner to array
     */
    function addMiner(address newOwner, Miner calldata miner) external {
        require(msg.sender == auctionAddress, "u");
        _minerStore[newOwner].push(miner);
    }

    /**
     * @notice public facing view, return miner specified by param of owner and minerIndex
     */
    function minerStore(address owner, uint256 minerIndex) public view returns(Miner memory miner) {
        return _minerStore[owner][minerIndex];
    }

    /**
     * @notice public facing view, length of miner store array
     */
    function minerStoreLength(address owner) public view returns (uint256 length) {
        return _minerStore[owner].length;
    }

    /**
     * @notice public facing view, get all miners of a specified owner
     */
    function getMiners(address owner) public view returns(Miner[] memory miners) {
        return _minerStore[owner];
    }

    /**
     * @dev    public facing, sets all miners owned by the sender as exodus
     *         status and does the necessary accounting
     * @param  callbackContract the contract with the 'exodus' function implemented that will be
     *         invoked as a result of proofOfExodus' success.
     */
    function proofOfExodus(address callbackContract) external nonReentrant {
        uint256 balance = geniContract.balanceOf(msg.sender);
        if (balance > 0) {
            geniContract.burn(msg.sender, balance);
            calendarContract.increaseBurnedSupply(balance);
        }

        Miner[] memory miners = _minerStore[msg.sender];
        uint256 length = miners.length;
        Miner[] memory exodusMiners = new Miner[](length);
        uint256 counter = 0;
        for (uint256 i = 0; i < length; i++) {
            Miner memory miner = miners[i];
            if (miner.exodus || miner.auctioned || miner.ended > 0) continue;
            _minerStore[msg.sender][i].exodus = true;
            miner.exodus = true;
            exodusMiners[counter] = miner;
            counter++;
        }
        IGeneral(callbackContract).exodus(msg.sender, balance, counter, exodusMiners);

        emit ProofOfExodus(callbackContract, msg.sender, balance, exodusMiners);
    }

    /**
     * @dev    Public facing, burns supply specified by sender.
     * @param  tokenAmount  the amount of tokens from the user's wallet that
     *                      will be used benevolently.
     * @param  settleCollateral  the token in the stability pool to settle debt.
     */
    function proofOfBenevolence(uint256 tokenAmount, address settleCollateral)
        external nonReentrant
    {
        // distribute the tokens benevolently
        uint256 toAdv = tokenAmount * PHI_PRECISION / PHI;
        uint256 burnedIndefinitely = tokenAmount * PHI_NPOW_3 / PHI_PRECISION;
        uint256 toOa = tokenAmount - toAdv - burnedIndefinitely;

        // NOTE: if the settle collateral is the GENI token itself, then POB
        // will not settle Stability Pool debt.  Instead, it will redistribute
        // and burn the EOA's tokens according to the same tokenomics of
        // redistributing mining penalties.
        //
        // OR: if the settle collateral is not a collateral in the stability
        // pool that can be settled, then also do not attempt to settle.
        if (settleCollateral == geniAddress ||
            !stabilityPoolContract.existingCollaterals(settleCollateral))
        {
            // STEP 1: Burn toAdv and burnedIndefinitely amount.
            geniContract.burn(msg.sender, toAdv + burnedIndefinitely);
            calendarContract.increaseBurnedSupply(toAdv + burnedIndefinitely);

            // STEP 2: Increase Daily Penalties so that Advanced Miners will
            // receive the burned tokens.
            calendarContract.incDailyPenalties(toAdv);
        }
        else {
            // STEP 0: settle as much debt with toAdv as possible.  Record the
            // amount that didn't get settled, because we will need to ensure
            // that amount is burned.  NOTE: the stability pool will burn the
            // amount of toAdv that is possible to be settled.
            uint256 unsettled = toAdv - stabilityPoolContract.pobSettleGeniusDebt(
                settleCollateral, toAdv);

            // STEP 1: Burn the burnedIndefinitely amount, and only burn the
            // amount toAdv that remains unsettled.
            geniContract.burn(msg.sender, burnedIndefinitely + unsettled);
            calendarContract.increaseBurnedSupply(burnedIndefinitely + unsettled);

            // STEP 2: Increase Daily Penalties by toAdv amount that did not
            // get settled.
            calendarContract.incDailyPenalties(unsettled);
        }

        // FINALLY: Send the OA Beneficiary their portion.
        IERC20(geniAddress).transferFrom(msg.sender,
            geniContract.oaBeneficiary(), toOa);
        emit ProofOfBenevolence(msg.sender, tokenAmount);
    }
}
