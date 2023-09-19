const hre = require("hardhat");
const {getContract} = require('../helpers/contracts-helpers');

async function main() {
  const {legacyContractEthMainnet, oaGrantorMainnet, oaBeneficiaryMainnet} = process.env;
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

  // let Genius = await hre.ethers.getContractFactory("Genius", {
  //   signer: geniusPrivKeyMainnet,
  // });
  // Genius = await Genius.deploy(oaGrantorMainnet, oaBeneficiaryMainnet);
  // await Genius.deployed();
  // console.log("Genius deployed to:", Genius.address);
  //
  // let StabilityPool = await hre.ethers.getContractFactory("StabilityPool", {
  //   signer: stabilityPrivKeyMainnet,
  // });
  // StabilityPool = await StabilityPool.deploy(Genius.address, oaBeneficiaryMainnet, oaGrantorMainnet);
  // await StabilityPool.deployed();
  // console.log("Stability Pool deployed to: ", StabilityPool.address);
  //
  // let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse", {
  //   signer: auctionPrivKeyMainnet,
  // });
  // AuctionHouse = await AuctionHouse.deploy(Genius.address);
  // await AuctionHouse.deployed();
  // console.log("Auction House deployed to:", AuctionHouse.address);
  //
  // let Calendar = await hre.ethers.getContractFactory("Calendar", {
  //   signer: calendarPrivKeyMainnet,
  // });
  // Calendar = await Calendar.deploy(Genius.address, AuctionHouse.address);
  // await Calendar.deployed();
  // console.log("Calendar deployed to:", Calendar.address);
  //
  // let Penalty = await hre.ethers.getContractFactory("PenaltyCounter", {
  //   signer: penaltyPrivKeyMainnet,
  // });
  // Penalty = await Penalty.deploy(Genius.address, Calendar.address, AuctionHouse.address);
  // await Penalty.deployed();
  // console.log("Penalty Counter deployed to: ", Penalty.address);
  //
  // let Miners = await hre.ethers.getContractFactory("Miners", {
  //   signer: minersPrivKeyMainnet,
  // });
  // Miners = await Miners.deploy(Genius.address, Penalty.address,
  //   Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractEthMainnet);
  // await Miners.deployed();
  // console.log("Miners deployed to: ", Miners.address);

  // let Hexodus = await hre.ethers.getContractFactory("Hexodus", {
  //   signer: hexodusPrivKeyMainnet,
  // });
  // Hexodus = await Hexodus.deploy(Genius.address, Miners.address, Calendar.address);
  // await Hexodus.deployed();
  // console.log("Hexodus deployed to: ", Hexodus.address);

  const Genius = await getContract("Genius", "0x444444444444C1a66F394025Ac839A535246FCc8");
  const AuctionHouse = await getContract("GeniusAuctionHouse", "0x4444445594EE5DeF125A9a30C9962dB911f24444");

  let Genft = await hre.ethers.getContractFactory("Genft", {
    signer: genftPrivKeyMainnet,
  });
  Genft = await Genft.deploy("0x444444444444C1a66F394025Ac839A535246FCc8",
    "0x4444445594EE5DeF125A9a30C9962dB911f24444",
    "0x44444489FA9588870d4e06003B516d54A2af4444",
    "0x4444444ffA9bD8AF854Ea4E353756b06472F4444",
    "0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444",
    "0x44444444444FBb03DDee0cce1B8191d0A64BC5Ee"
  );
  await Genft.deployed();
  console.log("Genft deployed to: ", Genft.address);

  console.log('setting aux');
  let tx = await Genius.setStabilityPoolAddress("0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444");
  await tx.wait();
  console.log('setStabilityPoolAddress');
  tx = await Genius.setAuctionContract(AuctionHouse.address);
  await tx.wait();
  console.log('setAuctionContract');
  tx = await Genius.setCalendarContract("0x44444489FA9588870d4e06003B516d54A2af4444");
  await tx.wait();
  console.log('setCalendarContract');
  tx = await Genius.setPenaltyContract("0x44444444444FBb03DDee0cce1B8191d0A64BC5Ee");
  await tx.wait();
  console.log('setPenaltyContract');
  tx = await Genius.setMinersContract("0x4444444ffA9bD8AF854Ea4E353756b06472F4444");
  await tx.wait();
  console.log('setMinersContract');
  tx = await Genius.setHexodusContract("0x3692DAb89BC1F77c9FD4D42F6a69E858f5da5555");
  await tx.wait();
  console.log('setHexodusContract');
  tx = await Genius.setGnftContract(Genft.address);
  await tx.wait();
  console.log('setGENFTContract');
  tx = await AuctionHouse.setStabilityContract("0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444");
  await tx.wait();
  console.log('setStabilityContract');

  console.log("Genius deployed to:", Genius.address);
  console.log("Calendar deployed to:", "0x44444489FA9588870d4e06003B516d54A2af4444");
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Stability Pool deployed to: ", "0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444");
  console.log("Penalty Counter deployed to: ", "0x44444444444FBb03DDee0cce1B8191d0A64BC5Ee");
  console.log("Miners deployed to: ", "0x4444444ffA9bD8AF854Ea4E353756b06472F4444");
  console.log("Hexodus deployed to: ", "0x3692DAb89BC1F77c9FD4D42F6a69E858f5da5555");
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
