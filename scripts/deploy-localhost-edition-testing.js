const hre = require("hardhat");
const fs = require("fs");
const claimsJson = fs.readFileSync("./data/genius-account-claims.json", "utf-8");
claimsJson.replace("0xb72070f64aa23bce06231a47973a24bfa96b39ec", "0xdf3e18d64bc6a983f673ab319ccae4f1a57c7097");
claimsJson.replace("0xc6f6d39abba940bb1d86cb3d448aa470670c0975", "0xf39fd6e51aad88f6f4ce6ab8827279cfffb92266");
fs.writeFileSync("./data/genius-account-claims.json", claimsJson);
const utils = require("../utils/index");
const claimList = require("../data/genius-account-claims.json");
const {beginCollateral, parse} = require('../utils');
const {ethers} = require('hardhat');
const [root] = utils.genMTree(claimList);
const configJSON = fs.readFileSync("./config.json", "utf-8");
const config = JSON.parse(configJSON);
const rootToReplace = config.dataMerkleRoot;
fs.writeFileSync("./config.json", configJSON.replace(rootToReplace, root));
const utilitiesSol = fs.readFileSync("./contracts/Utilities.sol", "utf-8");
fs.writeFileSync("./contracts/Utilities.sol", utilitiesSol.replace(rootToReplace, root));
console.log('merkle root set');

const mintNftEnabled = true;

async function main() {
  await hre.ethers.provider.send("hardhat_reset");
  const [account0, account1] = await hre.ethers.getSigners();
  let Genius = await hre.ethers.getContractFactory("Genius");
  Genius = await Genius.deploy(account0.address, account0.address);
  await Genius.deployed();

  let LGenius = await hre.ethers.getContractFactory("LegacyGenius");
  LGenius = await LGenius.deploy();
  await LGenius.deployed();

  let StabilityPool = await hre.ethers.getContractFactory("StabilityPool");
  StabilityPool = await StabilityPool.deploy(Genius.address, account0.address, account0.address);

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
  Dai = await Dai.deploy();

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

  //   1. Set New Edition to v1
  let Edition001Old = await hre.ethers.getContractFactory("Edition001");
  Edition001Old = await Edition001Old.deploy(Genius.address, Genft.address, StabilityPool.address, 'ipfs://QmYVVwTmpfCRvbM6HskFZ87CBt9ZWst361Nuonp2SrcWX6');

  await Edition001Old.defineUserMints(Dai.address, 1400000000000000, 1400000000000000);
  await Edition001Old.defineUserMints(Genius.address, 22220000000000, 22220000000000);

  await Genft.connect(account0).newEdition(Edition001Old.address);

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
  console.log("Dai deployed to: ", Dai.address);

  fs.writeFileSync("./data/addresses.json", JSON.stringify({
    LGenius: LGenius.address,
    Genius: Genius.address,
    Calendar: Calendar.address,
    AuctionHouse: AuctionHouse.address,
    StabilityPool: StabilityPool.address,
    Penalty: Penalty.address,
    Miners: Miners.address,
    Hexodus: Hexodus.address,
    Genft: Genft.address,
    Edition001Old: Edition001Old.address,
    Dai: Dai.address,
  }));

  //   2. Set BENE to someone else
  console.log('change beneficiary');
  await Genius.changeOaBeneficiary(account1.address);
  //   3. Summarize 100 1-days
  try {
    console.log('day summary');
    await Calendar.connect(account0).makeGeniusDaySummary(100, mintNftEnabled);
  } catch(err) {
    console.error(err.reason);
  }
  //   4. Summarize 100 1-days
  try {
    console.log('day summary');
    await Calendar.connect(account0).makeGeniusDaySummary(100, false);
  } catch(err) {
    console.error(err.reason);
  }
  //   5. Summarize 100 1-days
  try {
    console.log('day summary');
    await Calendar.connect(account0).makeGeniusDaySummary(100, false);
  } catch(err) {
    console.error(err.reason);
  }
  //   6. Summarize 35 10-days
  try {
    console.log('10day summary');
    await Calendar.connect(account0).makeGenius10DaySummary(35, false);
  } catch(err) {
    console.error(err.reason);
  }
  //   7. Summarize 3 100-days
  try {
    console.log('100day summary');
    await Calendar.connect(account0).makeGenius100DaySummary(3, false);
  } catch(err) {
    console.error(err.reason);
  }

  let tx;
  //   8. Approve unlimited LGENI spend for Miners contract
  console.log('Approve unlimited LGENI spend for Miners contract');
  tx = await LGenius.connect(account0).approve(Miners.address, ethers.constants.MaxUint256);
  await tx.wait();
  //   9. Create Adv. Miner: 4,444,000 LGENI / 365 days
  console.log('Create Adv. Miner: 4,444,000 LGENI / 365 days');
  tx = await Miners.mintGeniusMiner(parse("4444000", 18), 365, mintNftEnabled);
  await tx.wait();
  //   10. Create Adv. Miner: 4,444,000 LGENI / 4,444 days
  console.log('Create Adv. Miner: 4,444,000 LGENI / 4,444 days');
  tx = await Miners.mintGeniusMiner(parse("4444000", 18), 4444, mintNftEnabled);
  await tx.wait();
  //   11. Permit unlimited GENI spend for Miners contract
  console.log('Permit unlimited GENI spend for Miners contract');
  tx = await Genius.connect(account0).approve(Miners.address, ethers.constants.MaxUint256);
  await tx.wait();
  //   12. Create Adv. Miner: 100,000 GENI / 365 days
  console.log('Create Adv. Miner: 100,000 GENI / 365 days');
  tx = await Miners.mintGeniusMiner(parse("100000", 9), 365, mintNftEnabled);
  await tx.wait();
  //   13. Create Adv. Miner: 1 GENI / 365 days
  console.log('Create Adv. Miner: 1 GENI / 365 days');
  tx = await Miners.mintGeniusMiner(parse("1", 9), 365, mintNftEnabled);
  await tx.wait();
  //   14. Create Adv. Miner: 1 LGENI / 365 days
  console.log('Create Adv. Miner: 1 LGENI / 365 days');
  tx = await Miners.mintGeniusMiner(parse("1", 18), 365, mintNftEnabled);
  await tx.wait();
  //   15. Create Adv. Miner: 1 LGENI / 4,444 days
  console.log('Create Adv. Miner: 1 LGENI / 4,444 days');
  tx = await Miners.mintGeniusMiner(parse("1", 18), 4444, mintNftEnabled);
  await tx.wait();
  //   16. Create Adv. Miner: 1 LGENI / 90 days
  console.log('Create Adv. Miner: 1 LGENI / 90 days');
  tx = await Miners.mintGeniusMiner(parse("1", 18), 90, mintNftEnabled);
  await tx.wait();
  //   17. Create Adv. Miner: 1 LGENI / 400 days
  console.log('Create Adv. Miner: 1 LGENI / 400 days');
  tx = await Miners.mintGeniusMiner(parse("1", 18), 400, mintNftEnabled);
  await tx.wait();
  //   18. Create Adv. Miner: 10,000 LGENI / 720 days
  console.log('Create Adv. Miner: 10,000 LGENI / 720 days');
  tx = await Miners.mintGeniusMiner(parse("10000", 18), 720, mintNftEnabled);
  await tx.wait();
  //   19. Create Adv. Miner: 10,000 LGENI / 4,444 days
  console.log('Create Adv. Miner: 10,000 LGENI / 4,444 days');
  tx = await Miners.mintGeniusMiner(parse("10000", 18), 4444, mintNftEnabled);
  await tx.wait();
  //   20. Create Adv. Miner: 10,500 LGENI / 730 days
  console.log('Create Adv. Miner: 10,500 LGENI / 730 days');
  tx = await Miners.mintGeniusMiner(parse("10500", 18), 730, mintNftEnabled);
  await tx.wait();
  //   21. Create Adv. Miner: 10,500 LGENI / 1,090 days
  console.log('Create Adv. Miner: 10,500 LGENI / 1,090 days');
  tx = await Miners.mintGeniusMiner(parse("10500", 18), 1090, mintNftEnabled);
  await tx.wait();
  //   22. Create Adv. Miner: 9,500 LGENI / 90 days
  console.log('Create Adv. Miner: 9,500 LGENI / 90 days');
  tx = await Miners.mintGeniusMiner(parse("9500", 18), 90, mintNftEnabled);
  await tx.wait();
  //   23. Create Adv. Miner: 9,500 LGENI / 1090 days
  console.log('Create Adv. Miner: 9,500 LGENI / 1090 days');
  tx = await Miners.mintGeniusMiner(parse("9500", 18), 1090, mintNftEnabled);
  await tx.wait();
  //   24. Create Adv. Miner: 9,500 LGENI / 365 days
  console.log('Create Adv. Miner: 9,500 LGENI / 365 days');
  tx = await Miners.mintGeniusMiner(parse("9500", 18), 365, mintNftEnabled);
  await tx.wait();
  //   25. Create Adv. Miner: 9,600 LGENI / 1,000 days
  console.log('Create Adv. Miner: 9,600 LGENI / 1,000 days');
  tx = await Miners.mintGeniusMiner(parse("9600", 18), 1000, mintNftEnabled);
  await tx.wait();


}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });


