const { MerkleTree } = require("merkletreejs");
const keccak256 = require("keccak256");
const { ethers } = require("hardhat");
const { INITIAL_SHARE_RATE, SHARE_PRECISION, PHI_PRECISION, PHI_DIV_100, MIN_GENIUS_FOR_GIFT, MINER_MAX_GENIUS,
        GENIUS_LAUNCH_TIME, PHI, PHI_CALCULATED, PHI_NPOW_1, PHI_NPOW_2, PHI_NPOW_4, PHI_POW_PHI, GENIUS_PRECISION,
        GENFT_READY_BLOCKS, SUMMARY_REWARD_1_DAY, SUMMARY_REWARD_10_DAYS, SUMMARY_REWARD_100_DAYS,
        SUMMARY_REWARD_1000_DAYS, SUMMARY_REWARD_TOTAL_MOD_10, SUMMARY_REWARD_TOTAL_MOD_100, CALENDAR_MAX_PPS,
        PPS_EXTRA_PRECISION, PHI_NPOW_3, SUMMARY_REWARD_TOTAL_MOD_1000, GENIUS_RATIO, MAX_DAILY_INFLATION,
        PHI__TO__GENIUS_PRECISION }
        = require("./constants.js");
const { BigNumber } = require("ethers");
const { OwnerCappedDistGenius } = require("./structures.js")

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

//    console.log(dist)
//    const v2 = ownerCappedDistGeniusV2(amount);
//    console.log('v2 dist: ');
//    console.log(v2)
//    console.log(dist.owner==v2.owner.toString())
//    console.log(dist.exile==v2.exile.toString())
//    console.log(dist.treasury==v2.treasury.toString())
//    console.log(dist.revenue==v2.revenue.toString())

    return dist;
};

//// v2 results in slightly different revenue (off by like 0.00000000001%)
//const ownerCappedDistGenius = (amount) => {
//    console.log('amount: ', amount)
//    const phiNpow2 = amount/PHI_CALCULATED**2;
//    const phiNpow4 = amount/PHI_CALCULATED**4;
//
//    console.log('phiNpow2', phiNpow2.toString())
//
//    const dist = new OwnerCappedDistGenius(
//        ethers.BigNumber.from(Math.floor(phiNpow2)),
//        ethers.BigNumber.from(Math.floor(phiNpow2)),
//        ethers.BigNumber.from(Math.floor(phiNpow4)),
//        ethers.BigNumber.from(Math.floor(amount - (phiNpow2*2 + phiNpow4)))
//    );
//    console.log(dist)
//    return dist;
//};
//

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

// Calculate the commitment bonus
const commitmentBonus = (genius, promiseDays) => {
    return _min(
        genius.mul(PHI_POW_PHI).div(PHI_PRECISION),
        genius.mul(promiseDays.sub(1)).div(1456)
    );
}

// Calculate the genito size bonus
const genitoSizeBonus = (genius) => {
    return genius
        .mul(_min(genius.mul(PHI_PRECISION), PHI.mul(ethers.BigNumber.from(10).pow(17))))
        .div(ethers.BigNumber.from(10).pow(18))
        .div(PHI_PRECISION);
}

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
        let performanceOverNDays = [];
        let shareRateInc = ethers.BigNumber.from('0');
        let minted = 0;

//        console.log("\n\n************************\n IN JS FUNCTION:  calculateInflationAndPerformanceOverNDays ");
        for (let day = 0; day < n; day++) {
            let localGeniusDay = t.daySummaries;

//            console.log("reserveSupply: ", reserveSupply);
//            console.log("shares: ", shares);
//            console.log("t: ", t);

            let res = this.calculateInflationAndPerformance(reserveSupply, shares, t);
            let dailyPerf = res.perf;
            minted += res.newInflation;

            shareRateInc = shareRateInc.add(this.PHI.mul( Math.floor(localGeniusDay / 360) + 1));

            // Decrease premium every 90 days.
            if (localGeniusDay % 90 === 0) {
                // todo -- force big numbers
                t.premium = t.premium * this.PHI_NPOW_1 / this.PHI_PRECISION;
            }

            // Update the reserve supply for the next day.
            const previousReserveSupply = reserveSupply;
            reserveSupply = reserveSupply.add(reserveSupply.mul(this.GENIUS_RATIO).div(this.PHI_PRECISION));

            // Limit the reserve supply increase to MAX_DAILY_INFLATION.
            if (reserveSupply.sub(previousReserveSupply).gt(this.MAX_DAILY_INFLATION)) {
                reserveSupply = previousReserveSupply.add(this.MAX_DAILY_INFLATION);
            }

            // add pending
            shares.advanced = shares.advanced.add(shares.advancedPending);
            shares.basic = shares.basic.add(shares.basicPending);
            shares.advancedPending = 0;
            shares.basicPending = 0;

            performanceOverNDays.push(dailyPerf);
//            console.log("t: ");
//            console.log(t)

            t.daySummaries += 1;
        }

//        console.log("^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^^\n");


        // Return the results object.
        return {
            minted: reserveSupply - initialReserveSupply,
            shareRateInc: shareRateInc.div(PHI__TO__GENIUS_PRECISION),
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
  CalendarDaySummarizer
};
