const { MerkleTree } = require("merkletreejs");
const keccak256 = require("keccak256");
const { ethers } = require("hardhat");
const { INITIAL_SHARE_RATE, SHARE_PRECISION, PHI_PRECISION, PHI_DIV_100, GENIUS_LAUNCH_TIME, PHI_CALCULATED,
        PHI_NPOW_1, PHI_NPOW_2, PHI_NPOW_4} = require("./constants.js");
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
  getEventsByName
};
