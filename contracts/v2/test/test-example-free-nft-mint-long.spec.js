// TODO -- this file can be deleted when we fully transition to deployment as a function
const hre = require('hardhat');
const {beginCollateral} = require('../utils');
const { ethers } = require("hardhat");
const { expect } = require("chai");

describe('example', async () => {

  let daiContract;

  const GRANTOR_ADDRESS = process.env.GRANTOR_ADDRESS;
  const GRANTOR_PRIVATE_KEY = process.env.GRANTOR_PRIVATE_KEY;

  let legacyContract, geniusContractV1, stabilityPoolV1, auctionsContractV1, calendarContractV1, penaltyContractV1, minersContractV1, hexodusContractV1, genftContractV1;
  let auctionsContractV2, calendarContractV2, giftTokenContractV2, vaultContractV2, minersContractV2, genftContractV2, geniusContractV2, royaltyReceiverContractV2, editionContractV2;
  let alice;
  beforeEach(async () => {
    await hre.ethers.provider.send('hardhat_reset', []);

    // GRANTOR_ADDRESS wallet
    // Certain contract calls require transactions from this account, else will receive error: 'EUnauthorized()'
    const grantorWallet = new hre.ethers.Wallet(GRANTOR_PRIVATE_KEY, hre.ethers.provider);
    [alice] = await ethers.getSigners();

    // v1
    legacyContract = await hre.ethers.getContractFactory('LegacyGenius');
    legacyContract = await legacyContract.deploy();
    await legacyContract.deployed();

    geniusContractV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/Genius.sol:Genius');
    geniusContractV1 = await geniusContractV1.deploy(GRANTOR_ADDRESS, GRANTOR_ADDRESS);
    await geniusContractV1.deployed();

    stabilityPoolV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/StabilityPool.sol:StabilityPool');
    stabilityPoolV1 = await stabilityPoolV1.deploy(geniusContractV1.address, GRANTOR_ADDRESS, GRANTOR_ADDRESS);
    await stabilityPoolV1.deployed();

    auctionsContractV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/Auction.sol:GeniusAuctionHouse');
    auctionsContractV1 = await auctionsContractV1.deploy(geniusContractV1.address);
    await auctionsContractV1.deployed();

    calendarContractV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/Calendar.sol:Calendar');
    calendarContractV1 = await calendarContractV1.deploy(geniusContractV1.address, auctionsContractV1.address);
    await calendarContractV1.deployed();

    penaltyContractV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/Penalty.sol:PenaltyCounter');
    penaltyContractV1 = await penaltyContractV1.deploy(geniusContractV1.address, calendarContractV1.address, auctionsContractV1.address);
    await penaltyContractV1.deployed();

    minersContractV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/Miners.sol:Miners');
    minersContractV1 = await minersContractV1.deploy(geniusContractV1.address, penaltyContractV1.address,
      calendarContractV1.address, stabilityPoolV1.address, auctionsContractV1.address, legacyContract.address);
    await minersContractV1.deployed();

    hexodusContractV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/Hexodus.sol:Hexodus');
    hexodusContractV1 = await hexodusContractV1.deploy(geniusContractV1.address, minersContractV1.address, calendarContractV1.address);
    await hexodusContractV1.deployed();

    genftContractV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/nft/Controller.sol:Genft');
    genftContractV1 = await genftContractV1.deploy(geniusContractV1.address,
      auctionsContractV1.address,
      calendarContractV1.address,
      minersContractV1.address,
      stabilityPoolV1.address,
      penaltyContractV1.address
    );
    await geniusContractV1.deployed();

    await geniusContractV1.setStabilityPoolAddress(stabilityPoolV1.address);
    await geniusContractV1.setAuctionContract(auctionsContractV1.address);
    await geniusContractV1.setCalendarContract(calendarContractV1.address);
    await geniusContractV1.setPenaltyContract(penaltyContractV1.address);
    await geniusContractV1.setMinersContract(minersContractV1.address);
    await geniusContractV1.setHexodusContract(hexodusContractV1.address);
    await geniusContractV1.setGnftContract(genftContractV1.address);
    await auctionsContractV1.setStabilityContract(stabilityPoolV1.address);

    daiContract = await hre.ethers.getContractFactory('Dai');
    daiContract = await daiContract.deploy();

    await beginCollateral(stabilityPoolV1, [
      {
        address: daiContract.address,
        rate: 1400000000000000
      },
      {
        address: geniusContractV1.address,
        rate: 1098039216000
      },
      {
        address: hre.ethers.constants.AddressZero,
        rate: 1098039216000
      },
    ]);

    // v2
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

    auctionsContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Auctions.sol:Auctions', {signer: GENIUS_CONTRACT_AUCTIONS});
    auctionsContractV2 = await auctionsContractV2.deploy();
    await auctionsContractV2.deployed();

    geniusContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Genius.sol:Genius', {signer: GENIUS_CONTRACT_TOKEN});
    geniusContractV2 = await geniusContractV2.deploy(GRANTOR_ADDRESS, GRANTOR_ADDRESS);
    await geniusContractV2.deployed();

    vaultContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Vault.sol:Vault', {signer: GENIUS_CONTRACT_VAULT});
    vaultContractV2 = await vaultContractV2.deploy(1098039216000);
    await vaultContractV2.deployed();

    await vaultContractV2.connect(grantorWallet).beginCreditIssuance(daiContract.address, 1000000000000000);

    calendarContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Calendar.sol:Calendar', {signer: GENIUS_CONTRACT_CALENDAR});
    calendarContractV2 = await calendarContractV2.deploy();
    await calendarContractV2.deployed();

    giftTokenContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Gift.sol:Gift', {signer: GENIUS_CONTRACT_GIFT_TOKEN});
    giftTokenContractV2 = await giftTokenContractV2.deploy();
    await giftTokenContractV2.deployed();

    minersContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Miners.sol:Miners', {signer: GENIUS_CONTRACT_MINERS});
    minersContractV2 = await minersContractV2.deploy();
    await minersContractV2.deployed();

    genftContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/nft/Controller.sol:NftController', {signer: GENIUS_CONTRACT_NFT_CONTROLLER});
    genftContractV2 = await genftContractV2.deploy();
    await genftContractV2.deployed();

    royaltyReceiverContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/nft/RoyaltyReceiver.sol:RoyaltyReceiver', {signer: GENIUS_CONTRACT_NFT_ROYALTIES});
    royaltyReceiverContractV2 = await royaltyReceiverContractV2.deploy(calendarContractV2.address, geniusContractV2.address, genftContractV2.address, minersContractV2.address, vaultContractV2.address, vaultContractV2.address);
    await royaltyReceiverContractV2.deployed();

    editionContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/nft/Edition001-2023q3.sol:Edition001V2', {signer: GENIUS_CONTRACT_NFT_EDITION});

    editionContractV2 = await editionContractV2.deploy(geniusContractV2.address, genftContractV2.address, genftContractV2.address, minersContractV2.address, royaltyReceiverContractV2.address, "ipfs://QmREBr7uRAL1bCRnSVRv4mGfMHV2b4YaEX7gAuLYdvzxwF/");
    await editionContractV2.deployed();

    const tx = await genftContractV2.connect(grantorWallet).newEdition(editionContractV2.address, 0);
    await tx.wait();

    console.log('geniusContractV1', geniusContractV1.address)
    console.log('auctionsContractV1', auctionsContractV1.address)
    console.log('calendarContractV1', calendarContractV1.address)
    console.log('penaltyContractV1', penaltyContractV1.address)
    console.log('minersContractV1', minersContractV1.address)
    console.log('hexodusContractV1', hexodusContractV1.address)
    console.log('genftContractV1', genftContractV1.address)
    console.log('stabilityPoolV1', stabilityPoolV1.address)
    console.log('legacyContract', legacyContract.address)
    console.log('daiContract', daiContract.address)
    console.log('---------------------------------------------------')
    console.log('geniusContractV2', geniusContractV2.address)
    console.log('auctionsContractV2', auctionsContractV2.address)
    console.log('calendarContractV2', calendarContractV2.address)
    console.log('giftTokenContractV2', giftTokenContractV2.address)
    console.log('vaultContractV2', vaultContractV2.address)
    console.log('minersContractV2', minersContractV2.address)
    console.log('genftContractV2', genftContractV2.address)
    console.log('royaltyReceiverContractV2', royaltyReceiverContractV2.address)
    console.log('editionContractV2', editionContractV2.address)

  });


  describe('Edition', async () => {
    it.only('Should mint an nft to alice', async () => {
        const tx = await editionContractV2.freeMint(alice.address, 1, 1);
        await tx.wait();
        const tokens = await editionContractV2.tokensByAccount(alice.address);
        expect(tokens.length).to.equal(1);
    });
  });



})
