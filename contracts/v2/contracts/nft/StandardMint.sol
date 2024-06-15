// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023. All Rights Reserved.
pragma solidity 0.8.23;


/**
 * feeForUltimate: collateral amount cost to mint 1 "ULTIMATE PACK" NFT, this is
 *      in the smallest unit for the token.
 * feeForBooster: collateral amount cost to mint 1 "BOOSTER PACK" NFT, this is
 *      in the smallest unit for the token, considering the precision.
 */
struct StandardMintSetting {
    uint128 feeForUltimate;
    uint128 feeForBooster;
}

error ErrorMintSettingDoesNotExist();
error ErrorInvalidSetting();
error MustWaitAnotherBlock();
error ErrorUnauthorized();

/**
 * @dev PHI constants are necessary for rarity calculations
 */

uint256 constant PHI_PRECISION = 10**27;
// PHI^-3
uint256 constant PHI_NPOW_3 = 236067977499789696409173668;
// PHI^-6
uint256 constant PHI_NPOW_6 = 55728090000841214363305325;
// PHI^-7 = 0.034441853748633026659628846753295530364019337474917
uint256 constant PHI_NPOW_7 = 34441853748633026659628846;
// PHI^-10 = 0.0081306187557833487477241098899035253829951106830425
uint256 constant PHI_NPOW_10 = 8130618755783348747724109;
// PHI^-11 = 0.0050249987406414902082282585417924771075170027128947
uint256 constant PHI_NPOW_11 = 5024998740641490208228258;

// These numbers are all based on PHI ratio rarity, and the most rare rarity
// classes are defined, first.
uint256 constant MAX_MYTHIC_AMPED = PHI_NPOW_11;
uint256 constant MAX_MYTHIC = MAX_MYTHIC_AMPED + PHI_NPOW_10;
uint256 constant MAX_RARE_AMPED = MAX_MYTHIC + PHI_NPOW_10;
uint256 constant MAX_RARE = MAX_RARE_AMPED + PHI_NPOW_7;
uint256 constant MAX_UNCOMMON_AMPED = MAX_RARE + PHI_NPOW_7;
uint256 constant MAX_COMMON_AMPED = MAX_UNCOMMON_AMPED + PHI_NPOW_6;
uint256 constant MAX_UNCOMMON = MAX_COMMON_AMPED + PHI_NPOW_3;

// Rarities: maximum of 256 different rarities (8 bits)
uint8 constant RARITY_COMMON = 0;
uint8 constant RARITY_UNCOMMON = 1;
uint8 constant RARITY_COMMON_AMPED = 2;
uint8 constant RARITY_UNCOMMON_AMPED = 3;
uint8 constant RARITY_RARE = 4;
uint8 constant RARITY_RARE_AMPED = 5;
uint8 constant RARITY_MYTHIC = 6;
uint8 constant RARITY_MYTHIC_AMPED = 7;

uint256 constant ULTIMATE_TOKEN_ID = 2**255 - 1;
uint256 constant BOOSTER_TOKEN_ID = 2**255 - 2;

// Varieties: maximum of 256 different varieties (8 bits) per rarity.  Define
// this array in your Editions contract.
//uint256[] VARIETIES = [
//    // common (0)
//    15,
//    // uncommon (1)
//    9,
//    // common amped (2)
//    15,
//    // uncommon amped (3)
//    9,
//    // rare (4)
//    6,
//    // rare amped (5)
//    6,
//    // mythic (6)
//    2,
//    // mythic amped (7)
//    2
//];

/**
 * @dev  Calculate the Rarity of a PHI_PRECISION'd number.
 * @param  number  a (random) number from 0-PHI_PRECISION
 * @return  the Standard Rarity
 */
function standardCalculateRarity(uint256 number) pure returns (uint8) {
    // scale down between 0 to 1 (in phi precision)
    number %= PHI_PRECISION;

    if (number < MAX_MYTHIC_AMPED) {
        return RARITY_MYTHIC_AMPED;
    }
    else if (number < MAX_MYTHIC) {
        return RARITY_MYTHIC;
    }
    else if (number < MAX_RARE_AMPED) {
        return RARITY_RARE_AMPED;
    }
    else if (number < MAX_RARE) {
        return RARITY_RARE;
    }
    else if (number < MAX_UNCOMMON_AMPED) {
        return RARITY_UNCOMMON_AMPED;
    }
    else if (number < MAX_COMMON_AMPED) {
        return RARITY_COMMON_AMPED;
    }
    else if (number < MAX_UNCOMMON) {
        return RARITY_UNCOMMON;
    }

    return RARITY_COMMON;
}

function standardCalculateTokenId(
    uint8 rarity,
    uint8 variety
) pure returns (uint256) {
    return ((uint256(rarity) << 8) | variety) + 1;
}
