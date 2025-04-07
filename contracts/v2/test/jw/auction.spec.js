const { expect } = require("chai");
const { ethers } = require("hardhat");
const { beginCollateral } = require("../../utils");
const { waitForTx } = require('../../../v1/scripts/helpers/misc-utils');

describe("Local Deployment", function () {

  let summary = {};
  let snapshotId;
  before(async function () {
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
      GENIUS_CONTRACT_TOKEN,
      GENIUS_TRUST_MANAGER,
    ] = await hre.ethers.getSigners();

    // this is the deployer
    const GENIUS_OA = '0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266';
    const GENIUS_OA_PRIVATE_KEY = '0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80';

    // GENIUS_OA wallet
    // Certain contract calls require transactions from this account, else will receive error: 'EUnauthorized()'
    const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);
    console.log('Deploying V1 Contracts..........');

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
    ], true);

    console.log('--------------------------------------------');
    console.log('V1 Deployments complete');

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
    ];


    console.log('deploying v2 contracts');

    for (const config of V2_CONFIG) {
      let contract = await hre.ethers.getContractFactory(config.path, {signer: config.signer});
      const params = config.params || [];
      contract = await contract.deploy(...params);
      await contract.deployed();
      console.log(`${config.name} deployed to: ${contract.address}`);

      // dev
      if (config.name === 'VaultV2') {
        if (Dai) {
          const tx = await contract.connect(geniusOAWallet).beginCreditIssuance(Dai.address, 1400000000000000);
          await waitForTx(tx);
          console.log('beginCreditIssuance DAI');
        }
      }

      summary[config.name] = {
        id: config.id,
        name: config.name,
        address: contract.address,
        signer: config.signer.address,
        contract: contract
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


    // Deploy all contracts
    // contracts = await deployLocal();

    // Get signers
    signers = await ethers.getSigners();

    // Take a snapshot after deployment
    snapshotId = await ethers.provider.send("evm_snapshot");
  });

  beforeEach(async function () {
    // Revert to the snapshot taken after deployment
    await ethers.provider.send("evm_revert", [snapshotId]);
  });

  it("should deploy contracts, create a miner, move it to auction, and have another account bid on it", async function () {
    // Get the deployed contracts directly from summary
    const minersV2 = summary.MinersV2.contract;
    const geniusV2 = summary.GeniusV2.contract;
    const auctionsV2 = summary.AuctionHouseV2.contract;
    
    // Get two signers - one for creating the miner, one for bidding
    const [minerOwner, bidder] = await ethers.getSigners();
    
    // Get GENI tokens from faucet for both accounts
    await geniusV2.connect(minerOwner).mintFree();
    await geniusV2.connect(bidder).mintFree();
    
    // Create miner parameters
    const params = {
      token: geniusV2.address,  // Using GENI token
      amount: 1000 * 10**9,  // 1000 GENI (9 decimal places)
      beneficiary: ethers.constants.AddressZero,  // No beneficiary
      flags: 0,  // No special flags
      promiseDays: 100,  // Number of days promised
      unused1: 0,  // Required by struct but unused
      coAccess: ethers.constants.AddressZero  // No co-access
    };

    const meta = {
      owner: minerOwner.address,
      credit: 0  // No credit since using GENI directly
    };

    // Create the miner
    const tx = await minersV2.connect(minerOwner).newGeniusMiner(
      params,
      meta,
      ethers.constants.HashZero  // No comment
    );
    await tx.wait();

    const miner = await minersV2.minerStorage(minerOwner.address, 0);
    console.log('Miner details:', miner);
    // Verify miner details
    expect(miner.promiseDays).to.equal(100);  // Expect 100 days as set in params
    expect(miner.genius).to.equal(params.amount);
    expect(miner.state).to.equal(0);  // No special state flags

    // Increment time by 10 days
    await ethers.provider.send("evm_increaseTime", [10 * 24 * 60 * 60]);
    await ethers.provider.send("evm_mine");

    // Move miner to auction
    const offerTx = await auctionsV2.connect(minerOwner).offerMiner(
      0,  // minerKey - using index 1
      0   // fetchPermit (0 since we don't need trustee permission)
    );
    await offerTx.wait();

    // Verify the miner is now in auction
    const updatedMiner = await minersV2.minerStorage(minerOwner.address, 0);
    expect(updatedMiner.state).to.equal(64);  // Check if MINER_STATE_AUCTION flag is set

    // Get the auction index (should be 1 since it's the first auction)
    const auctionIndex = 1;

    // Have the bidder place the first bid
    const bidTx = await auctionsV2.connect(bidder).firstBid(
      auctionIndex,
      1000 * 10**9 // 1000 GENI
    );
    await bidTx.wait();

    // Verify the bid was placed
    const auction = await auctionsV2.auctionStorage(auctionIndex);
    expect(auction.highestBidder).to.equal(bidder.address);
    expect(auction.highestBid).to.be.gt(0);
    expect(auction.endingOn).to.be.gt(0); // Should have an ending time set

    // Increment time by 2 days
    await ethers.provider.send("evm_increaseTime", [2 * 24 * 60 * 60]);
    await ethers.provider.send("evm_mine");

    // Transfer the auction to the winning bidder
    const transferTx = await auctionsV2.connect(minerOwner).transfer(
      auctionIndex,
      false, // ruAccess
      bidder.address, // acct
      bidder.address, // beneficiary
      bidder.address, // treasury
      false // mintNft
    );
    await transferTx.wait();

    // Verify miner is removed from first account by checking storage
    const minerAfterTransfer = await minersV2.minerStorage(minerOwner.address, 0);
    expect(minerAfterTransfer.promiseDays).to.equal(0); // Should be empty/deleted

    // Verify miner is in second account with same parameters
    const bidderMiner = await minersV2.minerStorage(bidder.address, 0);
    expect(bidderMiner.genius).to.equal(params.amount); // Should have same GENI amount
    expect(bidderMiner.promiseDays).to.equal(params.promiseDays); // Should have same promise days
    expect(bidderMiner.state & 64).to.equal(0); // Should no longer be in auction state
  });

});
