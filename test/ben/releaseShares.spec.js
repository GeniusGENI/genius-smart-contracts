const { ethers } = require("hardhat");
const { expect } = require("chai");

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
  describe("Release Shares", async () => {
    // multiplier = 1000
    it("Should ", async () => {
      expect(await geniusMock._geniusBonusMultiplier(1)).to.equal(10000)
    });
});
