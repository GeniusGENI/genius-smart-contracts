const hre = require("hardhat");
const {ethers} = require('hardhat');
const {beginCollateral} = require('../../utils');
const {overrideLocal} = require('../helpers/localhost_overrides');

const main = async () => {
  await overrideLocal();
  const {GENIUS_OA} = process.env;

  let Genius = await hre.ethers.getContractFactory("Genius");
  Genius = await Genius.deploy(GENIUS_OA, GENIUS_OA);
  await Genius.deployed();

  let LGenius = await hre.ethers.getContractFactory("LegacyGenius");
  LGenius = await LGenius.deploy();
  await LGenius.deployed();

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool");
  StabilityPool = await StabilityPool.deploy(Genius.address, GENIUS_OA, GENIUS_OA);

  let AuctionHouse = await hre.ethers.getContractFactory("GeniusAuctionHouse");
  AuctionHouse = await AuctionHouse.deploy(Genius.address);

  let Calendar = await hre.ethers.getContractFactory("Calendar");
  Calendar = await Calendar.deploy(Genius.address, AuctionHouse.address);

  let Penalty = await hre.ethers.getContractFactory("PenaltyCounter");
  Penalty = await Penalty.deploy(Genius.address, Calendar.address, AuctionHouse.address);

  let Miners = await hre.ethers.getContractFactory("Miners");
  Miners = await Miners.deploy(Genius.address, Penalty.address,
    Calendar.address, StabilityPool.address, AuctionHouse.address, LGenius.address);

  let Hexodus = await hre.ethers.getContractFactory("Hexodus");
  Hexodus = await Hexodus.deploy(Genius.address, Miners.address, Calendar.address);

  let Genft = await hre.ethers.getContractFactory("Genft");
  Genft = await Genft.deploy(Genius.address,
    AuctionHouse.address,
    Calendar.address,
    Miners.address,
    StabilityPool.address,
    Penalty.address
  );

  await Genius.setStabilityPoolAddress(StabilityPool.address);
  await Genius.setAuctionContract(AuctionHouse.address);
  await Genius.setCalendarContract(Calendar.address);
  await Genius.setPenaltyContract(Penalty.address);
  await Genius.setMinersContract(Miners.address);
  await Genius.setHexodusContract(Hexodus.address);
  await Genius.setGnftContract(Genft.address);
  await AuctionHouse.setStabilityContract(StabilityPool.address);

  let Dai = await hre.ethers.getContractFactory("Dai");
  Dai = await Dai.deploy(1337);

  await beginCollateral(StabilityPool, [
    {
      address: Dai.address,
      rate: 1400000000000000
    },
    {
      address: Genius.address,
      rate: 1098039216000
    },
    {
      address: ethers.constants.AddressZero,
      rate: 1098039216000
    },
  ]);

  console.log("Legacy Genius deployed to:", LGenius.address);
  console.log("Genius deployed to:", Genius.address);
  console.log("Calendar deployed to:", Calendar.address);
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Stability Pool deployed to: ", StabilityPool.address);
  console.log("Penalty Counter deployed to: ", Penalty.address);
  console.log("Miners deployed to: ", Miners.address);
  console.log("Hexodus deployed to: ", Hexodus.address);
  console.log("GNFT deployed to: ", Genft.address);
  console.log("Dai deployed to: ", Dai.address);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });


