const hre = require("hardhat");
const {beginCollateral} = require('../utils');

async function main() {
  const {publicKeyTestnet: key, legacyContractBsc, daiTBsc, wrappedEthTBsc, wrappedBnbTBsc, oaGrantor} = process.env;
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey, 
    minersPrivKey, penaltyPrivKey] = hre.ethers.getSigners();

  let Genius = await hre.ethers.getContractFactory("Genius");
  Genius = await Genius.connect(geniusPrivKey).deploy(oaGrantor, oaGrantor);
  await Genius.deployed();

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool");
  StabilityPool = await StabilityPool.connect(stabilityPrivKey).deploy(Genius.address, oaGrantor, oaGrantor)

  let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse");
  AuctionHouse = await AuctionHouse.connect(auctionPrivKey).deploy(Genius.address);

  let Calendar = await hre.ethers.getContractFactory("Calendar");
  Calendar = await Calendar.connect(calendarPrivKey).deploy(Genius.address, AuctionHouse.address);

  let Penalty = await hre.ethers.getContractFactory("PenaltyCounter");
  Penalty = await Penalty.connect(penaltyPrivKey).deploy(Genius.address, Calendar.address, AuctionHouse.address);

  let Miners = await hre.ethers.getContractFactory("Miners");
  Miners = await Miners.connect(minersPrivKey).deploy(Genius.address, Penalty.address,
    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractTPls);

  await Genius.setStabilityPoolAddress(StabilityPool.address);
  await Genius.setAuctionContract(AuctionHouse.address);
  await Genius.setCalendarContract(Calendar.address);
  await Genius.setPenaltyContract(Penalty.address);
  await Genius.setMinersContract(Miners.address);

  // await beginCollateral(StabilityPool, [
  //   {
  //     address: daiTBsc,
  //     rate: 1400000000000000
  //   },
  //   {
  //     address: wrappedEthTBsc,
  //     rate: 1400000000000000
  //   },
  //   {
  //     address: wrappedBnbTBsc,
  //     rate: 5392880000000000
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
