const readline = require('readline');
const hre = require("hardhat");
const {beginCollateral} = require('../utils');
const {waitForTx} = require('../../v1/scripts/helpers/misc-utils');
const {ethers} = require('hardhat');
const main = async () => {

  let Dai;
  const [
    GENIUS_CONTRACT_AUCTIONS,
    GENIUS_CONTRACT_CALENDAR,
    GENIUS_CONTRACT_COLLATERAL_AUCTIONS,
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
    {signer: GENIUS_CONTRACT_GIFT_TOKEN, name: 'Gift Token'},
    {signer: GENIUS_CONTRACT_VAULT, name: 'Vault'},
    {signer: GENIUS_CONTRACT_MINERS, name: 'Miners'},
    {signer: GENIUS_CONTRACT_NFT_CONTROLLER, name: 'NFT Controller'},
    {signer: GENIUS_CONTRACT_NFT_CONTROLLER, name: 'NFT Edition'},
    {signer: GENIUS_CONTRACT_NFT_CONTROLLER, name: 'NFT Royalties'},
    {signer: GENIUS_CONTRACT_NFT_CONTROLLER, name: 'NFT Pack'},
    {signer: GENIUS_CONTRACT_PREMIUM, name: 'Premium'},
    {signer: GENIUS_CONTRACT_REWARDS, name: 'Rewards'},
    {signer: GENIUS_CONTRACT_TOKEN, name: 'Token'},
  ];
  const GENIUS_OA = process.env.GENIUS_OA;
  let StabilityPoolV1, GeniusV1;
  // v1
  let LGenius = await hre.ethers.getContractFactory("LegacyGenius");
  LGenius = await LGenius.deploy();
  await LGenius.deployed();

  GeniusV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Genius.sol:Genius");
  GeniusV1 = await GeniusV1.deploy(GENIUS_OA, GENIUS_OA);
  await GeniusV1.deployed();

  StabilityPoolV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/StabilityPool.sol:StabilityPool");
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

  let Edition001 = await hre.ethers.getContractFactory("contracts/v1/contracts/nft/Edition001-2022q4.sol:Edition001");
  Edition001 = await Edition001.deploy(GeniusV1.address, GenftV1.address, StabilityPoolV1.address, "ipfs://QmREBr7uRAL1bCRnSVRv4mGfMHV2b4YaEX7gAuLYdvzxwF/");
  await Edition001.deployed();

  await GeniusV1.setStabilityPoolAddress(StabilityPoolV1.address);
  await GeniusV1.setAuctionContract(AuctionHouseV1.address);
  await GeniusV1.setCalendarContract(CalendarV1.address);
  await GeniusV1.setPenaltyContract(PenaltyV1.address);
  await GeniusV1.setMinersContract(MinersV1.address);
  await GeniusV1.setHexodusContract(HexodusV1.address);
  await GeniusV1.setGnftContract(GenftV1.address);
  await AuctionHouseV1.setStabilityContract(StabilityPoolV1.address);


  Dai = await hre.ethers.getContractFactory("Dai");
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
  console.log("[V1] Edition deployed to: ", Edition001.address);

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

  // await new Promise((resolve) => {
  //   const rl = readline.createInterface({
  //     input: process.stdin,
  //     output: process.stdout
  //   });
  //   rl.question('Press any key to continue to the Vanity Address section (or CTRL+C to quit)', () => {
  //     rl.close();
  //     resolve();
  //   });
  // });

  // v2 verify addresses
//   for (const signerToVerify of SIGNERS_TO_VERIFY) {
//     await new Promise(async (resolve) => {
//
//       const txCount = await signerToVerify.signer.getTransactionCount();
// //      if (txCount > 0) {
// //        throw new Error(`${signerToVerify.name} address has already been used`);
// //      }
//
//       const contractAddress = hre.ethers.utils.getContractAddress({
//         from: signerToVerify.signer.address,
//         nonce: txCount
//       });
//
//       console.log(`${signerToVerify.name} -> ${contractAddress}`);
//       const rl = readline.createInterface({
//         input: process.stdin,
//         output: process.stdout
//       });
//       rl.question('is this address correct? (yes/no) --> ', (answer) => {
//         if (answer === 'no') {
//           throw new Error(`${signerToVerify.name} address is incorrect`);
//         } else {
//           rl.close();
//           resolve();
//         }
//       });
//     });
//   }
//   console.log('All addresses have been verified.');
  console.log('--------------------------------------------');

  // balance checks
  // for (const signerToVerify of SIGNERS_TO_VERIFY) {
  //   await new Promise(async (resolve) => {
  //     const rl = readline.createInterface({
  //       input: process.stdin,
  //       output: process.stdout
  //     });
  //     const balance = await signerToVerify.signer.getBalance();
  //     console.log(`Balance of ${signerToVerify.name} ${signerToVerify.signer.address} -> ${hre.ethers.utils.formatEther(balance)} ETH`);
  //     rl.question('Press any key to continue', (answer) => {
  //       rl.close();
  //       resolve();
  //     });
  //   });
  // }

  let V2_CONFIG = [
    {
      id: 0,
      name: 'GeniusV2',
      signer: GENIUS_CONTRACT_TOKEN,
      path: 'contracts/v2/contracts/Genius.sol:Genius',
      params: [GENIUS_OA, GENIUS_OA]
    },
    {
      id: 1,
      name: 'CalendarV2',
      signer: GENIUS_CONTRACT_CALENDAR,
      path: 'contracts/v2/contracts/Calendar.sol:Calendar'
    },
    {
      id: 2,
      name: 'AuctionHouseV2',
      signer: GENIUS_CONTRACT_AUCTIONS,
      path: 'contracts/v2/contracts/Auctions.sol:Auctions'
    },
    {
      id: 3,
      name: 'VaultV2',
      signer: GENIUS_CONTRACT_VAULT,
      path: 'contracts/v2/contracts/Vault.sol:Vault',
      params: [4577119893]
    },
    {
      id: 4,
      name: 'Gift',
      signer: GENIUS_CONTRACT_GIFT_TOKEN,
      path: 'contracts/v2/contracts/Gift.sol:Gift'
    },
    {
      id: 5,
      name: 'MinersV2',
      signer: GENIUS_CONTRACT_MINERS,
      path: 'contracts/v2/contracts/Miners.sol:Miners'
    },
    {
      id: 6,
      name: 'GenftV2',
      signer: GENIUS_CONTRACT_NFT_CONTROLLER,
      path: 'contracts/v2/contracts/nft/Controller.sol:NftController',
    },
    {
      id: 6,
      name: 'Royalty',
      signer: GENIUS_CONTRACT_NFT_ROYALTIES,
      path: 'contracts/v2/contracts/nft/RoyaltyReceiver.sol:RoyaltyReceiver',
      params: [
        '0x8464135c8F25Da09e49BC8782676a84730C318bC',
        '0x72bb9c7ffbE2Ed234e53bc64862DdA6d9fFF333b',
        '0xbdEd0D2bf404bdcBa897a74E6657f1f12e5C6fb6',
        '0x0116686E2291dbd5e317F47faDBFb43B599786Ef',
        '0x5FC8d32690cc91D4c39d9d3abcBD16989F875707',
        '0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0'
      ]
    },
    {
      id: 7,
      name: 'Edition001V2',
      signer: GENIUS_CONTRACT_NFT_EDITION,
      path: 'contracts/v2/contracts/nft/Edition001-2023q3.sol:Edition001V2',
      params: [
        '0x72bb9c7ffbE2Ed234e53bc64862DdA6d9fFF333b',
        '0xbdEd0D2bf404bdcBa897a74E6657f1f12e5C6fb6',
        '0x8A791620dd6260079BF849Dc5567aDC3F2FdC318',
        '0x0116686E2291dbd5e317F47faDBFb43B599786Ef',
        '0x95bD8D42f30351685e96C62EDdc0d0613bf9a87A',
        'ipfs://QmREBr7uRAL1bCRnSVRv4mGfMHV2b4YaEX7gAuLYdvzxwF/'
      ]
    },
    {
      id: 7,
      name: 'Pack001',
      signer: GENIUS_CONTRACT_NFT_EDITION,
      path: 'contracts/v2/contracts/nft/Pack001.sol:Pack001',
      params: [
        '0x8464135c8F25Da09e49BC8782676a84730C318bC',
        '0xbdEd0D2bf404bdcBa897a74E6657f1f12e5C6fb6',
        '0xef11D1c2aA48826D4c41e54ab82D1Ff5Ad8A64Ca',
        '0xbdEd0D2bf404bdcBa897a74E6657f1f12e5C6fb6',
        '0x72bb9c7ffbE2Ed234e53bc64862DdA6d9fFF333b',
        '0x95bD8D42f30351685e96C62EDdc0d0613bf9a87A'
      ]
    },
    {
      id: 8,
      name: 'Rewards',
      signer: GENIUS_CONTRACT_REWARDS,
      path: 'contracts/v2/contracts/Rewards.sol:Rewards',
      params: []
    }
  ];

  // await new Promise(async (resolve) => {
  //   const rl = readline.createInterface({
  //     input: process.stdin,
  //     output: process.stdout
  //   });
  //   console.log('--------------------------------------------');
  //   rl.question('Do you want to start from a specific contract? ', (answer) => {
  //     if (answer.toLowerCase() === 'yes') {
  //       rl.question('Enter the contract id --> ', (answer) => {
  //         V2_CONFIG = V2_CONFIG.filter((config) => {
  //           return config.id >= answer;
  //         });
  //         rl.close();
  //         resolve();
  //       });
  //     } else {
  //       rl.close();
  //       resolve();
  //     }
  //   });
  // });

  const summary = {};

  console.log('deploying contracts');

  for (const config of V2_CONFIG) {
    let contract = await hre.ethers.getContractFactory(config.path, {signer: config.signer});
    const params = config.params || [];
    contract = await contract.deploy(...params);
    await contract.deployed();
    console.log(`${config.name} deployed to: ${contract.address}`);

    // dev
    if (config.name === 'VaultV2') {
      if (Dai) {
        try {
          let tx = await contract.beginCreditIssuance(Dai.address, 1400000000000000);
          await waitForTx(tx);
          console.log('beginCreditIssuance DAI');
        } catch (e) {
          console.log(e);

        }
      }
    }

    if (config.name === 'GenftV2') {
      try {

      } catch(e) {
        console.log(e);
      }
    }

    summary[config.name] = {
      id: config.id,
      name: config.name,
      address: contract.address,
      signer: config.signer.address
    };
  }

  Object.keys(summary).forEach((key) => {
    console.log('--------------------------------------------');
    const {id, name, signer, address} = summary[key];
    console.log('version -> V2');
    console.log(`id -> ${id}`);
    console.log(`name -> ${name}`);
    console.log(`funder -> ${signer}`);
    console.log(`deployed to -> ${address}`);
  });

  console.log('Deploy Complete');
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
