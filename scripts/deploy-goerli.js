const hre = require("hardhat");
const {
  deployEdition
} = require("./contract-deploy");

async function main() {
  const {legacyContractGoerli, oaGrantor, publicKeyTestnet, oaBeneficiary} = process.env;
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
    minersPrivKey, penaltyPrivKey, hexodusPrivateKey, gnftPrivKey] = await hre.ethers.getSigners();

  let Genius = await hre.ethers.getContractFactory("Genius", {
    signer: geniusPrivKey,
  });
  Genius = await Genius.deploy(publicKeyTestnet, oaBeneficiary);

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool", {
    signer: stabilityPrivKey,
  });
  StabilityPool = await StabilityPool.deploy(Genius.address, oaBeneficiary, publicKeyTestnet);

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
    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractGoerli);

  let Hexodus = await hre.ethers.getContractFactory("Hexodus", {
    signer: hexodusPrivateKey,
  });
  Hexodus = await Hexodus.deploy(Genius.address, Miners.address, Calendar.address);

  let Gnft = await hre.ethers.getContractFactory("Gnft", {
    signer: gnftPrivKey,
  });
  Gnft = await Gnft.deploy(Genius.address, AuctionHouse.address,
    Calendar.address, Miners.address, StabilityPool.address, Penalty.address);
  await Gnft.deployed();

  await Genius.setStabilityPoolAddress(StabilityPool.address);
  await Genius.setAuctionContract(AuctionHouse.address);
  await Genius.setCalendarContract(Calendar.address);
  await Genius.setPenaltyContract(Penalty.address);
  await Genius.setMinersContract(Miners.address);
  await Genius.setHexodusContract(Hexodus.address);
  await AuctionHouse.setStabilityContract(StabilityPool.address);
  await Genius.setGnftContract(Gnft.address);
  Edition = await deployEdition(gnftPrivKey, Gnft, Genius, StabilityPool, "ipfs://CID/");

  await Genius.changeOaGrantor(oaGrantor);

  console.log("Genius deployed to:", Genius.address);
  console.log("Calendar deployed to:", Calendar.address);
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Stability Pool deployed to: ", StabilityPool.address);
  console.log("Penalty Counter deployed to: ", Penalty.address);
  console.log("Miners deployed to: ", Miners.address);
  console.log("Hexodus deployed to: ", Hexodus.address);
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
