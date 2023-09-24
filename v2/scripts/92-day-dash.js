const hre = require("hardhat");
const fs = require("fs");
const {deployContract, getContract} = require('./helpers/contracts-helpers');

// replace account claims with hh accounts
const claimsJson = fs.readFileSync("./data/genius-account-claims.json", "utf-8");
claimsJson.replace("0xb72070f64aa23bce06231a47973a24bfa96b39ec", "0xdf3e18d64bc6a983f673ab319ccae4f1a57c7097");
claimsJson.replace("0xc6f6d39abba940bb1d86cb3d448aa470670c0975", "0xf39fd6e51aad88f6f4ce6ab8827279cfffb92266");
fs.writeFileSync("./data/genius-account-claims.json",claimsJson);
// generate new merkle root and write to contract and UI
const utils = require("../utils/index");
const claimList = require("../data/genius-account-claims.json");
const {beginCollateral} = require('../utils');
const [root] = utils.genMTree(claimList);
const configJSON = fs.readFileSync("./config.json", "utf-8");
const config = JSON.parse(configJSON);
const rootToReplace = config.dataMerkleRoot;
fs.writeFileSync("./config.json", configJSON.replace(rootToReplace, root));
const utilitiesSol = fs.readFileSync("./contracts/Utilities.sol", "utf-8");
fs.writeFileSync("./contracts/Utilities.sol", utilitiesSol.replace(rootToReplace, root));
console.log('merkle root set');

async function main() {

    // STEP 1: pause the collateral decay ;)
    // (do this in the UI!)

    // STEP 2: fast forward into da FUTUREEEE (92 days)
//    await ethers.provider.send("evm_increaseTime", [86400 * 9200 / 100]);

    // 100 days
    await ethers.provider.send("evm_increaseTime", [86400 * 10000 / 100]);
    await ethers.provider.send("evm_mine");

    // STEP 3: resume collateral decay
    // (do this in the UI!)

    return;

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

  let Gnft = await hre.ethers.getContractFactory("Gnft");
  Gnft = await Gnft.deploy(key, Genius.address, AuctionHouse.address,
    Calendar.address, Miners.address, StabilityPool.address, Penalty.address);


  await Genius.setStabilityPoolAddress(StabilityPool.address);
  await Genius.setAuctionContract(AuctionHouse.address);
  await Genius.setCalendarContract(Calendar.address);
  await Genius.setPenaltyContract(Penalty.address);
  await Genius.setMinersContract(Miners.address);
  await Genius.setHexodusContract(Hexodus.address);
  await AuctionHouse.setStabilityContract(StabilityPool.address);
  await Genius.setGnftContract(Gnft.address);
  let Dai = await hre.ethers.getContractFactory("Dai");
  Dai = await Dai.deploy();

  let Weth = await hre.ethers.getContractFactory("WrappedEther");
  Weth = await Weth.deploy();

  await beginCollateral(StabilityPool, [
    {
      address: Dai.address,
      rate: 1400000000000000
    },
    {
      address: Weth.address,
      rate: 638103919800000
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
  console.log("Gnft deployed to: ", Gnft.address);
  console.log("Dai deployed to: ", Dai.address);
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


