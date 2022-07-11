const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("genius.sol - benevolence, exodus tests", async () => {
  describe("benevolence", function () {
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

    it("", async () => {});
    it("", async () => {});
  });
});
