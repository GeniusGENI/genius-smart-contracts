// constants.js
const { ethers } = require('ethers');
const INITIAL_SHARE_RATE = ethers.BigNumber.from('2618033988749');
const SHARE_PRECISION = ethers.utils.parseEther("1"); // 10**18
const PHI = ethers.BigNumber.from('1618033988749894848204586834');
const PHI_PRECISION = ethers.BigNumber.from('1' + '0'.repeat(27)); // 10**27
const PHI_DIV_100 = ethers.BigNumber.from('1618033988749894848204586834').div(100);
const MIN_GENIUS_FOR_GIFT = ethers.BigNumber.from('381967');
const MINER_MAX_GENIUS = ethers.BigNumber.from('4444000000000000000');
const GENIUS_LAUNCH_TIME = 1670964246;
const PHI_CALCULATED = (1 + Math.sqrt(5)) / 2;
const PHI_NPOW_1 = ethers.BigNumber.from('618033988749894848204586834');
const PHI_NPOW_2 = ethers.BigNumber.from('381966011250105151795413165');
const PHI_NPOW_4 = ethers.BigNumber.from('145898033750315455386239496');
const PHI_POW_PHI = ethers.BigNumber.from('2178457567937599147372545702');
//const phi = ethers.BigNumber.from('1618033988749894848204586834');
const GENIUS_PRECISION = ethers.BigNumber.from('10').pow(9);
const GENFT_READY_BLOCKS = 2;
//const NULL_ADDRESS = '0x0000000000000000000000000000000000000000';

const SUMMARY_REWARD_1_DAY = 10000000000000;
const SUMMARY_REWARD_10_DAYS = SUMMARY_REWARD_1_DAY;
const SUMMARY_REWARD_100_DAYS = 10 * SUMMARY_REWARD_1_DAY;
const SUMMARY_REWARD_1000_DAYS = 100 * SUMMARY_REWARD_1_DAY;
const SUMMARY_REWARD_TOTAL_MOD_10   = SUMMARY_REWARD_1_DAY
                                      + SUMMARY_REWARD_10_DAYS;
const SUMMARY_REWARD_TOTAL_MOD_100  = SUMMARY_REWARD_1_DAY
                                      + SUMMARY_REWARD_10_DAYS
                                      + SUMMARY_REWARD_100_DAYS;
const SUMMARY_REWARD_TOTAL_MOD_1000 = SUMMARY_REWARD_1_DAY
                                      + SUMMARY_REWARD_10_DAYS
                                      + SUMMARY_REWARD_100_DAYS
                                      + SUMMARY_REWARD_1000_DAYS;

const PHI_NPOW_3 = ethers.BigNumber.from('236067977499789696409173668');
const PHI__TO__GENIUS_PRECISION = ethers.BigNumber.from('1' + '0'.repeat(18)); // 10**18;
const PPS_EXTRA_PRECISION = ethers.BigNumber.from('10000');
const CALENDAR_MAX_PPS = ethers.BigNumber.from('2').pow(128).sub(1);
const MAX_DAILY_INFLATION = ethers.BigNumber.from('2').pow(64).sub(1);
const GENIUS_RATIO = ethers.BigNumber.from('115251152511525115251152');

module.exports = {
    INITIAL_SHARE_RATE,
    SHARE_PRECISION,
    PHI_PRECISION,
    PHI_DIV_100,
    MIN_GENIUS_FOR_GIFT,
    MINER_MAX_GENIUS,
    GENIUS_LAUNCH_TIME,
//    NULL_ADDRESS,
    PHI,
    PHI_CALCULATED,
    PHI_NPOW_1,
    PHI_NPOW_2,
    PHI_NPOW_4,
    PHI_POW_PHI,
    GENIUS_PRECISION,
    GENFT_READY_BLOCKS,
    SUMMARY_REWARD_1_DAY,
    SUMMARY_REWARD_10_DAYS,
    SUMMARY_REWARD_100_DAYS,
    SUMMARY_REWARD_1000_DAYS,
    SUMMARY_REWARD_TOTAL_MOD_10,
    SUMMARY_REWARD_TOTAL_MOD_100,
    CALENDAR_MAX_PPS,
    PPS_EXTRA_PRECISION,
    PHI_NPOW_3,
    SUMMARY_REWARD_TOTAL_MOD_1000,
    GENIUS_RATIO,
    MAX_DAILY_INFLATION,
    PHI__TO__GENIUS_PRECISION
};
