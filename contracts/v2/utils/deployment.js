
const {ethers} = require('hardhat');
const {beginCollateral} = require('../utils');
const {waitForTx} = require('../../v1/scripts/helpers/misc-utils');

const deployAllContracts = async ({verbose = false}) => {
  let Dai;
  let contracts = {};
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
    GENIUS_CONTRACT_TOKEN,
    GENIUS_TRUST_MANAGER,
  ] = await ethers.getSigners();

  // this is the deployer
  const GENIUS_OA = '0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266';
  const GENIUS_OA_PRIVATE_KEY = '0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80';

  const geniusOAWallet = new ethers.Wallet(GENIUS_OA_PRIVATE_KEY, ethers.provider);

  let LGenius = await ethers.getContractFactory("LegacyGenius");
  LGenius = await LGenius.deploy();
  await LGenius.deployed();

  let GeniusV1 = await ethers.getContractFactory("contracts/v1/contracts/Genius.sol:Genius");
  GeniusV1 = await GeniusV1.deploy(GENIUS_OA, GENIUS_OA);
  await GeniusV1.deployed();

  let StabilityPoolV1 = await ethers.getContractFactory("contracts/v1/contracts/StabilityPool.sol:StabilityPool");
  StabilityPoolV1 = await StabilityPoolV1.deploy(GeniusV1.address, GENIUS_OA, GENIUS_OA);
  await StabilityPoolV1.deployed();

  let AuctionHouseV1 = await ethers.getContractFactory("contracts/v1/contracts/Auction.sol:GeniusAuctionHouse");
  AuctionHouseV1 = await AuctionHouseV1.deploy(GeniusV1.address);
  await AuctionHouseV1.deployed();

  let CalendarV1 = await ethers.getContractFactory("contracts/v1/contracts/Calendar.sol:Calendar");
  CalendarV1 = await CalendarV1.deploy(GeniusV1.address, AuctionHouseV1.address);
  await CalendarV1.deployed();

  let PenaltyV1 = await ethers.getContractFactory("contracts/v1/contracts/Penalty.sol:PenaltyCounter");
  PenaltyV1 = await PenaltyV1.deploy(GeniusV1.address, CalendarV1.address, AuctionHouseV1.address);
  await PenaltyV1.deployed();

  let MinersV1 = await ethers.getContractFactory("contracts/v1/contracts/Miners.sol:Miners");
  MinersV1 = await MinersV1.deploy(GeniusV1.address, PenaltyV1.address,
    CalendarV1.address, StabilityPoolV1.address, AuctionHouseV1.address, LGenius.address);
  await MinersV1.deployed();

  let HexodusV1 = await ethers.getContractFactory("contracts/v1/contracts/Hexodus.sol:Hexodus");
  HexodusV1 = await HexodusV1.deploy(GeniusV1.address, MinersV1.address, CalendarV1.address);
  await HexodusV1.deployed();

  let GenftV1 = await ethers.getContractFactory("contracts/v1/contracts/nft/Controller.sol:Genft");
  GenftV1 = await GenftV1.deploy(
    GeniusV1.address,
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

  Dai = await ethers.getContractFactory("Dai");
  Dai = await Dai.deploy();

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
  ], verbose);

  const V2_CONFIG = [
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
      id: 7,
      name: 'TrustManager',
      signer: GENIUS_TRUST_MANAGER,
      path: 'contracts/v2/contracts/TrustManager.sol:TrustManager',
    },
    {
      id: 8,
      name: 'Rewards',
      signer: GENIUS_CONTRACT_REWARDS,
      path: 'contracts/v2/contracts/Rewards.sol:Rewards',
    },
    {
      id: 9,
      name: 'RoyaltyReceiver',
      signer: GENIUS_CONTRACT_NFT_ROYALTIES,
      path: 'contracts/v2/contracts/nft/RoyaltyReceiver.sol:RoyaltyReceiver',
    },
    {
      id: 11,
      name: 'CollateralAuctions',
      signer: GENIUS_CONTRACT_COLLATERAL_AUCTIONS,
      path: 'contracts/v2/contracts/CollateralAuctions.sol:CollateralAuctions',
    },
    {
      id: 10,
      name: 'Editions',
      signer: GENIUS_CONTRACT_NFT_EDITION,
      path: 'contracts/v2/contracts/nft/Edition001-2023q3.sol:Edition001V2',
    },
  ];

  for (const config of V2_CONFIG) {
    let contract = await ethers.getContractFactory(config.path, {signer: config.signer});
    let params = config.params || [];

    if (config.name === 'Editions') {
      const requiredContracts = {};
      Object.values(contracts).forEach(c => {
        if (['GeniusV2', 'GenftV2', 'MinersV2', 'RoyaltyReceiver'].includes(c.name)) {
          requiredContracts[c.name] = c.address;
        }
      });
      const {GeniusV2, GenftV2, MinersV2, RoyaltyReceiver} = requiredContracts;
      params = [
        GeniusV2, GenftV2, GenftV2, MinersV2, RoyaltyReceiver, 'replace me'];
    }

    console.log(params);
    contract = await contract.deploy(...params);
    await contract.deployed();
    contracts[config.name] = {
      id: config.id,
      name: config.name,
      address: contract.address,
      signer: config.signer,
      contract: contract
    };
  }

  const VaultContract = contracts.VaultV2.contract;
  const GenftV2Contract = contracts.GenftV2.contract;
  const EditionContract = contracts.Editions.contract;

  let tx = await VaultContract.connect(geniusOAWallet).beginCreditIssuance(Dai.address, 1400000000000000);
  await waitForTx(tx);

  tx = await GenftV2Contract.connect(geniusOAWallet).newEdition(EditionContract.address, 0);
  await waitForTx(tx);



  if (verbose) {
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
    console.log('--------------------------------------------');
    console.log('V2 Contracts');
    console.log('--------------------------------------------');
    for (const config of V2_CONFIG) {
      console.log(`[V2] ${config.name} deployed to: `, contracts[config.name].address);
    }
  }

  console.log('Deploy Complete');
  return contracts;
}


module.exports = {
  deployAllContracts,
}
