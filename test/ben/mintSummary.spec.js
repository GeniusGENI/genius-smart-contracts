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
  describe("Multiplier", async () => {
    // multiplier = 1000
    it("Should get the correct first multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(4)).to.equal(100000)
    });
    // multiplier = 864.4
    it("Should get the correct second multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(8)).to.equal(86440)
    });
    // multiplier = 728.8
    it("Should get the correct third multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(12)).to.equal(72880)
    });
    // multiplier = 593.2
    it("Should get the correct fourth multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(16)).to.equal(59320)
    });
    // multiplier = 457.6
    it("Should get the correct fith multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(20)).to.equal(45760)
    });
    // multiplier = 322.0
    it("Should get the correct sixth multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(24)).to.equal(32200)
    });
    // multiplier = 186.4
    it("Should get the correct seventh multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(28)).to.equal(18640)
    });
    // multiplier = 50.8
    it("Should get the correct eight multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(32)).to.equal(5080)
    });
    // multiplier = 16.9
    it("Should get the correct ninth multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(33)).to.equal(1690)
    });
  });
  describe("Current Period Control flow", async () => {
    /**
     * conditions...
     * periodEnd == 0,
     * periodStart <= currentDay && currentDay <= periodEnd
     */
    it("Should go down this flow after day 33", async () => {});
    it("Should check period end zero condition, only update relevant mintSummary data", async () => {});
    it("Should check period start and period end conditions, only update relevant mintSummary data", async () => {});
  });
  describe("New Period Control flow", async () => {
    it("Should get the right next multiplier for period 1", async () => {});
    it("Should get the right next multiplier for period 5", async () => {});
    it("Should adjust values if it is day 33", async () => {});
    it("Should get the right next bonusLostForever, and set it to oa balance", async () => {});
    it("Should get emit a mint summary record using the previous mint summary data", async () => {});
    it("Should return the right value: multiplier * genius principal  ", async () => {});
  });
});
