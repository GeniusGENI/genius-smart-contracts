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

    it("summarizes for first 10 day period", async () => {
      expect(await genius.geniusDay()).to.equal("0");

      await ethers.provider.send("evm_increaseTime", [86400]);
      await ethers.provider.send("evm_mine");

      console.log("currentGeniusDay after 1 day forward: ", await genius.getCurrentGeniusDay());

      await genius.connect(sally).makeGeniusDaySummary(5);
      expect(await genius.balanceOf(sally.address)).to.equal("10000000000000");

      expect(await genius.shareRate()).to.equal("2619652022737");

      console.log("genius day 1 summary : ", await genius.getDaySummary(0));

      await ethers.provider.send("evm_increaseTime", [86400 * 9]);
      await ethers.provider.send("evm_mine");

      await genius.connect(bob).makeGeniusDaySummary(9);
      expect(await genius.balanceOf(bob.address)).to.equal("90000000000000");

      console.log("currentgeniusDay after 9 day forward: ", await genius.getCurrentGeniusDay());

      await genius.connect(bob).makeGenius10DaySummary(5);
      expect(await genius.balanceOf(bob.address)).to.equal("100000000000000");
      console.log("genius 10 day summary 1 : ", await genius.get10DaySummary(0));

      expect(await genius.geniusDay()).to.equal("10");
      expect(await genius.getCurrentGeniusDay()).to.equal("10");

    });

    it("summarizes first 40 day periods", async () => {
      expect(await genius.geniusDay()).to.equal("10");
      expect(await genius.getCurrentGeniusDay()).to.equal("10");

      await ethers.provider.send("evm_increaseTime", [86400 * 20]);
      await ethers.provider.send("evm_mine");

      expect(await genius.getCurrentGeniusDay()).to.equal("30");

      await genius.connect(alice).makeGeniusDaySummary(40);
      expect(await genius.balanceOf(alice.address)).to.equal("200000000000000");

      await genius.connect(alice).makeGenius10DaySummary(6);
      expect(await genius.balanceOf(alice.address)).to.equal("220000000000000");
      for(i = 10; i < 20; i++) {
        console.log("genius day summary " + i + " : ", await genius.getDaySummary(i));
      }
      console.log("genius 10 day summary 2: ", await genius.get10DaySummary(1));
      console.log("genius 10 day summary 3: ", await genius.get10DaySummary(2));
      console.log("genius 10 day summary 4: ", await genius.get10DaySummary(3));
      console.log("genius 10 day summary 5: ", await genius.get10DaySummary(4));
  });


  // it("summarizes for first 100 day period", async () => {
  //     expect(await genius.getCurrentGeniusDay()).to.equal("40");

  //     await ethers.provider.send("evm_increaseTime", [86400 * 60]);
  //     await ethers.provider.send("evm_mine");

  //     await genius.makeGeniusDaySummary(30);
  //     await genius.makeGeniusDaySummary(30);
  //     expect(await genius.getCurrentGeniusDay()).to.equal("100");

  //     await genius.makeGenius100DaySummary(5);

  //     console.log("100 period summary 1: ", await genius.get100DaySummary(0));


  // });

  // it("summarizes for first 10 100 day periods", async () => {
  //     expect(await genius.getCurrentGeniusDay()).to.equal("100");

  //     await ethers.provider.send("evm_increaseTime", [86400 * 900]);
  //     await ethers.provider.send("evm_mine");

  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     await genius.makeGeniusDaySummary(50);
  //     console.log("geniusDay : ", await genius.geniusDay());
  //     console.log("currentGeniusDay : ", await genius.getCurrentGeniusDay());
  //     await genius.makeGenius100DaySummary(5);
  //     await genius.makeGenius100DaySummary(5);
  //     console.log("genius 100 day summary 8: ", await genius.get100DaySummary(8));

  //     console.log("genius 100 day summary 9: ", await genius.get100DaySummary(9));
  //     console.log("genius 100 day summary 10 : ", await genius.get100DaySummary(10));

  //     // await genius.makeGenius1000DaySummary(5);

  //     // console.log("Genius 1000 day summary 1: ", await genius.get1000DaySummary(0));

  //   });
  });
});
 