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
    hexodusPrivKeyMainnet,
    genftPrivKeyMainnet
  ] = await hre.ethers.getSigners();

  let Genius = await hre.ethers.getContractFactory("Genius", {
    signer: geniusPrivKeyMainnet,
  });
  Genius = await Genius.deploy(oaGrantorMainnet, oaBeneficiaryMainnet);
  await Genius.deployed();
  console.log("Genius deployed to:", Genius.address);

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool", {
    signer: stabilityPrivKeyMainnet,
  });
  StabilityPool = await StabilityPool.deploy(Genius.address, oaBeneficiaryMainnet, oaGrantorMainnet);
  await StabilityPool.deployed();
  console.log("Stability Pool deployed to: ", StabilityPool.address);

  let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse", {
    signer: auctionPrivKeyMainnet,
  });
  AuctionHouse = await AuctionHouse.deploy(Genius.address);
  await AuctionHouse.deployed();
  console.log("Auction House deployed to:", AuctionHouse.address);

  let Calendar = await hre.ethers.getContractFactory("Calendar", {
    signer: calendarPrivKeyMainnet,
  });
  Calendar = await Calendar.deploy(Genius.address, AuctionHouse.address);
  await Calendar.deployed();
  console.log("Calendar deployed to:", Calendar.address);

  let Penalty = await hre.ethers.getContractFactory("PenaltyCounter", {
    signer: penaltyPrivKeyMainnet,
  });
  Penalty = await Penalty.deploy(Genius.address, Calendar.address, AuctionHouse.address);
  await Penalty.deployed();
  console.log("Penalty Counter deployed to: ", Penalty.address);

  let Miners = await hre.ethers.getContractFactory("Miners", {
    signer: minersPrivKeyMainnet,
  });
  Miners = await Miners.deploy(Genius.address, Penalty.address,
    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractPolygonMainnet);
  await Miners.deployed();
  console.log("Miners deployed to: ", Miners.address);

  let Hexodus = await hre.ethers.getContractFactory("Hexodus", {
    signer: hexodusPrivKeyMainnet,
  });
  Hexodus = await Hexodus.deploy(Genius.address, Miners.address, Calendar.address);
  await Hexodus.deployed();
  console.log("Hexodus deployed to: ", Hexodus.address);

  let Genft = await hre.ethers.getContractFactory("Genft", {
    signer: genftPrivKeyMainnet,
  });
  Genft = await Genft.deploy(Genius.address,
    AuctionHouse.address,
    Calendar.address,
    Miners.address,
    StabilityPool.address,
    Penalty.address
  );
  await Genft.deployed();
  console.log("Genft deployed to: ", Genft.address);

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
  tx = await Genius.setHexodusContract(Hexodus.address);
  await tx.wait();
  console.log('setHexodusContract');
  tx = await Genius.setGnftContract(Genft.address);
  await tx.wait();
  console.log('setGENFTContract');
  tx = await AuctionHouse.setStabilityContract(StabilityPool.address);
  await tx.wait();
  console.log('setStabilityContract');

  console.log("Genius deployed to:", Genius.address);
  console.log("Calendar deployed to:", Calendar.address);
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Stability Pool deployed to: ", StabilityPool.address);
  console.log("Penalty Counter deployed to: ", Penalty.address);
  console.log("Miners deployed to: ", Miners.address);
  console.log("Hexodus deployed to: ", Hexodus.address);
  console.log("Genft deployed to: ", Genft.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
