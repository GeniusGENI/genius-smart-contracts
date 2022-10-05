// This is for the Ropsten testnet

const { ethers } = require("hardhat");
const hre = require("hardhat");
const {beginCollateral} = require('../utils');

async function main() {
  const {legacyContractRopsten, daiRopsten, wrappedEthRopsten, oaGrantor} = process.env;
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey, 
    minersPrivKey, penaltyPrivKey] = await hre.ethers.getSigners();

  let Genius = await hre.ethers.getContractFactory("Genius", {
    signer: geniusPrivKey,
  });
  Genius = await Genius.deploy(oaGrantor, oaGrantor);

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool", {
    signer: stabilityPrivKey,
  });
  StabilityPool = await StabilityPool.deploy(Genius.address, oaGrantor, oaGrantor);

  let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse", {
    signer: auctionPrivKey,
  });
  AuctionHouse = await AuctionHouse.deploy(Genius.address);

  let Calendar = await hre.ethers.getContractFactory("Calendar", {
    signer: calendarPrivKey,
  });
  Calendar = await Calendar.deploy(Genius.address, AuctionHouse.address);

  let Penalty = await hre.ethers.getContractFactory("PenaltyCounter", {
    signer: penaltyPrivKey,
  });
  Penalty = await Penalty.deploy(Genius.address, Calendar.address, AuctionHouse.address);

  let Miners = await hre.ethers.getContractFactory("Miners", {
    signer: minersPrivKey,
  });
  Miners = await Miners.deploy(Genius.address, Penalty.address,
    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractRopsten);

  await Genius.connect(privateKeyTestnet).setStabilityPoolAddress(StabilityPool.address);
  await Genius.connect(privateKeyTestnet).setAuctionContract(AuctionHouse.address);
  await Genius.connect(privateKeyTestnet).setCalendarContract(Calendar.address);
  await Genius.connect(privateKeyTestnet).setPenaltyContract(Penalty.address);
  await Genius.connect(privateKeyTestnet).setMinersContract(Miners.address);

  // await beginCollateral(StabilityPool, [
  //   {
  //     address: daiRopsten,
  //     rate: 1400000000000000
  //   },
  //   {
  //     address: wrappedEthRopsten,
  //     rate: 638103919800000
  //   },
  // ]);

  console.log("Genius deployed to:", Genius.address);
  console.log("Calendar deployed to:", Calendar.address);
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Stability Pool deployed to: ", StabilityPool.address);
  console.log("Penalty Counter deployed to: ", Penalty.address);
  console.log("Miners deployed to: ", Miners.address);

}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
