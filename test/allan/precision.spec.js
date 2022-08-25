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
    let geniusCalendar;

    it("deploys contracts", async () => {
      [deployer, alice, origin, originPrivileged, legacyGenius, bob, sally] =
        await ethers.getSigners();
      // deploy token contract

      genius = await (
        await ethers.getContractFactory("Genius")
      ).deploy(originPrivileged.address, origin.address, legacyGenius.address);

      geniusCalendar = await (
        await ethers.getContractFactory("Calendar")
      ).deploy(genius.address);

      await genius
        .connect(originPrivileged)
        .setCalendarContract(geniusCalendar.address);
    });

    it("Summarize w/ dummy data", async () => {
      console.log(
        "geniusCalendarAddress : ",
        await genius.calendarAddress()
      );
      let reservedSupply = await genius._reservedSupply();

      console.log("reservedSupply : ", reservedSupply);
      expect(reservedSupply).to.be.equal("240000000000000000000");
    });

    it("SHARE_PRECISION - GENIUS_PRECISION >= 1", async () => {
        let sharePrecision = await geniusCalendar.SHARE_PRECISION();
        let geniusPrecision = await genius.GENIUS_PRECISION();
        expect(sharePrecision - geniusPrecision).to.be.greaterThan(1);
    });
  });
});
