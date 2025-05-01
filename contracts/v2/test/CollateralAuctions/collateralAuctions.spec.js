const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");
const { MinerFlags } = require ("../../utils/structures");

describe("CollateralAuctions", () => {
  let contracts = {};
  let snapshotId;
  let dai;
  let minersV2, geniusV2, collateralAuctions, trustManager, newBidder, bidder, minerOwner, flags;

  before(async () => {
    const deployments = await deployAllContracts({ verbose: true });
    contracts = deployments.contracts;
    dai = deployments.Dai;
    snapshotId = await ethers.provider.send("evm_snapshot", []);

    [minerOwner, bidder, newBidder] = await ethers.getSigners();
  
    minersV2 = contracts.MinersV2.contract;
    geniusV2 = contracts.GeniusV2.contract;
    collateralAuctions = contracts.CollateralAuctions.contract;
    trustManager = contracts.TrustManager.contract;
  });

  afterEach(async () => {
    await ethers.provider.send("evm_revert", [snapshotId]);
    snapshotId = await ethers.provider.send("evm_snapshot", []);
  });

  describe("newBid must exceed the highest bid by (1 + 1/PHI/1000) and raise the vault by 0.01% not 0.1%", function () {

    describe("Scenario 1: Increases the user's _bid to meet the minimum bid if it's lower.", function () {
      beforeEach(async () => {
        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
    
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
        const requestTokens = await dai.connect(minerOwner).requestTokens();
        await requestTokens.wait();
        // console.log("Dai Balance: ", await dai.balanceOf(minerOwner.address));
  
        const requestTokensBidder = await dai.connect(bidder).requestTokens();
        await requestTokensBidder.wait();
  
        const offerTx = await collateralAuctions
          .connect(minerOwner)
          .offerMiner(0, dai.address, 1);
        await offerTx.wait();
  
        // Approve the exact bid amount using the bidder's signer
        const bidAmount = 50436300n * 10n ** 18n;
  
        const approveTx = await dai.connect(bidder)
          .approve(collateralAuctions.address, bidAmount);
        await approveTx.wait();
  
        const auctionIndex = 1;
        const bidTx = await collateralAuctions.connect(bidder)
          .firstBid(auctionIndex, bidAmount);
        await bidTx.wait();
  
        const requestTokensNewBidder = await dai.connect(newBidder)
          .requestTokens();
        await requestTokensNewBidder.wait();
  
        const allowanceTx = await dai.connect(newBidder)
          .approve(
            collateralAuctions.address,
            await dai.balanceOf(newBidder.address)
          );
        await allowanceTx.wait();
  
        console.log(
          await dai.allowance(newBidder.address, collateralAuctions.address)
        );
  
        const newBidTx = await collateralAuctions.connect(newBidder)
          .newBid(auctionIndex, bidAmount);
        const bidTxReciept = await newBidTx.wait();
  
        const bidEvent = bidTxReciept.events.find(
          (e) => e.event === "CollateralAuctionBid"
        );
  
        const bidFromEvent = BigInt(bidEvent.args.amount);
  
        assert(BigInt(bidFromEvent) > BigInt(bidAmount));
      });
    });

    describe("Scenario 2: Executes successfully if the user's _bid exceeds the minimum bid.", function () {

      beforeEach(async () => {
        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
    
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

      it("Should pass if the new bid raises the highest bid by at least (1 + 1/PHI/1000", async () => {
        const requestTokens = await dai.connect(minerOwner).requestTokens();
        await requestTokens.wait(1);
        // console.log("Dai Balance: ", await dai.balanceOf(minerOwner.address));
  
        const requestTokensBidder = await dai.connect(bidder).requestTokens();
        await requestTokensBidder.wait();
  
        const offerTx = await collateralAuctions.connect(minerOwner)
          .offerMiner(0, dai.address, 1);
        await offerTx.wait();
  
        // const auction = await collateralAuctions.collateralAuction(1);
        // console.log("Auction Highest Bid", BigInt(auction.highestBid));
  
        // const bidderBalance = await dai.balanceOf(bidder.address);
        // console.log("Bidder's balance: ", BigInt(bidderBalance));
  
        // Approve the exact bid amount using the bidder's signer
        const bidAmount = 50436300n * 10n ** 18n;
  
        const approveTx = await dai.connect(bidder)
          .approve(collateralAuctions.address, bidAmount);
        await approveTx.wait();
  
        // const currentAllowance = await dai.allowance(bidder.address, collateralAuctions.address);
        // console.log("Current allowance:", BigInt(currentAllowance));
  
        const auctionIndex = 1;
        const bidTx = await collateralAuctions.connect(bidder)
          .firstBid(auctionIndex, bidAmount);
        await bidTx.wait();
  
        const requestTokensNewBidder = await dai.connect(newBidder)
          .requestTokens();
        await requestTokensNewBidder.wait();
  
        // increase the new bid by (0.0618%)
        const newBidIncrease =
          (BigInt(bidAmount) * BigInt(1000618n)) / BigInt(1000000n);
  
        const approveTxNewBidder = await dai.connect(newBidder)
          .approve(
            collateralAuctions.address,
            BigInt(newBidIncrease) + BigInt(100)
          );
        await approveTxNewBidder.wait();
  
        // const newBidderAllowance = await dai.allowance(newBidder.address, collateralAuctions.address);
        // console.log("New bidder's allowance: ", BigInt(newBidderAllowance));
  
        await expect(
          collateralAuctions.connect(newBidder).newBid(auctionIndex, newBidIncrease)
        ).to.emit(collateralAuctions, "CollateralAuctionBid");
  
        const auction = await collateralAuctions.collateralAuction(1);
  
        assert.equal(BigInt(auction.highestBid), BigInt(newBidIncrease));
      });
    });

    describe("Scenario 3: collateral vault must now be pumped with 0.01% of the bid not 0.1%", function () {

      beforeEach(async () => {
        await geniusV2.connect(minerOwner).mintFree();
        await geniusV2.connect(bidder).mintFree();
    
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

      it("Should pump the Collateral Vault by 0.01% instead of 0.01%", async () => {
        const requestTokens = await dai.connect(minerOwner).requestTokens();
        await requestTokens.wait(1);
        // console.log("Dai Balance: ", await dai.balanceOf(minerOwner.address));
  
        const requestTokensBidder = await dai.connect(bidder).requestTokens();
        await requestTokensBidder.wait();
  
        const offerTx = await collateralAuctions.connect(minerOwner)
          .offerMiner(0, dai.address, 1);
        await offerTx.wait();
  
        let auction = await collateralAuctions.collateralAuction(1);
        const initialFees = auction.biddingFees;
        assert.equal(initialFees.toString(), "0", "Initial fees should be 0");
  
        const bidAmount = 50436300n * 10n ** 18n;
  
        const approveTx = await dai.connect(bidder)
          .approve(collateralAuctions.address, bidAmount);
        await approveTx.wait();
  
        const auctionIndex = 1;
        const bidTx = await collateralAuctions.connect(bidder)
          .firstBid(auctionIndex, bidAmount);
        await bidTx.wait();
  
        auction = await collateralAuctions.collateralAuction(auctionIndex);
        console.log("Auction fee: ", BigInt(auction.biddingFees));
  
        const requestTokensNewBidder = await dai.connect(newBidder)
          .requestTokens();
        await requestTokensNewBidder.wait();
  
        // increase the new bid by (0.0618%)
        const newBidIncrease =
          (BigInt(bidAmount) * BigInt(1000618n)) / BigInt(1000000n);
  
        const approveTxNewBidder = await dai.connect(newBidder)
          .approve(
            collateralAuctions.address,
            BigInt(newBidIncrease) + BigInt(100)
          );
        await approveTxNewBidder.wait();
  
        const newBidTx = await collateralAuctions.connect(newBidder)
          .newBid(auctionIndex, newBidIncrease);
        await newBidTx.wait();
  
        const auction2 = await collateralAuctions.collateralAuction(auctionIndex);
  
        const receiving = (BigInt(auction.highestBid) * BigInt(9999n)) / BigInt(10000n) +
          BigInt(1n);
        const expectedFee = BigInt(auction.highestBid) - BigInt(receiving);
  
        assert.equal(
          auction2.biddingFees.toString(),
          expectedFee.toString(),
          "Should accumulate 0.01% fee"
        );
      });
    });
  });

  describe("Collateral Auction Trustee Permit functionality", function () {

    let minerOwnerKeyParams;
    describe("Scenario 1: Revert if caller is not the miner owner: 'CollateralAuctions__Invalid_Miner_Owner'", function () {

      beforeEach(async () => {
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
          collateralAuctions.connect(newBidder).requestPermit(0)
        ).to.be.revertedWith("CollateralAuctions__Invalid_Miner_Owner()");
      });
    });

    describe("Scenario 2: when miner's owner calls requestPermit function it must emit an event", function () {

      beforeEach(async () => {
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

      it("Should emit CollateralAuctionPermitRequested on requestPermit function call", async () => {
        const trusteeAcceptanceTx = await trustManager.connect(bidder).acceptAssignment(minerOwnerKeyParams);
        await trusteeAcceptanceTx.wait();

        await expect(
          await collateralAuctions.connect(minerOwner).requestPermit(0)
        ).to.emit(collateralAuctions, "CollateralAuctionPermitRequested");
      });
    });

    describe("Scenario 3: The call to offerMiner should revert if a permit is not created and trustee exists", function () {

      beforeEach(async () => {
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
          collateralAuctions.connect(minerOwner).offerMiner(0, dai.address, 1)
        ).to.be.revertedWith("EMinerNotPermitted()");
      });
    });

    describe("Scenario 4: call to offerMiner must revert of the minerOwner calls it after permit expiration", function () {

      beforeEach(async () => {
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

        const requestPermitTx = await collateralAuctions.connect(minerOwner).requestPermit(0);
        await requestPermitTx.wait();

        const createPermitTx = await collateralAuctions.connect(bidder).createPermit(minerOwnerKeyParams);
        await createPermitTx.wait();

        await addDays(2);

        await expect(
          collateralAuctions.connect(minerOwner).offerMiner(0, dai.address, 1)
        ).to.be.revertedWith("EMinerNotPermitted()");
      });
    });

    describe("Scenario 5: Call to offerMiner must be successful if all the truatee permit requirements are met ", function () {
      
      beforeEach(async () => {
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

        const requestPermitTx = await collateralAuctions.connect(minerOwner).requestPermit(0);
        await requestPermitTx.wait();

        const createPermitTx = await collateralAuctions.connect(bidder).createPermit(minerOwnerKeyParams);
        await createPermitTx.wait();

        await expect(
          collateralAuctions.connect(minerOwner).offerMiner(0, dai.address, 1)
        ).to.emit(collateralAuctions, "MinerCollateralAuctionOffered");
      });
    });

    describe("Scenario 6: trustee can rescind the permit anytime they want before miner owner can auction", function () {
      beforeEach(async () => {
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

        const requestPermitTx = await collateralAuctions.connect(minerOwner).requestPermit(0);
        await requestPermitTx.wait();

        const createPermitTx = await collateralAuctions.connect(bidder).createPermit(minerOwnerKeyParams);
        await createPermitTx.wait();

        const rescindTx = await collateralAuctions.connect(bidder).rescindPermit(minerOwnerKeyParams);
        await rescindTx.wait();

        await expect(
          collateralAuctions.connect(minerOwner).offerMiner(0, dai.address, 1)
        ).to.be.revertedWith("EMinerNotPermitted()");
      });
    });
  });
});
