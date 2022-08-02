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

    it("getMaxOrder", async () => {
      console.log("max order: ", await genius.getMaxOrder());
    });

    it("minerRank", async () => {
      

      console.log("order: ", await genius.addMinerOrder(1000000000000));
      expect(await genius.minerOrders(12)).to.equal("1");
    });

  });
});
