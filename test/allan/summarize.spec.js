const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("summary tests", async () => {
  describe("summaries up to 10", function () {
    let result;
    let mockResult;
    let tree;
    let mockTree;
    let deployer;
    let genius;
    let geniusMock;
    let alice;
    let origin;
    let legacyGenius;
    let originPrivileged;

    it("deploys contracts", async () => {
      [deployer, alice, origin, originPrivileged, legacyGenius] =
        await ethers.getSigners();
      // deploy token contract

      genius = await (
        await ethers.getContractFactory("Genius")
      ).deploy(originPrivileged.address, origin.address, legacyGenius.address);
    });

    it("Summarize w/ dummy data", async () => {
      let reservedSupply = await genius._reservedSupply();

      console.log("reservedSupply : ", reservedSupply);
      expect(reservedSupply).to.be.equal("240000000000000000000");
    });

    it("forwards time properly", async () => {
      await ethers.provider.send("evm_increaseTime", [86400]);
      await ethers.provider.send("evm_mine");

      let geniusDay = await genius.getCurrentGeniusDay();

      expect(geniusDay).to.be.equal("1");

      let _geniusDay = await genius._geniusDay();

      console.log("_geniusDay: ", _geniusDay);
    });

    it("should provide correct results for summarizeGeniusDay()", async () => {
      await genius._summarizeGeniusDay();

      let shareRate = await genius._shareRate();

      console.log("_shareRate: ", shareRate);

      _geniusDay = await genius._geniusDay();

      console.log("_geniusDay after summarize: ", _geniusDay);

      reservedSupply = await genius._reservedSupply();

      console.log("reservedSupply after day 0: ", reservedSupply);

      await ethers.provider.send("evm_increaseTime", [86400]);
      await ethers.provider.send("evm_mine");

      await genius._summarizeGeniusDay();

      shareRate = await genius._shareRate();
      reservedSupply = await genius._reservedSupply();
      _geniusDay = await genius._geniusDay();
      let burnedSupply = await genius._burnedSupply();

      console.log("_shareRate after day 1 :", shareRate);
      console.log("reservedSupply after day 1: ", reservedSupply);
      console.log("_burnedSupply after day 1: ", burnedSupply);
      console.log("_geniusDay after day 1 : ", _geniusDay);
    }),
      it("should provide correct results for 10 day period", async () => {
        await ethers.provider.send("evm_increaseTime", [86400 * 8]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        _geniusDay = await genius._geniusDay();
        reservedSupply = await genius._reservedSupply();

        console.log("reservedSupply() : ", reservedSupply);
        console.log("genius day after 8 day forward: ", geniusDay);
        console.log("geniusDay(global) after 8 day forward: ", _geniusDay);
      });
  });
});
