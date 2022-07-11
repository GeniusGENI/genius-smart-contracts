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
    let bob;
    let origin;
    let legacyGenius;
    let originPrivileged;
    let sally;

    it("deploys contracts", async () => {
      [deployer, alice, origin, originPrivileged, legacyGenius, bob, sally] =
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

      it("should provide correct results for 100 day preiod", async () => {
        // 10 days for bob
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 10 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 10 day summary: ", balance);

        // 20 more days for bob
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 20 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 20 day summary: ", balance);

        // 30 more days for bob 
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 30 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 30 day summary: ", balance);

        // 40 more days for bob 
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 40 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 40 day summary: ", balance);

        // 50 more days for bob 
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 50 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 50 day summary: ", balance);

        // 60 more days for bob 
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 60 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 60 day summary: ", balance);

        // 70 more days for bob 
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 70 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 70 day summary: ", balance);

        // 80 more days for bob 
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 80 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 80 day summary: ", balance);

        // 90 more days for bob 
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 90 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 90 day summary: ", balance);

        // 100 more days for bob 
        await ethers.provider.send("evm_increaseTime", [86400 * 10]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();

        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(bob)._summarizeGeniusDay();
        balance = await genius.balanceOf(bob.address);

        console.log("bob balance after 100 day summary: ", balance);

        let summary100days = await genius.get100DaySummary(0);
        console.log("100 day summary period 0: ", summary100days);

      });

      it("should provide correct results for 1000 day period", async () => {
        // 100 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(1);
        console.log("100 day summary period 1: ", summary100days);

        // 200 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(2);
        console.log("100 day summary period 2: ", summary100days);

        // 300 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(3);
        console.log("100 day summary period 3: ", summary100days);

        // 400 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(4);
        console.log("100 day summary period 4: ", summary100days);

        // 500 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(5);
        console.log("100 day summary period 5: ", summary100days);

        // 600 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(6);
        console.log("100 day summary period 6: ", summary100days);

        // 700 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(7);
        console.log("100 day summary period 7: ", summary100days);

        // 808 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(8);
        console.log("100 day summary period 8: ", summary100days);

        // 900 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(9);
        console.log("100 day summary period 9: ", summary100days);

        // 1000 more days
        await ethers.provider.send("evm_increaseTime", [86400 * 100]);
        await ethers.provider.send("evm_mine");

        geniusDay = await genius.getCurrentGeniusDay();
        console.log("geniusDay after 100 day forward: ", geniusDay);

        await genius.connect(sally)._summarizeGeniusDay();

        summary100days = await genius.get100DaySummary(10);
        console.log("100 day summary period 10: ", summary100days);

        let summary1000days = await genius.get1000DaySummary(0);
        console.log("1000 day summary period 0: ", summary1000days);
        
        
      });
  });

  describe("summary edge cases", function () {
    let result;
    let mockResult;
    let tree;
    let mockTree;
    let deployer;
    let genius;
    let geniusMock;
    let alice;
    let bob;
    let origin;
    let legacyGenius;
    let originPrivileged;
    let sally;

    it("deploys contracts", async () => {
      [deployer, alice, origin, originPrivileged, legacyGenius, bob, sally] =
        await ethers.getSigners();
      // deploy token contract

      genius = await (
        await ethers.getContractFactory("Genius")
      ).deploy(originPrivileged.address, origin.address, legacyGenius.address);
    });

    it("does 10 day summary on day 11", async () => {
      let geniusDay = await genius.getCurrentGeniusDay();
      console.log("currentGeniusDay : ", geniusDay);
    });
  });
});
