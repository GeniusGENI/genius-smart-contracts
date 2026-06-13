const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");
const { MinerFlags } = require ("../../utils/structures");
const { PackedNewGeniusMiner } = require("../../utils/structures");
const { NULL_ADDRESS, PHI_NPOW_3 } = require("../../utils/constants");

// *** Important *** //
// When calling requestTokens() function in mock DAI contract
// Make sure that the mint amount is more than what we're using to place firstBid and newBid
describe("CollateralAuctions", () => {
  let contracts = {};
  let snapshotId;
  let dai;
  let minersV2, geniusV2, collateralAuctions, trustManager, newBidder, bidder, minerOwner, vaultV2, royalties;

  before(async () => {
    const deployments = await deployAllContracts({ verbose: true });
    contracts = deployments.contracts;
    dai = deployments.Dai;
    snapshotId = await ethers.provider.send("evm_snapshot", []);

    [minerOwner, bidder, newBidder, latestBidder] = await ethers.getSigners();
  
    minersV2 = contracts.MinersV2.contract;
    geniusV2 = contracts.GeniusV2.contract;
    vaultV2 = contracts.VaultV2.contract;
    collateralAuctions = contracts.CollateralAuctions.contract;
    trustManager = contracts.TrustManager.contract;
    royalties = contracts.RoyaltyReceiver.contract;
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

    describe("Scenario 1: when miner's owner calls requestPermit function it must emit an event", function () {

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

    describe("Scenario 2: The call to offerMiner should revert if a permit is not created and trustee exists", function () {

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
          collateralAuctions.connect(minerOwner).offerMiner(0, dai.address)
        ).to.be.revertedWith("EMinerNotPermitted()");
      });
    });

    describe("Scenario 3: call to offerMiner must revert of the minerOwner calls it after permit expiration", function () {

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
          collateralAuctions.connect(minerOwner).offerMiner(0, dai.address)
        ).to.be.revertedWith("EMinerNotPermitted()");
      });
    });

    describe("Scenario 4: Call to offerMiner must be successful if all the truatee permit requirements are met ", function () {
      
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
          collateralAuctions.connect(minerOwner).offerMiner(0, dai.address)
        ).to.emit(collateralAuctions, "MinerCollateralAuctionOffered");
      });
    });

    describe("Scenario 5: trustee can rescind the permit anytime they want before miner owner can auction", function () {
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
          collateralAuctions.connect(minerOwner).offerMiner(0, dai.address)
        ).to.be.revertedWith("EMinerNotPermitted()");
      });
    });
  });

  describe("earlyLiquidity for Collateral Auctions", function () {
    const PHI = ethers.BigNumber.from("1618033988749894848204586834");
    const PHI_PRECISION = 10n ** 27n;
    const auctionIndex = 1;
    const FLAG_EARLY_CLAIM = ethers.BigNumber.from(0x1);
    let premium;
    let initialOwnerBalance;

    beforeEach(async () => {
      const daiRequest = await dai.connect(minerOwner).requestTokens();
      await daiRequest.wait();
    
      const promiseDays = 4444;
      const amountForMiner = ethers.BigNumber.from("1000000000000");
      const NULL_ADDRESS = ethers.constants.AddressZero;

      console.log("Creating 100 credit miners with Dai as a collateral...");
      for (let i = 0; i < 100; i++) {
        const owner = minerOwner;
    
        await dai.connect(owner).approve(vaultV2.address, amountForMiner);

        const packed = new PackedNewGeniusMiner(
          dai.address,
          amountForMiner,
          owner.address,
          49152,
          promiseDays,
          0,
          NULL_ADDRESS,
          0
        );
        await vaultV2.connect(owner).issueGeniusCredit(packed, ethers.constants.HashZero);
      }
      console.log("Credit miners created successfuly!!");

      await addDays(10);

      // Offering credit miner up for auction
      const offerTx = await collateralAuctions.connect(minerOwner)
      .offerMiner(0, dai.address, 1);
      await offerTx.wait();

      // place the first bid
      const requestTokensBidder = await dai.connect(bidder).requestTokens();
      await requestTokensBidder.wait();

      const bidAmount = 5n * 10n ** 18n;

      const bidderApproveTx = await dai.connect(bidder).approve(collateralAuctions.address, await dai.balanceOf(bidder.address));
      await bidderApproveTx.wait();

      console.log("Allowance: ", BigInt(await dai.allowance(bidder.address, collateralAuctions.address)));

      const bidTx = await collateralAuctions.connect(bidder)
        .firstBid(auctionIndex, bidAmount);
      await bidTx.wait();

      // place the new bid
      const requestTokensNewBidder = await dai.connect(newBidder).requestTokens();
      await requestTokensNewBidder.wait();

      const newBidderAmount = 300n * 10n ** 18n;

      const newBidderApproveTx = await dai.connect(newBidder).approve(collateralAuctions.address, await dai.balanceOf(newBidder.address));
      await newBidderApproveTx.wait();

      const newBidTx = await collateralAuctions.connect(newBidder)
        .newBid(auctionIndex, newBidderAmount);
      await newBidTx.wait();

      premium = BigInt(newBidderAmount) * BigInt(PHI_NPOW_3) / BigInt(PHI_PRECISION);
      initialOwnerBalance = await dai.balanceOf(minerOwner.address);
      console.log("Initial owner Balance: ", BigInt(initialOwnerBalance));
    });    

    describe("allows the minerOwner to claim their liquidity before the auction ends", function () {
      it("should allow miner owner to claim early liquidity without ending auction", async () => {
        const auctionBefore = await collateralAuctions.collateralAuction(auctionIndex);
        const highestBidBefore = auctionBefore.highestBid;

        const tx = await collateralAuctions.connect(minerOwner).earlyLiquidity(auctionIndex);
        await tx.wait();

        const auctionAfter = await collateralAuctions.collateralAuction(auctionIndex);
        expect(auctionAfter.owner).to.equal(minerOwner.address);
        expect(auctionAfter.earlyClaimFlags).to.equal(FLAG_EARLY_CLAIM);

        const premiumBN = highestBidBefore.mul(PHI_NPOW_3).div(PHI_PRECISION);
        const expectedAmount = highestBidBefore.sub(premiumBN);

        const ownerBalance = await dai.balanceOf(minerOwner.address);
        expect(ownerBalance.sub(initialOwnerBalance)).to.equal(expectedAmount);
      });
    });

    describe("allows the bidders to continue bidding on collateral auctions after early claim", function () {
      it("should allow bidding to continue after early claim", async () => {
        await collateralAuctions.connect(minerOwner).earlyLiquidity(auctionIndex);
        
        const requestTokensNewBidder = await dai
        .connect(latestBidder)
        .requestTokens();
        await requestTokensNewBidder.wait();
        const latestBidderApproveTx = await dai
        .connect(latestBidder)
        .approve(
          collateralAuctions.address,
          await dai.balanceOf(latestBidder.address)
        );
        await latestBidderApproveTx.wait();
        // make sure the mock DAI contract requestTokens() mints more than this
        const newBidAmount = 350n * 10n ** 18n;
        await collateralAuctions.connect(latestBidder).newBid(auctionIndex, newBidAmount);

        const auction = await collateralAuctions.collateralAuction(auctionIndex);
        expect(auction.highestBid).to.equal(newBidAmount);
        expect(auction.highestBidder).to.equal(latestBidder.address);
      });
    });

    describe("transfer function changes after earlyLiquidity", function () {
      it("should send full bid + fees to correct recipient when early claimed", async () => {
        await collateralAuctions.connect(minerOwner).earlyLiquidity(auctionIndex);
        
        const requestTokensNewBidder = await dai
        .connect(latestBidder)
        .requestTokens();
        await requestTokensNewBidder.wait();
        const latestBidderApproveTx = await dai
        .connect(latestBidder)
        .approve(
          collateralAuctions.address,
          await dai.balanceOf(latestBidder.address)
        );
        await latestBidderApproveTx.wait();

        // make sure the mock DAI contract requestTokens() mints more than this
        const newBidAmount = 350n * 10n ** 18n;
        await collateralAuctions.connect(latestBidder).newBid(auctionIndex, newBidAmount);

        const auctionBefore = await collateralAuctions.collateralAuction(auctionIndex);
        const endingOn = auctionBefore.endingOn;
        const storedPremium = await collateralAuctions.earlyClaimedPremium(auctionIndex);
        const biddingFees = auctionBefore.biddingFees;

        await ethers.provider.send("evm_increaseTime", [endingOn + 1]);
        await ethers.provider.send("evm_mine", []);

        const phase3 = await geniusV2.phase3();
        const vaultRecipient = phase3 
            ? vaultV2.address
            : royalties.address;

        const initialRecipientBalance = await dai.balanceOf(vaultRecipient);
        const initialContractBalance = await dai.balanceOf(collateralAuctions.address);

        await collateralAuctions.connect(minerOwner).transfer(auctionIndex, false, NULL_ADDRESS, NULL_ADDRESS, true);

        const finalRecipientBalance = await dai.balanceOf(vaultRecipient);
        const finalContractBalance = await dai.balanceOf(collateralAuctions.address);

        const expectedVaultShare = storedPremium.add(biddingFees);
        expect(finalRecipientBalance.sub(initialRecipientBalance)).to.equal(expectedVaultShare);
        expect(initialContractBalance.sub(finalContractBalance)).to.equal(expectedVaultShare);
        expect(await collateralAuctions.earlyClaimedPremium(auctionIndex)).to.equal(0);
      });
    });
  });

  describe("phase3 collateralAuctions with early liquidity", function () {
      beforeEach(async function () {
        console.log("owner bal before: ", BigInt(await dai.balanceOf(minerOwner.address)));
        // Push Genius ecosystem to phase 3
        const daiApproveTx = await dai.connect(minerOwner).approve(
            vaultV2.address, 
            await dai.balanceOf(minerOwner.address)
        );
        await daiApproveTx.wait();

        const minerParams = {
            token: dai.address,
            amount: await dai.balanceOf(minerOwner.address),
            beneficiary: ethers.constants.AddressZero,
            flags: 1 << 15,
            promiseDays: 100,
            unused1: 0,
            coAccess: ethers.constants.AddressZero
        };

        await vaultV2.connect(minerOwner).issueGeniusCredit(
            minerParams,
            ethers.utils.formatBytes32String("massive credit")
        );

        const circulatingBefore = await geniusV2.balanceOf(minerOwner.address);
        const DEAD_ADDRESS = "0x000000000000000000000000000000000000dEaD";

        await geniusV2.connect(minerOwner).transfer(
            DEAD_ADDRESS,
            circulatingBefore
        );

        // Verify phase3 is active
        expect(await geniusV2.phase3()).to.be.true;
        console.log("\n--- PHASE 3 ACTIVATED ---");
        
        console.log("Creating 100 credit miners with Dai as a collateral...");
        const daiRequest = await dai.connect(minerOwner).requestTokens();
        await daiRequest.wait();

        const promiseDays = 4444;
        const amountForMiner = ethers.BigNumber.from("1000000000000");
        const NULL_ADDRESS = ethers.constants.AddressZero;

        for (let i = 0; i < 100; i++) {
          const owner = minerOwner;
      
          await dai.connect(owner).approve(vaultV2.address, amountForMiner);
  
          const packed = new PackedNewGeniusMiner(
            dai.address,
            amountForMiner,
            owner.address,
            49152,
            promiseDays,
            0,
            NULL_ADDRESS,
            0
          );
          await vaultV2.connect(owner).issueGeniusCredit(packed, ethers.constants.HashZero);
        }
        console.log("Credit miners created successfuly!!");
  
        await addDays(10);
  
        // Offering credit miner up for auction
        const offerTx = await collateralAuctions.connect(minerOwner)
        .offerMiner(1, dai.address, 1);
        await offerTx.wait();
      });

    describe("sending highest bid + fees to the vault in genius phase3", function () {
      it("should send bid and fees to vault when early claimed in phase3", async () => {
        const auctionIndex = 1n;
        const NULL_ADDRESS = ethers.constants.AddressZero;
        
        const collateralAuction = await collateralAuctions.collateralAuction(auctionIndex);
        const highestBid = await collateralAuction.highestBid;
        console.log("HighestBid: ", BigInt(highestBid));

        const requestTokensBidder = await dai.connect(bidder).requestTokens();
        await requestTokensBidder.wait();
        console.log("bidder bal: ", BigInt(await dai.balanceOf(bidder.address)));
  
        const bidAmount = 100n * 10n ** 18n; // make sure that the mock DAI contract mints more than this
  
        const bidderApproveTx = await dai.connect(bidder).approve(collateralAuctions.address, await dai.balanceOf(bidder.address));
        await bidderApproveTx.wait();
  
        console.log("Allowance: ", BigInt(await dai.allowance(bidder.address, collateralAuctions.address)));
  
        const bidTx = await collateralAuctions.connect(bidder)
          .firstBid(auctionIndex, bidAmount);
        await bidTx.wait();
        await collateralAuctions.connect(minerOwner).earlyLiquidity(auctionIndex);

        const higherBid = 500n * 10n ** 18n;
        await dai.connect(newBidder).requestTokens();
        await dai.connect(newBidder).approve(
            collateralAuctions.address,
            await dai.balanceOf(newBidder.address)
        );
        await collateralAuctions.connect(newBidder).newBid(auctionIndex, higherBid);

        const auction = await collateralAuctions.collateralAuction(auctionIndex);
        await ethers.provider.send("evm_increaseTime", [auction.endingOn + 1]);
        await ethers.provider.send("evm_mine", []);

        const storedPremium = await collateralAuctions.earlyClaimedPremium(auctionIndex);
        const biddingFees = auction.biddingFees;
        const initialVaultBalance = await dai.balanceOf(vaultV2.address);
        const initialContractBalance = await dai.balanceOf(collateralAuctions.address);

        const transferTx = await collateralAuctions.connect(minerOwner).transfer(
            auctionIndex, 
            false, 
            NULL_ADDRESS, 
            NULL_ADDRESS, 
            true
        );
        await transferTx.wait();

        const finalVaultBalance = await dai.balanceOf(vaultV2.address);
        const finalContractBalance = await dai.balanceOf(collateralAuctions.address);
        const storedPremiumAfter = await collateralAuctions.earlyClaimedPremium(auctionIndex);

        const expectedVaultShare = storedPremium.add(biddingFees);

        expect(await geniusV2.phase3()).to.be.true;
        expect(finalVaultBalance.sub(initialVaultBalance)).to.equal(expectedVaultShare);
        expect(initialContractBalance.sub(finalContractBalance)).to.equal(expectedVaultShare);
        expect(storedPremiumAfter).to.equal(0);
        
        console.log("Vault received:", finalVaultBalance.sub(initialVaultBalance).toString());
        console.log("Expected amount:", expectedVaultShare.toString());
      });
    });
  });

  describe("transfer function new specs", function () {
    const auctionIndex = 1n;

    const calculateExpectedShares = (highestBid, biddingFees, isFirst24Hours) => {
      const PHI_NPOW_2 = ethers.BigNumber.from("381966011250105151795413165");
      const PHI_POW_2_5 = ethers.BigNumber.from("3330190676785561214574403506");
      const PHI_POW_2_5_DIV_100 = BigInt(PHI_POW_2_5) / BigInt(100);
      const PHI_PRECISION = ethers.BigNumber.from("1000000000000000000000000000");
      console.log("PHI_POW_2_5_DIV_100 from test: ", PHI_POW_2_5_DIV_100);
      
      let ownerShare, vaultShareWithoutFees;
      
      if (isFirst24Hours) {
          ownerShare = highestBid.mul(PHI_NPOW_2).div(PHI_PRECISION);
          vaultShareWithoutFees = highestBid.sub(ownerShare);
      } else {
          vaultShareWithoutFees = highestBid.mul(PHI_POW_2_5_DIV_100).div(PHI_PRECISION);
          console.log("premim from test: ", BigInt(vaultShareWithoutFees));
          ownerShare = highestBid.sub(vaultShareWithoutFees);
      }
      
      const vaultShare = vaultShareWithoutFees.add(biddingFees);
      
      return { ownerShare, vaultShare };
    };
    
    beforeEach(async function () {
      console.log("owner bal before: ", BigInt(await dai.balanceOf(minerOwner.address)));
      // Push Genius ecosystem to phase 3
      const daiApproveTx = await dai.connect(minerOwner).approve(
          vaultV2.address, 
          await dai.balanceOf(minerOwner.address)
      );
      await daiApproveTx.wait();

      const minerParams = {
          token: dai.address,
          amount: await dai.balanceOf(minerOwner.address),
          beneficiary: ethers.constants.AddressZero,
          flags: 1 << 15,
          promiseDays: 100,
          unused1: 0,
          coAccess: ethers.constants.AddressZero
      };

      await vaultV2.connect(minerOwner).issueGeniusCredit(
          minerParams,
          ethers.utils.formatBytes32String("massive credit")
      );

      const circulatingBefore = await geniusV2.balanceOf(minerOwner.address);
      const DEAD_ADDRESS = "0x000000000000000000000000000000000000dEaD";

      await geniusV2.connect(minerOwner).transfer(
          DEAD_ADDRESS,
          circulatingBefore
      );

      // Verify phase3 is active
      expect(await geniusV2.phase3()).to.be.true;
      console.log("\n--- PHASE 3 ACTIVATED ---");
      
      console.log("Creating 100 credit miners with Dai as a collateral...");
      const daiRequest = await dai.connect(minerOwner).requestTokens();
      await daiRequest.wait();

      const promiseDays = 4444;
      const amountForMiner = ethers.BigNumber.from("1000000000000");
      const NULL_ADDRESS = ethers.constants.AddressZero;

      for (let i = 0; i < 100; i++) {
        const owner = minerOwner;
    
        await dai.connect(owner).approve(vaultV2.address, amountForMiner);

        const packed = new PackedNewGeniusMiner(
          dai.address,
          amountForMiner,
          owner.address,
          49152,
          promiseDays,
          0,
          NULL_ADDRESS,
          0
        );
        await vaultV2.connect(owner).issueGeniusCredit(packed, ethers.constants.HashZero);
      }
      console.log("Credit miners created successfuly!!");

      await addDays(10);

      // Offering credit miner up for auction
      const offerTx = await collateralAuctions.connect(minerOwner)
      .offerMiner(1, dai.address, 1);
      await offerTx.wait();
      
      const collateralAuction = await collateralAuctions.collateralAuction(auctionIndex);
      const highestBid = await collateralAuction.highestBid;
      console.log("HighestBid: ", BigInt(highestBid));

      const requestTokensBidder = await dai.connect(bidder).requestTokens();
      await requestTokensBidder.wait();
      console.log("bidder bal: ", BigInt(await dai.balanceOf(bidder.address)));

      const bidAmount = 100n * 10n ** 18n; // make sure that the mock DAI contract mints more than this

      const bidderApproveTx = await dai.connect(bidder).approve(collateralAuctions.address, await dai.balanceOf(bidder.address));
      await bidderApproveTx.wait();

      console.log("Allowance: ", BigInt(await dai.allowance(bidder.address, collateralAuctions.address)));

      const bidTx = await collateralAuctions.connect(bidder)
        .firstBid(auctionIndex, bidAmount);
      await bidTx.wait();

      const higherBid = 500n * 10n ** 18n;
      await dai.connect(newBidder).requestTokens();
      await dai.connect(newBidder).approve(
          collateralAuctions.address,
          await dai.balanceOf(newBidder.address)
      );
      await collateralAuctions.connect(newBidder).newBid(auctionIndex, higherBid);

      const auction = await collateralAuctions.collateralAuction(auctionIndex);
      const currentTimestamp = (await ethers.provider.getBlock()).timestamp;
      const timeToIncrease = Number(auction.endingOn) - currentTimestamp + 1;
      await ethers.provider.send("evm_increaseTime", [timeToIncrease]);
      await ethers.provider.send("evm_mine", []);
    });

    describe("within first 24 hours", function () {
      it("should only allow highest bidder to transfer", async function () {
        await expect(
          collateralAuctions.connect(bidder).transfer(
            auctionIndex, 
            false, 
            NULL_ADDRESS, 
            NULL_ADDRESS, 
            false
          )
        ).to.be.revertedWith("EUnauthorized");

        await expect(
          collateralAuctions.connect(newBidder).transfer(
            auctionIndex, 
            false, 
            NULL_ADDRESS, 
            NULL_ADDRESS, 
            false
          )
        ).to.not.be.reverted;
      });
    });

    it("should calculate distribution with PHI_NPOW_2 premium", async function () {
      const auction = await collateralAuctions.collateralAuction(auctionIndex);

      const currentTime = (await ethers.provider.getBlock("latest")).timestamp;
      if (currentTime > auction.endingOn + 86400) {
        await ethers.provider.send("evm_setNextBlockTimestamp", [auction.endingOn + 3600]);
        await ethers.provider.send("evm_mine");
      }
      
      const initialOwnerBalance = await dai.balanceOf(minerOwner.address);
      const initialVaultBalance = await dai.balanceOf(vaultV2.address);

      const expectedShares = calculateExpectedShares(
        auction.highestBid,
        auction.biddingFees,
        true
      );

      const transferTx = await collateralAuctions.connect(newBidder).transfer(
        auctionIndex, 
        false, 
        NULL_ADDRESS, 
        NULL_ADDRESS, 
        false
      );

      await expect(transferTx)
          .to.emit(collateralAuctions, "MinerCollateralAuctionTransfer")
          .withArgs(
            dai.address,
            minerOwner.address,
            auction.minerKey,
            newBidder.address,
            0,
            auction.highestBid,
            expectedShares.ownerShare,
            expectedShares.vaultShare
          );

      const finalOwnerBalance = await dai.balanceOf(minerOwner.address);
      const finalVaultBalance = await dai.balanceOf(vaultV2.address);
      
      expect(finalOwnerBalance.sub(initialOwnerBalance)).to.equal(expectedShares.ownerShare);
      expect(finalVaultBalance.sub(initialVaultBalance)).to.equal(expectedShares.vaultShare);
    });

    describe("Miner owner cannot call this function after 24 hrs", function () {
      it("Should revert if miner owner calls this function after 24 hrs", async () => {
        await expect(
            collateralAuctions.connect(minerOwner).transfer(
              auctionIndex, 
              false, 
              NULL_ADDRESS, 
              NULL_ADDRESS, 
              false
            )
        ).to.be.revertedWith("EUnauthorized");
      });
    });

    describe("Anyone but minerOwner can call transfer after 24 hrs", function () {
      it("Should allow non-owner to call transfer after 24 hrs", async () => {
        await expect(
            collateralAuctions.connect(newBidder).transfer(
              auctionIndex, 
              false, 
              NULL_ADDRESS, 
              NULL_ADDRESS, 
              false
            )
        ).to.not.be.reverted;
      });
    });

    describe("Premium should be PHI_NPOW_2_5 after 24 hrs", function () {
      it("Should calculate PHI_NPOW_2_5 premium after 24 hrs", async () => {
        await addDays(2);
        const auction = await collateralAuctions.collateralAuction(auctionIndex);
        const initialOwnerBalance = await dai.balanceOf(minerOwner.address);
        
        // Call transfer as a non-owner
        await collateralAuctions.connect(newBidder).transfer(
          auctionIndex, 
          false, 
          NULL_ADDRESS, 
          NULL_ADDRESS, 
          false
        );
        
        const expectedShares = calculateExpectedShares(
          auction.highestBid,
          auction.biddingFees,
          false
        );

        const finalOwnerBalance = await dai.balanceOf(minerOwner.address);
        expect(finalOwnerBalance.sub(initialOwnerBalance)).to.equal(expectedShares.ownerShare);
      });
    });

    describe("Auction cleanup", function () {
      it("should remove auction from storage after transfer", async function () {
        const auctionBefore = await collateralAuctions.collateralAuction(auctionIndex);
        expect(auctionBefore.owner).to.not.equal(ethers.constants.AddressZero);
        
        await collateralAuctions.connect(newBidder).transfer(
          auctionIndex, 
          false, 
          NULL_ADDRESS, 
          NULL_ADDRESS, 
          false
        );

        try {
          const auctionAfter = await collateralAuctions.collateralAuction(auctionIndex);
          expect(auctionAfter.owner).to.equal(ethers.constants.AddressZero);
        } 
        catch (e) {
          expect(e.message).to.include("revert");
        }
      });
    });
  });
});
