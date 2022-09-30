const hre = require("hardhat");

async function main() {
  const {publicKeyTestnet: key, legacyContractAddressGoerli} = process.env;

  let Genius = await hre.ethers.getContractFactory("Genius");
  Genius = await Genius.deploy(key, key);
  await Genius.deployed();

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool");
  StabilityPool = await StabilityPool.deploy(Genius.address, key, key)

  let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse");
  AuctionHouse = await AuctionHouse.deploy(Genius.address);

  let Calendar = await hre.ethers.getContractFactory("Calendar");
  Calendar = await Calendar.deploy(Genius.address, AuctionHouse.address);

  let Penalty = await hre.ethers.getContractFactory("PenaltyCounter");
  Penalty = await Penalty.deploy(Genius.address, Calendar.address);

  let Miners = await hre.ethers.getContractFactory("Miners");
  Miners = await Miners.deploy(Genius.address, Penalty.address,
    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractAddressGoerli);

  await Genius.setStabilityPoolAddress(StabilityPool.address);
  await Genius.setAuctionContract(AuctionHouse.address);
  await Genius.setCalendarContract(Calendar.address);
  await Genius.setPenaltyContract(Penalty.address);
  await Genius.setMinersContract(Miners.address);

  await StabilityPool.beginCollateral('0x01d590cfea345895bf53f764b30bf1f14edd80fd', 1400000000000000);
  await StabilityPool.beginCollateral('0xB4FBF271143F4FBf7B91A5ded31805e42b2208d6', 638103919800000);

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
