const hre = require('hardhat');
const {beginCollateral} = require('../utils');
const { ethers } = require("hardhat");
const { expect } = require("chai");

//const hre = require('hardhat');
//const { MerkleTree } = require("merkletreejs");
//const keccak256 = require("keccak256");
//const { ethers } = require("hardhat");
//
//const {beginCollateral} = require('../utils');

const deployV1 = async (daiContract=null, verbose = false) => {
    const GENIUS_OA = process.env.GENIUS_OA;
    // v1
    legacyContract = await hre.ethers.getContractFactory('LegacyGenius');
    legacyContract = await legacyContract.deploy();
    await legacyContract.deployed();

    geniusContractV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/Genius.sol:Genius');
    geniusContractV1 = await geniusContractV1.deploy(GENIUS_OA, GENIUS_OA);
    await geniusContractV1.deployed();

    stabilityPoolV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/StabilityPool.sol:StabilityPool');
    stabilityPoolV1 = await stabilityPoolV1.deploy(geniusContractV1.address, GENIUS_OA, GENIUS_OA);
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

    if (daiContract == null){
        daiContract = await hre.ethers.getContractFactory('Dai');
        daiContract = await daiContract.deploy();
    }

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

    // Function logic here
    if (verbose) {
        console.log('---------------------------------------------------')
        console.log("----------V1 Contracts Deployed--------------------")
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
    }

    return  daiContract, legacyContract, geniusContractV1, stabilityPoolV1, auctionsContractV1, calendarContractV1,
            penaltyContractV1, minersContractV1, hexodusContractV1, genftContractV1;
}

//todo -- for some reason, this causes genius to not compile
const deployV2 = async (daiContract = null, verbose = false) => {
    let auctionsContractV2, calendarContractV2, giftTokenContractV2, vaultContractV2, minersContractV2, genftContractV2, geniusContractV2;

    const GENIUS_OA = process.env.GENIUS_OA;
    const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;

    // GENIUS_OA wallet
    // Certain contract calls require transactions from this account, else will receive error: 'EUnauthorized()'
    const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);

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


    console.log("CHECKING DAI...")
    if (daiContract == null){
        daiContract = await hre.ethers.getContractFactory('Dai');
        daiContract = await daiContract.deploy();
    }

    console.log("GENIUS OA...")
    console.log(GENIUS_OA)

    console.log("DEPLOYING AUCTIONS...")

    auctionsContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Auctions.sol:Auctions', {signer: GENIUS_CONTRACT_AUCTIONS});
    auctionsContractV2 = await auctionsContractV2.deploy();
    await auctionsContractV2.deployed();

// TODO: start merge
    collateralAuctionsContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/CollateralAuctions.sol:CollateralAuctions', {signer: GENIUS_CONTRACT_AUCTIONS});
    collateralAuctionsContractV2 = await collateralAuctionsContractV2.deploy();
    await collateralAuctionsContractV2.deployed();
// TODO: end merge

    console.log("DEPLOYING GENIUS...")
    geniusContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Genius.sol:Genius', {signer: GENIUS_CONTRACT_TOKEN});
    geniusContractV2 = await geniusContractV2.deploy(GENIUS_OA, GENIUS_OA);
    await geniusContractV2.deployed();

    vaultContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Vault.sol:Vault', {signer: GENIUS_CONTRACT_VAULT});
    vaultContractV2 = await vaultContractV2.deploy(1098039216000);
    await vaultContractV2.deployed();

// TODO: start merge
    await vaultContractV2.connect(geniusOAWallet).beginCreditIssuance(daiContract.address, 1000000000000000);
// TODO: end merge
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

    if (verbose) {
        console.log('---------------------------------------------------')
        console.log("----------V2 Contracts Deployed--------------------")
        console.log('geniusContractV2', geniusContractV2.address)
        console.log('auctionsContractV2', auctionsContractV2.address)
        console.log('calendarContractV2', calendarContractV2.address)
        console.log('giftTokenContractV2', giftTokenContractV2.address)
        console.log('vaultContractV2', vaultContractV2.address)
        console.log('minersContractV2', minersContractV2.address)
        console.log('genftContractV2', genftContractV2.address)
        console.log('---------------------------------------------------')
    }

// TODO: start merge
    return daiContract, auctionsContractV2, collateralAuctionsContractV2, calendarContractV2, giftTokenContractV2,
           vaultContractV2, minersContractV2, genftContractV2, geniusContractV2;
//    return daiContract, auctionsContractV2, calendarContractV2, giftTokenContractV2, vaultContractV2, minersContractV2, genftContractV2, geniusContractV2;
// TODO: end merge
}

const deploy = async (verbose = false) => {

    // shared dai
    let daiContract = await hre.ethers.getContractFactory('Dai');
    daiContract = await daiContract.deploy();

    // v1
    let _, legacyContract, geniusContractV1, stabilityPoolV1, auctionsContractV1, calendarContractV1, penaltyContractV1,
     minersContractV1, hexodusContractV1, genftContractV1 = await deployV1(daiContract, verbose);
    // v2
// TODO: start merge
    let __, auctionsContractV2, collateralAuctionsContractV2, calendarContractV2, giftTokenContractV2, vaultContractV2,
     minersContractV2, genftContractV2, geniusContractV2  = await deployV2(daiContract, verbose);
//    let __, auctionsContractV2, calendarContractV2, giftTokenContractV2, vaultContractV2, minersContractV2, genftContractV2,
//     geniusContractV2  = await deployV2(daiContract, verbose);
// TODO: end merge

    console.log("NEED TO RETURN TESTS IN CLEAR WAY--v1/v2 structure?")
    return ""
};

// working
const deployAll = async (verbose = false) => {

  let daiContract;

  const GENIUS_OA = process.env.GENIUS_OA;
  const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;

// TODO: start merge
  let legacyContract, geniusContractV1, stabilityPoolV1, auctionsContractV1, calendarContractV1, penaltyContractV1,
      minersContractV1, hexodusContractV1, genftContractV1;
  let auctionsContractV2, collateralAuctionsContractV2, calendarContractV2, giftTokenContractV2, vaultContractV2,
      minersContractV2, genftContractV2, geniusContractV2, royaltyReceiverContractV2, editionContractV2;

//  let legacyContract, geniusContractV1, stabilityPoolV1, auctionsContractV1, calendarContractV1, penaltyContractV1, minersContractV1, hexodusContractV1, genftContractV1;
//  let auctionsContractV2, calendarContractV2, giftTokenContractV2, vaultContractV2, minersContractV2, genftContractV2, geniusContractV2;
// TODO: end merge

  // GENIUS_OA wallet
    // Certain contract calls require transactions from this account, else will receive error: 'EUnauthorized()'
    const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);

    // v1
    legacyContract = await hre.ethers.getContractFactory('LegacyGenius');
    legacyContract = await legacyContract.deploy();
    await legacyContract.deployed();

    geniusContractV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/Genius.sol:Genius');
    geniusContractV1 = await geniusContractV1.deploy(GENIUS_OA, GENIUS_OA);
    await geniusContractV1.deployed();

    stabilityPoolV1 = await hre.ethers.getContractFactory('contracts/v1/contracts/StabilityPool.sol:StabilityPool');
    stabilityPoolV1 = await stabilityPoolV1.deploy(geniusContractV1.address, GENIUS_OA, GENIUS_OA);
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

// TODO: start merge
    collateralAuctionsContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/CollateralAuctions.sol:CollateralAuctions', {signer: GENIUS_CONTRACT_AUCTIONS});
    collateralAuctionsContractV2 = await collateralAuctionsContractV2.deploy();
    await collateralAuctionsContractV2.deployed();
// TODO: end merge
    geniusContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Genius.sol:Genius', {signer: GENIUS_CONTRACT_TOKEN});
    geniusContractV2 = await geniusContractV2.deploy(GENIUS_OA, GENIUS_OA);
    await geniusContractV2.deployed();

    vaultContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Vault.sol:Vault', {signer: GENIUS_CONTRACT_VAULT});
    vaultContractV2 = await vaultContractV2.deploy(1098039216000);
    await vaultContractV2.deployed();

// TODO: start merge
    const grantor = await geniusContractV2.grantor();
// TODO: end merge
    await vaultContractV2.connect(geniusOAWallet).beginCreditIssuance(daiContract.address, 1000000000000000);

    calendarContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Calendar.sol:Calendar', {signer: GENIUS_CONTRACT_CALENDAR});
    calendarContractV2 = await calendarContractV2.deploy();
    await calendarContractV2.deployed();

// TODO: start merge
    rewardsContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Rewards.sol:Rewards', {signer: GENIUS_CONTRACT_REWARDS});
    rewardsContractV2 = await rewardsContractV2.deploy();
    await rewardsContractV2.deployed();
// TODO: end merge

    giftTokenContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Gift.sol:Gift', {signer: GENIUS_CONTRACT_GIFT_TOKEN});
    giftTokenContractV2 = await giftTokenContractV2.deploy();
    await giftTokenContractV2.deployed();

    minersContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/Miners.sol:Miners', {signer: GENIUS_CONTRACT_MINERS});
    minersContractV2 = await minersContractV2.deploy();
    await minersContractV2.deployed();

    genftContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/nft/Controller.sol:NftController', {signer: GENIUS_CONTRACT_NFT_CONTROLLER});
    genftContractV2 = await genftContractV2.deploy();
    await genftContractV2.deployed();

// TODO: start merge
    royaltyReceiverContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/nft/RoyaltyReceiver.sol:RoyaltyReceiver', {signer: GENIUS_CONTRACT_NFT_ROYALTIES});
    royaltyReceiverContractV2 = await royaltyReceiverContractV2.deploy(calendarContractV2.address, geniusContractV2.address, genftContractV2.address, minersContractV2.address, vaultContractV2.address, vaultContractV2.address);
    await royaltyReceiverContractV2.deployed();

    editionContractV2 = await hre.ethers.getContractFactory('contracts/v2/contracts/nft/Edition001-2023q3.sol:Edition001V2', {signer: GENIUS_CONTRACT_NFT_EDITION});

    editionContractV2 = await editionContractV2.deploy(geniusContractV2.address, genftContractV2.address, genftContractV2.address, minersContractV2.address, royaltyReceiverContractV2.address, "ipfs://QmREBr7uRAL1bCRnSVRv4mGfMHV2b4YaEX7gAuLYdvzxwF/");
    await editionContractV2.deployed();

    const tx = await genftContractV2.connect(geniusOAWallet).newEdition(editionContractV2.address, 0);
    await tx.wait();
// TODO: end merge

    if (verbose) {
        console.log('---------------------------------------------------')
        console.log("----------GeniusContracts Deployed--------------------")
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
// TODO: start merge
        console.log('collateralAuctionsContractV2', collateralAuctionsContractV2.address)
// TODO: end merge
        console.log('calendarContractV2', calendarContractV2.address)
        console.log('giftTokenContractV2', giftTokenContractV2.address)
        console.log('vaultContractV2', vaultContractV2.address)
        console.log('minersContractV2', minersContractV2.address)
        console.log('genftContractV2', genftContractV2.address)
// TODO: start merge
        console.log('royaltyReceiverContractV2', royaltyReceiverContractV2.address)
        console.log('editionContractV2', editionContractV2.address)
        console.log('rewardsContractV2', rewardsContractV2.address)
// TODO: end merge
        console.log('---------------------------------------------------')
    }

    return {
        "v1": { daiContract, legacyContract, geniusContractV1, stabilityPoolV1, auctionsContractV1, calendarContractV1,
                penaltyContractV1, minersContractV1, hexodusContractV1, genftContractV1},
// TODO: start merge
        "v2": { daiContract, auctionsContractV2, collateralAuctionsContractV2, calendarContractV2, giftTokenContractV2,
                vaultContractV2, minersContractV2, genftContractV2, geniusContractV2, royaltyReceiverContractV2, editionContractV2}
//        "v2": { daiContract, auctionsContractV2, calendarContractV2, giftTokenContractV2, vaultContractV2,
//                minersContractV2, genftContractV2, geniusContractV2, rewardsContractV2}
// TODO: end merge
    }

};


module.exports = {
  deploy,
  deployAll
};
