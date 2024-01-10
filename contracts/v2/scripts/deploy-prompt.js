const readline = require('readline');
const hre = require("hardhat");
const {beginCollateral} = require('../utils');

const main = async () => {
  const [
    SEPOLIA_PRIV_KEY,
    GENIUS_CONTRACT_AUCTIONS,
    GENIUS_CONTRACT_CALENDAR,
    GENIUS_CONTRACT_COLLATERAL_AUCTIONS,
    GENIUS_CONTRACT_COLLATERAL_VAULT,
    GENIUS_CONTRACT_GIFT_TOKEN,
    GENIUS_CONTRACT_VAULT,
    GENIUS_CONTRACT_MINERS,
    GENIUS_CONTRACT_NFT_CONTROLLER,
    GENIUS_CONTRACT_NFT_EDITION,
    GENIUS_CONTRACT_NFT_ROYALTIES,
    GENIUS_CONTRACT_PREMIUM,
    GENIUS_CONTRACT_REWARDS,
    GENIUS_CONTRACT_TOKEN
  ] = await hre.ethers.getSigners();

  const SIGNERS_TO_VERIFY = [
    {signer: GENIUS_CONTRACT_AUCTIONS, name: 'Auctions'},
    {signer: GENIUS_CONTRACT_CALENDAR, name: 'Calendar'},
    {signer: GENIUS_CONTRACT_COLLATERAL_AUCTIONS, name: 'Collateral Auctions'},
    {signer: GENIUS_CONTRACT_COLLATERAL_VAULT, name: 'Collateral Vault'},
    {signer: GENIUS_CONTRACT_GIFT_TOKEN, name: 'Gift Token'},
    {signer: GENIUS_CONTRACT_VAULT, name: 'Vault'},
    {signer: GENIUS_CONTRACT_MINERS, name: 'Miners'},
    {signer: GENIUS_CONTRACT_NFT_CONTROLLER, name: 'NFT Controller'},
    {signer: GENIUS_CONTRACT_NFT_EDITION, name: 'NFT Edition'},
    {signer: GENIUS_CONTRACT_NFT_ROYALTIES, name: 'NFT Royalties'},
    {signer: GENIUS_CONTRACT_PREMIUM, name: 'Premium'},
    {signer: GENIUS_CONTRACT_REWARDS, name: 'Rewards'},
    {signer: GENIUS_CONTRACT_TOKEN, name: 'Token'},
  ];
  const GENIUS_OA = process.env.GENIUS_OA;

  // v1
  await new Promise((resolve) => {
    const rl = readline.createInterface({
      input: process.stdin,
      output: process.stdout
    });
    rl.question('Would you like to deploy the V1 Contracts? (yes/no) --> ', async (answer) => {
      if (answer.toLowerCase() === 'yes') {
        console.log('Deploying V1 Contracts');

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
        console.log("[V1] LegacyGenius deployed to: ", LGenius.address);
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
            address: hre.ethers.constants.AddressZero,
            rate: 1098039216000
          },
        ]);

        console.log('--------------------------------------------');
        console.log('V1 Deployments complete');
      }
      rl.close();
      resolve();
    });
  });

  await new Promise((resolve) => {
    const rl = readline.createInterface({
      input: process.stdin,
      output: process.stdout
    });
    rl.question('Press any key to continue to the Vanity Address section (or CTRL+C to quit)', () => {
      rl.close();
      resolve();
    });
  });

  // v2 verify addresses
  for (const signerToVerify of SIGNERS_TO_VERIFY) {
    await new Promise(async (resolve) => {

      const txCount = await signerToVerify.signer.getTransactionCount();
      if (txCount > 0) {
        throw new Error(`${signerToVerify.name} address has already been used`);
      }

      const contractAddress = hre.ethers.utils.getContractAddress({
        from: signerToVerify.signer.address,
        nonce: 0
      });

      console.log(`${signerToVerify.name} -> ${contractAddress}`);
      const rl = readline.createInterface({
        input: process.stdin,
        output: process.stdout
      });
      rl.question('is this address correct? (yes/no) --> ', (answer) => {
        if (answer === 'no') {
          throw new Error(`${signerToVerify.name} address is incorrect`);
        } else {
          rl.close();
          resolve();
        }
      });
    });
  }
  console.log('All addresses have been verified.');

  // balance checks
  for (const signerToVerify of SIGNERS_TO_VERIFY) {
    await new Promise(async (resolve) => {
      const rl = readline.createInterface({
        input: process.stdin,
        output: process.stdout
      });
      const balance = await signerToVerify.signer.getBalance();
      console.log(`Balance of ${signerToVerify.name} ${signerToVerify.signer.address} -> ${hre.ethers.utils.formatEther(balance)} ETH`);
      rl.question('Press any key to continue', (answer) => {
        rl.close();
        resolve();
      });
    });
  }


  let GeniusLib = await hre.ethers.getContractFactory("LibGenius", {signer: SEPOLIA_PRIV_KEY});
  GeniusLib = await GeniusLib.deploy();
  await GeniusLib.deployed();

  // depends on GENIUS_CONTRACT_TOKEN, GENIUS_CONTRACT_CALENDAR, GENIUS_CONTRACT_REWARDS
  let AuctionHouseV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Auctions.sol:Auctions", {signer: GENIUS_CONTRACT_AUCTIONS});
  AuctionHouseV2 = await AuctionHouseV2.deploy();
  await AuctionHouseV2.deployed();

  // depends on GENIUS_CONTRACT_TOKEN, GENIUS_CONTRACT_MINERS, GENIUS_CONTRACT_CALENDAR
  let Migration = await hre.ethers.getContractFactory("Migration", {signer: SEPOLIA_PRIV_KEY});
  Migration = await Migration.deploy();
  await Migration.deployed();

  // depends on GENIUS_CONTRACT_VAULT, GENIUS_CONTRACT_AUCTIONS, GENIUS_CONTRACT_CALENDAR
  let GeniusV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius", {signer: GENIUS_CONTRACT_TOKEN});
  GeniusV2 = await GeniusV2.deploy(GENIUS_OA, GENIUS_OA);
  await GeniusV2.deployed();

  // depends on GENIUS_CONTRACT_CALENDAR, GENIUS_CONTRACT_MINERS, GENIUS_CONTRACT_GIFT_TOKEN, GENIUS_CONTRACT_TOKEN, GENIUS_CONTRACT_REWARDS
  let VaultV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Vault.sol:Vault", {signer: GENIUS_CONTRACT_COLLATERAL_VAULT});
  VaultV2 = await VaultV2.deploy(4577119893);
  await VaultV2.deployed();

  // depends on GENIUS_CONTRACT_AUCTIONS, GENIUS_CONTRACT_MINERS, GENIUS_CONTRACT_REWARDS, GENIUS_CONTRACT_TOKEN
  let CalendarV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Calendar.sol:Calendar", {signer: GENIUS_CONTRACT_CALENDAR});
  CalendarV2 = await CalendarV2.deploy();
  await CalendarV2.deployed();

  // depends on GENIUS_CONTRACT_MINERS
  let Gift = await hre.ethers.getContractFactory("contracts/v2/contracts/Gift.sol:Gift", {signer: GENIUS_CONTRACT_GIFT_TOKEN});
  Gift = await Gift.deploy();
  await Gift.deployed();

  // depends on GENIUS_CONTRACT_CALENDAR, GENIUS_CONTRACT_VAULT, GENIUS_CONTRACT_EXODUS, GENIUS_CONTRACT_CALENDAR, GENIUS_CONTRACT_AUCTIONS, GENIUS_CONTRACT_COLLATERAL_AUCTIONS, GENIUS_CONTRACT_TOKEN, GENIUS_CONTRACT_GIFT_TOKEN
  let MinersV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners", {signer: GENIUS_CONTRACT_MINERS});
  MinersV2 = await MinersV2.deploy();
  await MinersV2.deployed();

  let GenftV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/nft/Controller.sol:NftController", {signer: GENIUS_CONTRACT_NFT_CONTROLLER});
  GenftV2 = await GenftV2.deploy();

  console.log('--------------------------------------------');
  console.log("GeniusLib deployed to:", GeniusLib.address);
  console.log("Migration deployed to:", Migration.address);
  console.log('--------------------------------------------');
  console.log('V2 Contracts');
  console.log('--------------------------------------------');
  console.log("[V2] Genius deployed to:", GeniusV2.address);
  console.log("[V2] Calendar deployed to:", CalendarV2.address);
  console.log("[V2] Auction House deployed to:", AuctionHouseV2.address);
  console.log("[V2] Vault deployed to: ", VaultV2.address);
  console.log("[V2] Gift deployed to: ", Gift.address);
  console.log("[V2] Miners deployed to: ", MinersV2.address);
  console.log("[V2] GNFT deployed to: ", GenftV2.address);
  console.log('--------------------------------------------');


  await GeniusV2.mintFree();
  await Gift.mintFree();

  console.log('Deploy Complete');

}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
