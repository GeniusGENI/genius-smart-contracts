const { expect } = require("chai");
const { ethers } = require("hardhat");
const {deployAllContracts} = require('../utils/deploymentUtils');

describe("Local Deployment", function () {

  let contracts = {};
  let snapshotId;
  before(async function () {
    // deploy all contracts
    contracts = await deployAllContracts({verbose: true});
    // Take a snapshot after deployment
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  afterEach(async () => {
    // Revert to the snapshot
    await ethers.provider.send('evm_revert', [snapshotId]);
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  it("should deploy contracts, create a miner, move it to auction, and have another account bid on it", async function () {
    // Get the deployed contracts directly from contracts
    const minersV2 = contracts.MinersV2.contract;
    const geniusV2 = contracts.GeniusV2.contract;
    const auctionsV2 = contracts.AuctionHouseV2.contract;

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
