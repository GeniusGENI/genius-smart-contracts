const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("genius.sol - summary tests", async () => {

  describe("summary execution", function () {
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
      //1 day forward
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

      //2nd day forward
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
        //3rd day forward
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius._summarizeGeniusDay();

        //4th day forward
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius._summarizeGeniusDay();

        //5th day forward
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius._summarizeGeniusDay();

        //6th day forward
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius._summarizeGeniusDay();

        //7th day forward
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius._summarizeGeniusDay();

        //8th day forward
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius._summarizeGeniusDay();

        //9th day forward
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius._summarizeGeniusDay();

        //10th day forward
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius.connect(alice)._summarizeGeniusDay();

        geniusDay = await genius.getCurrentGeniusDay();
        _geniusDay = await genius._geniusDay();
        reservedSupply = await genius._reservedSupply();

        console.log("reservedSupply() : ", reservedSupply);
        console.log("genius day after 8 day forward: ", geniusDay);
        console.log("geniusDay(global) after 8 day forward: ", _geniusDay);

        let geniusBalance = await genius.balanceOf(alice.address);
        console.log("genius balance after 9th day summary :", geniusBalance);

        let summaryDay = await genius.getDaySummary(9);
        console.log("geniusDaySummary day 9 :", summaryDay);

         //11th day forward
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius.connect(alice)._summarizeGeniusDay();

        summaryDay = await genius.getDaySummary(9);
        console.log("geniusDaySummary day 9 :", summaryDay);

        summaryDay = await genius.getDaySummary(1);
        console.log("geniusDaySummary day 1 :", summaryDay);

        let summary10day = await genius.get10DaySummary(0);
        console.log("genius 10 day period 0: ", summary10day);

        geniusBalance = await genius.balanceOf(alice.address);
        console.log("genius balance after 10 day summary :", geniusBalance);
      });

      it("should provide correct results for 100 day preiod", async () => {});
      it("should provide correct results for 1000 day period", async () => {});
  });
});
