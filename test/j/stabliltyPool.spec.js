const { ethers } = require("hardhat");
const { expect } = require("chai");
const { format } = require("../../../utils");

describe("mintSummary", function () {
    let genius, spool;
  
    beforeEach(async function () {
      [deployer] = await ethers.getSigners();
  
      genius = await ethers.getContractFactory("genius");
      genius = await genius.deploy();

      spool = await ethers.getContractFactory("StabilityPool")
      spool = await spool.deploy()


    });
    it("Should calculate the right settlement rate", async () => {})
    it("Should calculate the right issue rate", async () => {})
    it("Should begin collateral", async () => {})
});
