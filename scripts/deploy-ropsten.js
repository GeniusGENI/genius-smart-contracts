// This is for the Ropsten testnet

const hre = require("hardhat");

async function main() {
  const {publicKeyTestnet: key, legacyContractAddressRopsten} = process.env;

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
    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractAddressRopsten);

  await Genius.setStabilityPoolAddress(StabilityPool.address);
  await Genius.setAuctionContract(AuctionHouse.address);
  await Genius.setCalendarContract(Calendar.address);
  await Genius.setPenaltyContract(Penalty.address);
  await Genius.setMinersContract(Miners.address);

  await StabilityPool.beginCollateral('0x8a4485dc08ae6a839f6ca0f168ab6bc622086f75', 1400000000000000);
  await StabilityPool.beginCollateral('0xc778417E063141139Fce010982780140Aa0cD5Ab', 638103919800000);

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
