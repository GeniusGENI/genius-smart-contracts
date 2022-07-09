const { ethers } = require("hardhat");
const { expect } = require("chai");
const BigNumber = require("bignumber.js");

describe("AuctionHouse", function () {
  let geniusMock, alice, bob;

  beforeEach(async function () {
    [deployer, alice, bob, charlie] = await ethers.getSigners();

    const latestBlock = await hre.ethers.provider.getBlock("latest");

    geniusMock = await ethers.getContractFactory("GeniusMock");
    auctionHouse = await ethers.getContractFactory("GeniusAuctionHouse");

    geniusMock = await geniusMock.deploy(
      deployer.address,
      deployer.address,
      deployer.address,
      alice.address,
      latestBlock.timestamp
    );

    auctionHouse = await auctionHouse.deploy(geniusMock.address);

    await geniusMock.setAuctionContract(auctionHouse.address);

    await geniusMock
      .connect(alice)
      .approve(
        geniusMock.address,
        ethers.utils.parseUnits((10000000).toString(), 9)
      );

    await geniusMock
      .connect(bob)
      .approve(
        geniusMock.address,
        ethers.utils.parseUnits((10000000).toString(), 9)
      );

    await geniusMock
      .connect(charlie)
      .approve(
        geniusMock.address,
        ethers.utils.parseUnits((10000000).toString(), 9)
      );

    await geniusMock
      .connect(alice)
      .newGeniusMiner(ethers.utils.parseUnits((10000).toString(), 9), 0, 90);

    await geniusMock
      .connect(alice)
      .transfer(bob.address, ethers.utils.parseUnits((12000).toString(), 9));

    await geniusMock
      .connect(alice)
      .transfer(
        charlie.address,
        ethers.utils.parseUnits((12000).toString(), 9)
      );

    await geniusMock
      .connect(bob)
      .approve(
        auctionHouse.address,
        ethers.utils.parseUnits((19000).toString(), 9)
      );

    await geniusMock
      .connect(alice)
      .approve(
        auctionHouse.address,
        ethers.utils.parseUnits((19000).toString(), 9)
      );

    await geniusMock
      .connect(charlie)
      .approve(
        auctionHouse.address,
        ethers.utils.parseUnits((12000).toString(), 9)
      );
  });
  describe("startGeniusAuction", async () => {
    it("Should revert if miner ends today", async () => {
      await network.provider.send("evm_increaseTime", [62294400]);
      await network.provider.send("evm_mine");

      await expect(
        auctionHouse.connect(alice).startGeniusAuction(0)
      ).to.be.revertedWith("Miner has ended");
    });
    it("Should revert if miner already auctioned", async () => {
      await auctionHouse.connect(alice).startGeniusAuction(0);

      await expect(
        auctionHouse.connect(alice).startGeniusAuction(0)
      ).to.be.revertedWith("Already auctioned");
    });
    it("Should store new auction", async () => {
      await auctionHouse.connect(alice).startGeniusAuction(0);
      const latestBlock = await hre.ethers.provider.getBlock("latest");

      const auction = await auctionHouse.getGeniusAuction(alice.address, 0);
      const miner = await geniusMock.getGeniusMiner(alice.address, 0);

      expect(miner.auctioned).to.equal(true);
      expect(auction.owner).to.equal(alice.address);
      expect(auction.highestBidder).to.equal(
        "0x0000000000000000000000000000000000000000"
      );
      expect(auction.active).to.equal(true);
      expect(auction.end).to.equal(0);
    });
  });
  describe("getGeniusAuctionState", async () => {
    it("Should locate a miner's auction after instantiation", async () => {
      await geniusMock
        .connect(alice)
        .newGeniusMiner(ethers.utils.parseUnits((1).toString(), 9), 0, 90);

      await geniusMock
        .connect(bob)
        .newGeniusMiner(ethers.utils.parseUnits((1).toString(), 9), 0, 90);

      await geniusMock
        .connect(charlie)
        .newGeniusMiner(ethers.utils.parseUnits((1).toString(), 9), 0, 90);

      await geniusMock
        .connect(charlie)
        .newGeniusMiner(ethers.utils.parseUnits((1).toString(), 9), 0, 90);

      await auctionHouse.connect(alice).startGeniusAuction(1);
      await auctionHouse.connect(bob).startGeniusAuction(0);
      await expect(
        auctionHouse.connect(bob).startGeniusAuction(1)
      ).to.be.revertedWith(
        "panic code 0x32 (Array accessed at an out-of-bounds or negative index)"
      );
      await auctionHouse.connect(charlie).startGeniusAuction(0);
      await auctionHouse.connect(charlie).startGeniusAuction(1);

      const aliceAuction = await auctionHouse.getGeniusAuctionState(
        alice.address,
        1
      );
      const bobAuction = await auctionHouse.getGeniusAuctionState(bob.address, 0);
      const charlieAuction = await auctionHouse.getGeniusAuctionState(
        charlie.address,
        1
      );

      const emptyAuction = await auctionHouse.getGeniusAuctionState(charlie.address, 5)

      console.log(emptyAuction)

      expect(aliceAuction.active).to.equal(true)
      expect(bobAuction.active).to.equal(true)
      expect(charlieAuction.active).to.equal(true)
      expect(emptyAuction.active).to.equal(false)

    });
  });
  describe("auctionBid", async () => {
    it("Should revert bid is lower than highest bid", async () => {
      await auctionHouse.connect(alice).startGeniusAuction(0);

      await expect(
        auctionHouse
          .connect(bob)
          .auctionBid(
            alice.address,
            0,
            ethers.utils.parseUnits((100).toString(), 9)
          )
      ).to.be.revertedWith("Bid too low");

      await expect(
        auctionHouse
          .connect(bob)
          .auctionBid(
            alice.address,
            0,
            ethers.utils.parseUnits((10).toString(), 9)
          )
      ).to.be.revertedWith("Bid too low");
    });
    it("Should revert if auction has ended", async () => {
      await auctionHouse.connect(alice).startGeniusAuction(0);

      await auctionHouse
        .connect(bob)
        .auctionBid(
          alice.address,
          0,
          ethers.utils.parseUnits((1200).toString(), 9)
        );

      await network.provider.send("evm_increaseTime", [62294400]);
      await network.provider.send("evm_mine");

      await expect(
        auctionHouse
          .connect(charlie)
          .auctionBid(
            alice.address,
            0,
            ethers.utils.parseUnits((1300).toString(), 9)
          )
      ).to.be.revertedWith("Auction ended");
    });
    it("Should revert bid if highest bid outbids itself", async () => {
      await auctionHouse.connect(alice).startGeniusAuction(0);

      await expect(
        auctionHouse.connect(alice).auctionBid(alice.address, 0, 10000000000000)
      ).to.be.revertedWith("Bid against self");
    });
    it("Should transfer funds to dead address and update relevant auction and miner fields", async () => {
      await auctionHouse.connect(alice).startGeniusAuction(0);

      const initialAuction = await auctionHouse.getGeniusAuction(
        alice.address,
        0
      );
      await auctionHouse
        .connect(bob)
        .auctionBid(
          alice.address,
          0,
          ethers.utils.parseUnits((10000).toString(), 9)
        );

      expect(
        await geniusMock.balanceOf("0x000000000000000000000000000000000000dEaD")
      ).to.equal(ethers.utils.parseUnits((10000).toString(), 9));

      const auction = await auctionHouse.getGeniusAuction(alice.address, 0);

      expect(auction.highestBidder).to.equal(bob.address);
      expect(auction.highestBid).to.equal(auction.firstBid);
      expect(await geniusMock._burnedSupply()).to.equal(
        Number(ethers.utils.parseUnits((10000).toString(), 9)) -
          Number(initialAuction.highestBid)
      );
    });
    it("Should increase time if the auction is within 5 minutes of closing", async () => {
      await auctionHouse.connect(alice).startGeniusAuction(0);

      await auctionHouse
        .connect(bob)
        .auctionBid(
          alice.address,
          0,
          ethers.utils.parseUnits((10000).toString(), 9)
        );
      const auction = await auctionHouse.getGeniusAuction(alice.address, 0);

      // 4 minutes before the end of the auction
      await network.provider.send("evm_increaseTime", [86300]);
      await network.provider.send("evm_mine");

      await auctionHouse
        .connect(charlie)
        .auctionBid(
          alice.address,
          0,
          ethers.utils.parseUnits((12000).toString(), 9)
        );

      const auctionAfter = await auctionHouse.getGeniusAuction(
        alice.address,
        0
      );

      const latestBlock = await hre.ethers.provider.getBlock("latest");

      // note: hardhat can be weird with time tests, here the end time is only increased by one minute.
      // TODO investigate why this is.
      expect(auctionAfter.end - latestBlock.timestamp).to.equal(300);
    });
  });
  describe("claimAuction", async () => {
    it("Should revert if auction is ongoing, or first bid hasnt been placed", async () => {
      await auctionHouse.connect(alice).startGeniusAuction(0);

      await expect(
        auctionHouse.connect(alice).claimAuction(alice.address, 0)
      ).to.be.revertedWith("Invalid auction");
    });
    it("Should transfer ownership and update global values", async () => {
      const aliceBeforeBalance = await geniusMock.balanceOf(alice.address);
      // gather globals before the auction happens
      const beforeBurnedSupply = await geniusMock._burnedSupply();

      const beforeMiner = await geniusMock.getGeniusMiner(alice.address, 0);

      await auctionHouse.connect(alice).startGeniusAuction(0);

      let auction = await auctionHouse.getGeniusAuction(alice.address, 0);
      expect(auction.firstBid).to.equal(901699437494);

      await auctionHouse
        .connect(bob)
        .auctionBid(
          alice.address,
          0,
          ethers.utils.parseUnits((11000).toString(), 9)
        );

      await auctionHouse
        .connect(charlie)
        .auctionBid(
          alice.address,
          0,
          ethers.utils.parseUnits((12000).toString(), 9)
        );

      await network.provider.send("evm_increaseTime", [86000]);
      await network.provider.send("evm_mine");

      auction = await auctionHouse.getGeniusAuction(alice.address, 0);
      const latestBlock = await hre.ethers.provider.getBlock("latest");

      await network.provider.send("evm_increaseTime", [1000]);
      await network.provider.send("evm_mine"); // at this point, bob can claim

      await auctionHouse.connect(bob).claimAuction(alice.address, 0);

      // check alice's old miner for zero value start day
      const afterAliceMiner = await geniusMock.getGeniusMiner(alice.address, 0);
      expect(afterAliceMiner.startDay).to.equal(0);

      // check bob new miners data is equivalent to alice's old miner data
      const charliesNewMiner = await geniusMock.getGeniusMiner(
        charlie.address,
        0
      );

      expect(charliesNewMiner.principal).to.equal(beforeMiner.principal);
      expect(charliesNewMiner.rewardShares).to.equal(beforeMiner.rewardShares);
      expect(charliesNewMiner.promiseDays).to.equal(beforeMiner.promiseDays);
      expect(charliesNewMiner.shareRate).to.equal(beforeMiner.shareRate);
      expect(charliesNewMiner.lemClaimDay).to.equal(beforeMiner.lemClaimDay);
      expect(charliesNewMiner.policy).to.equal(beforeMiner.policy);
      expect(charliesNewMiner.auctioned).to.equal(false);

      const afterOABlanace = await geniusMock._oaMintableBalanace();
      const afterPenalties = await geniusMock._penaltyCounter();

      expect(afterOABlanace).to.equal(1061939330033);
      expect(afterPenalties).to.equal(1718253929980);
      // 901699437494 alice's initial bid (see spreadsheet)
      // 3819660112501 seller amount (see spreadsheet)
      // alice is awarded the seller liquidity upon miner transfer
      expect(await geniusMock.balanceOf(alice.address)).to.equal(
        Number(aliceBeforeBalance) + 3819660112501
      );

      // 4498447189992 burn amount (see spreadsheet)
      /* this becomes more complex as there are two bids; simulation data ?
      expect(await geniusMock._burnedSupply()).to.equal(
        beforeBurnedSupply - auction.highestBid + 4498447189992 - 3819660112501
      );
      */

      // 240000104721359549995 ---> initial total supply + seller amount (3819660112501) + bobs's bid amount (901699437494)
      expect(await geniusMock.totalSupply()).to.equal("240000104721359549995");
    });
  });
});
