const hre = require("hardhat");
const {
  deployEdition
} = require("./contract-deploy");

async function main() {
  const {legacyContractFuji, publicKeyTestnet, oaBeneficiary} = process.env;
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
    minersPrivKey, penaltyPrivKey, gnftPrivKey] = await hre.ethers.getSigners();

  let Genius = await hre.ethers.getContractFactory("Genius", {
    signer: geniusPrivKey,
  });
  Genius = await Genius.deploy(publicKeyTestnet, oaBeneficiary);
  await Genius.deployed();
  console.log("Genius deployed to:", Genius.address);

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool", {
    signer: stabilityPrivKey,
  });
  StabilityPool = await StabilityPool.deploy(Genius.address, oaBeneficiary, publicKeyTestnet);
  await StabilityPool.deployed();
  console.log("Stability Pool deployed to: ", StabilityPool.address);

  let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse", {
    signer: auctionPrivKey,
  });
  AuctionHouse = await AuctionHouse.deploy(Genius.address);
  await AuctionHouse.deployed();
  console.log("Auction House deployed to:", AuctionHouse.address);

  let Calendar = await hre.ethers.getContractFactory("Calendar", {
    signer: calendarPrivKey,
  });
  Calendar = await Calendar.deploy(Genius.address, AuctionHouse.address);
  await Calendar.deployed();
  console.log("Calendar deployed to:", Calendar.address);

  let Penalty = await hre.ethers.getContractFactory("PenaltyCounter", {
    signer: penaltyPrivKey,
  });
  Penalty = await Penalty.deploy(Genius.address, Calendar.address, AuctionHouse.address);
  await Penalty.deployed();
  console.log("Penalty Counter deployed to: ", Penalty.address);

  let Miners = await hre.ethers.getContractFactory("Miners", {
    signer: minersPrivKey,
  });
  Miners = await Miners.deploy(Genius.address, Penalty.address,
    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractFuji);
  await Miners.deployed();
  console.log("Miners deployed to: ", Miners.address);

  let Gnft = await hre.ethers.getContractFactory("Gnft", {
    signer: gnftPrivKey,
  });
  Gnft = await Gnft.deploy(Genius.address, AuctionHouse.address,
    Calendar.address, Miners.address, StabilityPool.address, Penalty.address);
  await Gnft.deployed();

  console.log('setting aux');
  let tx = await Genius.setStabilityPoolAddress(StabilityPool.address);
  await tx.wait();
  console.log('setStabilityPoolAddress');
  tx = await Genius.setAuctionContract(AuctionHouse.address);
  await tx.wait();
  console.log('setAuctionContract');
  tx = await Genius.setCalendarContract(Calendar.address);
  await tx.wait();
  console.log('setCalendarContract');
  tx = await Genius.setPenaltyContract(Penalty.address);
  await tx.wait();
  console.log('setPenaltyContract');
  tx = await Genius.setMinersContract(Miners.address);
  await tx.wait();
  console.log('setMinersContract');
  tx = await AuctionHouse.setStabilityContract(StabilityPool.address);
  await tx.wait();
  console.log('setStabilityContract');
  tx = await Genius.setGnftContract(Gnft.address);
  await tx.wait();
  console.log('setGnftContract');

  Edition = await deployEdition(gnftPrivKey, Gnft, Genius, StabilityPool, "ipfs://CID/");
  
  console.log("Genius deployed to:", Genius.address);
  console.log("Calendar deployed to:", Calendar.address);
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Stability Pool deployed to: ", StabilityPool.address);
  console.log("Penalty Counter deployed to: ", Penalty.address);
  console.log("Miners deployed to: ", Miners.address);
  console.log("Gnft deployed to: ", Gnft.address);
  console.log("The First Edition deployed to: ", Edition.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
