const hre = require("hardhat");

async function main() {
  const key = process.env.publicKey
  // Hardhat always runs the compile task when running scripts with its command
  // line interface.
  //
  // If this script is run directly using `node` you may want to call compile
  // manually to make sure everything is compiled
  // await hre.run('compile');

  // We get the contract to deploy
  const Genius = await hre.ethers.getContractFactory("Genius");
  const genius = await Genius.deploy(key, key, '0x4410E268322fa910E8037B51fBE357A76C5083AA');
  await genius.deployed();

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool");
  StabilityPool = await StabilityPool.deploy(genius.address, key, key)

  let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse");
  AuctionHouse = await AuctionHouse.deploy(genius.address);

  let Calendar = await hre.ethers.getContractFactory("Calendar");
  Calendar = await Calendar.deploy(genius.address, AuctionHouse.address);

  await AuctionHouse.setCalendarContract(Calendar.address);

  let Penalty = await hre.ethers.getContractFactory("PenaltyCounter");
  Penalty = await Penalty.deploy(genius.address, Calendar.address);

  await genius.setStabilityPoolAddress(StabilityPool.address);
  await genius.setAuctionContract(AuctionHouse.address);
  await genius.setCalendarContract(Calendar.address);
  await genius.setPenaltyContract(Penalty.address);

  await StabilityPool.beginCollateral('0x2937496568cdDa2107Ce09811FF2356a152A7C96', 1400000000000000); //DAI
  await StabilityPool.beginCollateral('0x1e33833a035069f42d68d1f53b341643de1c018d', 5392880000000000); //tBNB
  await StabilityPool.beginCollateral('0xae13d989daC2f0dEbFf460aC112a837C89BAa7cd', 50000000000000);
  
  console.log("Genius deployed to:", genius.address);
  console.log("Calendar deployed to:", Calendar.address);
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Stability Pool deployed to: ", StabilityPool.address);
  console.log("Penalty Counter deployed to: ", Penalty.address);

  
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
