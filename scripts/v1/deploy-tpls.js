//const hre = require("hardhat");
//
//async function main() {
//  const {legacyContractTPls, oaGrantor, publicKeyTestnet, oaBeneficiary} = process.env;
//  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
//    minersPrivKey, penaltyPrivKey, hexodusPrivKey, genftPrivKey] = await hre.ethers.getSigners();
//
//  let Genius = await hre.ethers.getContractFactory("Genius", {
//    signer: geniusPrivKey,
//  });
//  Genius = await Genius.deploy(publicKeyTestnet, oaBeneficiary);
//
//  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool", {
//    signer: stabilityPrivKey,
//  });
//  StabilityPool = await StabilityPool.deploy(Genius.address, oaBeneficiary, publicKeyTestnet);
//
//  let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse", {
//    signer: auctionPrivKey,
//  });
//  AuctionHouse = await AuctionHouse.deploy(Genius.address);
//
//  let Calendar = await hre.ethers.getContractFactory("Calendar", {
//    signer: calendarPrivKey,
//  });
//  Calendar = await Calendar.deploy(Genius.address, AuctionHouse.address);
//
//  let Penalty = await hre.ethers.getContractFactory("PenaltyCounter", {
//    signer: penaltyPrivKey,
//  });
//  Penalty = await Penalty.deploy(Genius.address, Calendar.address, AuctionHouse.address);
//
//  let Miners = await hre.ethers.getContractFactory("Miners", {
//    signer: minersPrivKey,
//  });
//  Miners = await Miners.deploy(Genius.address, Penalty.address,
//    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractTPls);
//
//  let Hexodus = await hre.ethers.getContractFactory("Hexodus", {
//    signer: hexodusPrivKey,
//  });
//  Hexodus = await Hexodus.deploy(Genius.address, Miners.address, Calendar.address);
//  await Hexodus.deployed();
//
//  let Genft = await hre.ethers.getContractFactory("Genft", {
//    signer: genftPrivKey,
//  });
//  Genft = await Genft.deploy("0x444444444444C1a66F394025Ac839A535246FCc8",
//    "0x4444445594EE5DeF125A9a30C9962dB911f24444",
//    "0x44444489FA9588870d4e06003B516d54A2af4444",
//    "0x4444444ffA9bD8AF854Ea4E353756b06472F4444",
//    "0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444",
//    "0x44444444444FBb03DDee0cce1B8191d0A64BC5Ee"
//  );
//  await Genft.deployed();
//  console.log("Genft deployed to: ", Genft.address);
//
//  console.log('setting aux');
//  let tx = await Genius.setStabilityPoolAddress(StabilityPool.address);
//  await tx.wait();
//  console.log('setStabilityPoolAddress');
//
//  tx = await Genius.setAuctionContract(AuctionHouse.address);
//  await tx.wait();
//  console.log('setAuctionContract');
//
//  tx = await Genius.setCalendarContract(Calendar.address);
//  await tx.wait();
//  console.log('setCalendarContract');
//
//  tx = await Genius.setPenaltyContract(Penalty.address);
//  await tx.wait();
//  console.log('setPenaltyContract');
//
//  tx = await Genius.setMinersContract(Miners.address);
//  await tx.wait();
//  console.log('setMinersContract');
//
//  tx = await Genius.setHexodusContract(Hexodus.address);
//  await tx.wait();
//  console.log('setHexodusContract');
//
//  tx = await Genius.setGnftContract(Genft.address);
//  await tx.wait();
//  console.log('setGENFTContract');
//
//  tx = await AuctionHouse.setStabilityContract(StabilityPool.address);
//  await tx.wait();
//  console.log('setStabilityContract');
//
//  tx = await Genius.changeOaGrantor(oaGrantor);
//  await tx.wait();
//
//  console.log("Genius deployed to:", Genius.address);
//  console.log("Calendar deployed to:", Calendar.address);
//  console.log("Auction House deployed to:", AuctionHouse.address);
//  console.log("Stability Pool deployed to: ", StabilityPool.address);
//  console.log("Penalty Counter deployed to: ", Penalty.address);
//  console.log("Miners deployed to: ", Miners.address);
//  console.log("Hexodus deployed to: ", Hexodus.address);
//  console.log("Genft deployed to: ", Genft.address);
//}
//
//// We recommend this pattern to be able to use async/await everywhere
//// and properly handle errors.
//main()
//  .then(() => process.exit(0))
//  .catch((error) => {
//    console.error(error);
//    process.exit(1);
//  });



const hre = require("hardhat");
const {getContract} = require('../helpers/contracts-helpers');

async function main() {
  const [geniusPrivKey] = await hre.ethers.getSigners();
  const Genius = await getContract("Genius", "0x444444444444C1a66F394025Ac839A535246FCc8");
  await Genius.connect(geniusPrivKey).setHexodusContract("0x3692DAb89BC1F77c9FD4D42F6a69E858f5da5555");
  console.log('set Hexodus')
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
