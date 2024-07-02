const { MerkleTree } = require("merkletreejs");
const keccak256 = require("keccak256");
const { ethers } = require("hardhat");
const { INITIAL_SHARE_RATE, SHARE_PRECISION, PHI_PRECISION, PHI_DIV_100, MIN_GENIUS_FOR_GIFT, MINER_MAX_GENIUS,
        GENIUS_LAUNCH_TIME, PHI, PHI_CALCULATED, PHI_NPOW_1, PHI_NPOW_2, PHI_NPOW_4, PHI_POW_PHI, GENIUS_PRECISION,
        GENFT_READY_BLOCKS, SUMMARY_REWARD_1_DAY, SUMMARY_REWARD_10_DAYS, SUMMARY_REWARD_100_DAYS,
        SUMMARY_REWARD_1000_DAYS, SUMMARY_REWARD_TOTAL_MOD_10, SUMMARY_REWARD_TOTAL_MOD_100, CALENDAR_MAX_PPS,
        PPS_EXTRA_PRECISION, PHI_NPOW_3, SUMMARY_REWARD_TOTAL_MOD_1000, GENIUS_RATIO, MAX_DAILY_INFLATION,
        PHI__TO__GENIUS_PRECISION, PREMIUM_PRECISION }
        = require("./constants.js");
const { BigNumber } = require("ethers");
const { OwnerCappedDistGenius } = require("./structures.js")
const fs = require('fs');

const genMTree = (data) => {
  result = Object.keys(data).map(
    (key) =>
      ethers.utils
        .solidityKeccak256(["address", "uint256"], [key, data[key].toString()])
        .substr(2),
    "hex"
  );

  tree = new MerkleTree(result, keccak256, { sortPairs: true });

  const root = tree.getHexRoot();
  // verify
  result.forEach((leaf, index) => {
    const proof = tree.getHexProof(leaf);
    if (!tree.verify(proof, leaf, root)) console.log(leaf);
  });

  return [root, tree];
};

const format = (amount, dec) => {
  return Number(Number(ethers.utils.formatUnits(amount, dec)).toFixed(6));
};

const parse = (amount, dec) => {
  return ethers.utils.parseUnits(amount.toString(), dec);
};

// get a random key from our address: amount pairs
const randomAddress = (obj) => {
  var keys = Object.keys(obj);
  const r = (keys.length * Math.random()) << 0;
  const key = keys[(keys.length * Math.random()) << 0];
  const amount = obj[key].toString();
  const leaf = Buffer.from(
    ethers.utils
      .solidityKeccak256(["address", "uint256"], [key, amount])
      .substr(2),
    "hex"
  );
  return { leaf, address: String(key), amount };
};

const beginCollateral = async (stabilityPoolContract, collateralToBegin, verbose = false) => {
  for (const {address, rate} of collateralToBegin) {
    if (address && rate) {
      await stabilityPoolContract.beginCollateral(address, rate);
      if (verbose) {
          console.log("beginCollateral", address, rate);
      }
    }
  }
}

const calculateExpectedGeniusAfterRedeemingGift = (_amount, _shareRate) => {
    // Ensure amount and shareRate are BigNumbers
    let amount = ethers.BigNumber.from(_amount);
    let shareRate = ethers.BigNumber.from(_shareRate);

    // STEP 1: calculate the initial amount of Genius
    let expectedGenius = amount.mul(INITIAL_SHARE_RATE).div(SHARE_PRECISION);

    // STEP 2: calculate the amount of Genius after decay
    expectedGenius = expectedGenius.mul(INITIAL_SHARE_RATE).div(shareRate);

    // STEP 3: remove the GIFT premium from the Genius calculation
    expectedGenius = expectedGenius.mul(PHI_PRECISION.sub(PHI_DIV_100)).div(PHI_PRECISION);
    return expectedGenius;
}

const baseGenius = (_genius, _shareRate) => {
    // Convert to BigNumbers if they aren't already
    let genius = ethers.BigNumber.from(_genius);
    let shareRate = ethers.BigNumber.from(_shareRate);

    // Perform calculations using BigNumber methods
    let base = genius.mul(shareRate).div(INITIAL_SHARE_RATE);
    return base;
}


const calculateExpectedGiftAfterMintingWithGenius = (_geniusAmount, _shareRate) => {
    // Ensure inputs are BigNumbers and calculate the base
    let base = baseGenius(_geniusAmount, _shareRate);

    // Perform calculations using BigNumber methods
    let expectedGift = base.mul(SHARE_PRECISION).div(INITIAL_SHARE_RATE);

    return expectedGift;
}

const currentGeniusDayGivenTempo = (tempo, blockTimestamp) => {
        // uint256 tempo = ICalendarDevelopment(GENIUS_CONTRACT_CALENDAR).getTempo();
        if (tempo > 0) {
            return (blockTimestamp - GENIUS_LAUNCH_TIME) / tempo;
        }
        else {
        // return (block.timestamp - GENIUS_LAUNCH_TIME) / 1 days;
        return Math.floor((blockTimestamp - GENIUS_LAUNCH_TIME) / 86400);
        }
}

const getCurrentBlockTimestamp = async (ethers) => {
    const currentBlockNumber = await ethers.provider.getBlockNumber();
    const block = await ethers.provider.getBlock(currentBlockNumber);
    const timestamp = block.timestamp;
    const date = new Date(timestamp * 1000);

    // example for output
    // console.log(`Current Block Number: ${currentBlockNumber}`);
    // console.log(`Current Block Timestamp: ${timestamp} (${date.toUTCString()})`);

    return { currentBlockNumber, timestamp, readableDate: date.toUTCString() };
}

const generateSupplyEdgeCaseValues = () => {
  let values = [];
  for (let x = 80; x <= 85; x++) {
    let base = BigNumber.from(2).pow(x).sub(1);
    for (let i = -10; i <= 10; i++) {
      let val = base.add(i);
      if (val.lte(BigNumber.from(2).pow(85).sub(1))) {
        values.push(val);
      }
    }
  }
  return values;
}

const advanceBlockchainTime = async (provider, seconds) => {
//    const currentBlock = await provider.getBlock("latest");
//    console.log("Current timestamp:", currentBlock.timestamp);
//    console.log("advancing seconds: ", seconds)

    await provider.send("evm_increaseTime", [seconds]);
    await provider.send("evm_mine"); // Mine a new block to apply the time increase

//    const newBlock = await provider.getBlock("latest");
//    console.log("New timestamp:", newBlock.timestamp);
}


const ownerCappedDistGenius = (amount) => {
    const phiNpow2 = amount.mul(PHI_NPOW_2);
    const phiNpow4 = amount.mul(PHI_NPOW_4);

    const dist = new OwnerCappedDistGenius(
        phiNpow2.div(PHI_PRECISION),
        phiNpow2.div(PHI_PRECISION),
        phiNpow4.div(PHI_PRECISION),
        amount.sub(phiNpow2.mul(2).add(phiNpow4).div(PHI_PRECISION))
    );

    return dist;
};

// TODO -- phase this out and use the class GeniusCalculator
// this is the reward shares used in Mining.sol
const calculateRewardShares = (genius, promiseDays, shareRate) => {
    const effectiveGenius =  calculateEffectiveGenius(genius, promiseDays);
    const rewardShares = effectiveGenius
        .mul(SHARE_PRECISION)
        .div(shareRate);

    // Assuming you want to return a uint88 value, you can mask the higher bits
    const rewardSharesMasked = rewardShares.and(ethers.BigNumber.from("0xFFFFFFFFFFFFFFFFFFFF")); // 80 bits mask for uint88
    if (!rewardSharesMasked.eq(rewardShares)){
        console.log("OVERFLOW in offchain calculateRewardShares");
    }
    return rewardSharesMasked;
}

// Helper function to calculate the minimum of two BigNumbers
function _min(a, b) {
    return a.lt(b) ? a : b;
}

// TODO -- this should be phased out for use of the class GeniusCalculator
// Calculate the commitment bonus
const commitmentBonus = (genius, promiseDays) => {
    return _min(
        genius.mul(PHI_POW_PHI).div(PHI_PRECISION),
        genius.mul(promiseDays.sub(1)).div(1456)
    );
}

// TODO -- this should be phased out for use of the class GeniusCalculator
// Calculate the genito size bonus
const genitoSizeBonus = (genius) => {
    return genius
        .mul(_min(genius.mul(PHI_PRECISION), PHI.mul(ethers.BigNumber.from(10).pow(17))))
        .div(ethers.BigNumber.from(10).pow(18))
        .div(PHI_PRECISION);
}

// TODO -- this should be phased out for use of the class GeniusCalculator
// Calculate the effective genius
const calculateEffectiveGenius = (genius, promiseDays) => {
    // Ensure that the parameters are BigNumber instances
    const geniusBN = BigNumber.isBigNumber(genius) ? genius : BigNumber.from(genius);
    const promiseDaysBN = BigNumber.isBigNumber(promiseDays) ? promiseDays : BigNumber.from(promiseDays);

    return geniusBN
        .add(commitmentBonus(geniusBN, promiseDaysBN))
        .add(genitoSizeBonus(geniusBN));
}

/**
 * GeniusCalculator - A class for calculating various aspects of the Genius token economics.
 *
 * This class provides methods to calculate effective genius, commitment bonus, genito size bonus,
 * reward shares, and approximate genius from reward shares.
 *
 * Usage:
 * const geniusCalculator = new GeniusCalculator();
 * const effectiveGenius = geniusCalculator.calculateEffectiveGenius(genius, promiseDays);
 * const rewardShares = geniusCalculator.calculateRewardShares(genius, promiseDays, shareRate);
 * const approximatedGenius = geniusCalculator.calculateGeniusFromRewardShares(rewardShares, promiseDays, shareRate);
 */
class GeniusCalculator {
    constructor() {
        this.PHI = PHI;
        this.PHI_POW_PHI = PHI_POW_PHI;
        this.PHI_PRECISION = PHI_PRECISION;
    }

    /**
     * Calculates the effective genius based on the original genius amount and the number of promise days.
     *
     * @param {BigNumber} genius - The original amount of genius tokens.
     * @param {BigNumber} promiseDays - The number of days for the promise.
     * @returns {BigNumber} - The effective genius amount.
     */
    calculateEffectiveGenius(genius, promiseDays) {
        const geniusBN = BigNumber.from(genius);
        const promiseDaysBN = BigNumber.from(promiseDays);

        return geniusBN
            .add(this.commitmentBonus(geniusBN, promiseDaysBN))
            .add(this.genitoSizeBonus(geniusBN));
    }

    /**
     * Calculates the commitment bonus based on the genius amount and the number of promise days.
     *
     * @param {BigNumber} genius - The original amount of genius tokens.
     * @param {BigNumber} promiseDays - The number of days for the promise.
     * @returns {BigNumber} - The commitment bonus.
     */
    commitmentBonus(genius, promiseDays) {
        const bonus1 = genius.mul(this.PHI_POW_PHI).div(this.PHI_PRECISION);
        const bonus2 = genius.mul(promiseDays.sub(1)).div(1456);
        return _min(bonus1, bonus2);
    }

    /**
     * Calculates the genito size bonus based on the genius amount.
     *
     * @param {BigNumber} genius - The original amount of genius tokens.
     * @returns {BigNumber} - The genito size bonus.
     */
    genitoSizeBonus(genius) {
        const minBonus = ethers.BigNumber.from(10).pow(17);
        return genius
            .mul(_min(genius.mul(this.PHI_PRECISION), this.PHI.mul(minBonus)))
            .div(ethers.BigNumber.from(10).pow(18))
            .div(this.PHI_PRECISION);
    }

    /**
     * Calculates the Genius amount based on the effective Genius and the number of promise days.
     *  This is a simplified calculation that is not accurate but is used as a starting guess.
     *
     * @param {string|number|BigNumber} effectiveGenius - The effective Genius amount.
     * @param {string|number|BigNumber} promiseDays - The number of days for which the Genius is promised.
     * @returns {BigNumber} The calculated Genius amount.
     */
    guessGeniusFromEffectiveGenius(effectiveGenius, promiseDays) {
        const effectiveGeniusBN = BigNumber.from(effectiveGenius);
        const promiseDaysBN = BigNumber.from(promiseDays);

        const bonus1 = effectiveGeniusBN.mul(this.PHI_PRECISION).div(this.PHI_POW_PHI);
        const bonus2 = effectiveGeniusBN.mul(1456).div(promiseDaysBN.sub(1));
        const approxCommitmentBonus = _min(bonus1, bonus2);

        return effectiveGeniusBN.sub(approxCommitmentBonus);
    }

    /**
     * Calculates the reward shares based on the genius amount, the number of promise days, and the share rate.
     *
     * @param {BigNumber} genius - The original amount of genius tokens.
     * @param {BigNumber} promiseDays - The number of days for the promise.
     * @param {BigNumber} shareRate - The share rate.
     * @returns {BigNumber} - The reward shares.
     */
    calculateRewardShares(genius, promiseDays, shareRate) {
        const effectiveGenius = this.calculateEffectiveGenius(genius, promiseDays);
        const SHARE_PRECISION = ethers.BigNumber.from(10).pow(18);

        const rewardShares = effectiveGenius
            .mul(SHARE_PRECISION)
            .div(shareRate);

        // Assuming you want to return a uint88 value, you can mask the higher bits
        // If you create a test problem that overflows, change the test numbers.
        const rewardSharesMasked = rewardShares.and(ethers.BigNumber.from("0xFFFFFFFFFFFFFFFFFFFF"));
        if (!rewardSharesMasked.eq(rewardShares)){
            console.log("OVERFLOW in class calculateRewardShares");
        }
        return rewardSharesMasked;
    }

    /**
     * Converts reward shares to effective genius.
     *
     * @param {BigNumber} rewardShares - The reward shares.
     * @param {BigNumber} shareRate - The share rate.
     * @returns {BigNumber} - The effective genius amount.
     */
    rewardSharesToEffectiveGenius(rewardShares, shareRate) {
        const SHARE_PRECISION = ethers.BigNumber.from(10).pow(18);
        return rewardShares.mul(shareRate).div(SHARE_PRECISION);
    }

    /**
     * Approximates the original genius amount from the reward shares, promise days, and share rate.
     * This method provides starts with a guess and approximates the best answer over a loop.
     *
     * @param {BigNumber} rewardShares - The reward shares.
     * @param {BigNumber} promiseDays - The number of days for the promise.
     * @param {BigNumber} shareRate - The share rate.
     * @returns {BigNumber} - The approximate original genius amount.
     */
    calculateGeniusFromRewardShares(rewardShares, promiseDays, shareRate) {
        const effectiveGenius = this.rewardSharesToEffectiveGenius(rewardShares, shareRate); // rewardShares.div(shareRate);
        return this.calculateGeniusFromEffectiveGenius(effectiveGenius, promiseDays);
    }

    /**
     * Approximates the original genius amount from the effective genius and the number of promise days.
     * This method provides starts with a guess and approximates the best answer over a loop.
     *
     * @param {BigNumber} effectiveGenius - The effective genius amount.
     * @param {BigNumber} promiseDays - The number of days for the promise.
     * @param {number} [maxIterations=20] - The maximum number of iterations for the approximation.
     * @param {BigNumber} [tolerance=BigNumber.from(1)] - The tolerance for the approximation.
     * @returns {BigNumber} - The more accurately approximated original genius amount.
     */
    calculateGeniusFromEffectiveGenius(effectiveGenius, promiseDays, maxIterations = 20, tolerance = BigNumber.from(1)) {
        let currentGuess = this.guessGeniusFromEffectiveGenius(effectiveGenius, promiseDays);
        let iteration = 0;

        while (iteration < maxIterations) {
            const currentEffectiveGenius = this.calculateEffectiveGenius(currentGuess, promiseDays);
            const difference = currentEffectiveGenius.sub(effectiveGenius);
            if (difference.abs().lte(tolerance)) {
                return currentGuess;
            }

            const derivative = this.calculateEffectiveGenius(currentGuess.add(tolerance), promiseDays).sub(currentEffectiveGenius);
            currentGuess = currentGuess.sub(difference.mul(tolerance).div(derivative));

            iteration++;
        }

        return currentGuess;
    }
} // end genius class

// TODO -- phase this out for MinerShareData class
// TODO -- I'm not  sure this is accurate. Docs conflict w/ smart contracts.
/**
 * Extracts share data and flags from a bigNumber. Bits:
 *
 *   | bit 88 | bit 87 | bit 86   | bit 85    | bit 84      | bit 83      | bit 82  | bit 81  | bit 80 ... bit 1  |
 *   | Policy | Credit | Released | CO Access | Beneficiary | ReservedB   | ReservedA | mintNft | Shares           |
 *
 * @param {BigNumber|string} shareData - The big number, either as an ethers.BigNumber or a string that can be parsed as ethers.BigNumber,
 *                                    representing the encoded shares and flags.
 * @returns {Object} An object containing the shares amount and boolean values for each flag.
 */
const getSharesFlags = (shareData) => {
  // Ensure shareData is a BigNumber, even if passed as a string
  let bigNumber;
  if (typeof shareData === 'string') {
    bigNumber = BigNumber.from(shareData);
  } else if (BigNumber.isBigNumber(shareData)) {
    bigNumber = shareData;
  } else {
    throw new Error('shareData must be a BigNumber or a string');
  }

  // Extract flags
  const flags = bigNumber.shr(80).toNumber();  // Extract flags and convert to a standard integer

  // Extract shares
  const mask = BigNumber.from(2).pow(80).sub(1); // Create a mask for the first 80 bits
  const shares = bigNumber.and(mask); // Mask the first 80 bits to get the shares

  // Decode each flag
  const policy = (flags >> 7) & 1;
  const credit = (flags >> 6) & 1;
  const released = (flags >> 5) & 1;
  const coAccess = (flags >> 4) & 1;
  const beneficiary = (flags >> 3) & 1;
  const reservedB = (flags >> 2) & 1;
  const reservedA = (flags >> 1) & 1;
  const mintNft = (flags >> 0) & 1;

  return {
    shares,
    flags,
    mintNft: Boolean(mintNft),
    beneficiary: Boolean(beneficiary),
    coAccess: Boolean(coAccess),
    released: Boolean(released),
    credit: Boolean(credit),
    reservedA: Boolean(reservedA),
    reservedB: Boolean(reservedB),
    policy: Boolean(policy)
  };
};

// TODO -- phase this out for MinerShareData class
// It would be nice to easily get the "shares" values, which includes shares and flags
/**
 * Constructs the shareFlags integer from the given boolean flags.
 * Each flag is represented as one of the 5 least significant bits, with the order
 * from most significant to least significant: Policy, Credit, Released, CO Access, Beneficiary.
 *
 * @param {Object} flags - An object containing boolean values for each flag.
 * @returns {number} The integer representing the encoded 5-bit share flags.
 */
const constructShareFlags = (flags) => {
  let shareFlags = 0;

  // Set each flag in its bit position using bitwise OR (|)
  if (flags.policy) shareFlags |= (1 << 7);        // Bit 7 (most significant)
  if (flags.credit) shareFlags |= (1 << 6);        // Bit 6
  if (flags.released) shareFlags |= (1 << 5);      // Bit 5
  if (flags.coAccess) shareFlags |= (1 << 4);      // Bit 4
  if (flags.beneficiary) shareFlags |= (1 << 3);   // Bit 3
  if (flags.mintNft) shareFlags |= (1 << 0);       // Bit 0 (least significant)

  return shareFlags;
};

/**
 * This class summarizes daily activity and calculates performance metrics.
 */
class CalendarDaySummarizer {
    /**
     * Initializes class attributes with global constants.
     */
    constructor() {
        this.SUMMARY_REWARD_TOTAL_MOD_1000 = SUMMARY_REWARD_TOTAL_MOD_1000;
        this.SUMMARY_REWARD_TOTAL_MOD_100 = SUMMARY_REWARD_TOTAL_MOD_100;
        this.SUMMARY_REWARD_TOTAL_MOD_10 = SUMMARY_REWARD_TOTAL_MOD_10;
        this.SUMMARY_REWARD_1_DAY = SUMMARY_REWARD_1_DAY;
        this.PHI = PHI;
        this.PHI_NPOW_1 = PHI_NPOW_1;
        this.PHI_NPOW_3 = PHI_NPOW_3;
        this.PHI_PRECISION = PHI_PRECISION;
        this.PPS_EXTRA_PRECISION = PPS_EXTRA_PRECISION;
        this.SHARE_PRECISION = SHARE_PRECISION;
        this.CALENDAR_MAX_PPS = CALENDAR_MAX_PPS;
        this.GENIUS_RATIO = GENIUS_RATIO;
        this.MAX_DAILY_INFLATION = MAX_DAILY_INFLATION;
        this.PHI__TO__GENIUS_PRECISION = PHI__TO__GENIUS_PRECISION;
    }


    /**
     * Calculates daily inflation and performance per share over n days.
     *
     * @param {number} initialReserveSupply: ethers.BigNumber - Initial reserve supply.
     * @param {Object} shares: ShareSummary - Contains the advanced and basic shares for each day. .
     * @param {Object} t - Contains the revenue for each day.
     * @param {number} n - Number of days to calculate over.
     */
    calculateInflationAndPerformanceOverNDays(initialReserveSupply, shares, t, n) {
        let reserveSupply = initialReserveSupply;
        let performanceOverNDays = {}; // Change to an object
        let shareRateInc = ethers.BigNumber.from('0');
        let minted = 0;

        // force to big number
        t.premium = BigNumber.from(t.premium);

        for (let day = 0; day < n; day++) {
            let localGeniusDay = parseInt(t.daySummaries);
            let res = this.calculateInflationAndPerformance(reserveSupply, shares, t);
            let dailyPerf = res.perf;
            minted += res.newInflation;

            shareRateInc = shareRateInc.add(this.PHI.mul(Math.floor(localGeniusDay / 360) + 1));

            if (localGeniusDay % 90 === 0) {
                t.premium = t.premium.mul(this.PHI_NPOW_1).div(this.PHI_PRECISION);
            }

            const previousReserveSupply = reserveSupply;
            reserveSupply = reserveSupply.add(reserveSupply.mul(this.GENIUS_RATIO).div(this.PHI_PRECISION));

            if (reserveSupply.sub(previousReserveSupply).gt(this.MAX_DAILY_INFLATION)) {
                reserveSupply = previousReserveSupply.add(this.MAX_DAILY_INFLATION);
            }

            shares.advanced = shares.advanced.add(shares.advancedPending);
            shares.basic = shares.basic.add(shares.basicPending);
            shares.advancedPending = ethers.BigNumber.from(0);
            shares.basicPending = ethers.BigNumber.from(0);

            performanceOverNDays[localGeniusDay] = dailyPerf; // Store performance with the day as the key

            t.daySummaries += 1;
        }

        return {
            minted: reserveSupply.sub(initialReserveSupply),
            shareRateInc: shareRateInc.div(this.PHI__TO__GENIUS_PRECISION),
            numPeriods: n,
            premiumLevel: t.premium,
            perf: performanceOverNDays
        };
    }

   /**
     * Calculates daily inflation and performance per share based on mining and reserve supply.
     *
     * @param {Object} packed - Object containing current day's data.
     * @param {number} miningSupply - Total mining supply for the day.
     * @param {number} reserveSupply - Total reserve supply for the day.
     * @param {number} localGeniusDay - Index of the current day being processed.
     * @param {Object} shares - Contains the advanced and basic shares for the day.
     * @param {Object} t - Contains the revenue for the day.
     */
    calculateInflationAndPerformance(reserveSupply, shares, t) {
        let newInflation = reserveSupply.mul(this.GENIUS_RATIO).div(this.PHI_PRECISION);
        const localGeniusDay = t.daySummaries;

        if (newInflation > this.MAX_DAILY_INFLATION) {
            newInflation = this.MAX_DAILY_INFLATION;
        }

        let perf = {
            advanced: this.calculatePps(true, localGeniusDay, newInflation, t.revenue, shares.advanced, shares.basic),
            basic: this.calculatePps(false, localGeniusDay, newInflation, t.revenue, shares.advanced, shares.basic)
        };

//        console.log("OFF CONTRACT perf values");
//        console.log("perf: ", perf);

        return {
            perf: perf,
            newInflation: newInflation
        };
    }

    /**
     * Calculates the Performance Per Share (PPS) for a given day, depending on policy, shares, and revenue.
     *
     * @param {boolean} _policy - Indicates whether the mining policy is advanced (true) or basic (false).
     * @param {number} _dayIndex - The index of the current day being processed.
     * @param {number} _minted - The gross amount of tokens minted for the day.
     * @param {number} _revenue - The revenue earned by the economy for the day.
     * @param {number} _advShares - The total advanced shares actively mining for the day.
     * @param {number} _basicShares - The total basic shares actively mining for the day.
     * @returns {number} The calculated PPS for the given day.
     */
    calculatePps(_policy, _dayIndex, _minted, _revenue, _advShares, _basicShares) {
        if (_dayIndex === 0) {
            return BigNumber.from(0);
        }

        // Convert parameters to BigNumber if they are not already
        _minted = BigNumber.from(_minted);
        _revenue = BigNumber.from(_revenue);
        _advShares = BigNumber.from(_advShares);
        _basicShares = BigNumber.from(_basicShares);

        let summaryRewards;
        if (_dayIndex % 1000 === 0) {
            summaryRewards = this.SUMMARY_REWARD_TOTAL_MOD_1000;
        } else if (_dayIndex % 100 === 0) {
            summaryRewards = this.SUMMARY_REWARD_TOTAL_MOD_100;
        } else if (_dayIndex % 10 === 0) {
            summaryRewards = this.SUMMARY_REWARD_TOTAL_MOD_10;
        } else {
            summaryRewards = this.SUMMARY_REWARD_1_DAY;
        }

        let pps = BigNumber.from(0);
        // advanced shares
        if (_policy) {
            if (_advShares.isZero()) {
                return BigNumber.from(0);
            } else {
                let basicPerformance = BigNumber.from(0);
                if (!_basicShares.isZero()) {
                    basicPerformance = _minted.sub(summaryRewards)
                        .mul(this.PHI_NPOW_3.min(
                            this.PHI_NPOW_3.mul(_basicShares).div(_advShares)
                        )).div(this.PHI_PRECISION);
                }

                pps = _minted.add(_revenue).sub(summaryRewards).sub(basicPerformance)
                    .mul(this.PPS_EXTRA_PRECISION).mul(this.SHARE_PRECISION).div(_advShares);
            }
        // basic shares
        } else {
            if (_basicShares.isZero()) {
                return BigNumber.from(0);
            } else if (_advShares.isZero()) {
                pps = _minted.sub(summaryRewards)
                    .mul(this.PPS_EXTRA_PRECISION).mul(this.SHARE_PRECISION)
                    .div(_basicShares);
            } else {
                pps = _minted.sub(summaryRewards)
                    .mul(this.PHI_NPOW_3.min(
                        this.PHI_NPOW_3.mul(_basicShares).div(_advShares)
                    )).div(this.PHI_PRECISION)
                    .mul(this.PPS_EXTRA_PRECISION).mul(this.SHARE_PRECISION)
                    .div(_basicShares);
            }
        }

        if (pps.gt(this.CALENDAR_MAX_PPS)) {
            pps = this.CALENDAR_MAX_PPS;
        }

        return pps;
    }
}

/**
 * @title MinerShareData
 * @dev This class extracts and manipulates share data and flags from a big number. The bit layout is as follows:
 *
 *   | bit 88 | bit 87 | bit 86   | bit 85    | bit 84      | bit 83      | bit 82  | bit 81  | bit 80 ... bit 1  |
 *   | Policy | Credit | Released | CO Access | Beneficiary | ReservedB   | ReservedA | mintNft | Shares           |
 */
class MinerShareData {
  /**
   * @notice Constructs a MinerShareData instance.
   *
   * @param {BigNumber|string} shareDataNumber - The big number, either as an ethers.BigNumber or a string that can be parsed as ethers.BigNumber,
   *                                             representing the encoded shares and flags.
   * @throws Will throw an error if the input is neither a string nor a BigNumber.
   */
  constructor(shareDataNumber) {
    this.shareDataNumber = this.ensureBigNumber(shareDataNumber);
    this.parseShareData();
  }

  /**
   * @notice Ensures the input is an ethers.BigNumber.
   *
   * @param {BigNumber|string} data - The input data.
   * @returns {BigNumber} The ethers.BigNumber representation of the input data.
   * @throws Will throw an error if the input is neither a string nor a BigNumber.
   */
  ensureBigNumber(data) {
    if (typeof data === 'string') {
      return BigNumber.from(data);
    } else if (BigNumber.isBigNumber(data)) {
      return data;
    } else {
      throw new Error('shareDataNumber must be a BigNumber or a string');
    }
  }

  /**
   * @notice Parses the shareDataNumber to extract shares and flags.
   */
  parseShareData() {
    const flags = this.shareDataNumber.shr(80).toNumber();  // Extract flags and convert to a standard integer
    const mask = BigNumber.from(2).pow(80).sub(1); // Create a mask for the first 80 bits
    this.shares = this.shareDataNumber.and(mask); // Mask the first 80 bits to get the shares

    // Decode each flag
    this.policy = Boolean((flags >> 7) & 1);
    this.credit = Boolean((flags >> 6) & 1);
    this.released = Boolean((flags >> 5) & 1);
    this.coAccess = Boolean((flags >> 4) & 1);
    this.beneficiary = Boolean((flags >> 3) & 1);
    this.reservedB = Boolean((flags >> 2) & 1);
    this.reservedA = Boolean((flags >> 1) & 1);
    this.mintNft = Boolean((flags >> 0) & 1);
  }

  /**
   * @notice Constructs the shareFlags integer from the current boolean flags.
   *
   * @returns {number} The integer representing the encoded share flags.
   */
  getShareFlags() {
    let shareFlags = 0;
    if (this.policy) shareFlags |= (1 << 7);        // Bit 7 (most significant)
    if (this.credit) shareFlags |= (1 << 6);        // Bit 6
    if (this.released) shareFlags |= (1 << 5);      // Bit 5
    if (this.coAccess) shareFlags |= (1 << 4);      // Bit 4
    if (this.beneficiary) shareFlags |= (1 << 3);   // Bit 3
    if (this.reservedB) shareFlags |= (1 << 2);     // Bit 2
    if (this.reservedA) shareFlags |= (1 << 1);     // Bit 1
    if (this.mintNft) shareFlags |= (1 << 0);       // Bit 0 (least significant)
    return shareFlags;
  }

  /**
   * @notice Recalculates the shareDataNumber based on shares and share flags.
   *
   * @returns {BigNumber} The recalculated shareDataNumber.
   */
  getShareDataNumber() {
    const shareFlags = BigNumber.from(this.getShareFlags());
    return this.shares.or(shareFlags.shl(80));
  }

  /**
   * @notice Updates the flags using a given flag number and readjusts all the flags.
   *
   * @param {number|BigNumber} flagNumber - The integer or BigNumber representing the encoded share flags.
   * @throws Will throw an error if the input is neither a number nor a BigNumber.
   */
  updateFlagsByFlagNumber(flagNumber) {
    let bigFlagNumber;

    if (typeof flagNumber === 'number') {
      bigFlagNumber = BigNumber.from(flagNumber);
    } else if (BigNumber.isBigNumber(flagNumber)) {
      bigFlagNumber = flagNumber;
    } else {
      throw new Error('flagNumber must be a number or a BigNumber');
    }

    const newShareDataNumber = this.shares.or(bigFlagNumber.shl(80));
    this.shareDataNumber = newShareDataNumber;
    this.parseShareData();
  }
}

/**
 * @notice Analyzes and prints event information from a list of events and contracts.
 *           This is particularly useful to see where events are coming from and what they are
 *          when they would have been not formatted into human-readable form due to cross-chain calls.
 * @param {Object} contracts - An object containing contract instances keyed by their names.
 * @param {Array} events - An array of events to analyze.
 */
function analyzeAndPrintEvents(contracts, events) {
    // Helper function to get event name from topic
    const getEventNameFromTopic = (contractAbis, topic) => {
        for (const abi of contractAbis) {
            const abiInterface = new ethers.utils.Interface(abi);
            try {
                const eventFragment = abiInterface.getEvent(topic);
                return eventFragment.name;
            } catch (error) {
                // Continue if this ABI doesn't decode the topic
                continue;
            }
        }
        return undefined;
    };

    // Collect all ABIs from the contracts
    const contractAbis = Object.values(contracts).map(contract => contract.interface.format(ethers.utils.FormatTypes.json));

    // Initialize a map to keep track of event counts by contract and event name
    const eventCounts = {};

    // Process each event to categorize and count them
    events.forEach((event) => {
        const eventName = getEventNameFromTopic(contractAbis, event.topics[0]);
        const eventAddress = event.address;

        // Find the contract name from the address
        let contractName = "Unknown Contract";
        for (const [name, contract] of Object.entries(contracts)) {
            if (contract.address === eventAddress) {
                contractName = name;
                break;
            }
        }

        // Initialize nested structure if not already done
        if (!eventCounts[contractName]) {
            eventCounts[contractName] = {};
        }
        if (!eventCounts[contractName][eventName]) {
            eventCounts[contractName][eventName] = 0;
        }

        // Increment the event count
        eventCounts[contractName][eventName]++;
    });

    // Log the categorized event counts
    console.log("Event Counts by Contract and Event Name:");
    for (const contractName in eventCounts) {
        console.log(`Contract: ${contractName}`);
        for (const eventName in eventCounts[contractName]) {
            console.log(`  Event: ${eventName || 'Unknown Event'}, Count: ${eventCounts[contractName][eventName]}`);
        }
    }

    // Log the total number of events
    console.log("number of events: ", events.length);
}

/**
 * Extracts and returns all events of a specific type from a transaction receipt.
 *
 * @param {Contract} contract - An ethers.js contract instance.
 * @param {TransactionReceipt} receipt - The transaction receipt containing logs.
 * @param {string} eventName - The name of the event to filter for.
 * @returns {Array} An array of event objects with decoded arguments.
 */
async function getEventsByName(contract, receipt, eventName) {
    // Get the event topic hash from the event name
    const eventTopic = contract.interface.getEventTopic(eventName);

    // Filter the logs to find events with the matching topic
    const eventLogs = receipt.logs.filter(log => log.topics[0] === eventTopic);

    // Decode each log to get a readable event object
    const events = eventLogs.map(log => contract.interface.parseLog(log));

    // Extract the parsed event data
    return events.map(event => ({
        eventName: event.name,
        args: event.args
    }));
}

/**
 * @notice Modifies specified contract addresses in the given Solidity file.
 * @dev This function reads a Solidity contract file, modifies the specified contract addresses,
 *      and writes the modified content back to the file. If any specified contract name is not found,
 *      or if the file does not exist, an error is thrown.
 * @param filePath The relative or absolute path to the Solidity contract file.
 * @param modifications An array of objects containing the contract names and their new addresses.
 *                      Each object should have the properties:
 *                      - contractName: The name of the contract constant to be modified.
 *                      - address: The new address to replace the existing one.
 * @throws Will throw an error if the contract file does not exist.
 * @throws Will throw an error if there is an issue reading the contract file.
 * @throws Will throw an error if a specified contract name is not found in the file.
 * @throws Will throw an error if there is an issue writing to the contract file.
 */
function modifyAllContractsFile(filePath, modifications) {
    // Check if the contract file exists
    if (!fs.existsSync(filePath)) {
        throw new Error(`Contract file at ${filePath} does not exist.`);
    }

    // Read the contract file
    let contractContent;
    try {
        contractContent = fs.readFileSync(filePath, 'utf8');
    } catch (err) {
        throw new Error(`Error reading the contract file: ${err.message}`);
    }

    // Track modifications
    let modificationTracker = {};

    // Apply modifications
    modifications.forEach(mod => {
        const regex = new RegExp(`(address constant ${mod.contractName} = ).*;`, 'g');
        const match = contractContent.match(regex);

//        console.log(`Searching for: ${regex}`);
//        console.log(`Matches found: ${match}`);

        if (match) {
            modificationTracker[mod.contractName] = true;
            contractContent = contractContent.replace(regex, `$1${mod.address};`);
        } else {
            throw new Error(`Contract name ${mod.contractName} not found.`);
        }
    });

    // Check if all modifications were applied
    modifications.forEach(mod => {
        if (!modificationTracker[mod.contractName]) {
            throw new Error(`Contract name ${mod.contractName} was not modified.`);
        }
    });

    // Write the modified content back to the file
    try {
        fs.writeFileSync(filePath, contractContent, 'utf8');
        console.log('Contract modified successfully.');
    } catch (err) {
        throw new Error(`Error writing the contract file: ${err.message}`);
    }
}

/**
 * Checks if the attributes of an object fit the types defined in a class.
 * @param {Array} data - The array of data to check.
 * @param {Function} cls - The class definition.
 * @returns {boolean} - Returns true if the object fits the class definition, otherwise throws an error.
 */
function checkDataFitsClass(data, cls) {
    try {
        const instance = new cls(); // Create an instance of the class to get the default values
        const keys = Object.keys(instance);

        if (data.length !== keys.length) {
            throw new Error(`Data length (${data.length}) does not match class length (${keys.length})`);
        }

        // Loop through each attribute in the class instance
        for (let i = 0; i < keys.length; i++) {
            const key = keys[i];
            const expectedType = typeof instance[key];

            if (expectedType === 'object' && BigNumber.isBigNumber(instance[key])) {
                // Check if the attribute is a BigNumber
                if (!BigNumber.isBigNumber(data[i])) {
                    throw new Error(`${key} should be a BigNumber`);
                }
            } else {
                // Check the type of the attribute
                if (typeof data[i] !== expectedType) {
                    throw new Error(`${key} should be of type ${expectedType}`);
                }
            }
        }

        // create instance of class
        const myInstance = new cls(...data);

        return true;
    } catch (error) {
        console.error("Error in checkDataFitsClass:", error);
        throw error;
    }
}

/**
 * VaultHelper - A class to interact with a vault contract and perform various calculations.
 *
 * This class provides methods to retrieve the price per Dai for a target token, the amount of tokens
 * equivalent to $1, and to calculate the rate and genius credit for a target token. It also handles
 * the retrieval of token decimals for accurate calculations.
 *
 * @param {Contract} vaultContract - An instance of the vault contract with necessary methods.
 * @param {string} daiAddress - The address of the Dai token.
 *
 * Usage:
 * const vaultHelper = new VaultHelper(vaultContract, daiAddress);
 * const { ratePerDai, decimals } = await vaultHelper.getPriceInDai(targetTokenAddress);
 * const { dollarEquiv, decimals } = await vaultHelper.getDollarEquiv(targetTokenAddress);
 * const { rate, geniusCredit, decimals } = await vaultHelper.getRateAndGeniusCredit(targetTokenAddress);
 * const expectedShares = await vaultHelper.getExpectedShares(targetTokenAddress, promiseDays, shareRate);
 */
class VaultHelper {
    /**
     * Constructor for the VaultHelper class.
     *
     * @param {Contract} vaultContract - An instance of the vault contract with necessary methods.
     * @param {string} daiAddress - The address of the Dai token.
     */
    constructor(vaultContract, daiAddress) {
        this.vaultContract = vaultContract;
        this.daiAddress = daiAddress;
        this.geniusCalculator = new GeniusCalculator();
        this.GENIUS_PRECISION = GENIUS_PRECISION; // Adjust this value as needed
    }

    /**
     * Retrieves the price per Dai (dollar) for a given target token.
     *
     * @param {string} targetTokenAddress - The address of the target token.
     * @returns {Promise<Object>} - An object containing the rate per dollar and the number of decimals for the Dai token.
    */
    async getPriceInDai(targetTokenAddress) {
        const rateInDollar = await this.vaultContract.pricePerToken(targetTokenAddress, this.daiAddress);
        const decimals = await this.getTokenDecimals(this.daiAddress);
        return { rateInDollar, decimals };
    }

    /**
     * Retrieves the amount of target tokens equivalent to $1.
     *
     * @param {string} targetTokenAddress - The address of the target token.
     * @returns {Promise<Object>} - An object containing the dollar equivalent in target tokens and the number of decimals for the target token.
    */
    async getDollarEquiv(targetTokenAddress) {
        const dollarEquiv = await this.vaultContract.pricePerToken(this.daiAddress, targetTokenAddress);
        const decimals = await this.getTokenDecimals(targetTokenAddress);
        return { dollarEquiv, decimals };
    }

    /**
     * Calculates and returns the rate and genius credit for a target token.
     *
     * @param {string} targetTokenAddress - The address of the target token.
     * @returns {Promise<Object>} - An object containing the rate, genius credit, and the number of decimals for the target token.
    */
    async getRateAndGeniusCredit(targetTokenAddress) {
        // rate in Genius (10**9 atomic units)
        const rate = await this.vaultContract.price(targetTokenAddress);
        const { dollarEquiv, decimals } = await this.getDollarEquiv(targetTokenAddress);
        const geniusCredit = dollarEquiv * this.GENIUS_PRECISION / rate;
        return { rate, geniusCredit, decimals };
    }

    /**
     * Retrieves the number of decimals for a given ERC20 target token.
     * Assumes 18 decimals for the native blockchain coin if the target token is the null address.
     *
     * @param {string} targetTokenAddress - The address of the target token.
     * @returns {Promise<number>} - The number of decimals for the target token.
     */
    async getTokenDecimals(targetTokenAddress) {
        if (targetTokenAddress === '0x0000000000000000000000000000000000000000') {
            return 18; // Assume 18 decimals for the native blockchain coin
        }
        const tokenContract = new ethers.Contract(targetTokenAddress, [
            "function decimals() view returns (uint8)"
        ], this.vaultContract.provider);
        const decimals = await tokenContract.decimals();
        return decimals;
    }

    /**
     * Calculates and returns the expected shares based on the genius credit, promise days, and share rate.
     *
     * @param {string} targetTokenAddress - The address of the target token.
     * @param {number} promiseDays - The number of days for the promise.
     * @param {number} shareRate - The share rate.
     * @returns {Promise<number>} - The expected shares.
     */
    async getExpectedShares(targetTokenAddress, promiseDays, shareRate) {
        const { geniusCredit } = await this.getRateAndGeniusCredit(targetTokenAddress);
        const expectedShares = this.geniusCalculator.calculateRewardShares(geniusCredit, promiseDays, shareRate);
        return expectedShares;
    }



    /**
     * Retrieves collateral details for a list of token addresses.
     *
     * @param {Array<string>} tokenAddresses - The list of token addresses.
     * @param {number} promiseDays - The number of days for the promise.
     * @param {number} shareRate - The share rate.
     * @returns {Promise<Array<Object>>} - A sorted array of objects containing collateral details.
     */
    async getCollateralDetails(tokenAddresses, promiseDays, shareRate) {
        const collateralDetails = await Promise.all(
            tokenAddresses.map(async (tokenAddress) => {
                const { dollarEquiv, decimals } = await this.getDollarEquiv(tokenAddress);
                const dollarEquivalentAsDecimal = this.parse(dollarEquiv, decimals);
                const rewardShares = await this.getExpectedShares(tokenAddress, promiseDays, shareRate);
                return {
                    tokenAddress,
                    dollarEquivalent: dollarEquiv.toString(),
                    dollarEquivalentAsDecimal,
                    rewardShares: rewardShares.toString()
                };
            })
        );

        // Sort the array by rewardShares (increasing order) and then by dollarEquivalent (increasing order)
        collateralDetails.sort((a, b) => {
            if (a.rewardShares !== b.rewardShares) {
                return a.rewardShares - b.rewardShares;
            } else {
                return a.dollarEquivalent - b.dollarEquivalent;
            }
        });

        return collateralDetails;
    }

    /**
     * Parses a value based on the number of decimals.
     *
     * @param {string|number|BigNumber} value - The value to parse.
     * @param {number} decimals - The number of decimals.
     * @returns {number} - The parsed value as a floating-point number.
     */
    parse(value, decimals) {
        // Ensure decimals is a valid integer
        if (!Number.isInteger(decimals) || decimals < 0) {
            throw new Error(`Invalid decimals: ${decimals}`);
        }

        // Convert value to a decimal string if it's in scientific notation
        let valueString;
        if (typeof value === 'number' && value.toString().includes('e')) {
            const [base, exponent] = value.toString().split('e');
            const zerosToAdd = Math.abs(Number(exponent)) - (base.includes('.') ? base.split('.')[1].length : 0);
            valueString = base.replace('.', '') + new Array(zerosToAdd + 1).join('0');
        } else {
            valueString = value.toString();
        }

        // Convert value to BigNumber
        const bigValue = ethers.BigNumber.from(valueString);

        // Use formatUnits to divide by 10**decimals and convert to a floating-point number
        const formattedValue = ethers.utils.formatUnits(bigValue, decimals);

        return parseFloat(formattedValue);
    }
}



/**
 * @notice Analyzes and prints event information from a list of events and contracts.
 *           This is particularly useful to see where events are coming from and what they are
 *          when they would have been not formatted into human-readable form due to cross-chain calls.
 * @param {Object} contracts - An object containing contract instances keyed by their names.
 * @param {Array} events - An array of events to analyze.
 */
function analyzeAndPrintEvents(contracts, events) {
    // Helper function to get event name from topic
    const getEventNameFromTopic = (contractAbis, topic) => {
        for (const abi of contractAbis) {
            const abiInterface = new ethers.utils.Interface(abi);
            try {
                const eventFragment = abiInterface.getEvent(topic);
                return eventFragment.name;
            } catch (error) {
                // Continue if this ABI doesn't decode the topic
                continue;
            }
        }
        return undefined;
    };

    // Collect all ABIs from the contracts
    const contractAbis = Object.values(contracts).map(contract => contract.interface.format(ethers.utils.FormatTypes.json));

    // Initialize a map to keep track of event counts by contract and event name
    const eventCounts = {};

    // Process each event to categorize and count them
    events.forEach((event) => {
        const eventName = getEventNameFromTopic(contractAbis, event.topics[0]);
        const eventAddress = event.address;

        // Find the contract name from the address
        let contractName = "Unknown Contract";
        for (const [name, contract] of Object.entries(contracts)) {
            if (contract.address === eventAddress) {
                contractName = name;
                break;
            }
        }

        // Initialize nested structure if not already done
        if (!eventCounts[contractName]) {
            eventCounts[contractName] = {};
        }
        if (!eventCounts[contractName][eventName]) {
            eventCounts[contractName][eventName] = 0;
        }

        // Increment the event count
        eventCounts[contractName][eventName]++;
    });

    // Log the categorized event counts
    console.log("Event Counts by Contract and Event Name:");
    for (const contractName in eventCounts) {
        console.log(`Contract: ${contractName}`);
        for (const eventName in eventCounts[contractName]) {
            console.log(`  Event: ${eventName || 'Unknown Event'}, Count: ${eventCounts[contractName][eventName]}`);
        }
    }

    // Log the total number of events
    console.log("number of events: ", events.length);
}

/**
 * Extracts and returns all events of a specific type from a transaction receipt.
 *
 * @param {Contract} contract - An ethers.js contract instance.
 * @param {TransactionReceipt} receipt - The transaction receipt containing logs.
 * @param {string} eventName - The name of the event to filter for.
 * @returns {Array} An array of event objects with decoded arguments.
 */
async function getEventsByName(contract, receipt, eventName) {
    // Get the event topic hash from the event name
    const eventTopic = contract.interface.getEventTopic(eventName);

    // Filter the logs to find events with the matching topic
    const eventLogs = receipt.logs.filter(log => log.topics[0] === eventTopic);
    // Decode each log to get a readable event object
    const events = eventLogs.map(log => contract.interface.parseLog(log));

    // Extract the parsed event data
    return events.map(event => ({
        eventName: event.name,
        args: event.args
    }));
}


// WeightedByShares Functions
const WbsFunctions = {
    weight: (perc) => {
        let x1, x2, y1, y2;

        x1 = Math.floor(perc / 5) * 5;
        x1 = x1 > 95 ? 95 : x1;
        x2 = x1 + 5;

        if (0 <= perc && perc < 5) {
            y1 = 158436219;
            y2 = 911051194;
        } else if (5 <= perc && perc < 10) {
            y1 = 911051194;
            y2 = 5220125694;
        } else if (10 <= perc && perc < 15) {
            y1 = 5220125694;
            y2 = 29312230751;
        } else if (15 <= perc && perc < 20) {
            y1 = 29312230751;
            y2 = 148047198032;
        } else if (20 <= perc && perc < 25) {
            y1 = 148047198032;
            y2 = 500000000000;
        } else if (25 <= perc && perc < 30) {
            y1 = 500000000000;
            y2 = 851952801968;
        } else if (30 <= perc && perc < 35) {
            y1 = 851952801968;
            y2 = 970687769249;
        } else if (35 <= perc && perc < 40) {
            y1 = 970687769249;
            y2 = 994779874306;
        } else if (40 <= perc && perc < 45) {
            y1 = 994779874306;
            y2 = 999088948806;
        } else if (45 <= perc && perc < 50) {
            y1 = 999088948806;
            y2 = 1000000000000;
        } else if (50 <= perc && perc < 55) {
            y1 = 1000000000000;
            y2 = 1358357398351;
        } else if (55 <= perc && perc < 60) {
            y1 = 1358357398351;
            y2 = 1635148952387;
        } else if (60 <= perc && perc < 65) {
            y1 = 1635148952387;
            y2 = 1809301070202;
        } else if (65 <= perc && perc < 70) {
            y1 = 1809301070202;
            y2 = 1905148253645;
        } else if (70 <= perc && perc < 75) {
            y1 = 1905148253645;
            y2 = 1954045260180;
        } else if (75 <= perc && perc < 80) {
            y1 = 1954045260180;
            y2 = 1978026114739;
        } else if (80 <= perc && perc < 85) {
            y1 = 1978026114739;
            y2 = 1989559748613;
        } else if (85 <= perc && perc < 90) {
            y1 = 1989559748613;
            y2 = 1995054753687;
        } else if (90 <= perc && perc < 95) {
            y1 = 1995054753687;
            y2 = 1997660979470;
        } else {
            y1 = 1997660979470;
            y2 = 1998894442726;
        }

        return Math.floor((y1 + (y2 - y1) * (perc - x1) / (x2 - x1)) /
                          (10**12 / PREMIUM_PRECISION));
    }
}



module.exports = {
  format,
  parse,
  randomAddress,
  genMTree,
  beginCollateral,
  calculateExpectedGeniusAfterRedeemingGift,
  calculateExpectedGiftAfterMintingWithGenius,
  currentGeniusDayGivenTempo,
  getCurrentBlockTimestamp,
  generateSupplyEdgeCaseValues,
  advanceBlockchainTime,
  ownerCappedDistGenius,
  calculateRewardShares,
  calculateEffectiveGenius,
  GeniusCalculator,
  VaultHelper,
  getSharesFlags,
  constructShareFlags,
  CalendarDaySummarizer,
  WbsFunctions,
  analyzeAndPrintEvents,
  getEventsByName,
  modifyAllContractsFile,
  MinerShareData,
  checkDataFitsClass
};
