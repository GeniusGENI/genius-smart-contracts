const { ethers } = require("hardhat");

describe("mintSummary", function () {
  let geniusMock, alice, bob;

  beforeEach(async function () {
    [deployer, alice, bob] = await ethers.getSigners();

    const latestBlock = await hre.ethers.provider.getBlock("latest");

    geniusMock = await ethers.getContractFactory("GeniusMock");

    geniusMock = await geniusMock.deploy(
      deployer.address,
      deployer.address,
      deployer.address,
      deployer.address,
      latestBlock.timestamp
    );
  });
  describe("startGeniusAuction", async () => {
    // multiplier = 1000
    it("Should revert if miner inactive", async () => {});
    it("Should revert if miner ends today", async () => {});
    it("Should revert if miner already auctioned", async () => {});
    it("Should store new auction", async () => {});
  });
  describe("auctionBid", async () => {
    it("Should revert if auction has ended", async () => {});
    it("Should revert bid is lower than highest bid", async () => {});
    it("Should revert bid if highest bid outbids itself", async () => {});
    it("Should transfer funds to dead address", async () => {});
    it("Should update relevant auction fields", async () => {});
    it("Should lower burned supply and mint the previous highest bidder their amount", async () => {});
  });
  describe("claimAuction", async () => {
    it("Should revert if auction is ongoing", async () => {});
    it("Should transfer ownership and update global values", async () => {});
  });
});
