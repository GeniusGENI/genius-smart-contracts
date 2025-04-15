const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const {deployAllContracts} = require('../../utils/deployment');

describe("CollateralAuctions",  () => {

  let contracts = {};
  let snapshotId;
  let dai;

  before(async () => {
    const deployments = await deployAllContracts({verbose: true});
    contracts = deployments.contracts;
    dai = deployments.Dai;
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  afterEach(async () => {
    await ethers.provider.send('evm_revert', [snapshotId]);
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  it("should revert if the new bid doesn't increase the higest bid by 0.0618%", async () => {
    const minersV2 = contracts.MinersV2.contract;
    const geniusV2 = contracts.GeniusV2.contract;
    const collateralAuctions = contracts.CollateralAuctions.contract;

    const [minerOwner, bidder, newBidder] = await ethers.getSigners();

    await geniusV2.connect(minerOwner).mintFree();
    await geniusV2.connect(bidder).mintFree();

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

    // Increment time by 10 days
    await ethers.provider.send("evm_increaseTime", [10 * 24 * 60 * 60]);
    await ethers.provider.send("evm_mine");

    const requestTokens = await dai.connect(minerOwner).requestTokens();
    await requestTokens.wait(1);
    // console.log("Dai Balance: ", await dai.balanceOf(minerOwner.address));

    const requestTokensBidder = await dai.connect(bidder).requestTokens();
    await requestTokensBidder.wait();

    const offerTx = await collateralAuctions.connect(minerOwner).offerMiner(0, dai.address, 1);    
    await offerTx.wait();
    
    // Approve the exact bid amount using the bidder's signer
    const bidAmount = 50436300n * (10n ** 18n);

    const approveTx = await dai.connect(bidder).approve(collateralAuctions.address, bidAmount);
    await approveTx.wait();

    const auctionIndex = 1;
    const bidTx = await collateralAuctions.connect(bidder).firstBid(auctionIndex, bidAmount);
    await bidTx.wait();

    const requestTokensNewBidder = await dai.connect(newBidder).requestTokens();
    await requestTokensNewBidder.wait();

    await expect(collateralAuctions.connect(newBidder).newBid(auctionIndex, bidAmount)).to.be.revertedWith("EMustBidHigher()");
  });

  it("Should pass if the new bid increase the highest bid by 0.0618%", async () => {
    const minersV2 = contracts.MinersV2.contract;
    const geniusV2 = contracts.GeniusV2.contract;
    const collateralAuctions = contracts.CollateralAuctions.contract;

    const [minerOwner, bidder, newBidder] = await ethers.getSigners();

    await geniusV2.connect(minerOwner).mintFree();
    await geniusV2.connect(bidder).mintFree();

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
    
    // const miner = await minersV2.minerStorage(minerOwner.address, 0);
    // console.log('Miner details:', miner);

    // Increment time by 10 days
    await ethers.provider.send("evm_increaseTime", [10 * 24 * 60 * 60]);
    await ethers.provider.send("evm_mine");

    const requestTokens = await dai.connect(minerOwner).requestTokens();
    await requestTokens.wait(1);
    // console.log("Dai Balance: ", await dai.balanceOf(minerOwner.address));

    const requestTokensBidder = await dai.connect(bidder).requestTokens();
    await requestTokensBidder.wait();

    const offerTx = await collateralAuctions.connect(minerOwner).offerMiner(0, dai.address, 1);    
    await offerTx.wait();

    // const auction = await collateralAuctions.collateralAuction(1);
    // console.log("Auction Highest Bid", BigInt(auction.highestBid));

    // const bidderBalance = await dai.balanceOf(bidder.address);
    // console.log("Bidder's balance: ", BigInt(bidderBalance));
    
    // Approve the exact bid amount using the bidder's signer
    const bidAmount = 50436300n * (10n ** 18n);

    const approveTx = await dai.connect(bidder).approve(collateralAuctions.address, bidAmount);
    await approveTx.wait();

    // const currentAllowance = await dai.allowance(bidder.address, collateralAuctions.address);
    // console.log("Current allowance:", BigInt(currentAllowance));

    const auctionIndex = 1;
    const bidTx = await collateralAuctions.connect(bidder).firstBid(auctionIndex, bidAmount);
    await bidTx.wait();

    const requestTokensNewBidder = await dai.connect(newBidder).requestTokens();
    await requestTokensNewBidder.wait();

    // increase the new bid more than (0.0618%)
    const newBidIncrease = BigInt(bidAmount) * BigInt(1000618n) / BigInt(1000000n)

    const approveTxNewBidder = await dai.connect(newBidder).approve(collateralAuctions.address, BigInt(newBidIncrease) + BigInt(100));
    await approveTxNewBidder.wait();

    // const newBidderAllowance = await dai.allowance(newBidder.address, collateralAuctions.address);
    // console.log("New bidder's allowance: ", BigInt(newBidderAllowance));

    await expect(collateralAuctions.connect(newBidder).newBid(auctionIndex, newBidIncrease)).to.emit(collateralAuctions, "CollateralAuctionBid");

    const auction = await collateralAuctions.collateralAuction(1);

    assert.equal(BigInt(auction.highestBid), BigInt(newBidIncrease));
  });

  it("Should pump the Collateral Vault by 0.01%", async () => {
    const minersV2 = contracts.MinersV2.contract;
    const geniusV2 = contracts.GeniusV2.contract;
    const collateralAuctions = contracts.CollateralAuctions.contract;

    const [minerOwner, bidder, newBidder] = await ethers.getSigners();

    await geniusV2.connect(minerOwner).mintFree();
    await geniusV2.connect(bidder).mintFree();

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
    
    // const miner = await minersV2.minerStorage(minerOwner.address, 0);
    // console.log('Miner details:', miner);

    // Increment time by 10 days
    await ethers.provider.send("evm_increaseTime", [10 * 24 * 60 * 60]);
    await ethers.provider.send("evm_mine");

    const requestTokens = await dai.connect(minerOwner).requestTokens();
    await requestTokens.wait(1);
    // console.log("Dai Balance: ", await dai.balanceOf(minerOwner.address));

    const requestTokensBidder = await dai.connect(bidder).requestTokens();
    await requestTokensBidder.wait();

    const offerTx = await collateralAuctions.connect(minerOwner).offerMiner(0, dai.address, 1);    
    await offerTx.wait();

    let auction = await collateralAuctions.collateralAuction(1);
    const initialFees = auction.biddingFees;
    assert.equal(initialFees.toString(), '0', "Initial fees should be 0");

    const bidAmount = 50436300n * (10n ** 18n);

    const approveTx = await dai.connect(bidder).approve(collateralAuctions.address, bidAmount);
    await approveTx.wait();

    const auctionIndex = 1;
    const bidTx = await collateralAuctions.connect(bidder).firstBid(auctionIndex, bidAmount);
    await bidTx.wait();

    auction = await collateralAuctions.collateralAuction(auctionIndex);
    console.log("Auction fee: ", BigInt(auction.biddingFees));

    const requestTokensNewBidder = await dai.connect(newBidder).requestTokens();
    await requestTokensNewBidder.wait();

    // increase the new bid by (0.0618%)
    const newBidIncrease = BigInt(bidAmount) * BigInt(1000618n) / BigInt(1000000n)

    const approveTxNewBidder = await dai.connect(newBidder).approve(collateralAuctions.address, BigInt(newBidIncrease) + BigInt(100));
    await approveTxNewBidder.wait();

    const newBidTx = await collateralAuctions.connect(newBidder).newBid(auctionIndex, newBidIncrease);
    await newBidTx.wait();

    const auction2 = await collateralAuctions.collateralAuction(auctionIndex);

    const receiving = (BigInt(auction.highestBid) * BigInt(9999n)) / BigInt(10000n) + BigInt(1n);
    const expectedFee = BigInt(auction.highestBid) - BigInt(receiving); 

    assert.equal(
      auction2.biddingFees.toString(),
      expectedFee.toString(),
      "Should accumulate 0.01% fee"
    );
  });
});
