const hre = require("hardhat");
const fs = require("fs");

// replace account claims with hh accounts
const claimsJson = fs.readFileSync("./data/genius-account-claims.json", "utf-8");
claimsJson.replace("0xb72070f64aa23bce06231a47973a24bfa96b39ec", "0xdf3e18d64bc6a983f673ab319ccae4f1a57c7097");
claimsJson.replace("0xc6f6d39abba940bb1d86cb3d448aa470670c0975", "0xf39fd6e51aad88f6f4ce6ab8827279cfffb92266");
fs.writeFileSync("./data/genius-account-claims.json",claimsJson);
// generate new merkle root and write to contract and UI
const utils = require("../utils/index");
const claimList = require("../data/genius-account-claims.json");
const {beginCollateral} = require('../utils');
const {ethers} = require('hardhat');
const [root] = utils.genMTree(claimList);
const configJSON = fs.readFileSync("./config.json", "utf-8");
const config = JSON.parse(configJSON);
const rootToReplace = config.dataMerkleRoot;
fs.writeFileSync("./config.json", configJSON.replace(rootToReplace, root));
const utilitiesSol = fs.readFileSync("./contracts/Utilities.sol", "utf-8");
fs.writeFileSync("./contracts/Utilities.sol", utilitiesSol.replace(rootToReplace, root));
console.log('merkle root set');

async function main() {
  const key = process.env.publicKeyLocal;
  let Genius = await hre.ethers.getContractFactory("Genius");
  Genius = await Genius.deploy(key, key);
  await Genius.deployed();

  let LGenius = await hre.ethers.getContractFactory("LegacyGenius");
  LGenius = await LGenius.deploy();
  await LGenius.deployed();

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool");
  StabilityPool = await StabilityPool.deploy(Genius.address, key, key)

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

  let Royalty = await hre.ethers.getContractFactory("RoyaltyReceiver");
  Royalty = await Royalty.deploy(Genius.address);

  let Edition001Old = await hre.ethers.getContractFactory("Edition001");
  Edition001Old = await Edition001Old.deploy(Genius.address, Genft.address, StabilityPool.address, 'ipfs://QmYVVwTmpfCRvbM6HskFZ87CBt9ZWst361Nuonp2SrcWX6');


  // let Edition001 = await hre.ethers.getContractFactory("Edition001V2");
  // Edition001 = await Edition001.deploy(Genius.address, Genft.address, StabilityPool.address, Royalty.address, Edition001Old.address, 'ipfs://QmYVVwTmpfCRvbM6HskFZ87CBt9ZWst361Nuonp2SrcWX6');


  await Genius.setStabilityPoolAddress(StabilityPool.address);
  await Genius.setAuctionContract(AuctionHouse.address);
  await Genius.setCalendarContract(Calendar.address);
  await Genius.setPenaltyContract(Penalty.address);
  await Genius.setMinersContract(Miners.address);
  await Genius.setHexodusContract(Hexodus.address);
  await Genius.setGnftContract(Genft.address);
  // await Genft.newEdition(Edition001.address);
  await AuctionHouse.setStabilityContract(StabilityPool.address);

  let Dai = await hre.ethers.getContractFactory("Dai");
  Dai = await Dai.deploy();

  let USDC = await hre.ethers.getContractFactory("UsdCoin");
  USDC = await USDC.deploy();

  let Weth = await hre.ethers.getContractFactory("WrappedEther");
  Weth = await Weth.deploy();

  await beginCollateral(StabilityPool, [
    {
      address: Dai.address,
      rate: 1400000000000000
    },
    {
      address: USDC.address,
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
    {
      address: Weth.address,
      rate: 638103919800000
    },
  ]);


  // await Edition001.defineUserMints(Dai.address, 1400000000000000, 1400000000000000);
  // await Edition001.defineUserMints(USDC.address, 140000000, 140000000);
  // await Edition001.defineUserMints(Genius.address, 22220000000000, 22220000000000);

  console.log("Legacy Genius deployed to:", LGenius.address);
  console.log("Genius deployed to:", Genius.address);
  console.log("Calendar deployed to:", Calendar.address);
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Stability Pool deployed to: ", StabilityPool.address);
  console.log("Penalty Counter deployed to: ", Penalty.address);
  console.log("Miners deployed to: ", Miners.address);
  console.log("Hexodus deployed to: ", Hexodus.address);
  console.log("GNFT deployed to: ", Genft.address);
  console.log("EDITION001 OLD deployed to: ", Edition001Old.address);
  // console.log("EDITION001 deployed to: ", Edition001.address);
  console.log("Royalty deployed to: ", Royalty.address);
  console.log("Dai deployed to: ", Dai.address);
  console.log("Usdc deployed to: ", USDC.address);
  console.log("Weth deployed to: ", Weth.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });


