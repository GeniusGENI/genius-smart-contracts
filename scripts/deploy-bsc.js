const hre = require("hardhat");
const {beginCollateral} = require('../utils');

async function main() {
  const {key, legacyContractBsc, daiTBsc, wrappedEthTBsc, wrappedBnbTBsc, oaGrantor, publicKeyTestnet, oaBeneficiary} = process.env;
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey, 
    minersPrivKey, penaltyPrivKey, hexodusPrivateKey] = await hre.ethers.getSigners();

  let Genius = await hre.ethers.getContractFactory("Genius", {
    signer: geniusPrivKey,
  });
  Genius = await Genius.deploy(publicKeyTestnet, oaBeneficiary);

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool", {
    signer: stabilityPrivKey,
  });
  StabilityPool = await StabilityPool.deploy(Genius.address, publicKeyTestnet, oaBeneficiary);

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
    Calendar.address, StabilityPool.address, AuctionHouse.address, legacyContractBsc);

  let Hexodus = await hre.ethers.getContractFactory("Hexodus", {
    signer: hexodusPrivateKey,
  });
  Hexodus = await Hexodus.deploy(Genius.address, Miners.address, Calendar.address);
  
  await Genius.setStabilityPoolAddress(StabilityPool.address);
  await Genius.setAuctionContract(AuctionHouse.address);
  await Genius.setCalendarContract(Calendar.address);
  await Genius.setPenaltyContract(Penalty.address);
  await Genius.setMinersContract(Miners.address);
  await Genius.setHexodusContract(Hexodus.address);
  await Genius.changeOaGrantor(oaGrantor);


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
