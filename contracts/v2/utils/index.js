const { MerkleTree } = require("merkletreejs");
const keccak256 = require("keccak256");
const { ethers } = require("hardhat");
const { INITIAL_SHARE_RATE, SHARE_PRECISION, PHI_PRECISION, PHI_DIV_100, GENIUS_LAUNCH_TIME, PHI_CALCULATED,
        PHI_NPOW_1, PHI_NPOW_2, PHI_NPOW_4, PHI_POW_PHI, PHI, GENIUS_PRECISION} = require("./constants.js");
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

//const requiredInvestmentGivenDays = (shares, days, shareRate) => {
//    const effectiveGenius = shares.mul(shareRate).div(SHARE_PRECISION);
//    genius = 0;
//    return genius;
//}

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


class GeniusCalculator {
    constructor() {
        this.PHI = PHI;
        this.PHI_POW_PHI = PHI_POW_PHI;
        this.PHI_PRECISION = PHI_PRECISION;
    }

    calculateEffectiveGenius(genius, promiseDays) {
        const geniusBN = BigNumber.from(genius);
        const promiseDaysBN = BigNumber.from(promiseDays);

        return geniusBN
            .add(this.commitmentBonus(geniusBN, promiseDaysBN))
            .add(this.genitoSizeBonus(geniusBN));
    }

    commitmentBonus(genius, promiseDays) {
        const bonus1 = genius.mul(this.PHI_POW_PHI).div(this.PHI_PRECISION);
        const bonus2 = genius.mul(promiseDays.sub(1)).div(1456);
        return _min(bonus1, bonus2);
    }

    genitoSizeBonus(genius) {
        const minBonus = ethers.BigNumber.from(10).pow(17);
        return genius
            .mul(_min(genius.mul(this.PHI_PRECISION), this.PHI.mul(minBonus)))
            .div(ethers.BigNumber.from(10).pow(18))
            .div(this.PHI_PRECISION);
    }

    calculateGeniusFromEffectiveGenius(effectiveGenius, promiseDays) {
        const effectiveGeniusBN = BigNumber.from(effectiveGenius);
        const promiseDaysBN = BigNumber.from(promiseDays);

        const bonus1 = effectiveGeniusBN.mul(this.PHI_PRECISION).div(this.PHI_POW_PHI);
        const bonus2 = effectiveGeniusBN.mul(1456).div(promiseDaysBN.sub(1));
        const approxCommitmentBonus = _min(bonus1, bonus2);

        return effectiveGeniusBN.sub(approxCommitmentBonus);
    }

    calculateRewardShares(genius, promiseDays, shareRate) {
        const effectiveGenius = this.calculateEffectiveGenius(genius, promiseDays);
        return effectiveGenius.mul(shareRate);
    }

    calculateRewardShares(genius, promiseDays, shareRate) {
        const effectiveGenius = this.calculateEffectiveGenius(genius, promiseDays);
        const SHARE_PRECISION = ethers.BigNumber.from(10).pow(18); // Assuming this is the correct precision

        const rewardShares = effectiveGenius
            .mul(SHARE_PRECISION)
            .div(shareRate);

        // Assuming you want to return a uint88 value, you can mask the higher bits
        const rewardSharesMasked = rewardShares.and(ethers.BigNumber.from("0xFFFFFFFFFFFFFFFFFFFF")); // 80 bits mask for uint88
        if (!rewardSharesMasked.eq(rewardShares)){
            console.log("OVERFLOW in class calculateRewardShares");
        }
        return rewardSharesMasked;
    }


    calculateGeniusFromRewardShares(rewardShares, promiseDays, shareRate) {
        const effectiveGenius = rewardShares.div(shareRate);
        return this.approximateGenius(effectiveGenius, promiseDays);
    }

    approximateGenius(effectiveGenius, promiseDays, maxIterations = 20, tolerance = BigNumber.from(1)) {
        let currentGuess = this.calculateGeniusFromEffectiveGenius(effectiveGenius, promiseDays);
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
  GeniusCalculator
};
