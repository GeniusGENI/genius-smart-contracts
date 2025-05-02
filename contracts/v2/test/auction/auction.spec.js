// yarn hardhat test --grep "offerMiner" contracts/v2/test/auctions/auctions-offerMiner.spec.js

const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");
const { MinerFlags } = require ("../../utils/structures");

describe("Auction", function () {
  let contracts = {};
  let snapshotId;
  let nftId = 1;
  let minersV2,
    geniusV2,
    auctionsV2,
    editionContractV2,
    trustManager,
    minerOwner,
    bidder,
    newBidder,
    lowestMinerId;

  before(async function () {
    // deploy all contracts
    const deployments = await deployAllContracts({ verbose: true });
    contracts = deployments.contracts;
    // Take a snapshot after deployment
    snapshotId = await ethers.provider.send("evm_snapshot", []);

    minersV2 = contracts.MinersV2.contract;
    geniusV2 = contracts.GeniusV2.contract;
    auctionsV2 = contracts.AuctionHouseV2.contract;
    editionContractV2 = contracts.Editions.contract;
    trustManager = contracts.TrustManager.contract;
    [minerOwner, bidder, newBidder] = await ethers.getSigners();
  });

  afterEach(async () => {
    // Revert to the snapshot
    await ethers.provider.send("evm_revert", [snapshotId]);
    snapshotId = await ethers.provider.send("evm_snapshot", []);
  });

  describe("offerMiner weight calculation revert and NFT burning", function () {

    describe("Scenario: 1. Miner owner cannot offer the miner up for auction if miner weight < 500", function () {

      beforeEach(async function () {
        try {
          const tx = await editionContractV2.connect(minerOwner)
            .freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(
            `freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`
          );
        }
        catch (err) {
          console.error("freeMint failed:", err);
        }
    
        // Get GENI tokens from faucet for both accounts
        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
    
        function randomInt(min, max) {
          return Math.floor(Math.random() * (max - min + 1)) + min;
        }
    
        lowestMinerId = null;
    
        // 1) Creating the lowest miner up front ---
        {
          const params = {
            token: geniusV2.address,
            amount: ethers.utils.parseUnits("1", 9), // 1 GENI
            beneficiary: ethers.constants.AddressZero,
            flags: 0,
            promiseDays: 1, // 1 day
            unused1: 0,
            coAccess: ethers.constants.AddressZero,
          };
          const meta = { owner: minerOwner.address, credit: 0 };
    
          // Dry-run to get the ID without sending
          lowestMinerId = await minersV2.connect(minerOwner)
            .callStatic.newGeniusMiner(params, meta, ethers.constants.HashZero);
    
          // Actual on-chain creation
          const tx0 = await minersV2.connect(minerOwner)
            .newGeniusMiner(params, meta, ethers.constants.HashZero);
          await tx0.wait();
    
          console.log(
            `Lowest miner created: ID=${lowestMinerId.toString()}, ` +
              `1 GENI, 1 day`
          );
        }
    
        // 2) Create the other 99 miners with random values ---
        for (let i = 0; i < 99; i++) {
          const geniAmount = randomInt(1, 4444);
          const promiseDays = randomInt(1, 4444);
    
          const params = {
            token: geniusV2.address,
            amount: ethers.utils.parseUnits(geniAmount.toString(), 9),
            beneficiary: ethers.constants.AddressZero,
            flags: 0,
            promiseDays,
            unused1: 0,
            coAccess: ethers.constants.AddressZero,
          };
          const meta = { owner: minerOwner.address, credit: 0 };
    
          // get the ID
          const minerId = await minersV2.connect(minerOwner)
            .callStatic.newGeniusMiner(params, meta, ethers.constants.HashZero);
    
          // send the tx
          const tx = await minersV2.connect(minerOwner)
            .newGeniusMiner(params, meta, ethers.constants.HashZero);
          await tx.wait();
    
          //////////////////////////////////////////////////////////////////
          // *** uncomment the log below to see all the miner details *** //
          //////////////////////////////////////////////////////////////////
          // console.log(
          //   `Miner #${i + 2} created: ID=${minerId.toString()}, ` +
          //   `${geniAmount} GENI, ${promiseDays} days`
          // );
        }
    
        console.log("All 100 miners created!");
        console.log("Lowest miner ID was:", lowestMinerId.toString());
    
        await addDays(10);
      });

      it("Should revert if the miner Weight is less than 500", async () => {
        await expect(
          auctionsV2.connect(minerOwner).offerMiner(
            lowestMinerId, // minerKey - using index 1
            0, // fetchPermit (0 since we don't need trustee permission)
            1 //Nft Id that was minted to the miner
          )
        ).to.be.revertedWith("ENotEnoughWeight()");
      });
    });

    describe("Scenrio: 2. If miner weight > 500 the miner can be auctioned and a GENFT will be burned", function () {

      beforeEach(async function () {
        try {
          const tx = await editionContractV2.connect(minerOwner)
            .freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(
            `freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`
          );
        }
        catch (err) {
          console.error("freeMint failed:", err);
        }
    
        // Get GENI tokens from faucet for both accounts
        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
    
        function randomInt(min, max) {
          return Math.floor(Math.random() * (max - min + 1)) + min;
        }
    
        lowestMinerId = null;
    
        // 1) Creating the lowest miner up front ---
        {
          const params = {
            token: geniusV2.address,
            amount: ethers.utils.parseUnits("1", 9), // 1 GENI
            beneficiary: ethers.constants.AddressZero,
            flags: 0,
            promiseDays: 1, // 1 day
            unused1: 0,
            coAccess: ethers.constants.AddressZero,
          };
          const meta = { owner: minerOwner.address, credit: 0 };
    
          // Dry-run to get the ID without sending
          lowestMinerId = await minersV2.connect(minerOwner)
            .callStatic.newGeniusMiner(params, meta, ethers.constants.HashZero);
    
          // Actual on-chain creation
          const tx0 = await minersV2.connect(minerOwner)
            .newGeniusMiner(params, meta, ethers.constants.HashZero);
          await tx0.wait();
    
          console.log(
            `Lowest miner created: ID=${lowestMinerId.toString()}, ` +
              `1 GENI, 1 day`
          );
        }
    
        // 2) Create the other 99 miners with random values ---
        for (let i = 0; i < 99; i++) {
          const geniAmount = randomInt(1, 4444);
          const promiseDays = randomInt(1, 4444);
    
          const params = {
            token: geniusV2.address,
            amount: ethers.utils.parseUnits(geniAmount.toString(), 9),
            beneficiary: ethers.constants.AddressZero,
            flags: 0,
            promiseDays,
            unused1: 0,
            coAccess: ethers.constants.AddressZero,
          };
          const meta = { owner: minerOwner.address, credit: 0 };
    
          // get the ID
          const minerId = await minersV2.connect(minerOwner)
            .callStatic.newGeniusMiner(params, meta, ethers.constants.HashZero);
    
          // send the tx
          const tx = await minersV2.connect(minerOwner)
            .newGeniusMiner(params, meta, ethers.constants.HashZero);
          await tx.wait();
    
          //////////////////////////////////////////////////////////////////
          // *** uncomment the log below to see all the miner details *** //
          //////////////////////////////////////////////////////////////////
          // console.log(
          //   `Miner #${i + 2} created: ID=${minerId.toString()}, ` +
          //   `${geniAmount} GENI, ${promiseDays} days`
          // );
        }
    
        console.log("All 100 miners created!");
        console.log("Lowest miner ID was:", lowestMinerId.toString());
    
        await addDays(10);
      });

      it("Should offer the miner for auction and pass with burning Genft", async () => {
        const randomMinerKey = Math.floor(Math.random() * 99) + 1;
  
        await expect(
          auctionsV2.connect(minerOwner).offerMiner(
            randomMinerKey, // random minerKey from created miners
            0, //fetch permit
            1 // GenftId
          )
        ).to.emit(editionContractV2, "TransferSingle");
      });
    });

    describe("Scenario: 3. If the miner owner doesn't own a GENFT the transaction must revert", function () {

      beforeEach(async function () {
        // Get GENI tokens from faucet for both accounts
        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
    
        function randomInt(min, max) {
          return Math.floor(Math.random() * (max - min + 1)) + min;
        }
    
        lowestMinerId = null;
    
        // 1) Creating the lowest miner up front ---
        {
          const params = {
            token: geniusV2.address,
            amount: ethers.utils.parseUnits("1", 9), // 1 GENI
            beneficiary: ethers.constants.AddressZero,
            flags: 0,
            promiseDays: 1, // 1 day
            unused1: 0,
            coAccess: ethers.constants.AddressZero,
          };
          const meta = { owner: minerOwner.address, credit: 0 };
    
          // Dry-run to get the ID without sending
          lowestMinerId = await minersV2.connect(minerOwner)
            .callStatic.newGeniusMiner(params, meta, ethers.constants.HashZero);
    
          // Actual on-chain creation
          const tx0 = await minersV2.connect(minerOwner)
            .newGeniusMiner(params, meta, ethers.constants.HashZero);
          await tx0.wait();
    
          console.log(
            `Lowest miner created: ID=${lowestMinerId.toString()}, ` +
              `1 GENI, 1 day`
          );
        }
    
        // 2) Create the other 99 miners with random values ---
        for (let i = 0; i < 99; i++) {
          const geniAmount = randomInt(1, 4444);
          const promiseDays = randomInt(1, 4444);
    
          const params = {
            token: geniusV2.address,
            amount: ethers.utils.parseUnits(geniAmount.toString(), 9),
            beneficiary: ethers.constants.AddressZero,
            flags: 0,
            promiseDays,
            unused1: 0,
            coAccess: ethers.constants.AddressZero,
          };
          const meta = { owner: minerOwner.address, credit: 0 };
    
          // get the ID
          const minerId = await minersV2.connect(minerOwner)
            .callStatic.newGeniusMiner(params, meta, ethers.constants.HashZero);
    
          // send the tx
          const tx = await minersV2.connect(minerOwner)
            .newGeniusMiner(params, meta, ethers.constants.HashZero);
          await tx.wait();
    
          //////////////////////////////////////////////////////////////////
          // *** uncomment the log below to see all the miner details *** //
          //////////////////////////////////////////////////////////////////
          // console.log(
          //   `Miner #${i + 2} created: ID=${minerId.toString()}, ` +
          //   `${geniAmount} GENI, ${promiseDays} days`
          // );
        }
    
        console.log("All 100 miners created!");
        console.log("Lowest miner ID was:", lowestMinerId.toString());
    
        await addDays(10);
      });

      it("should fail when there's no GENFT to burn", async () => {
        const randomMinerKey = Math.floor(Math.random() * 99) + 1;
  
        await expect(
          auctionsV2.connect(minerOwner).offerMiner(
            randomMinerKey, // random miner key from created miners
            0, //fetch permit
            33 // GenftId false value
          )
        ).to.be.reverted;
      });
    });
  });

  describe("newBid functionality to raise the highest bid by (1 + 1/PHI/1000)", function () {  
    ////////////////////////////////////////////////////////
    //                                                    //
    //        Johnathan's input is required here          //
    //                                                    //
    ////////////////////////////////////////////////////////
    // Giving all miners the same values for promiseDays and GENI because I think we need to predict the bid values
    // When I create random miners with random GENI values. I run into an "overflow revert at ERC1618 _batch function"
    // at Genius._batch (contracts/v2/contracts/ERC1618/ERC1618.sol:1327)

    describe("Scenario 1: Increases the user's _bid to meet the minimum bid if it's lower.", function () {

      beforeEach(async () => {
        try {
          const tx = await editionContractV2.connect(minerOwner).freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(`freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`);
        } 
        catch (err) {
          console.error('freeMint failed:', err);
        }
    
        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
        await geniusV2.connect(newBidder).mintFree();
    
        // Create the miners
        console.log("Creating 100 miners...");
    
        //creating 100 miners
        for (let i = 0; i < 100; i++) {
          const params = {
            token: geniusV2.address, // Using GENI token
            amount: ethers.utils.parseUnits("1000", 9), // 1000 GENI (9 decimals)
            beneficiary: ethers.constants.AddressZero,
            flags: 0,
            promiseDays: 100,
            unused1: 0,
            coAccess: ethers.constants.AddressZero,
          };
    
          const meta = {
            owner: minerOwner.address,
            credit: 0,
          };
    
          try {
            const tx = await minersV2
              .connect(minerOwner)
              .newGeniusMiner(params, meta, ethers.constants.HashZero);
            await tx.wait();
          } 
          catch (err) {
            console.error(`Failed to create miner ${i + 1}:`, err);
            break;
          }
        }
    
        console.log("Miners created successfuly!!");
    
        await addDays(10);
      });

      it("should increase the _bid to match minBid if the user inputs lesser bid", async () => {
        const tx = await auctionsV2.connect(minerOwner).offerMiner(
          3,  // minerKey at 3rd index.
          0,  //fetch permit
          1   // GenftId
        );
        await tx.wait();
  
        const auctionIndex = 1;
        const bid = BigInt(100) * BigInt(1e9);
  
        const firstBidTx = await auctionsV2.connect(bidder).firstBid(auctionIndex, bid);
        await firstBidTx.wait();
  
        const auction = await auctionsV2.auctionStorage(auctionIndex);
  
        const bidTx = await auctionsV2.connect(newBidder).newBid(auctionIndex, bid);
        const bidTxReciept = await bidTx.wait();
  
        const bidEvent = bidTxReciept.events.find(e => e.event === "AuctionBid");
  
        const bidFromEvent = BigInt(bidEvent.args.amount);
  
        assert(BigInt(bidFromEvent) > BigInt(auction.highestBid));
      });
    });

    describe("Scenario 2: Executes successfully if the user's _bid exceeds the minimum bid.", function () {
      
      beforeEach(async () => {
        try {
          const tx = await editionContractV2.connect(minerOwner).freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(`freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`);
        } 
        catch (err) {
          console.error('freeMint failed:', err);
        }
    
        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
        await geniusV2.connect(newBidder).mintFree();
    
        // Create the miners
        console.log("Creating 100 miners...");
    
        //creating 100 miners
        for (let i = 0; i < 100; i++) {
          const params = {
            token: geniusV2.address, // Using GENI token
            amount: ethers.utils.parseUnits("1000", 9), // 1000 GENI (9 decimals)
            beneficiary: ethers.constants.AddressZero,
            flags: 0,
            promiseDays: 100,
            unused1: 0,
            coAccess: ethers.constants.AddressZero,
          };
    
          const meta = {
            owner: minerOwner.address,
            credit: 0,
          };
    
          try {
            const tx = await minersV2
              .connect(minerOwner)
              .newGeniusMiner(params, meta, ethers.constants.HashZero);
            await tx.wait();
          } 
          catch (err) {
            console.error(`Failed to create miner ${i + 1}:`, err);
            break;
          }
        }
    
        console.log("Miners created successfuly!!");
    
        await addDays(10);
      });

      it("Should pass if the new bid raises the highest bid by at least (1 + 1/PHI/1000)", async () => {
        const tx = await auctionsV2.connect(minerOwner).offerMiner(
          1,  // minerKey at first index.
          0,  //fetch permit
          1   // GenftId
        );
        await tx.wait();
  
        const auctionIndex = 1;
        const bid = BigInt(100) * BigInt(1e9);
  
        const firstBidTx = await auctionsV2.connect(bidder).firstBid(auctionIndex, bid);
        await firstBidTx.wait();
  
        const minIncrease = (bid * 618n) / 1000000n; // 0.0618% = 618/1,000,000
  
        // Add small buffer (1 unit) to ensure it's slightly over
        const newBid = bid + minIncrease;
  
        const newBidTx = await auctionsV2.connect(newBidder).newBid(auctionIndex, newBid);
        await newBidTx.wait();
  
        const auction = await auctionsV2.auctionStorage(auctionIndex);
        console.log("Auction: ", BigInt(auction.highestBid));
  
        assert.equal(BigInt(newBid), BigInt(auction.highestBid));
      });
    })
  });

  describe("Auction Trustee Permit functionality", function () {

    let minerOwnerKeyParams;
    describe("Scenario 1: Revert if caller is not the miner owner: 'Auctions__Invalid_Miner_Owner'", function () {

      beforeEach(async () => {
        try {
          const tx = await editionContractV2.connect(minerOwner)
            .freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(
            `freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`
          );
        }
        catch (err) {
          console.error("freeMint failed:", err);
        }

        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
  
        const flags = new MinerFlags();
        flags.ruAccess   = true;   // turn on RU-access (bit 5)
        // flags.coAccess   = false;  // leave the co-access **share** flag off
        // flags.autoTrust  = false;  // (EOAs can’t auto-accept)
        const encodedFlag = flags.encodeFlags();
    
        console.log("Creating 100 miners...");
    
        //creating 100 miners
        for (let i = 0; i < 100; i++) {
          const params = {
            token: geniusV2.address, // Using GENI token
            amount: ethers.utils.parseUnits("1000", 9), // 1000 GENI (9 decimals)
            beneficiary: ethers.constants.AddressZero,
            flags: encodedFlag, // ruAccess 
            promiseDays: 100,
            unused1: 0,
            coAccess: bidder.address, // EOA trustee
          };
    
          const meta = {
            owner: minerOwner.address,
            credit: 0,
          };
    
          try {
            const tx = await minersV2
              .connect(minerOwner)
              .newGeniusMiner(params, meta, ethers.constants.HashZero);
            await tx.wait();
          } 
          catch (err) {
            console.error(`Failed to create miner ${i + 1}:`, err);
            break;
          }
        }
    
        console.log("Miners created successfuly!!");
    
        await addDays(10);

        minerOwnerKeyParams = {
          owner: minerOwner.address,
          key: 0,
          reserved: 0
        }
      });

      it("Should revert if someone other than minerOwner calls requestPermit", async () => {
        const trusteeAcceptanceTx = await trustManager.connect(bidder).acceptAssignment(minerOwnerKeyParams);
        await trusteeAcceptanceTx.wait();

        await expect(             // False msg.sender
          auctionsV2.connect(newBidder).requestPermit(0)
        ).to.be.revertedWith("Auctions__Invalid_Miner_Owner()");
      });
    });

    describe("Scenario 2: when miner's owner calls requestPermit function it must emit an event", function () {

      beforeEach(async () => {
        try {
          const tx = await editionContractV2.connect(minerOwner)
            .freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(
            `freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`
          );
        }
        catch (err) {
          console.error("freeMint failed:", err);
        }

        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
  
        const flags = new MinerFlags();
        flags.ruAccess   = true;   // turn on RU-access (bit 5)
        // flags.coAccess   = false;  // leave the co-access **share** flag off
        // flags.autoTrust  = false;  // (EOAs can’t auto-accept)
        const encodedFlag = flags.encodeFlags();
    
        console.log("Creating 100 miners...");
    
        //creating 100 miners
        for (let i = 0; i < 100; i++) {
          const params = {
            token: geniusV2.address, // Using GENI token
            amount: ethers.utils.parseUnits("1000", 9), // 1000 GENI (9 decimals)
            beneficiary: ethers.constants.AddressZero,
            flags: encodedFlag, // ruAccess 
            promiseDays: 100,
            unused1: 0,
            coAccess: bidder.address, // EOA trustee
          };
    
          const meta = {
            owner: minerOwner.address,
            credit: 0,
          };
    
          try {
            const tx = await minersV2
              .connect(minerOwner)
              .newGeniusMiner(params, meta, ethers.constants.HashZero);
            await tx.wait();
          } 
          catch (err) {
            console.error(`Failed to create miner ${i + 1}:`, err);
            break;
          }
        }
    
        console.log("Miners created successfuly!!");
    
        await addDays(10);

        minerOwnerKeyParams = {
          owner: minerOwner.address,
          key: 0,
          reserved: 0
        }
      });

      it("Should emit AuctionPermitRequested on requestPermit function call", async () => {
        const trusteeAcceptanceTx = await trustManager.connect(bidder).acceptAssignment(minerOwnerKeyParams);
        await trusteeAcceptanceTx.wait();

        await expect(
          await auctionsV2.connect(minerOwner).requestPermit(0)
        ).to.emit(auctionsV2, "AuctionPermitRequested");
      });
    });

    describe("Scenario 3: The call to offerMiner should revert if a permit is not created and trustee exists", function () {

      beforeEach(async () => {
        try {
          const tx = await editionContractV2.connect(minerOwner)
            .freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(
            `freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`
          );
        }
        catch (err) {
          console.error("freeMint failed:", err);
        }

        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
  
        const flags = new MinerFlags();
        flags.ruAccess   = true;   // turn on RU-access (bit 5)
        // flags.coAccess   = false;  // leave the co-access **share** flag off
        // flags.autoTrust  = false;  // (EOAs can’t auto-accept)
        const encodedFlag = flags.encodeFlags();
    
        console.log("Creating 100 miners...");
    
        //creating 100 miners
        for (let i = 0; i < 100; i++) {
          const params = {
            token: geniusV2.address, // Using GENI token
            amount: ethers.utils.parseUnits("1000", 9), // 1000 GENI (9 decimals)
            beneficiary: ethers.constants.AddressZero,
            flags: encodedFlag, // ruAccess 
            promiseDays: 100,
            unused1: 0,
            coAccess: bidder.address, // EOA trustee
          };
    
          const meta = {
            owner: minerOwner.address,
            credit: 0,
          };
    
          try {
            const tx = await minersV2
              .connect(minerOwner)
              .newGeniusMiner(params, meta, ethers.constants.HashZero);
            await tx.wait();
          } 
          catch (err) {
            console.error(`Failed to create miner ${i + 1}:`, err);
            break;
          }
        }
    
        console.log("Miners created successfuly!!");
    
        await addDays(10);

        minerOwnerKeyParams = {
          owner: minerOwner.address,
          key: 0,
          reserved: 0
        }
      });

      it("Should revert if minerOwner calls offerMiner before permit is created", async () => {
        const trusteeAcceptanceTx = await trustManager.connect(bidder).acceptAssignment(minerOwnerKeyParams);
        await trusteeAcceptanceTx.wait();

        await expect(
          auctionsV2.connect(minerOwner).offerMiner(0, 1, nftId)
        ).to.be.revertedWith("EMinerNotPermitted()");
      });
    });

    describe("Scenario 4: call to offerMiner must revert of the minerOwner calls it after permit expiration", function () {

      beforeEach(async () => {
        try {
          const tx = await editionContractV2.connect(minerOwner)
            .freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(
            `freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`
          );
        }
        catch (err) {
          console.error("freeMint failed:", err);
        }

        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
  
        const flags = new MinerFlags();
        flags.ruAccess   = true;   // turn on RU-access (bit 5)
        // flags.coAccess   = false;  // leave the co-access **share** flag off
        // flags.autoTrust  = false;  // (EOAs can’t auto-accept)
        const encodedFlag = flags.encodeFlags();
    
        console.log("Creating 100 miners...");
    
        //creating 100 miners
        for (let i = 0; i < 100; i++) {
          const params = {
            token: geniusV2.address, // Using GENI token
            amount: ethers.utils.parseUnits("1000", 9), // 1000 GENI (9 decimals)
            beneficiary: ethers.constants.AddressZero,
            flags: encodedFlag, // ruAccess 
            promiseDays: 100,
            unused1: 0,
            coAccess: bidder.address, // EOA trustee
          };
    
          const meta = {
            owner: minerOwner.address,
            credit: 0,
          };
    
          try {
            const tx = await minersV2
              .connect(minerOwner)
              .newGeniusMiner(params, meta, ethers.constants.HashZero);
            await tx.wait();
          } 
          catch (err) {
            console.error(`Failed to create miner ${i + 1}:`, err);
            break;
          }
        }
    
        console.log("Miners created successfuly!!");
    
        await addDays(10);

        minerOwnerKeyParams = {
          owner: minerOwner.address,
          key: 0,
          reserved: 0
        }
      });

      it("Should revert if minerOwner calls offerMiner after the permit has expired", async () => {
        const trusteeAcceptanceTx = await trustManager.connect(bidder).acceptAssignment(minerOwnerKeyParams);
        await trusteeAcceptanceTx.wait();

        const requestPermitTx = await auctionsV2.connect(minerOwner).requestPermit(0);
        await requestPermitTx.wait();

        const createPermitTx = await auctionsV2.connect(bidder).createPermit(minerOwnerKeyParams);
        await createPermitTx.wait();

        await addDays(2);

        await expect(
          auctionsV2.connect(minerOwner).offerMiner(0, 1, nftId)
        ).to.be.revertedWith("EMinerNotPermitted()");
      });
    });

    describe("Scenario 5: Call to offerMiner must be successful if all the truatee permit requirements are met ", function () {

      beforeEach(async () => {
        try {
          const tx = await editionContractV2.connect(minerOwner)
            .freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(
            `freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`
          );
        }
        catch (err) {
          console.error("freeMint failed:", err);
        }

        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
  
        const flags = new MinerFlags();
        flags.ruAccess   = true;   // turn on RU-access (bit 5)
        // flags.coAccess   = false;  // leave the co-access **share** flag off
        // flags.autoTrust  = false;  // (EOAs can’t auto-accept)
        const encodedFlag = flags.encodeFlags();
    
        console.log("Creating 100 miners...");
    
        //creating 100 miners
        for (let i = 0; i < 100; i++) {
          const params = {
            token: geniusV2.address, // Using GENI token
            amount: ethers.utils.parseUnits("1000", 9), // 1000 GENI (9 decimals)
            beneficiary: ethers.constants.AddressZero,
            flags: encodedFlag, // ruAccess 
            promiseDays: 100,
            unused1: 0,
            coAccess: bidder.address, // EOA trustee
          };
    
          const meta = {
            owner: minerOwner.address,
            credit: 0,
          };
    
          try {
            const tx = await minersV2
              .connect(minerOwner)
              .newGeniusMiner(params, meta, ethers.constants.HashZero);
            await tx.wait();
          } 
          catch (err) {
            console.error(`Failed to create miner ${i + 1}:`, err);
            break;
          }
        }
    
        console.log("Miners created successfuly!!");
    
        await addDays(10);

        minerOwnerKeyParams = {
          owner: minerOwner.address,
          key: 0,
          reserved: 0
        }
      });

      it("Should Auction the miner if a permit is created and offerMiner is called within 24h of permit creation", async () => {
        const trusteeAcceptanceTx = await trustManager.connect(bidder).acceptAssignment(minerOwnerKeyParams);
        await trusteeAcceptanceTx.wait();

        const requestPermitTx = await auctionsV2.connect(minerOwner).requestPermit(0);
        await requestPermitTx.wait();

        const createPermitTx = await auctionsV2.connect(bidder).createPermit(minerOwnerKeyParams);
        await createPermitTx.wait();

        await expect(
          auctionsV2.connect(minerOwner).offerMiner(0, 1, nftId)
        ).to.emit(auctionsV2, "MinerAuctionOffered");
      });
    });

    describe("Scenario 6: trustee can rescind the permit anytime they want before miner owner can auction", function () {

      beforeEach(async () => {
        try {
          const tx = await editionContractV2.connect(minerOwner)
            .freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(
            `freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`
          );
        }
        catch (err) {
          console.error("freeMint failed:", err);
        }

        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
  
        const flags = new MinerFlags();
        flags.ruAccess   = true;   // turn on RU-access (bit 5)
        // flags.coAccess   = false;  // leave the co-access **share** flag off
        // flags.autoTrust  = false;  // (EOAs can’t auto-accept)
        const encodedFlag = flags.encodeFlags();
    
        console.log("Creating 100 miners...");
    
        //creating 100 miners
        for (let i = 0; i < 100; i++) {
          const params = {
            token: geniusV2.address, // Using GENI token
            amount: ethers.utils.parseUnits("1000", 9), // 1000 GENI (9 decimals)
            beneficiary: ethers.constants.AddressZero,
            flags: encodedFlag, // ruAccess 
            promiseDays: 100,
            unused1: 0,
            coAccess: bidder.address, // EOA trustee
          };
    
          const meta = {
            owner: minerOwner.address,
            credit: 0,
          };
    
          try {
            const tx = await minersV2
              .connect(minerOwner)
              .newGeniusMiner(params, meta, ethers.constants.HashZero);
            await tx.wait();
          } 
          catch (err) {
            console.error(`Failed to create miner ${i + 1}:`, err);
            break;
          }
        }
    
        console.log("Miners created successfuly!!");
    
        await addDays(10);

        minerOwnerKeyParams = {
          owner: minerOwner.address,
          key: 0,
          reserved: 0
        }
      });

      it("Should revert the call to offerMiner after the trustee rescinds the permit", async () => {
        const trusteeAcceptanceTx = await trustManager.connect(bidder).acceptAssignment(minerOwnerKeyParams);
        await trusteeAcceptanceTx.wait();

        const requestPermitTx = await auctionsV2.connect(minerOwner).requestPermit(0);
        await requestPermitTx.wait();

        const createPermitTx = await auctionsV2.connect(bidder).createPermit(minerOwnerKeyParams);
        await createPermitTx.wait();

        const rescindTx = await auctionsV2.connect(bidder).rescindPermit(minerOwnerKeyParams);
        await rescindTx.wait();

        await expect(
          auctionsV2.connect(minerOwner).offerMiner(0, 1, nftId)
        ).to.be.revertedWith("EMinerNotPermitted()");
      });
    });
  });
});
