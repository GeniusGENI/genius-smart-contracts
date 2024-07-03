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
const PHI_NPOW_3 = ethers.BigNumber.from('236067977499789696409173668');
const PHI_NPOW_4 = ethers.BigNumber.from('145898033750315455386239496');
const PHI_NPOW_5 = ethers.BigNumber.from('90169943749474241022934171');
const PHI_NPOW_6 = ethers.BigNumber.from('55728090000841214363305325');
const PHI_NPOW_7 = ethers.BigNumber.from('34441853748633026659628846');
const PHI_POW_PHI = ethers.BigNumber.from('2178457567937599147372545702');
const PHI_DIV_10 = PHI.div(10);
//const phi = ethers.BigNumber.from('1618033988749894848204586834');
const GENIUS_PRECISION = ethers.BigNumber.from('10').pow(9);
const PREMIUM_PRECISION = ethers.BigNumber.from('10').pow(6);

const GENFT_READY_BLOCKS = 2;
// TODO -- update to use ethers
const NULL_ADDRESS = '0x0000000000000000000000000000000000000000';
const LGENI_GENI_DIFF_PRECISION = ethers.BigNumber.from('1000000000');
const MINER_MAX_LEGACY = ethers.BigNumber.from('4444000000000000000000000');
const PREMIUM_PRECISION = 10 ** 4;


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

const PHI__TO__GENIUS_PRECISION = ethers.BigNumber.from('1' + '0'.repeat(18)); // 10**18;
const PPS_EXTRA_PRECISION = ethers.BigNumber.from('10000');
const CALENDAR_MAX_PPS = ethers.BigNumber.from('2').pow(128).sub(1);
const MAX_DAILY_INFLATION = ethers.BigNumber.from('2').pow(64).sub(1);
const GENIUS_RATIO = ethers.BigNumber.from('115251152511525115251152');

// TODO -- make a better description of the type of miner. Implement more.
const COLLATERAL_MINER_FLAGS = 49152;
const BASIC_MINER_FLAGS = 32768;
const MIN_PUMPABLE_RATE = 180000;
const VAULT_PRECISION = ethers.BigNumber.from('10').pow(18);;
const GENIUS_AND_VAULT_PRECISION = GENIUS_PRECISION.mul(VAULT_PRECISION);
const MAX_REDEEM_RATE = ethers.BigNumber.from('2').pow(128).sub(1);
const MAX_ISSUE_RATE = ethers.BigNumber.from('2').pow(96).sub(1);

const MinerFlagsEnums = {
  State: Object.freeze({
    ERA: 0,           // Bit 0: ERA state
    EXODUS: 1,        // Bit 1: EXODUS state
    RESERVED: 2,      // Bit 2: Flag marking to allow access to reserved data
    LEM_CLAIM: 3,     // Bit 3: LEM claim
    NO_TX: 4,         // Bit 4: Flag marking "do not transfer"
    RU_ACCESS: 5,     // Bit 5: Flag marking to allow Registered User access
    AUCTION: 6,       // Bit 6: Auction state
    GUARANTEED: 7     // Bit 7: Guaranteed state
  }),
  Share: Object.freeze({
    RESERVED_A: 0,     // Bit 0: Reserved
    RESERVED_B: 1,     // Bit 1: Reserved
    EEM: 2,           // Bit 2: The miner ended early
    BENEFICIARY: 3,   // Bit 3: The rewards were sent to the miner's beneficiary, not the owner
    CO_ACCESS: 4,     // Bit 4: Co-access
    LEM_CLAIM: 5,     // Bit 5: LEM claim
    CREDIT: 6,        // Bit 6: Credit
    POLICY: 7         // Bit 7: Policy
  })
};

module.exports = {
    INITIAL_SHARE_RATE,
    SHARE_PRECISION,
    PHI_PRECISION,
    PHI_DIV_100,
    MIN_GENIUS_FOR_GIFT,
    MINER_MAX_GENIUS,
    GENIUS_LAUNCH_TIME,
    NULL_ADDRESS,
    PHI,
    PHI_CALCULATED,
    PHI_NPOW_1,
    PHI_NPOW_2,
    PHI_NPOW_3,
    PHI_NPOW_4,
    PHI_NPOW_5,
    PHI_NPOW_6,
    PHI_NPOW_7,
    PHI_POW_PHI,
    PHI_DIV_10,
    GENIUS_PRECISION,
    PREMIUM_PRECISION,
    GENFT_READY_BLOCKS,
    COLLATERAL_MINER_FLAGS,
    BASIC_MINER_FLAGS,
    MinerFlagsEnums,
    GENFT_READY_BLOCKS,
    PREMIUM_PRECISION,
    SUMMARY_REWARD_1_DAY,
    SUMMARY_REWARD_10_DAYS,
    SUMMARY_REWARD_100_DAYS,
    SUMMARY_REWARD_1000_DAYS,
    SUMMARY_REWARD_TOTAL_MOD_10,
    SUMMARY_REWARD_TOTAL_MOD_100,
    SUMMARY_REWARD_TOTAL_MOD_1000,
    CALENDAR_MAX_PPS,
    PPS_EXTRA_PRECISION,
    GENIUS_RATIO,
    MAX_DAILY_INFLATION,
    PHI__TO__GENIUS_PRECISION,
    LGENI_GENI_DIFF_PRECISION,
    MINER_MAX_LEGACY,
    MIN_PUMPABLE_RATE,
    VAULT_PRECISION,
    GENIUS_AND_VAULT_PRECISION,
    MAX_REDEEM_RATE,
    MAX_ISSUE_RATE
};
