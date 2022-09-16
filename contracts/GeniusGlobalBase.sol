// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.

pragma solidity ^0.8.4;

abstract contract GeniusGlobalBase {

    /** PHI Constants
     * @notice all of the above constants (PHI & GENIUS_RATIO) have 21 decimals of precision
     */

    uint256 internal constant PHI = 1618033988749894848204586834;
    // PHI^-1 = 0.61803398874989484820458683436563811772030917980576
    uint256 internal constant PHI_NPOW_1 = 618033988749894848204586834;
    // PHI^-2 = 0.38196601125010515179541316563436188227969082019424
    uint256 internal constant PHI_NPOW_2 = 381966011250105151795413165;
    // PHI^-3 = 0.23606797749978969640917366873127623544061835961153
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409173668;
    // PHI^-3.5 = 0.18558516575586807029616916594610619486184991016702
    uint256 internal constant PHI_NPOW_35 = 185585165755868070296169165;
    // PHI^-4 = 0.14589803375031545538623949690308564683907246058271
    uint256 internal constant PHI_NPOW_4 = 145898033750315455386239496;
    // PHI^-5 = 0.090169943749474241022934171828190588601545899028814
    uint256 internal constant PHI_NPOW_5 = 90169943749474241022934171;
    // PHI^2 = 2.6180339887498948482045868343656381177203091798058
    uint256 internal constant PHI_POW_2 = 2618033988749894848204586834;
    // PHI^3.5 = 5.3883617040570534648963845568983923341930682411958
    uint256 internal constant PHI_POW_35 = 5388361704057053464896384556;
    // PHI^PHI = 2.1784575679375991473725457028712458518070433016933
    uint256 internal constant PHI_POW_PHI = 2178457567937599147372545702;
    // PHI*(10^-1) = 0.16180339887498948482045868343656381177203091798058
    uint256 internal constant PHI_ORDER_NPOW_1 = 161803398874989484820458683;
    // 11525 / 99999 / 1000 = 0.00011525115251152511525115251152511525115251152511525
    uint256 internal constant GENIUS_RATIO = 115251152511525115251152;

    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;

    uint256 public constant GENIUS_PRECISION = 1000000000;

    uint256 internal constant LGENI_GENI_DIFF_PRECISION = 1000000000;

    uint8 internal constant GENIUS_DECIMALS = 9;

    // TODO: LAUNCH TIMESTAMP HAS TO BE UDPATED FOR MAINNET DEPLOYMENT
    // use: https://www.unixtimestamp.com/
    //
    // TODO make constant for deployment
    // Tue SEP 11 2022 00:00:00 UTC

    // @notice LAUNCH_TIMESTAMP must be initialized twice, once on calendar, and once on utilities
    uint256 public LAUNCH_TIMESTAMP = 1662854400;

    // 10 ** 18
    uint256 internal constant SHARE_PRECISION = 1000000000000000000;

    // Percentile Precision: 10 ** 2
    uint256 internal constant MINER_PERCENTILE_PRECISION = 100;

    // Penalty Counter Precision: 10 ** 12
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;

    /**
     * @dev round up or ceil a number with the precision specified.
     * @param a number to be rounded up or ceiled
     * @param m precision (10^x, where x >= 0) of ceiling the number
     * @return ceiled value
     */
    function _ceiling(uint256 a, uint256 m) internal pure returns (uint256) {
        //return ((a + m - 1) / m) * m;
        return (a / m + (a % m == 0 ? 0 : 1)) * m;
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
     * @dev compare two numbers and return greater one.
     * @param a number a
     * @param b number b
     * @return greater value
     */
    function _max(uint256 a, uint256 b) internal pure returns (uint256) {
        return a > b ? a : b;
    }    
}