// yarn hardhat test --grep "offerMiner" contracts/v2/test/auctions/auctions-offerMiner.spec.js

const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");

describe("Auction", function () {
  let contracts = {};
  let snapshotId;
  let nftId = 1;
  let minersV2,
    geniusV2,
    calendarV2,
    auctionsV2,
    editionContractV2,
    minerOwner,
    bidder,
    newBidder,
    latestBidder,
    lowestMinerId;

  before(async function () {
    // deploy all contracts
    const deployments = await deployAllContracts({ verbose: true });
    contracts = deployments.contracts;
    // Take a snapshot after deployment
    snapshotId = await ethers.provider.send("evm_snapshot", []);

    minersV2 = contracts.MinersV2.contract;
    calendarV2 = contracts.CalendarV2.contract;
    geniusV2 = contracts.GeniusV2.contract;
    auctionsV2 = contracts.AuctionHouseV2.contract;
    editionContractV2 = contracts.Editions.contract;
    [minerOwner, bidder, newBidder, latestBidder] = await ethers.getSigners();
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

  describe("earlyLiquidity feature for Auctions", function () {

    let bid, newBid, auctionIndex;
    const PHI_NPOW_1 = BigInt(618033988749894848204586834);
    const PHI_NPOW_2 = BigInt(381966011250105151795413165);
    const PHI_NPOW_4 = BigInt(145898033750315455386239496);
    const PHI_PRECISION = BigInt(10 ** 27);
    const EXILED_ACCOUNT = "0x11ed000000000000000000000000000000000000";

    beforeEach(async function () {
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
      await geniusV2.connect(latestBidder).mintFree();
  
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

      const tx = await auctionsV2.connect(minerOwner).offerMiner(
        1,  // minerKey at first index.
        0,  //fetch permit
        1   // GenftId
      );
      await tx.wait();

      auctionIndex = 1;
      bid = BigInt(100) * BigInt(1e9);

      const firstBidTx = await auctionsV2.connect(bidder).firstBid(auctionIndex, bid);
      await firstBidTx.wait();

      const minIncrease = (bid * 618n) / 1000000n; // 0.0618% = 618/1,000,000

      // Add small buffer (1 unit) to ensure it's slightly over
      newBid = bid + minIncrease;

      const newBidTx = await auctionsV2.connect(newBidder).newBid(auctionIndex, newBid);
      await newBidTx.wait();

      // const auction = await auctionsV2.auctionStorage(auctionIndex);
      // console.log("Auction: ", auction);
    });

    describe("Caller must be the owner of the Auction", function () {
      it("Should revert if someone other than auction owner calls this function", async () => {
        await expect (auctionsV2.connect(bidder).earlyLiquidity(1, nftId)).to.be.revertedWith("EUnauthorized()");
        // await ethers.provider.send("evm_revert", [snapshotId]);
      });
    });

    describe("If owner has already claimed the call to earlyLiquidity must revert", function () {
      it("Should revert if owner has already claimed", async () => {
        const tx = await auctionsV2.connect(minerOwner).earlyLiquidity(1, nftId);
        await tx.wait();

        await expect(auctionsV2.connect(minerOwner).earlyLiquidity(1, nftId)).to.be.revertedWith("Auctions__OwnerAlreadyClaimed()");
      });
    });

    describe("The call to claimEarly should burn a genft", function () {
      it("Should burn a genft on call to earlyLiquidity", async () => {
        await expect (auctionsV2.connect(minerOwner).earlyLiquidity(1, nftId)).to.emit(editionContractV2, "TransferSingle");
      });
    });

    describe("earlyCollectedBid gets set to auction.highestBid", function () {
      it("should set earlyCollectBid to auction.highestBid", async function () {
        const auctionBefore = await auctionsV2.auctionStorage(1);
        const expectedBid = auctionBefore.highestBid;
    
        await auctionsV2.connect(minerOwner).earlyLiquidity(1, nftId);

        const auctionAfter = await auctionsV2.auctionStorage(1);
        const minerKey = auctionAfter.minerKey;

        const storedBid = await auctionsV2.earlyCollectBid(
          minerOwner.address, 
          minerKey
        );
        
        assert.equal(
          storedBid.toString(),
          expectedBid.toString(),
          "earlyCollectBid not set correctly"
        );
      });
    });

    describe("auction.unused must be updated correctly to reflect claimedAmount", function () {
      it("Should update auction.earlyCollect correctly", async () => {
        const tx = await auctionsV2.connect(minerOwner).earlyLiquidity(1, nftId);
        await tx.wait();

        const auction = await auctionsV2.auctionStorage(1);
        const unused = auction.earlyCollect;

        assert.equal((unused & 1), 1);
      });
    });

    describe("Accounting and transfer logic in earlyLiquidity", function () {
      it("Should create correct journal entries and transfer events", async () => {
        // Get initial state
        const initialOwnerBalance = await geniusV2.balanceOf(minerOwner.address);
        const initialSupply = await geniusV2.supply();
        const initialAuction = await auctionsV2.auctionStorage(1);
        const treasuryAddress = await geniusV2.treasury();
        const revenueStorageBefore = await calendarV2.today();
        const revenueBefore = revenueStorageBefore.revenue;

        // Execute earlyLiquidity
        const txResponse = await auctionsV2.connect(minerOwner).earlyLiquidity(1, nftId);
        const txReceipt = await txResponse.wait();

        // Verify EarlyLiquidityClaimed event
        const claimEvent = txReceipt.events.find(e => e.event === "EarlyCollect");
        expect(claimEvent).to.exist;

        // Verify auction state
        const auction = await auctionsV2.auctionStorage(1);
        const highestBid = auction.highestBid;
        const dist = await auctionsV2._ownerCappedDistGenius(highestBid); // Make this public in the contract
        const expectedClaimedAmount = dist.owner;

        // Verify earlyCollect slot was updated
        const earlyCollect = auction.earlyCollect;
        assert.equal(earlyCollect, 1);

        // Verify transfer event
        const transferEvents = txReceipt.events.filter(e => 
          e.address === geniusV2.address && 
          e.topics[0] === "0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef"
        );
        expect(transferEvents.length).to.equal(3);

        let totalToOwner = ethers.BigNumber.from(0);

        transferEvents.forEach(event => {
          const toAddress = ethers.utils.getAddress(event.topics[2].slice(26));
          if (toAddress === minerOwner.address) {
              totalToOwner = totalToOwner.add(ethers.BigNumber.from(event.data));
          }
        });

        // Calculate total distributed amount (owner + treasury)
        const totalDistributed = dist.owner.add(dist.treasury);
        const netExileChange = dist.revenue.sub(totalDistributed);

        // Verify supply changes
        const finalSupply = await geniusV2.supply();
        const revenueStorageAfter = await calendarV2.today();
        const revenueAfter = revenueStorageAfter.revenue;

        expect(finalSupply.exiled).to.equal(
            initialSupply.exiled.add(netExileChange)  // Initial + net change
        );

        expect(finalSupply.normal).to.equal(
            initialSupply.normal.add(totalDistributed).sub(dist.revenue)
        );

        expect(finalSupply.mining).to.equal(
            initialSupply.mining
        );

        // Verify highest bid remains unchanged
        expect(auction.highestBid).to.equal(initialAuction.highestBid);
        expect(auction.highestBidder).to.equal(initialAuction.highestBidder);
        expect(auction.endingOn).to.equal(initialAuction.endingOn);

        assert(revenueAfter.toString() > revenueBefore.toString());
      });
    });

    describe("transfer function operations after early claims", function () {
      it("Owner should get remaining share during transfer after early claim", async () => {
        const treasuryAddress = await geniusV2.treasury();
      
        // Get initial state
        const initialOwnerBalance = await geniusV2.balanceOf(minerOwner.address);
        const initialSupply = await geniusV2.supply();
        
        // Step 1: Early claim
        const earlyClaimTx = await auctionsV2.connect(minerOwner).earlyLiquidity(1, nftId);
        await earlyClaimTx.wait();
    
        // Get stored early distribution
        const auctionBefore = await auctionsV2.auctionStorage(1);
        const minerKey = auctionBefore.minerKey;
        const earlyDist = await auctionsV2.earlyCollectBid(minerOwner.address, minerKey);
        
        // Get auction state after early claim
        const auctionAfter = await auctionsV2.auctionStorage(1);
        const earlyBid = auctionAfter.highestBid;
    
        // Increase bid
        const newBid = earlyBid.mul(2);
        const bidAfterEarlyClaim = await auctionsV2.connect(latestBidder).newBid(1, newBid);
        await bidAfterEarlyClaim.wait();
    
        // Record pre-transfer state
        const preTransferOwnerBalance = await geniusV2.balanceOf(minerOwner.address);
        const preTransferTreasuryBalance = await geniusV2.balanceOf(treasuryAddress);
        const preTransferRevenue = (await calendarV2.today()).revenue;
        const preTransferSupply = await geniusV2.supply();
    
        // Advance time
        await ethers.provider.send("evm_increaseTime", [auctionAfter.endingOn + 1]);
        await ethers.provider.send("evm_mine", []);
    
        // Execute transfer (without treasury parameter)
        const transferTx = await auctionsV2.connect(minerOwner).transfer(
          1, 
          false, 
          ethers.constants.AddressZero, 
          ethers.constants.AddressZero,
          false
        );
        await transferTx.wait();
    
        // Calculate balance changes
        const postTransferOwnerBalance = await geniusV2.balanceOf(minerOwner.address);
        const ownerBalanceChange = postTransferOwnerBalance.sub(preTransferOwnerBalance);
        
        const postTransferTreasuryBalance = await geniusV2.balanceOf(treasuryAddress);
        const treasuryChange = postTransferTreasuryBalance.sub(preTransferTreasuryBalance);
        
        const postTransferRevenue = (await calendarV2.today()).revenue;
        const revenueChange = postTransferRevenue.sub(preTransferRevenue);
        
        const postTransferSupply = await geniusV2.supply();
    
        // Get final distribution
        const finalDist = await auctionsV2._ownerCappedDistGenius(newBid);
    
        // Calculate expected changes
        const expectedOwnerChange = finalDist.owner.sub(earlyDist.ownerAmount);
        const expectedTreasuryChange = finalDist.treasury.sub(earlyDist.treasuryAmount);
        const expectedRevenueChange = finalDist.revenue.sub(earlyDist.revenueAmount);
    
        // Calculate expected supply changes
        const netExileChange = expectedRevenueChange.sub(expectedOwnerChange.add(expectedTreasuryChange));
        const expectedExiled = preTransferSupply.exiled.add(netExileChange);
        const expectedNormal = preTransferSupply.normal
          .add(expectedOwnerChange)
          .add(expectedTreasuryChange)
          .sub(expectedRevenueChange);
    
        // Assert balance changes
        expect(ownerBalanceChange).to.be.closeTo(expectedOwnerChange, 1);
        expect(treasuryChange).to.be.closeTo(expectedTreasuryChange, 1);
        expect(revenueChange).to.be.closeTo(expectedRevenueChange, 1);
        
        // Assert supply changes
        expect(postTransferSupply.exiled).to.be.closeTo(expectedExiled, 1);
        expect(postTransferSupply.normal).to.be.closeTo(expectedNormal, 1);
      });
    });
  });
});
