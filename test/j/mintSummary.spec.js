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
    it("Should go down this flow after day 33", async () => {
      const currentDay = await geniusMock.getCurrentGeniusDay();

      await network.provider.send("evm_increaseTime", [
        (currentDay + 33) * 86400,
      ]);
      await network.provider.send("evm_mine");

      const legacyGenius = ethers.utils.parseEther((10).toString());
      const genius = ethers.utils.parseUnits((10).toString(), 9);

      await geniusMock._updateMintSummary(
        await geniusMock.getCurrentGeniusDay(),
        legacyGenius,
        genius
      );

      let mintSummary = await geniusMock.mintSummary();

      expect(mintSummary.periodEnd).to.equal(0);
      expect(mintSummary.bonusMultiplier).to.equal(169);

      // should check period end condition now
      await geniusMock._updateMintSummary(
        await geniusMock.getCurrentGeniusDay(),
        legacyGenius,
        genius
      );

      mintSummary = await geniusMock.mintSummary();

      expect(
        Number(ethers.utils.formatEther(mintSummary.actualBurned))
      ).to.equal(10);
    });
    it("Should check period start and period end conditions, only update relevant mintSummary data", async () => {
      const currentDay = await geniusMock.getCurrentGeniusDay();

      await network.provider.send("evm_increaseTime", [
        (currentDay + 1) * 86400,
      ]);
      await network.provider.send("evm_mine");

      const legacyGenius = ethers.utils.parseEther((10).toString());
      const genius = ethers.utils.parseUnits((10).toString(), 9);

      await geniusMock._updateMintSummary(
        await geniusMock.getCurrentGeniusDay(),
        legacyGenius,
        genius
      );

      const mintSummary = await geniusMock.mintSummary();

      expect(
        Number(ethers.utils.formatEther(mintSummary.actualBurned))
      ).to.equal(10);
    });
  });
  describe("New Period Control flow", async () => {
    it("Should get the right next multiplier for period start = 5", async () => {
      const currentDay = await geniusMock.getCurrentGeniusDay();

      await network.provider.send("evm_increaseTime", [
        (currentDay + 5) * 86400,
      ]);
      await network.provider.send("evm_mine");

      const legacyGenius = ethers.utils.parseEther((10).toString());
      const genius = ethers.utils.parseUnits((10).toString(), 9);

      await geniusMock._updateMintSummary(5, legacyGenius, genius);

      const mintSummary = await geniusMock.mintSummary();
      expect(Number(mintSummary.bonusMultiplier)).to.equal(8644);
      expect(
        Number(ethers.utils.formatEther(mintSummary.actualBurned))
      ).to.equal(10);
      expect(Number(mintSummary.periodStart)).to.equal(4);
      expect(Number(mintSummary.periodEnd)).to.equal(7);
    });
    it("Should get the right next bonusLostForever, and set it to oa balance", async () => {
      // following the spreadsheet values
      // 1-4 days, 33M LGENI get burned
      const currentDay = await geniusMock.getCurrentGeniusDay();

      await network.provider.send("evm_increaseTime", [
        (currentDay + 1) * 86400,
      ]);
      await network.provider.send("evm_mine");

      let legacyGenius = ethers.utils.parseEther((33300000).toString());
      let genius = ethers.utils.parseUnits((33300000).toString(), 9);

      await geniusMock._updateMintSummary(
        await geniusMock.getCurrentGeniusDay(),
        legacyGenius,
        genius
      );

      let mintSummary = await geniusMock.mintSummary();
      expect(
        Number(ethers.utils.formatEther(mintSummary.actualBurned))
      ).to.equal(33300000);

      // fast forward to day 5, 500k is burned in this period
      await network.provider.send("evm_increaseTime", [
        (currentDay + 4) * 86400,
      ]);
      await network.provider.send("evm_mine");

      legacyGenius = ethers.utils.parseEther((500000).toString());
      genius = ethers.utils.parseUnits((500000).toString(), 9);

      await geniusMock._updateMintSummary(
        await geniusMock.getCurrentGeniusDay(),
        legacyGenius,
        genius
      );

      mintSummary = await geniusMock.mintSummary();
      const oaMintableBalance =
        await geniusMock.oaLegacyGeniusMintableBalance();

      expect(Number(mintSummary.bonusLostForever)).to.equal(
        Number(230520000000000000)
      );
      expect(Number(oaMintableBalance)).to.equal(Number(230520000000000000));
    });
    it("Should return correct values for days 0-3", async () => {
      /**
       * This is done to validate correct outputs
       */
      let currentDay = await geniusMock.getCurrentGeniusDay();
      expect(Number(currentDay)).to.equal(0);

      let legacyGenius = ethers.utils.parseEther((1000).toString());
      let genius = ethers.utils.parseUnits((1000).toString(), 9);

      let res = await geniusMock.callStatic._updateMintSummary(
        currentDay,
        legacyGenius,
        genius
      );

      // 1000 multiplier day 0-3
      // note that the multiplication by 10 is due to precision
      // it is divided by 10 in the mintGeniusMiner function
      expect(Number(ethers.utils.formatUnits(res, 9))).to.equal(1_000_000 * 10);

      // fast forward to day 1
      await network.provider.send("evm_increaseTime", [86400]);
      await network.provider.send("evm_mine");

      currentDay = await geniusMock.getCurrentGeniusDay();
      expect(Number(currentDay)).to.equal(1);

      res = await geniusMock.callStatic._updateMintSummary(
        currentDay,
        legacyGenius,
        genius
      );

      // 1000 multiplier day 0-3
      // note that the multiplication by 10 is due to precision
      // it is divided by 10 in the mintGeniusMiner function
      expect(Number(ethers.utils.formatUnits(res, 9))).to.equal(1_000_000 * 10);

      // fast forward to day 2
      await network.provider.send("evm_increaseTime", [86400]);
      await network.provider.send("evm_mine");

      currentDay = await geniusMock.getCurrentGeniusDay();
      expect(Number(currentDay)).to.equal(2);

      res = await geniusMock.callStatic._updateMintSummary(
        currentDay,
        legacyGenius,
        genius
      );

      // 1000 multiplier day 0-3
      // note that the multiplication by 10 is due to precision
      // it is divided by 10 in the mintGeniusMiner function
      expect(Number(ethers.utils.formatUnits(res, 9))).to.equal(1_000_000 * 10);

      // fast forward to day 3
      await network.provider.send("evm_increaseTime", [86400]);
      await network.provider.send("evm_mine");

      currentDay = await geniusMock.getCurrentGeniusDay();
      expect(Number(currentDay)).to.equal(3);

      res = await geniusMock.callStatic._updateMintSummary(
        currentDay,
        legacyGenius,
        genius
      );

      // 1000 multiplier day 0-3
      // note that the multiplication by 10 is due to precision
      // it is divided by 10 in the mintGeniusMiner function
      expect(Number(ethers.utils.formatUnits(res, 9))).to.equal(1_000_000 * 10);
      // fast forward to day 4
      await network.provider.send("evm_increaseTime", [86400]);
      await network.provider.send("evm_mine");

      currentDay = await geniusMock.getCurrentGeniusDay();
      expect(Number(currentDay)).to.equal(4);

      res = await geniusMock.callStatic._updateMintSummary(
        currentDay,
        legacyGenius,
        genius
      );

      // 1000 multiplier day 0-3
      // 
      expect(Number(ethers.utils.formatUnits(res, 9))).to.equal(864_400 * 10);
    });
  });
});
