const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 12));
};

describe("genius.sol - penalty counter", async () => {
  describe("penalty counter tests", function () {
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


    it("minerRank", async () => {
      expect(await genius.getMinerOrder(1000000000000)).to.equal("12");
    });

    it("expEfficient : ", async () => {
      let k = -150000;
      let num =  5000;
      let x = k * num;
      let number = "-7500000000000000000000000";
      let expEfficient = await genius._expEfficient(x);
      console.log(expEfficient);
    });

    // it("penaltyCounterDelta", async () => {
    //   console.log("penalty counter delta: ", (await genius.penaltyCounterDelta(1000000000000)).toString());
    // });

  });
});
