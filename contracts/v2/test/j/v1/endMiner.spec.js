const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse } = require("../../../utils");

describe("End Miner", function () {
  let deployer, alice;

  beforeEach(async function () {
    [deployer, alice] = await ethers.getSigners();

    genius = await ethers.getContractFactory("Genius");
    auctionHouse = await ethers.getContractFactory("GeniusAuctionHouse");
    calendar = await ethers.getContractFactory("Calendar");

    genius = await genius.deploy(
      deployer.address,
      deployer.address,
      deployer.address
    );

    calendar = await calendar.deploy(genius.address);

    await genius.setCalendarContract(calendar.address)

    auctionHouse = await auctionHouse.deploy(genius.address);

    await genius.setAuctionContract(auctionHouse.address);

    await genius.approve(genius.address, parse("10000000", 9));

    await genius.transferToTest(deployer.address, parse("100000000", 9));
    await genius.transferToTest(alice.address, parse("100000000", 9));
  });
  it("Should revert if auction is active", async () => {
    await genius.newGeniusMiner(parse("1000", 9), false, 90);

    await network.provider.send("evm_increaseTime", [80 * 86400]);
    await network.provider.send("evm_mine");

    await auctionHouse.startGeniusAuction(0);

    let auction = await auctionHouse.getGeniusAuction(0);

    expect(auction.active).to.equal(true);
    expect(auction.highestBid).to.equal(0);

    await auctionHouse
      .connect(alice)
      .auctionBid(deployer.address, 0, parse("100", 9));

    await expect(
      genius.endMiner(deployer.address, 0, false)
    ).to.be.revertedWith("Auctioned");
  }),
    it("Should remove auction from auction pool if auction has no bids", async () => {
      await genius.newGeniusMiner(parse("1000", 9), false, 90);

      await network.provider.send("evm_increaseTime", [80 * 86400]);
      await network.provider.send("evm_mine");

      await auctionHouse.startGeniusAuction(0);

      let auction = await auctionHouse.getGeniusAuction(0);

      expect(auction.active).to.equal(true);
      expect(auction.highestBid).to.equal(0);

      await genius.endMiner(deployer.address, 0, false);

      await expect(auctionHouse._auctionPool(0)).to.be.reverted;
    }),
    it("Should cancel simple miner end if within blackout period", async () => {
      await genius.newGeniusMiner(parse("1000", 9), false, 108);

      await network.provider.send("evm_increaseTime", [6 * 86400]);
      await network.provider.send("evm_mine");

      await expect(
        genius.endMiner(deployer.address, 0, false)
      ).to.be.revertedWith("Blackout Days");
    });
  it("Should end simple miner on time", async () => {
    await genius.newGeniusMiner(parse("1000", 9), false, 1);

    await network.provider.send("evm_increaseTime", [1 * 86400]);
    await network.provider.send("evm_mine");

    await genius.endMiner(deployer.address, 0, false);
  });

  it("Should end simple miner late", async () => {
    await genius.newGeniusMiner(parse("1000", 9), false, 1);

    await network.provider.send("evm_increaseTime", [9 * 86400]);
    await network.provider.send("evm_mine");

    await genius.endMiner(deployer.address, 0, false);
  });
});
