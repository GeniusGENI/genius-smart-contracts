const hre = require("hardhat");
const {ethers} = require('hardhat');
const {beginCollateral} = require('../utils');
const {overrideLocal} = require('../utils/override-local');
const main = async () => {
  const {GENIUS_OA} = process.env;

  // await overrideLocal();

  let LGenius = await hre.ethers.getContractFactory("LegacyGenius");
  LGenius = await LGenius.deploy();
  await LGenius.deployed();

  let GeniusV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Genius.sol:Genius");
  GeniusV1 = await GeniusV1.deploy(GENIUS_OA, GENIUS_OA);
  await GeniusV1.deployed();

  let StabilityPoolV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/StabilityPool.sol:StabilityPool");
  StabilityPoolV1 = await StabilityPoolV1.deploy(GeniusV1.address, GENIUS_OA, GENIUS_OA);
  await StabilityPoolV1.deployed();

  let AuctionHouseV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Auction.sol:GeniusAuctionHouse");
  AuctionHouseV1 = await AuctionHouseV1.deploy(GeniusV1.address);
  await AuctionHouseV1.deployed();

  let CalendarV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Calendar.sol:Calendar");
  CalendarV1 = await CalendarV1.deploy(GeniusV1.address, AuctionHouseV1.address);
  await CalendarV1.deployed();

  let PenaltyV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Penalty.sol:PenaltyCounter");
  PenaltyV1 = await PenaltyV1.deploy(GeniusV1.address, CalendarV1.address, AuctionHouseV1.address);
  await PenaltyV1.deployed();

  let MinersV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Miners.sol:Miners");
  MinersV1 = await MinersV1.deploy(GeniusV1.address, PenaltyV1.address,
    CalendarV1.address, StabilityPoolV1.address, AuctionHouseV1.address, LGenius.address);
  await MinersV1.deployed();

  let HexodusV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Hexodus.sol:Hexodus");
  HexodusV1 = await HexodusV1.deploy(GeniusV1.address, MinersV1.address, CalendarV1.address);
  await HexodusV1.deployed();

  let GenftV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/nft/Controller.sol:Genft");
  GenftV1 = await GenftV1.deploy(GeniusV1.address,
    AuctionHouseV1.address,
    CalendarV1.address,
    MinersV1.address,
    StabilityPoolV1.address,
    PenaltyV1.address
  );
  await GenftV1.deployed();

  await GeniusV1.setStabilityPoolAddress(StabilityPoolV1.address);
  await GeniusV1.setAuctionContract(AuctionHouseV1.address);
  await GeniusV1.setCalendarContract(CalendarV1.address);
  await GeniusV1.setPenaltyContract(PenaltyV1.address);
  await GeniusV1.setMinersContract(MinersV1.address);
  await GeniusV1.setHexodusContract(HexodusV1.address);
  await GeniusV1.setGnftContract(GenftV1.address);
  await AuctionHouseV1.setStabilityContract(StabilityPoolV1.address);

  let Dai = await hre.ethers.getContractFactory("Dai");
  Dai = await Dai.deploy();

  console.log("Legacy Genius deployed to:", LGenius.address);
  console.log("Dai deployed to: ", Dai.address);

  console.log('--------------------------------------------');
  console.log('V1 Contracts');
  console.log('--------------------------------------------');
  console.log("[V1] Genius deployed to: ", GeniusV1.address);
  console.log("[V1] Calendar deployed to: ", CalendarV1.address);
  console.log("[V1] Auction House deployed to: ", AuctionHouseV1.address);
  console.log("[V1] Stability Pool deployed to: ", StabilityPoolV1.address);
  console.log("[V1] Penalty Counter deployed to: ", PenaltyV1.address);
  console.log("[V1] Miners deployed to: ", MinersV1.address);
  console.log("[V1] Hexodus deployed to: ", HexodusV1.address);
  console.log("[V1] GNFT deployed to: ", GenftV1.address);

  await beginCollateral(StabilityPoolV1, [
    {
      address: Dai.address,
      rate: 1400000000000000
    },
    {
      address: GeniusV1.address,
      rate: 1098039216000
    },
    {
      address: ethers.constants.AddressZero,
      rate: 1098039216000
    },
  ]);

  let GeniusLib = await hre.ethers.getContractFactory("GeniusLib");
  GeniusLib = await GeniusLib.deploy();
  await GeniusLib.deployed();

  let AuctionHouseV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Auctions.sol:Auctions");
  AuctionHouseV2 = await AuctionHouseV2.deploy();
  await AuctionHouseV2.deployed();

  let Migration = await hre.ethers.getContractFactory("Migration");
  Migration = await Migration.deploy();
  await Migration.deployed();

  let GeniusV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius");
  GeniusV2 = await GeniusV2.deploy(GENIUS_OA, GENIUS_OA);
  await GeniusV2.deployed();

  let StabilityPoolV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/CollateralVault.sol:CollateralVault");
  StabilityPoolV2 = await StabilityPoolV2.deploy();
  await StabilityPoolV2.deployed();

  let CalendarV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Calendar.sol:Calendar");
  CalendarV2 = await CalendarV2.deploy(GeniusV2.address, AuctionHouseV2.address);
  await CalendarV2.deployed();

  let PenaltyV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Penalty.sol:PenaltyCounter");
  PenaltyV2 = await PenaltyV2.deploy(GeniusV2.address, CalendarV2.address, AuctionHouseV2.address);
  await PenaltyV2.deployed();

  let MinersV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners");
  MinersV2 = await MinersV2.deploy();
  await MinersV2.deployed();

  // await Migration.ownerSetUpgradeContracts(GeniusV2.address, MinersV2.address, CalendarV2.address);

  // let HexodusV2 = await hre.ethers.getContractFactory("contracts/Hexodus.sol:Hexodus");
  // HexodusV2 = await HexodusV2.deploy(GeniusV2.address, MinersV2.address, CalendarV2.address);

  let GenftV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/nft/Controller.sol:GenftController");
  GenftV2 = await GenftV2.deploy();
  // await GeniusV2.setHexodusContract(HexodusV2.address);
  console.log('--------------------------------------------');
  console.log("GeniusLib deployed to:", GeniusLib.address);
  console.log("Migration deployed to:", Migration.address);
  console.log('--------------------------------------------');
  console.log('V2 Contracts');
  console.log('--------------------------------------------');
  console.log("[V2] Genius deployed to:", GeniusV2.address);
  console.log("[V2] Calendar deployed to:", CalendarV2.address);
  console.log("[V2] Auction House deployed to:", AuctionHouseV2.address);
  console.log("[V2] Stability Pool deployed to: ", StabilityPoolV2.address);
  console.log("[V2] Penalty Counter deployed to: ", PenaltyV2.address);
  console.log("[V2] Miners deployed to: ", MinersV2.address);
  // console.log("[V2] Hexodus deployed to: ", HexodusV2.address);
  console.log("[V2] GNFT deployed to: ", GenftV2.address);
  console.log('--------------------------------------------');
  console.log('Deploy Complete');

}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
