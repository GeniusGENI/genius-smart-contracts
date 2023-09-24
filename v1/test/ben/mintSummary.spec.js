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
      expect(await geniusMock._geniusBonusMultiplier(1)).to.equal(10000);
    });
    // multiplier = 864.4
    it("Should get the correct second multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(5)).to.equal(8644);
    });
    // multiplier = 728.8
    it("Should get the correct third multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(9)).to.equal(7288);
    });
    // multiplier = 593.2
    it("Should get the correct fourth multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(13)).to.equal(5932);
    });
    // multiplier = 457.6
    it("Should get the correct fith multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(17)).to.equal(4576);
    });
    // multiplier = 322.0
    it("Should get the correct sixth multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(21)).to.equal(3220);
    });
    // multiplier = 186.4
    it("Should get the correct seventh multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(25)).to.equal(1864);
    });
    // multiplier = 50.8
    it("Should get the correct eight multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(29)).to.equal(508);
    });
    // multiplier = 16.9
    it("Should get the correct ninth multipler", async () => {
      expect(await geniusMock._geniusBonusMultiplier(33)).to.equal(169);
    });
  });
  describe("Current Period Control flow", async () => {
    /**
     * conditions...
     * periodEnd == 0,
     * periodStart <= currentDay && currentDay <= periodEnd
     */

    it("Should go down this flow after day 33", async () => {
      //add "adjust values"
      //input for current day == 33
      //write
      //expect mintSummary.periodEnd = 0;
      //expect mintSummary.bonusMulti = 169;
      //expect mintedGeni == 169 * input for mintedGenius;
      expect(await geniusMock._updateMintSummary(0, 100, 1)).to.equal(169);
      //expect(await geniusMock.)
    });
    it("Should check period end zero condition, only update relevant mintSummary data", async () => {
      //check for correct stoppage of flow after running/setting day 33 as period end
    });
    it("Should check period start and period end conditions, only update relevant mintSummary data", async () => {
      //checking to see if the dates are in range
      //check legacyGenius is updated correctly
      //check that mintedGenius * mintSum.bonusMulti is correct;
    });
  });
  describe("New Period Control flow", async () => {
    it("Should get the right next multiplier for period 1", async () => {
      //if not in range and not zero, new range is there
      //has to get next bonus multiplier and assign it
      //Use getter to check math on new mintSummary
    });
    it("Should get the right next multiplier for period 5", async () => {
      //if not in range and not zero, new range is there
      //has to get next bonus multiplier and assign it
      //Use getter to check math on new mintSummary
    });
    it("Should get the right next bonusLostForever, and set it to oa balance", async () => {
      //479-484
      //check math is correct here
    });
    it("Should get emit a mint summary record using the previous mint summary data", async () => {
      //call function
      //expect thing
    });
  });
});
