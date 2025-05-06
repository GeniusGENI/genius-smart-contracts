const hre = require("hardhat");
const fs = require('fs');
const {ethers} = require('hardhat');


/*
 This is for deploying legacy Genius contracts to Sepolia
 */

async function main() {
  const walletJson = JSON.parse(fs.readFileSync('./wallet.json', 'utf-8'));
  const RPC_URL = `https://sepolia.infura.io/v3/25c11a4bbf3741b4aae182188ac5fb9a`;
  const provider = new ethers.providers.JsonRpcProvider(RPC_URL);
  const SEPOLIA_SIGNER = new ethers.Wallet(walletJson.privateKey, provider);
  const SEPOLIA_ADDRESS = await SEPOLIA_SIGNER.getAddress();

  console.log("Signer balance:", await SEPOLIA_SIGNER.getBalance());

  const deployParams = {
    gasLimit: 7000000,
    gasPrice: ethers.utils.parseUnits('10', 'gwei')
  }

  let Genius = await hre.ethers.getContractFactory("contracts/v1/contracts/Genius.sol:Genius", {
    signer: SEPOLIA_SIGNER,
  });
  console.log('Deploying Genius contract...', SEPOLIA_ADDRESS);
  Genius = await Genius.deploy(SEPOLIA_ADDRESS, SEPOLIA_ADDRESS, deployParams);
  console.log(Genius)
  console.log("Waiting for confirmation...");
  await Genius.deployed();

  let StabilityPool = await hre.ethers.getContractFactory("contracts/v1/contracts/StabilityPool.sol:StabilityPool", {
    signer: SEPOLIA_SIGNER,
  });
  console.log('Deploying Stability Pool contract...');
  StabilityPool = await StabilityPool.deploy(Genius.address, SEPOLIA_ADDRESS, SEPOLIA_ADDRESS, deployParams);
  await StabilityPool.deployed();

  let AuctionHouse = await hre.ethers.getContractFactory("contracts/v1/contracts/Auction.sol:GeniusAuctionHouse", {
    signer: SEPOLIA_SIGNER,
  });
  console.log('Deploying Auction House contract...');
  AuctionHouse = await AuctionHouse.deploy(Genius.address, deployParams);
  await AuctionHouse.deployed();

  let Calendar = await hre.ethers.getContractFactory("contracts/v1/contracts/Calendar.sol:Calendar", {
    signer: SEPOLIA_SIGNER,
  });
  console.log('Deploying Calendar contract...');
  Calendar = await Calendar.deploy(Genius.address, AuctionHouse.address, deployParams);
  await Calendar.deployed();


  let Penalty = await hre.ethers.getContractFactory("contracts/v1/contracts/Penalty.sol:PenaltyCounter", {
    signer: SEPOLIA_SIGNER,
  });
  console.log('Deploying Penalty Counter contract...');
  Penalty = await Penalty.deploy(Genius.address, Calendar.address, AuctionHouse.address, deployParams);
  await Penalty.deployed();

  let Miners = await hre.ethers.getContractFactory("contracts/v1/contracts/Miners.sol:Miners", {
    signer: SEPOLIA_SIGNER,
  });
  console.log('Deploying Miners contract...');
  Miners = await Miners.deploy(Genius.address, Penalty.address,
    Calendar.address, StabilityPool.address, AuctionHouse.address, '0x5FbDB2315678afecb367f032d93F642f64180aa3', deployParams);
  await Miners.deployed();

  let Hexodus = await hre.ethers.getContractFactory("contracts/v1/contracts/Hexodus.sol:Hexodus", {
    signer: SEPOLIA_SIGNER,
  });
  console.log('Deploying Hexodus contract...');
  Hexodus = await Hexodus.deploy(Genius.address, Miners.address, Calendar.address, deployParams);
  await Hexodus.deployed();


  console.log('Setting up contracts...');
  console.log('setStabilityPoolAddress');
  try {
    await Genius.connect(SEPOLIA_SIGNER).setStabilityPoolAddress(StabilityPool.address);
    console.log('setAuctionContract');
    await Genius.connect(SEPOLIA_SIGNER).setAuctionContract(AuctionHouse.address);
    console.log('setCalendarContract');
    await Genius.connect(SEPOLIA_SIGNER).setCalendarContract(Calendar.address);
    console.log('setPenaltyContract');
    await Genius.connect(SEPOLIA_SIGNER).setPenaltyContract(Penalty.address);
    console.log('setMinersContract');
    await Genius.connect(SEPOLIA_SIGNER).setMinersContract(Miners.address);
    console.log('setHexodusContract');
    await Genius.connect(SEPOLIA_SIGNER).setHexodusContract(Hexodus.address);
    console.log('setStabilityContract');
    await AuctionHouse.connect(SEPOLIA_SIGNER).setStabilityContract(StabilityPool.address);
  } catch (e) {
    console.error(e);
  }

  console.log("Genius deployed to:", Genius.address);
  console.log("Calendar deployed to:", Calendar.address);
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Stability Pool deployed to: ", StabilityPool.address);
  console.log("Penalty Counter deployed to: ", Penalty.address);
  console.log("Miners deployed to: ", Miners.address);
  console.log("Hexodus deployed to: ", Hexodus.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
