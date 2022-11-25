const hre = require("hardhat");

async function main() {
  const {legacyContractPolygonMainnet, oaGrantorMainnet, oaBeneficiaryMainnet} = process.env;
  const [
    geniusPrivKeyMainnet,
    calendarPrivKeyMainnet,
    auctionPrivKeyMainnet,
    stabilityPrivKeyMainnet,
    minersPrivKeyMainnet,
    penaltyPrivKeyMainnet,
  ] = await hre.ethers.getSigners();

  let Genius = await hre.ethers.getContractFactory("Genius", {
    signer: geniusPrivKeyMainnet,
  });
  Genius = await Genius.deploy(oaGrantorMainnet, oaBeneficiaryMainnet);

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool", {
    signer: stabilityPrivKeyMainnet,
  });
  StabilityPool = await StabilityPool.deploy(Genius.address, oaBeneficiaryMainnet, oaGrantorMainnet);

  let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse", {
    signer: auctionPrivKeyMainnet,
  });
  AuctionHouse = await AuctionHouse.deploy(Genius.address);

  let Calendar = await hre.ethers.getContractFactory("Calendar", {
    signer: calendarPrivKeyMainnet,
  });
  Calendar = await Calendar.deploy(Genius.address, AuctionHouse.address);

  let Penalty = await hre.ethers.getContractFactory("PenaltyCounter", {
    signer: penaltyPrivKeyMainnet,
  });
  Penalty = await Penalty.deploy(Genius.address, Calendar.address, AuctionHouse.address);

  let Miners = await hre.ethers.getContractFactory("Miners", {
    signer: minersPrivKeyMainnet,
  });
  Miners = await Miners.deploy(Genius.address, Penalty.address,
    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractPolygonMainnet);

  await Genius.setStabilityPoolAddress(StabilityPool.address);
  await Genius.setAuctionContract(AuctionHouse.address);
  await Genius.setCalendarContract(Calendar.address);
  await Genius.setPenaltyContract(Penalty.address);
  await Genius.setMinersContract(Miners.address);
  await AuctionHouse.setStabilityContract(StabilityPool.address);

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
