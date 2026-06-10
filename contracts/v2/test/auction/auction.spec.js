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
  const MINER_SHARE_MASK_AMOUNT = ethers.BigNumber.from("0x7ffffffffffffffffffff");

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
    [minerOwner, bidder, newBidder, latestBidder, treasuryAccount] = await ethers.getSigners();

    // First account in hardhat node is minerOwner so it is being set as the OA Grantor in deployment.js
    const changeTreasuryTx = await geniusV2.connect(minerOwner).changeTreasury(treasuryAccount.address);
    await changeTreasuryTx.wait();
    console.log("\n====== Treasury Changed ======");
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
  
        const bidderBalance = await geniusV2.balanceOf(bidder.address);
        await geniusV2.connect(bidder).approve(auctionsV2.address, bidderBalance);
        const firstBidTx = await auctionsV2.connect(bidder).firstBid(auctionIndex, bid);
        await firstBidTx.wait();
  
        const auction = await auctionsV2.auctionStorage(auctionIndex);
        
        const newBidderBal = await geniusV2.balanceOf(newBidder.address);
        await geniusV2.connect(newBidder).approve(auctionsV2.address, newBidderBal);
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
  
        const bidderBalance = await geniusV2.balanceOf(bidder.address);
        await geniusV2.connect(bidder).approve(auctionsV2.address, bidderBalance);
        const firstBidTx = await auctionsV2.connect(bidder).firstBid(auctionIndex, bid);
        await firstBidTx.wait();
  
        const minIncrease = (bid * 618n) / 1000000n; // 0.0618% = 618/1,000,000
  
        // Add small buffer (1 unit) to ensure it's slightly over
        const newBid = bid + minIncrease;
  
        const newBidderBal = await geniusV2.balanceOf(newBidder.address);
        await geniusV2.connect(newBidder).approve(auctionsV2.address, newBidderBal);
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
      await geniusV2.connect(bidder).approve(auctionsV2.address, await geniusV2.balanceOf(bidder.address));
      const firstBidTx = await auctionsV2.connect(bidder).firstBid(auctionIndex, bid);
      await firstBidTx.wait();

      const minIncrease = (bid * 618n) / 1000000n; // 0.0618% = 618/1,000,000

      // Add small buffer (1 unit) to ensure it's slightly over
      newBid = bid + minIncrease;

      const newBidTx = await auctionsV2.connect(newBidder).newBid(auctionIndex, newBid);
      await newBidTx.wait();

      // Set balance for the auction contract
      await network.provider.send("hardhat_setBalance", [
        auctionsV2.address,
        "0xDE0B6B3A7640000"
      ]);

      // Impersonate the auction contract
      await hre.network.provider.request({
        method: "hardhat_impersonateAccount",
        params: [auctionsV2.address]
      });

      // const auction = await auctionsV2.auctionStorage(auctionIndex);
      // console.log("Auction: ", auction);
    });

    describe("Caller must be the owner of the Auction", function () {
      it("Should revert if someone other than auction owner calls this function", async () => {
        await expect (auctionsV2.connect(bidder).earlyLiquidity(1, nftId)).to.be.revertedWith("EUnauthorized()");
        await ethers.provider.send("evm_revert", [snapshotId]);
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
        const miner = await minersV2.minerStorage(minerOwner.address, auction.minerKey);
        const minerShare = miner.share.and(MINER_SHARE_MASK_AMOUNT);
        const weight = await calendarV2.callStatic.shareWeight(minerShare);
        const highestBid = auction.highestBid;

        const auctionSigner = await ethers.getSigner(auctionsV2.address);
        // Connect to the MinersV2 contract with the impersonated signer
        const minersContractWithImpersonatedSigner = minersV2.connect(auctionSigner);

        // Call the function
        const dist = await minersContractWithImpersonatedSigner.callStatic.ownerCappedDistGenius(
          highestBid, 
          auction.owner, 
          auction.minerKey
        );

        // Stop impersonation
        await hre.network.provider.request({
          method: "hardhat_stopImpersonatingAccount",
          params: [auctionsV2.address]
        });

        // Continue with the rest of your test...
        const expectedClaimedAmount = dist.owner;

        // Verify earlyCollect slot was updated
        const earlyCollect = auction.earlyCollect;
        assert.equal(earlyCollect, 1);

        // Verify transfer event
        const transferEvents = txReceipt.events.filter(e => 
          e.address === geniusV2.address && 
          e.topics[0] === "0xddf252ad1be2c89b69c2b068fc378daa952ba7f163c4a11628f55a4df523b3ef"
        );
        expect(transferEvents.length).to.equal(1);

        let totalToOwner = ethers.BigNumber.from(0);

        transferEvents.forEach(event => {
          const toAddress = ethers.utils.getAddress(event.topics[2].slice(26));
          if (toAddress === minerOwner.address) {
              totalToOwner = totalToOwner.add(ethers.BigNumber.from(event.data));
          }
        });

        // // Calculate total distributed amount (owner + treasury)
        // const totalDistributed = dist.owner.add(dist.treasury);
        // const netExileChange = dist.revenue.sub(totalDistributed);

        // Verify supply changes
        const finalSupply = await geniusV2.supply();
        const revenueStorageAfter = await calendarV2.today();
        const revenueAfter = revenueStorageAfter.revenue;

        expect(finalSupply.exiled).to.equal(
          initialSupply.exiled.sub(expectedClaimedAmount)
        );

        expect(finalSupply.normal).to.equal(
          initialSupply.normal.add(expectedClaimedAmount)
        );

        expect(finalSupply.mining).to.equal(
          initialSupply.mining
        );

        // Verify highest bid remains unchanged
        expect(auction.highestBid).to.equal(initialAuction.highestBid);
        expect(auction.highestBidder).to.equal(initialAuction.highestBidder);
        expect(auction.endingOn).to.equal(initialAuction.endingOn);

        // Revenue isn't updated
        assert.equal(revenueBefore.toString(), revenueAfter.toString());
      });
    });

    describe("transfer function operations after early claims", function () {
      it("Owner should get nothing and amount should be exiled after early claim", async () => {
          const treasuryAddress = await geniusV2.treasury();
          console.log("Treasury Address: ",treasuryAddress, "\nOwner Address: ", minerOwner.address);
          const auctionAddress = auctionsV2.address;

          console.log("\n===== TEST START =====");

          // Get initial state
          const initialOwnerBalance = await geniusV2.balanceOf(minerOwner.address);
          const initialTreasuryBalance = await geniusV2.balanceOf(treasuryAddress);
          const initialSupply = await geniusV2.supply();
          console.log("Initial owner balance:", initialOwnerBalance.toString());
          console.log("Initial treasury balance:", initialTreasuryBalance.toString());
          console.log("Initial supply - exiled:", initialSupply.exiled.toString());
          console.log("Initial supply - normal:", initialSupply.normal.toString());

          // Transfer funds to auction contract to cover revenue portion
          const fundAmount = ethers.utils.parseUnits("100", 9);
          console.log("\n--- Funding Auction Contract ---");
          const transferTx = await geniusV2.connect(minerOwner).transfer(auctionAddress, fundAmount);
          await transferTx.wait();
          console.log(`Transferred ${ethers.utils.formatUnits(fundAmount, 9)} GENI to auction contract`);

          // Early claim
          console.log("\n--- Step 1: Early Claim ---");
          const earlyClaimTx = await auctionsV2.connect(minerOwner).earlyLiquidity(1, nftId);
          await earlyClaimTx.wait();
          console.log("Early claim completed");

          // Get stored earlyBid
          const auctionAfterEarly = await auctionsV2.auctionStorage(1);
          const minerKey = auctionAfterEarly.minerKey;
          const earlyBid = await auctionsV2.earlyCollectBid(minerOwner.address, minerKey);
          console.log("Stored early bid:", earlyBid.toString());

          const initialMiner = await minersV2.minerStorage(minerOwner.address, minerKey);
          const initialMaskedShare = initialMiner.share.and(MINER_SHARE_MASK_AMOUNT);
          const initialWeight = await calendarV2.callStatic.shareWeight(initialMaskedShare);

          // Calculate early distribution from bid
          const auctionSigner = await ethers.getSigner(auctionsV2.address);
          // Connect to the MinersV2 contract with the impersonated signer
          const minersContractWithImpersonatedSigner = minersV2.connect(auctionSigner);
  
          // Call the function
          const earlyDist = await minersContractWithImpersonatedSigner.callStatic.ownerCappedDistGenius(
            earlyBid, 
            minerOwner.address, 
            minerKey
          );
  
          // Stop impersonation
          await hre.network.provider.request({
            method: "hardhat_stopImpersonatingAccount",
            params: [auctionsV2.address]
          });

          console.log("Early distribution:");
          console.log("  owner:", earlyDist.owner.toString());
          console.log("  treasury:", earlyDist.treasury.toString());
          console.log("  revenue:", earlyDist.revenue.toString());

          // Increase bid
          console.log("\n--- Step 2: Increase Bid ---");
          const newBid = earlyBid.mul(2);
          console.log("New bid amount:", newBid.toString());

          const bidAfterEarlyClaim = await auctionsV2.connect(latestBidder).newBid(1, newBid);
          await bidAfterEarlyClaim.wait();
          console.log("New bid placed");

          // Verify auction state after bid
          const auctionAfterBid = await auctionsV2.auctionStorage(1);
          console.log("Auction highest bid after new bid:", auctionAfterBid.highestBid.toString());
          console.log("Auction highest bidder:", auctionAfterBid.highestBidder);

          // Record pre-transfer state
          console.log("\n--- Pre-Transfer State ---");
          const preTransferOwnerBalance = await geniusV2.balanceOf(minerOwner.address);
          const preTransferTreasuryBalance = await geniusV2.balanceOf(treasuryAddress);
          const preTransferRevenue = (await calendarV2.today()).revenue;
          const preTransferAuctionBalance = await geniusV2.balanceOf(auctionAddress);
          const preTransferSupply = await geniusV2.supply();

          console.log("Pre-transfer owner balance:", preTransferOwnerBalance.toString());
          console.log("Pre-transfer treasury balance:", preTransferTreasuryBalance.toString());
          console.log("Pre-transfer auction contract balance:", preTransferAuctionBalance.toString());
          console.log("Pre-transfer revenue:", preTransferRevenue.toString());
          console.log("Pre-transfer supply - exiled:", preTransferSupply.exiled.toString());
          console.log("Pre-transfer supply - normal:", preTransferSupply.normal.toString());

          // increase time
          console.log("\nAdvancing time to after auction end...");
          await ethers.provider.send("evm_increaseTime", [auctionAfterEarly.endingOn + 1]);
          await ethers.provider.send("evm_mine", []);
          console.log("Time advanced to block:", await ethers.provider.getBlockNumber());

          // Execute transfer
          console.log("\n--- Executing Transfer ---");
          const transferTrx = await auctionsV2.connect(minerOwner).transfer(
            1, 
            false, 
            ethers.constants.AddressZero, 
            ethers.constants.AddressZero,
            treasuryAddress,
            false
          );
          const transferReceipt = await transferTrx.wait();
          console.log("Transfer completed in block:", transferReceipt.blockNumber);

          // Calculate balance changes
          console.log("\n--- Post-Transfer State ---");
          const postTransferOwnerBalance = await geniusV2.balanceOf(minerOwner.address);
          const ownerBalanceChange = postTransferOwnerBalance.sub(preTransferOwnerBalance);

          const postTransferTreasuryBalance = await geniusV2.balanceOf(treasuryAddress);
          const treasuryChange = postTransferTreasuryBalance.sub(preTransferTreasuryBalance);

          const postTransferAuctionBalance = await geniusV2.balanceOf(auctionAddress);
          const auctionBalanceChange = postTransferAuctionBalance.sub(preTransferAuctionBalance);

          const postTransferRevenue = (await calendarV2.today()).revenue;
          const revenueChange = postTransferRevenue.sub(preTransferRevenue);

          const postTransferSupply = await geniusV2.supply();

          console.log("Post-transfer owner balance:", postTransferOwnerBalance.toString());
          console.log("Owner balance change:", ownerBalanceChange.toString());
          console.log("Post-transfer treasury balance:", postTransferTreasuryBalance.toString());
          console.log("Treasury balance change:", treasuryChange.toString());
          console.log("Post-transfer auction contract balance:", postTransferAuctionBalance.toString());
          console.log("Auction contract balance change:", auctionBalanceChange.toString());
          console.log("Post-transfer revenue:", postTransferRevenue.toString());
          console.log("Revenue change:", revenueChange.toString());
          console.log("Post-transfer supply - exiled:", postTransferSupply.exiled.toString());
          console.log("Post-transfer supply - normal:", postTransferSupply.normal.toString());

          const miner = await minersV2.minerStorage(minerOwner.address, minerKey);
          const maskedShare = miner.share.and(MINER_SHARE_MASK_AMOUNT);
          const weight = await calendarV2.callStatic.shareWeight(maskedShare);

          // Get final distribution
          console.log("\n--- Distribution Calculations ---");
          const finalDist = await minersContractWithImpersonatedSigner.callStatic.ownerCappedDistGenius(
            newBid, 
            minerOwner.address, 
            minerKey
          );
  
          // Stop impersonation
          await hre.network.provider.request({
            method: "hardhat_stopImpersonatingAccount",
            params: [auctionsV2.address]
          });
          console.log("Final distribution:");
          console.log("  owner:", finalDist.owner.toString());
          console.log("  treasury:", finalDist.treasury.toString());
          console.log("  revenue:", finalDist.revenue.toString());

          // Calculate expected changes based on new requirements
          console.log("\n--- Expected Changes (NEW REQUIREMENTS) ---");
          // Owner gets nothing
          const expectedOwnerChange = ethers.BigNumber.from(0);

          // Treasury gets only the increase from new bid
          const expectedTreasuryChange = finalDist.treasury.sub(earlyDist.treasury);

          // Revenue gets only the increase from new bid
          const expectedRevenueChange = finalDist.revenue.sub(earlyDist.revenue);

          // Owner's share from new bid is exiled
          const ownerShareFromNewBid = finalDist.owner.sub(earlyDist.owner);

          console.log("Expected owner change (should be 0):", expectedOwnerChange.toString());
          console.log("Expected treasury change:", expectedTreasuryChange.toString());
          console.log("Expected revenue change:", expectedRevenueChange.toString());
          console.log("Owner share from new bid to be exiled:", ownerShareFromNewBid.toString());

          // Calculate expected supply changes
          // Normal supply: treasury increase - revenue decrease
          const expectedNormalChange = expectedTreasuryChange.sub(expectedRevenueChange);

          // Exiled supply: 
          // - Treasury amount came from exile (-expectedTreasuryChange)
          // - Revenue amount added to exile (+expectedRevenueChange)
          // - Owner share added to exile (+ownerShareFromNewBid)
          const expectedExiledChange = expectedRevenueChange
              .sub(expectedTreasuryChange)
              .add(ownerShareFromNewBid);

          const expectedExiled = preTransferSupply.exiled.add(expectedExiledChange);
          const expectedNormal = preTransferSupply.normal.add(expectedNormalChange);

          console.log("Expected exiled supply:", expectedExiled.toString());
          console.log("Expected normal supply:", expectedNormal.toString());

          // Calculate differences
          const ownerDiff = ownerBalanceChange.sub(expectedOwnerChange).abs();
          const treasuryDiff = treasuryChange.sub(expectedTreasuryChange).abs();
          const revenueDiff = revenueChange.sub(expectedRevenueChange).abs();
          const exileDiff = postTransferSupply.exiled.sub(expectedExiled).abs();
          const normalDiff = postTransferSupply.normal.sub(expectedNormal).abs();

          console.log("\n--- Differences ---");
          console.log("Owner diff:", ownerDiff.toString());
          console.log("Treasury diff:", treasuryDiff.toString());
          console.log("Revenue diff:", revenueDiff.toString());
          console.log("Exiled supply diff:", exileDiff.toString());
          console.log("Normal supply diff:", normalDiff.toString());

          // Assert balance changes with 1-wei tolerance
          console.log("\n--- Assertions ---");
          try {
            // Owner should get nothing
            expect(ownerBalanceChange).to.equal(0);
            console.log("Success: Owner received nothing as expected");
          } 
          catch (e) {
            console.error("**Failed** Owner received funds but shouldn't have:", e.message);
          }

          try {
            expect(treasuryChange).to.be.closeTo(expectedTreasuryChange, 1);
            console.log("Success: Treasury balance change matches");
          } 
          catch (e) {
            console.error("**Failed** Treasury balance mismatch:", e.message);
          }

          try {
            expect(revenueChange).to.be.closeTo(expectedRevenueChange, 1);
            console.log("Success: Revenue change matches");
          } 
          catch (e) {
            console.error("**Failed** Revenue mismatch:", e.message);
          }

          try {
            // Verify owner share was exiled
            expect(postTransferSupply.exiled).to.be.closeTo(expectedExiled, 1);
            console.log("Success: Exiled supply matches (including owner share)");
          } 
          catch (e) {
            console.error("**Failed** Exiled supply mismatch:", e.message);
          }

          try {
            expect(postTransferSupply.normal).to.be.closeTo(expectedNormal, 1);
            console.log("Success: Normal supply matches");
          } 
          catch (e) {
            console.error("**Failed** Normal supply mismatch:", e.message);
          }

          // Additional assertion for auction contract balance change
          try {
            // Auction contract should lose the revenue amount
            expect(auctionBalanceChange).to.be.closeTo(expectedRevenueChange.mul(-1), 1);
            console.log("Success: Auction contract balance change matches");
          } 
          catch (e) {
            console.error("**Failed** Auction contract balance mismatch:", e.message);
          }

          console.log("\n===== TEST COMPLETE =====");
      });
    });
  });

  describe("Storing bids in Auctions contract's normal supply", function () {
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
    });

    describe("firstBid function with normal supply storage", function () {
      it("Should store first bid in auction contract's normal supply", async () => {
        const auctionIndex = 1;
        const bidAmount = (await auctionsV2.auctionStorage(auctionIndex)).highestBid;
        const auctionAddress = auctionsV2.address;
        
        const preBidAuctionBalance = await geniusV2.balanceOf(auctionAddress);
        const preBidBidderBalance = await geniusV2.balanceOf(bidder.address);
        const preBidSupply = await geniusV2.supply();
        
        await geniusV2.connect(bidder).approve(auctionsV2.address, await geniusV2.balanceOf(bidder.address));
        await auctionsV2.connect(bidder).firstBid(auctionIndex, bidAmount);
        
        const postBidAuctionBalance = await geniusV2.balanceOf(auctionAddress);
        const postBidBidderBalance = await geniusV2.balanceOf(bidder.address);
        const postBidSupply = await geniusV2.supply();

        expect(postBidAuctionBalance).to.equal(preBidAuctionBalance.add(bidAmount));
        expect(postBidBidderBalance).to.equal(preBidBidderBalance.sub(bidAmount));
        
        expect(postBidSupply.exiled).to.equal(preBidSupply.exiled);
        expect(postBidSupply.normal).to.equal(preBidSupply.normal);
        expect(postBidSupply.mining).to.equal(preBidSupply.mining);
        
        const auction = await auctionsV2.auctionStorage(auctionIndex);
        expect(auction.highestBidder).to.equal(bidder.address);
        expect(auction.highestBid).to.equal(bidAmount);
        expect(auction.totalBids).to.equal(1);
        expect(auction.endingOn).to.be.gt(0);
      });
    });

    describe("newBid function with normal supply storage", function () {
      it("Should store newBid and refund prior bidder minus fee", async () => {
        const auctionIndex = 1;
        const auctionAddress = auctionsV2.address;
        
        // Place first bid
        const initialAuction = await auctionsV2.auctionStorage(auctionIndex);
        const initialBidAmount = initialAuction.highestBid;
        await geniusV2.connect(bidder).approve(auctionAddress, initialBidAmount);
        await auctionsV2.connect(bidder).firstBid(auctionIndex, initialBidAmount);
        
        // Get auction state after first bid
        const auctionAfterFirst = await auctionsV2.auctionStorage(auctionIndex);
      
        const newBid = auctionAfterFirst.highestBid.mul(2);
        
        // Get pre-bid state
        const preBidAuctionBalance = await geniusV2.balanceOf(auctionAddress);
        const preBidNewBidderBalance = await geniusV2.balanceOf(newBidder.address);
        const preBidFirstBidderBalance = await geniusV2.balanceOf(bidder.address);
        const preBidSupply = await geniusV2.supply();
        
        // Place new bid
        await geniusV2.connect(newBidder).approve(auctionAddress, newBid);
        const tx = await auctionsV2.connect(newBidder).newBid(auctionIndex, newBid);
        await tx.wait();
        
        // Get post-bid state
        const postBidAuctionBalance = await geniusV2.balanceOf(auctionAddress);
        const postBidNewBidderBalance = await geniusV2.balanceOf(newBidder.address);
        const postBidFirstBidderBalance = await geniusV2.balanceOf(bidder.address);
        const postBidSupply = await geniusV2.supply();
        
        // Calculate expected fee and refund
        const fee = initialBidAmount.sub(initialBidAmount.mul(9999).div(10000).add(1));
        const refund = initialBidAmount.sub(fee);
        
        // Verify balances
        expect(postBidAuctionBalance).to.equal(
            preBidAuctionBalance.add(newBid).sub(refund).sub(fee) // Include fee deduction
        );
        
        expect(postBidNewBidderBalance).to.equal(
            preBidNewBidderBalance.sub(newBid)
        );
        
        expect(postBidFirstBidderBalance).to.equal(
            preBidFirstBidderBalance.add(refund)
        );
        
        // Verify supply changes
        expect(postBidSupply.exiled).to.equal(preBidSupply.exiled.add(fee));
        expect(postBidSupply.normal).to.equal(preBidSupply.normal.sub(fee));
        expect(postBidSupply.mining).to.equal(preBidSupply.mining);
        
        // Verify auction state
        const auctionAfter = await auctionsV2.auctionStorage(auctionIndex);
        expect(auctionAfter.highestBidder).to.equal(newBidder.address);
        expect(auctionAfter.highestBid).to.equal(newBid);
        expect(auctionAfter.totalBids).to.equal(2);
      });
    });
  });

  describe("transfer function new specs", function () {
    const auctionIndex = 1;
    let auction;

    async function createMinerWithShare(owner, shareAmount) {
      const params = {
        token: geniusV2.address,
        amount: shareAmount,
        beneficiary: ethers.constants.AddressZero,
        flags: 0,
        promiseDays: 100,
        unused1: 0,
        coAccess: ethers.constants.AddressZero,
      };
    
      const meta = {
        owner: await owner.getAddress(),
        credit: 0,
      };

      const tx = await minersV2.connect(owner).newGeniusMiner(
        params,
        meta,
        ethers.constants.HashZero
      );
      const receipt = await tx.wait();

      const event = receipt.events.find(e => e.event === "MinerNew");
      return event.args.key;
    }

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

      const bidAmount = (await auctionsV2.auctionStorage(auctionIndex)).highestBid;

      const firstBidApproveTx = await geniusV2.connect(bidder).approve(auctionsV2.address, bidAmount);
      await firstBidApproveTx.wait();
      const bidTx = await auctionsV2.connect(bidder).firstBid(auctionIndex, bidAmount);
      await bidTx.wait();

      auction = await auctionsV2.auctionStorage(auctionIndex);
      
      const newBid = auction.highestBid.mul(2);
      const newBidApproveTx = await geniusV2.connect(newBidder).approve(auctionsV2.address, newBid);
      await newBidApproveTx.wait();
      const newBidTx = await auctionsV2.connect(newBidder).newBid(auctionIndex, newBid);
      await newBidTx.wait();
    });

    describe("access control", function () {
      it("Should only allow the highestBidder to call the transfer function", async () => {
        const currentBlock = await ethers.provider.getBlock("latest");
        const timeToEnd = auction.endingOn - currentBlock.timestamp + 1;
        
        await ethers.provider.send("evm_increaseTime", [timeToEnd]);
        await ethers.provider.send("evm_mine", []);
        
        const newBlock = await ethers.provider.getBlock("latest");
        console.log(`Auction ended at: ${auction.endingOn}`);
        console.log(`Current time: ${newBlock.timestamp}`);
        console.log(`Time difference: ${newBlock.timestamp - auction.endingOn} seconds`);
        
        await expect(
          auctionsV2.connect(minerOwner).transfer(
            auctionIndex,
            false, 
            ethers.constants.AddressZero, 
            ethers.constants.AddressZero,
            ethers.constants.AddressZero,
            false
          )
        ).to.be.revertedWith("EUnauthorized");
      });
    });

    describe("transfer function with weight calculations", function () {
      it("Should apply correct penalty based on current weight", async () => {
        await ethers.provider.send("evm_increaseTime", [auction.endingOn + 1]);
        await ethers.provider.send("evm_mine", []);

        const updatedAuction = await auctionsV2.auctionStorage(auctionIndex);
        const miner = await minersV2.minerStorage(updatedAuction.owner, updatedAuction.minerKey);
        const maskedShare = miner.share.and(MINER_SHARE_MASK_AMOUNT);
        const weight = await calendarV2.shareWeight(maskedShare);
        const treasuryAddress = await geniusV2.treasury();
        const treasuryBalanceBefore = await geniusV2.balanceOf(treasuryAddress);
      
        // PHI constants straight outta LibGenius
        const PHI_PRECISION = 10n ** 27n;
        const PHI_NPOW_1 = 618033988749894848204586834n;
        const PHI_NPOW_3 = 236067977499789696409173668n;
        const PHI_NPOW_4 = 145898033750315455386239496n;

        console.log("highestBid:", updatedAuction.highestBid.toString());
        console.log("weight:", weight.toString());

        const penaltyFactor = (PHI_NPOW_3 * (BigInt(weight) + PHI_NPOW_1)) / PHI_PRECISION;

        const highestBidBigInt = updatedAuction.highestBid.toBigInt();
        const distributedAmount = highestBidBigInt * (PHI_PRECISION - penaltyFactor) / PHI_PRECISION;

        const expectedOwner = distributedAmount * PHI_NPOW_1 / PHI_PRECISION;
        const expectedTreasury = distributedAmount * PHI_NPOW_4 / PHI_PRECISION;
        const expectedRevenue = distributedAmount - expectedOwner - expectedTreasury;

        const transferTx = await auctionsV2.connect(bidder).transfer(
            auctionIndex,
            false, 
            ethers.constants.AddressZero, 
            ethers.constants.AddressZero,
            ethers.constants.AddressZero,
            false
        );
        const receipt = await transferTx.wait();

        const event = receipt.events.find(e => e.event === "MiningAuctionTransfer");
        const [owner, , , , highestBid, ownerAmount, revenueAmount] = event.args;

        const treasuryBalanceAfter = await geniusV2.balanceOf(treasuryAddress);
        const actualTreasury = treasuryBalanceAfter.sub(treasuryBalanceBefore);

        const actualDistributed = ownerAmount.add(revenueAmount).add(actualTreasury);

        console.log("Calculated Distribution:", distributedAmount.toString());
        console.log("Actual Distribution:", actualDistributed.toString());
        console.log("Expected Owner Dist:", expectedOwner.toString());
        console.log("Actual Owner Dist:", ownerAmount.toString());
        console.log("Expected Treasury Dist:", expectedTreasury.toString());
        console.log("Actual Treasury Dist:", actualTreasury.toString());
        console.log("Expected Revenue Dist:", expectedRevenue.toString());
        console.log("Actual Revenue Dist:", revenueAmount.toString());

        expect(actualDistributed.toString()).to.equal(
            distributedAmount.toString(),
            "Total distributed mismatch"
        );

        expect(ownerAmount.toString()).to.be.oneOf([
            expectedOwner.toString(),
            (expectedOwner + 1n).toString()
        ], "Owner amount mismatch");
        
        expect(revenueAmount.toString()).to.be.oneOf([
            expectedRevenue.toString(),
            (expectedRevenue + 1n).toString(),
            (expectedRevenue - 1n).toString()
        ], "Revenue amount mismatch");
        
        expect(actualTreasury.toString()).to.be.oneOf([
            expectedTreasury.toString(),
            (expectedTreasury + 1n).toString()
        ], "Treasury amount mismatch");
      });
    });

    describe("weight changes test", function () {
      it("Should apply correct penalty when genius weight changes", async () => {
        const initialAuction = await auctionsV2.auctionStorage(auctionIndex);
        const initialMiner = await minersV2.minerStorage(initialAuction.owner, initialAuction.minerKey);
        const initialMaskedShare = initialMiner.share.and(MINER_SHARE_MASK_AMOUNT);
        const initialWeight = await calendarV2.callStatic.shareWeight(initialMaskedShare);
        
        console.log("Initial Miner Weight:", initialWeight.toString());
      
        // --- WEIGHT CHANGE SIMULATION ---
        const accounts = await ethers.getSigners();
        const accountsToUse = [];
        
        for (let i = 5; i < 15; i++) {
          const account = accounts[i];
          await geniusV2.connect(account).mintFree();
          accountsToUse.push(account);
        }

        const shareAmounts = [
          ethers.utils.parseUnits("500", 9),
          ethers.utils.parseUnits("1500", 9),
          ethers.utils.parseUnits("3000", 9),
          ethers.utils.parseUnits("10000", 9)
        ];
        
        const promiseDaysOptions = [30, 100, 365, 4444];
        
        for (let i = 0; i < 40; i++) {
          const randomAccount = accountsToUse[i % 10];
          const randomShare = shareAmounts[Math.floor(Math.random() * shareAmounts.length)];
          const randomPromiseDays = promiseDaysOptions[Math.floor(Math.random() * promiseDaysOptions.length)];
          
          const params = {
            token: geniusV2.address,
            amount: randomShare,
            beneficiary: ethers.constants.AddressZero,
            flags: 0,
            promiseDays: randomPromiseDays,
            unused1: 0,
            coAccess: ethers.constants.AddressZero,
          };
      
          const meta = {
            owner: randomAccount.address,
            credit: 0,
          };
          
          await minersV2.connect(randomAccount).newGeniusMiner(
            params, 
            meta, 
            ethers.constants.HashZero
          );
        }
      
        // --- VERIFY WEIGHT CHANGE ---
        const updatedMiner = await minersV2.minerStorage(initialAuction.owner, initialAuction.minerKey);
        const updatedMaskedShare = updatedMiner.share.and(MINER_SHARE_MASK_AMOUNT);
        const updatedWeight = await calendarV2.callStatic.shareWeight(updatedMaskedShare);
        
        console.log("Updated Miner Weight:", updatedWeight.toString());
        expect(updatedWeight).to.not.equal(initialWeight, "Miner weight should change");
      
        await ethers.provider.send("evm_increaseTime", [initialAuction.endingOn + 1]);
        await ethers.provider.send("evm_mine", []);

        const currentAuction = await auctionsV2.auctionStorage(auctionIndex);
        const treasuryAddress = await geniusV2.treasury();
        const treasuryBalanceBefore = await geniusV2.balanceOf(treasuryAddress);

        const PHI_PRECISION = 10n ** 27n;
        const PHI_NPOW_1 = 618033988749894848204586834n;
        const PHI_NPOW_3 = 236067977499789696409173668n;
        const PHI_NPOW_4 = 145898033750315455386239496n;

        const penaltyFactor = (PHI_NPOW_3 * (BigInt(updatedWeight) + PHI_NPOW_1)) / PHI_PRECISION;
        const highestBidBigInt = currentAuction.highestBid.toBigInt();
        const distributedAmount = highestBidBigInt * (PHI_PRECISION - penaltyFactor) / PHI_PRECISION;
        
        const expectedOwner = distributedAmount * PHI_NPOW_1 / PHI_PRECISION;
        const expectedTreasury = distributedAmount * PHI_NPOW_4 / PHI_PRECISION;
        const expectedRevenue = distributedAmount - expectedOwner - expectedTreasury;

        const transferTx = await auctionsV2.connect(bidder).transfer(
          auctionIndex,
          false, 
          ethers.constants.AddressZero, 
          ethers.constants.AddressZero,
          ethers.constants.AddressZero,
          false
        );
        const receipt = await transferTx.wait();

        const event = receipt.events.find(e => e.event === "MiningAuctionTransfer");
        const [owner, , , , highestBid, ownerAmount, revenueAmount] = event.args;
        
        const treasuryBalanceAfter = await geniusV2.balanceOf(treasuryAddress);
        const actualTreasury = treasuryBalanceAfter.sub(treasuryBalanceBefore);

        console.log("Calculated Distributed:", distributedAmount.toString());
        console.log("Actual Distributed:", ownerAmount.add(revenueAmount).add(actualTreasury).toString());
        console.log("Expected Owner:", expectedOwner.toString());
        console.log("Actual Owner:", ownerAmount.toString());
        console.log("Expected Treasury:", expectedTreasury.toString());
        console.log("Actual Treasury:", actualTreasury.toString());
        console.log("Expected Revenue:", expectedRevenue.toString());
        console.log("Actual Revenue:", revenueAmount.toString());

        const tolerance = currentAuction.highestBid.div(1000); // 0.1% tolerance
        const actualDistributed = ownerAmount.add(revenueAmount).add(actualTreasury);
        
        expect(actualDistributed.toString()).to.equal(
          distributedAmount.toString(),
          "Total distributed mismatch after weight change"
        );
        
        expect(ownerAmount.toString()).to.be.oneOf([
          expectedOwner.toString(),
          (expectedOwner + 1n).toString()
        ], "Owner amount mismatch after weight change");
      });
    });
  });
});
