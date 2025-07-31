const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");
const { PackedNewGeniusMiner } = require("../../utils/structures");
const { NULL_ADDRESS, PHI_NPOW_3 } = require("../../utils/constants");

describe("CollateralAuctions", () => {
  let contracts = {};
  let snapshotId;
  let dai;
  let minersV2, geniusV2, collateralAuctions, trustManager, newBidder, bidder, minerOwner, vaultV2;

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
        const newBidAmount = 350n * 10n ** 18n;
        await collateralAuctions.connect(latestBidder).newBid(auctionIndex, newBidAmount);

        const auction = await collateralAuctions.collateralAuction(auctionIndex);
        expect(auction.highestBid).to.equal(newBidAmount);
        expect(auction.highestBidder).to.equal(latestBidder.address);
      });
    });
  });
});
