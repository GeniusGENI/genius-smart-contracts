const { expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};


describe("summarizeGeniusDay() tests", async () => {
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

  beforeEach(async function () {
    [deployer, alice, origin, originPrivileged, legacyGenius] = await ethers.getSigners();
    // deploy token contract

    let genius = await (await ethers.getContractFactory("Genius")).deploy(originPrivileged.address, origin.address, legacyGenius.address);
    
  });

  it("Should verify ability to claim on chain, and then claim", async () => {
    
  })
    
});
