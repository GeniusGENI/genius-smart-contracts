// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity ^0.8.4;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "../Utilities.sol";

contract GeniusMock is ERC20, Utilities {
    constructor() ERC20("Genius", "GENI") {}

    function _geniusBonusMultiplier(uint256 periodStart)
        internal
        pure
        returns (uint256 multiplier)
    {
        uint256 p = (periodStart) * 10 <= 290 ? (periodStart) * 10 : 290;

        // this should work as the 29.5 x 10 = 295 cancels out (?)
        multiplier =
            ((10000 * GENIUS_PRECISION) * (295 - p)) /
            (295 * GENIUS_PRECISION);
    }

    /**
        @notice this is an internal helper function to update the current mint summary
    */
    function _updateMintSummary(
        uint256 _currentDay,
        uint256 _legacyGenius,
        uint256 _mintedGenius
    ) public returns (uint256) {
        MintSummary storage summary = mintSummary;

        // check max burnable out of bounds condition
        uint256 legacyGenius = _legacyGenius;
        uint256 mintedGenius = _mintedGenius;
        if (_legacyGenius + summary.actualBurned > summary.maxBurnableLegacy) {
            // threshold exceeded, take the difference and set the above values
            legacyGenius =
                _legacyGenius +
                summary.actualBurned -
                summary.maxBurnableLegacy;
            mintedGenius = legacyGenius / GENIUS_PRECISION;
        }

        if (
            (summary.periodStart <= _currentDay &&
                _currentDay <= summary.periodEnd) || summary.periodEnd == 0
        ) {
            // TODO what else should be done here?
            summary.actualBurned += legacyGenius;
            return mintedGenius * summary.bonusMultiplier;
        }

        // after day 33, we are done with the logic below.
        if (_currentDay >= 33) {
            summary.periodEnd = 0;
            summary.bonusMultiplier = 169;
            return 169 * mintedGenius;
        }
        // at this point, the current day falls outside of the current periods range, so the mint summary store must be updated.
        uint256 nextMultiplier = _geniusBonusMultiplier(
            summary.periodStart + 5
        );
        /**
            @notice bonusLostForever = oaMintableBalance for this period
            @dev bonusLostForever = Bonus Multiplier - Next Multiplier) * (Max Burnable - Actual Burned) / 10^9
         */
        uint256 bonusLostForever = ((summary.bonusMultiplier - nextMultiplier) *
            (summary.maxBurnableLegacy - summary.actualBurned)) /
            (GENIUS_PRECISION * 10);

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

    /** @notice PHI PRECISION return value */
    function _penaltyMultiplier(uint256 minerPenaltyDelta)
        public
        view
        returns (uint256)
    {
        int256 max = (((int256(penaltyCounter) - int256(minerPenaltyDelta)) *
            (int256(PHI_NPOW_5))) + int256(PHI_PRECISION));

        return max > 0 ? uint256(max) : 0;
    }

    function _blackOutPeriod(uint256 penaltyMultilpier)
        public
        pure
        returns (uint256)
    {
        uint256 phiDiv10 = PHI_PRECISION / 10;

        uint256 min = (penaltyMultilpier) /
            (phiDiv10 * PHI_NPOW_35);

        min = PHI_NPOW_2 > min ? min : PHI_NPOW_2;

        return phiDiv10 > min ? phiDiv10 : min;
    }

    function _blackOutDays(uint256 promiseDays, uint256 blackOutPeriod)
        internal
        pure
        returns (uint256)
    {
        uint256 blackOutPeriodUnPrecisioned = blackOutPeriod / PHI_PRECISION;

        int256 max = int256(promiseDays * blackOutPeriodUnPrecisioned) - 1;

        return max > 0 ? uint256(max) : 0;
    }
}
