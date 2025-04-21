// yarn hardhat test --grep "offerMiner" contracts/v2/test/auctions/auctions-offerMiner.spec.js

const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const {deployAllContracts} = require('../../utils/deployment');
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");

describe("Auction", function () {

  let contracts = {};
  let snapshotId;
  let nftId = 1;
  before(async function () {
    // deploy all contracts
    const deployments = await deployAllContracts({verbose: true});
    contracts = deployments.contracts;
    // Take a snapshot after deployment
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  afterEach(async () => {
    // Revert to the snapshot
    await ethers.provider.send('evm_revert', [snapshotId]);
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });
  
  describe("offerMiner tests", function () {
    it("Should revert if the miner Weight is less than 500", async () => {
        const minersV2 = contracts.MinersV2.contract;
        const geniusV2 = contracts.GeniusV2.contract;
        const auctionsV2 = contracts.AuctionHouseV2.contract;
        const editionContractV2 = contracts.Editions.contract;
    
        const [minerOwner, bidder] = await ethers.getSigners();
    
        try {
          const tx = await editionContractV2.connect(minerOwner).freeMint(minerOwner.address, nftId, 3);
          await tx.wait();
          console.log(`freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`);
        } 
        catch (err) {
          console.error('freeMint failed:', err);
        }
    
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

        await addDays(10);
    
        await expect(auctionsV2.connect(minerOwner).offerMiner(
          0,  // minerKey - using index 1
          0,  // fetchPermit (0 since we don't need trustee permission)
          1   //Nft Id that was minted to the miner
        )).to.be.revertedWith("ENotEnoughWeight()");
      });    

    it("Should create 100 miners and pass with burning Genft", async () => {
      const minersV2 = contracts.MinersV2.contract;
      const geniusV2 = contracts.GeniusV2.contract;
      const auctionsV2 = contracts.AuctionHouseV2.contract;
      const editionContractV2 = contracts.Editions.contract;
  
      const [minerOwner, bidder] = await ethers.getSigners();
  
      try {
        const tx = await editionContractV2.connect(minerOwner).freeMint(minerOwner.address, nftId, 3);
        await tx.wait();
        console.log(`freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`);
      } 
      catch (err) {
        console.error('freeMint failed:', err);
      }
  
      // Get GENI tokens from faucet for both accounts
      await geniusV2.connect(minerOwner).mintFree();
      await geniusV2.connect(bidder).mintFree();
      
      console.log("Creating 100 miners...");

      //creating 100 miners
      for (let i = 0; i < 100; i++) {
        const params = {
          token: geniusV2.address,  // Using GENI token
          amount: ethers.utils.parseUnits("1000", 9),  // 1000 GENI (9 decimals)
          beneficiary: ethers.constants.AddressZero,
          flags: 0,
          promiseDays: 100,
          unused1: 0,
          coAccess: ethers.constants.AddressZero
        };
      
        const meta = {
          owner: minerOwner.address,
          credit: 0
        };
      
        try {
          const tx = await minersV2.connect(minerOwner).newGeniusMiner(
            params,
            meta,
            ethers.constants.HashZero
          );
          await tx.wait();
        } 
        catch (err) {
          console.error(`Failed to create miner ${i + 1}:`, err);
          break;
        }
      }
      
      console.log("Miners created successfuly!!");
      
      await addDays(10);
  
      await expect(auctionsV2.connect(minerOwner).offerMiner(
        0,  // minerKey at first index.
        0,  //fetch permit
        1   // GenftId
      )).to.emit(editionContractV2, "TransferSingle");
        
    });

    it("should fail when there's no GENFT to burn", async () => {
      const minersV2 = contracts.MinersV2.contract;
      const geniusV2 = contracts.GeniusV2.contract;
      const auctionsV2 = contracts.AuctionHouseV2.contract;

      const [minerOwner] = await ethers.getSigners();
      await geniusV2.connect(minerOwner).mintFree();

      console.log("Creating 100 miners...");
      //creating 100 miners
      for (let i = 0; i < 100; i++) {
        const params = {
          token: geniusV2.address,  // Using GENI token
          amount: ethers.utils.parseUnits("1000", 9),  // 1000 GENI (9 decimals)
          beneficiary: ethers.constants.AddressZero,
          flags: 0,
          promiseDays: 100,
          unused1: 0,
          coAccess: ethers.constants.AddressZero
        };
      
        const meta = {
          owner: minerOwner.address,
          credit: 0
        };
      
        try {
          const tx = await minersV2.connect(minerOwner).newGeniusMiner(
            params,
            meta,
            ethers.constants.HashZero
          );
          await tx.wait();
        } 
        catch (err) {
          console.error(`Failed to create miner ${i + 1}:`, err);
          break;
        }
      }
      
      console.log("Miners created successfuly!!");
  
      await addDays(10);

      await expect(auctionsV2.connect(minerOwner).offerMiner(
        0,  // minerKey at first index.
        0,  //fetch permit
        1   // GenftId false value
      )).to.be.reverted;
    });
  });

  describe("newBid tests", function () {  
    it("should increase the _bid to match minBid if the user inputs lesser bid", async () => {
      const minersV2 = contracts.MinersV2.contract;
      const geniusV2 = contracts.GeniusV2.contract;
      const auctionsV2 = contracts.AuctionHouseV2.contract;
      const editionContractV2 = contracts.Editions.contract;
  
      const [minerOwner, bidder, newBidder] = await ethers.getSigners();
  
      try {
        const tx = await editionContractV2.connect(minerOwner).freeMint(minerOwner.address, nftId, 3);
        await tx.wait();
        console.log(`freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`);
      } 
      catch (err) {
        console.error('freeMint failed:', err);
      }
  
      // Get GENI tokens from faucet all both accounts
      await geniusV2.connect(minerOwner).mintFree();
      await geniusV2.connect(bidder).mintFree();
      await geniusV2.connect(newBidder).mintFree();
      
      console.log("Creating 100 miners...");

      //creating 100 miners
      for (let i = 0; i < 100; i++) {
        const params = {
          token: geniusV2.address,  // Using GENI token
          amount: ethers.utils.parseUnits("1000", 9),  // 1000 GENI (9 decimals)
          beneficiary: ethers.constants.AddressZero,
          flags: 0,
          promiseDays: 100,
          unused1: 0,
          coAccess: ethers.constants.AddressZero
        };
      
        const meta = {
          owner: minerOwner.address,
          credit: 0
        };
      
        try {
          const tx = await minersV2.connect(minerOwner).newGeniusMiner(
            params,
            meta,
            ethers.constants.HashZero
          );
          await tx.wait();
        } 
        catch (err) {
          console.error(`Failed to create miner ${i + 1}:`, err);
          break;
        }
      }
      
      console.log("Miners created successfuly!!");
  
      await addDays(10);
  
      const tx = await auctionsV2.connect(minerOwner).offerMiner(
        0,  // minerKey at first index.
        0,  //fetch permit
        1   // GenftId
      );
      await tx.wait();

      const auctionIndex = 1;
      const bid = BigInt(100) * BigInt(1e9);

      const firstBidTx = await auctionsV2.connect(bidder).firstBid(auctionIndex, bid);
      await firstBidTx.wait();

      const auction = await auctionsV2.auctionStorage(auctionIndex);
      console.log("Auction: ", BigInt(auction.highestBid));

      const bidTx = await auctionsV2.connect(newBidder).newBid(auctionIndex, auction.highestBid);
      const bidTxReciept = await bidTx.wait();

      const bidEvent = bidTxReciept.events.find(e => e.event === "AuctionBid");

      const bidFromEvent = BigInt(bidEvent.args.amount);

      assert(bidFromEvent > BigInt(auction.highestBid));
    });

    it("Should pass if the new bid is increasing the highest bid by 0.0618%", async () => {
      const minersV2 = contracts.MinersV2.contract;
      const geniusV2 = contracts.GeniusV2.contract;
      const auctionsV2 = contracts.AuctionHouseV2.contract;
      const editionContractV2 = contracts.Editions.contract;
  
      const [minerOwner, bidder, newBidder] = await ethers.getSigners();
  
      try {
        const tx = await editionContractV2.connect(minerOwner).freeMint(minerOwner.address, nftId, 3);
        await tx.wait();
        console.log(`freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`);
      } 
      catch (err) {
        console.error('freeMint failed:', err);
      }
  
      // Get GENI tokens from faucet all both accounts
      await geniusV2.connect(minerOwner).mintFree();
      await geniusV2.connect(bidder).mintFree();
      await geniusV2.connect(newBidder).mintFree();
      
      console.log("Creating 100 miners...");

      //creating 100 miners
      for (let i = 0; i < 100; i++) {
        const params = {
          token: geniusV2.address,  // Using GENI token
          amount: ethers.utils.parseUnits("1000", 9),  // 1000 GENI (9 decimals)
          beneficiary: ethers.constants.AddressZero,
          flags: 0,
          promiseDays: 100,
          unused1: 0,
          coAccess: ethers.constants.AddressZero
        };
      
        const meta = {
          owner: minerOwner.address,
          credit: 0
        };
      
        try {
          const tx = await minersV2.connect(minerOwner).newGeniusMiner(
            params,
            meta,
            ethers.constants.HashZero
          );
          await tx.wait();
        } 
        catch (err) {
          console.error(`Failed to create miner ${i + 1}:`, err);
          break;
        }
      }
      
      console.log("Miners created successfuly!!");
  
      await addDays(10);
  
      const tx = await auctionsV2.connect(minerOwner).offerMiner(
        0,  // minerKey at first index.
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
      const newBid = bid + minIncrease + 1n;

      const newBidTx = await auctionsV2.connect(newBidder).newBid(auctionIndex, newBid);
      await newBidTx.wait();

      const auction = await auctionsV2.auctionStorage(auctionIndex);
      console.log("Auction: ", BigInt(auction.highestBid));

      assert.equal(BigInt(newBid), BigInt(auction.highestBid));
    });
  });
});
