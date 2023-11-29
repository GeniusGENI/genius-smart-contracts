const { ethers } = require("hardhat");
const { expect } = require("chai");
const { format } = require("../../../utils");

describe("Stability Pool Contract Tests", function () {
    let genius, spool, calendar;

    beforeEach(async function () {
      [deployer] = await ethers.getSigners();

      genius = await ethers.getContractFactory("Genius");
      genius = await genius.deploy(deployer.address, deployer.address, deployer.address);

      spool = await ethers.getContractFactory("StabilityPool")
      spool = await spool.deploy(genius.address, deployer.address, deployer.address)

      calendar = await ethers.getContractFactory("Calendar");
      calendar = await calendar.deploy(genius.address);

      await genius.setCalendarContract(calendar.address)
      await genius.setStabilityPoolAddress(spool.address);

    });
    it("Should calculate the right settlement rate", async () => {
      await spool.beginCollateral(genius.address, 1, 9);

      await spool.issueGeniusDebt(genius.address, 1, 90);
    })
    it("Should calculate the right issue rate", async () => {})
    it("Should begin collateral", async () => {})
});
