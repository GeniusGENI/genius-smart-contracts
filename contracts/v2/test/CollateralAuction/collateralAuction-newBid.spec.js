const { expect } = require("chai");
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

  it("should do stuff", async () => {
    const minersV2 = contracts.MinersV2.contract;
    const geniusV2 = contracts.GeniusV2.contract;
    const collateralAuctions = contracts.CollateralAuctions.contract;

    const [minerOwner, bidder] = await ethers.getSigners();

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
    
    const miner = await minersV2.minerStorage(minerOwner.address, 0);
    console.log('Miner details:', miner);

    // Increment time by 10 days
    await ethers.provider.send("evm_increaseTime", [10 * 24 * 60 * 60]);
    await ethers.provider.send("evm_mine");

    const requestTokens = await dai.connect(minerOwner).requestTokens();
    await requestTokens.wait(1);
    console.log("Dai Balance: ", await dai.balanceOf(minerOwner.address));

    const requestTokensBidder = await dai.connect(bidder).requestTokens();
    await requestTokensBidder.wait(1);

    const offerTx = await collateralAuctions.connect(minerOwner).offerMiner(0, dai.address, 1);    
    await offerTx.wait();

    const auction = await collateralAuctions.collateralAuction(1);
    console.log("Auction",auction.highestBid.toString());
    console.log("Auction Collateral Address: ", auction.collateral);

    const bidderBalance = await dai.balanceOf(bidder.address);
    console.log("Bidder's balance: ", bidderBalance.toString());

    console.log("Dai address: ", dai.address);
    
    // Approve the exact bid amount using the bidder's signer
    const bidAmount = 125n * (10n ** 18n); // Correct: 12.5 million DAI (1.25e25)

    const approveTx = await dai.connect(bidder).approve(collateralAuctions.address, bidAmount);
    await approveTx.wait();

    const currentAllowance = await dai.allowance(bidder.address, collateralAuctions.address);
    console.log("Current allowance:", currentAllowance.toString());

    const auctionIndex = 1;
    const bidTx = await collateralAuctions.connect(bidder).firstBid(auctionIndex, bidAmount);
    await bidTx.wait();

    console.log("Bid Placed");
  });

});
