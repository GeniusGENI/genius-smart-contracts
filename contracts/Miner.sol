// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";


contract Miner {

    constructor(address _geniAddress, address _penaltyAddress, address _calendarAddress) {
    }

    /**
     * @dev Initiates a new genius miner
     * @param _geniPrincipal amount of GENI allocated to this miner
     * @param _miningPolicy 0 = basic, 1 = advanced
     * @param _promiseDays amount of time pledged to mine
     */
    function calcNewGeniusMiner(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays
    ) public {
        require(_geniPrincipal > 0, "T");
        require(_promiseDays <= 4444 && _promiseDays > 0, "d");

        if (_miningPolicy && _promiseDays < 90) revert("F");

        calendar.localSummarizeGeniusDay(0, msg.sender);

        uint256 rewardShares = _calculateRewardShares(
            _geniPrincipal,
            _promiseDays
        );

        uint256 start = _currentGeniusDay() + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: _miningPolicy,
            principal: _geniPrincipal,
            promiseDays: start == 1 ? _promiseDays + 1 : _promiseDays,
            startDay: start == 1 ? 0 : start,
            shareRate: calendar.getShareRate(),
            penaltyDelta: penaltyContract.counter(),
            rewardShares: rewardShares,
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: false,
            transferred: false
        });

        minerStore[msg.sender].push(miner);

        if (_miningPolicy) {
            calendar.incAdvSharesNext(rewardShares);
            advLockedSupply += _geniPrincipal;
        } else {
            calendar.incBasicSharesNext(rewardShares);
            basicLockedSupply += _geniPrincipal;
        }
        penaltyContract.incMinerPopulation(_geniPrincipal);

        _burn(msg.sender, _geniPrincipal);

        emit NewGeniusMiner(msg.sender, miner);
    }

    /**
        @dev creates a new genius miner with legacy tokens
     */
    function calcMintGeniusMiner(uint256 _legacyGeni, uint256 _promiseDays) public {
        require(_legacyGeni > 0, "T");
        require(_promiseDays <= 4444 && _promiseDays >= 90, "d");

        calendar.localSummarizeGeniusDay(0, msg.sender);

        uint256 geniusDay = _currentGeniusDay();
        uint256 geniusTotal = (
            _updateMintSummary(geniusDay, _legacyGeni)
        ) / 10;
        require(geniusTotal > 0, "T");

        uint256 rewardShares = _calculateRewardShares(
            geniusTotal,
            _promiseDays
        );

        uint256 start = geniusDay + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: geniusTotal,
            promiseDays: start == 1 ? _promiseDays + 1 : _promiseDays,
            startDay: start == 1 ? 0 : start,
            shareRate: calendar.getShareRate(),
            penaltyDelta: penaltyContract.counter(),
            rewardShares: rewardShares,
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: false,
            transferred: false
        });

        minerStore[msg.sender].push(miner);
        calendar.incAdvSharesNext(rewardShares);
        advLockedSupply += geniusTotal;
        penaltyContract.incMinerPopulation(geniusTotal);

        legacyGeni.transferFrom(msg.sender, address(0), _legacyGeni);
        emit NewGeniusMiner(msg.sender, miner);
    }

    function calcMintDebtMiner(
        address owner,
        uint256 principal,
        uint256 promiseDays,
        uint256 issueRate,
        address collateralToken
    ) external {
        require(msg.sender == stabilityPoolAddress, "u");

        // NOTE: this requirement is performed in the Stability Pool
        //require(principal > 0, "T");

        // NOTE: this requirement is performed in the Stability Pool
        //require(promiseDays <= 4444 && promiseDays >= 90, "d");

        calendar.localSummarizeGeniusDay(0, owner);

        uint256 rewardShares = _calculateRewardShares(principal, promiseDays);

        uint256 start = _currentGeniusDay() + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: principal,
            promiseDays: start == 1 ? promiseDays + 1 : promiseDays,
            startDay: start == 1 ? 0 : start,
            shareRate: calendar.getShareRate(),
            penaltyDelta: penaltyContract.counter(),
            rewardShares: rewardShares,
            debtIssueRate: issueRate,
            auctioned: false,
            exodus: false,
            ended: false,
            transferred: false
        });

        minerStore[owner].push(miner);
        calendar.incAdvSharesNext(rewardShares);
        advLockedSupply += principal;
        penaltyContract.incMinerPopulation(principal);

        emit NewGeniusMiner(msg.sender, miner);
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
            (calendar.getShareRate());
    }
    /**
        @notice this is an internal helper function to update the current mint summary
    */
    function _updateMintSummary(
        uint256 _currentDay,
        uint256 _legacyGenius
    ) public returns (uint256) {
        MintSummary storage summary = mintSummary;

        // check max burnable out of bounds condition
        uint256 legacyGenius = _legacyGenius;
        uint256 mintedGenius = _legacyGenius / LGENI_GENI_DIFF_PRECISION;
        if (_legacyGenius + summary.actualBurned > summary.maxBurnableLegacy) {
            // threshold exceeded, take the difference and set the above values
            legacyGenius =
                _legacyGenius +
                summary.actualBurned -
                summary.maxBurnableLegacy;
            mintedGenius = legacyGenius / LGENI_GENI_DIFF_PRECISION;
        }

        // at this point, the current day falls outside of the current periods range, so the mint summary store must be updated.
        uint256 nextMultiplier = _geniusBonusMultiplier(_currentDay);
        /**
            @notice bonusLostForever = oaMintableBalance for this period
            @dev bonusLostForever = Bonus Multiplier - Next Multiplier) * (Max Burnable - Actual Burned) / 10^9
         */
        uint256 bonusLostForever = ((summary.bonusMultiplier - nextMultiplier) *
            (summary.maxBurnableLegacy - summary.actualBurned)) /
            (LGENI_GENI_DIFF_PRECISION * 10);

        oaLegacyGeniusMintableBalance += bonusLostForever;

        /**
            @notice emit record of old summary
        */
        emit MintSummaryRecord(mintSummary, bonusLostForever);

        /**
         *@dev construct new summary and set it to the current mint summary and update values
         */
        mintSummary = MintSummary({
            periodStart: summary.periodEnd + 1,
            periodEnd: summary.periodEnd + 4,
            maxBurnableLegacy: summary.maxBurnableLegacy - summary.actualBurned,
            bonusMultiplier: nextMultiplier,
            actualBurned: legacyGenius,
            bonusLostForever: bonusLostForever
        });

        return mintedGenius * nextMultiplier;
    }

    /**
        @notice MIN(Genitos * φ^φ, Genitos * (Promise Days - 1) / 1456)
     */
    function _promiseDayBonus(uint256 _genitoPrincipal, uint256 _promiseDays)
        public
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
        @notice Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18
     */
    function _genitoSizeBonus(uint256 _genitoPrincipal)
        public
        pure
        returns (uint256 cappedSizeBonus)
    {
        // we are upscaling genito principal to compare accurately with the raw PHI number
        // MIN(Genitos, φ/10 * 10^18)
        // genitoSizeBonus = Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18 / PHI_PRECISION (from previous upscaling)
        cappedSizeBonus = _genitoPrincipal * _min(_genitoPrincipal * PHI_PRECISION, PHI * 10**17) / 10**18 / PHI_PRECISION;
    }

}
