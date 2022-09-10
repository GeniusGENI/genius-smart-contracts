const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("genius.sol - summary tests", async () => {
  describe("summary execution", function () {
    let deployer;
    let genius;
    let alice;
    let bob;
    let origin;
    let legacyGenius;
    let originPrivileged;
    let sally;
    let geniusCalendar;
    let nate;

    it("deploys contracts", async () => {
      [deployer, alice, origin, originPrivileged, legacyGenius, bob, sally, nate] =
        await ethers.getSigners();
      // deploy token contract

      genius = await (
        await ethers.getContractFactory("Genius")
      ).deploy(originPrivileged.address, origin.address, legacyGenius.address);

      geniusCalendar = await (
        await ethers.getContractFactory("Calendar")
      ).deploy(genius.address, genius.address); // 2nd arg should be auction house for prod

      await genius
        .connect(originPrivileged)
        .setCalendarContract(geniusCalendar.address);
    });
    
    it("not allowed to summarize multiple times on day 0", async () => {
      await expect(geniusCalendar.makeGeniusDaySummary(0))
          .to.be.revertedWith('not enough days has passed');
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

    it("summarizes for first 10 day period", async () => {
      expect(await geniusCalendar.geniusDay()).to.equal("0");

      await ethers.provider.send("evm_increaseTime", [86400]);
      await ethers.provider.send("evm_mine");

      console.log(
        "currentGeniusDay after 1 day forward: ",
        await geniusCalendar.getCurrentGeniusDay()
      );

      await geniusCalendar.connect(sally).makeGeniusDaySummary(5);
      expect(await genius.balanceOf(sally.address)).to.equal("10000000000000");

      expect(await geniusCalendar.shareRate()).to.equal("2619652022737");

      console.log(
        "genius day 1 summary : ",
        await geniusCalendar.getDaySummary(0)
      );

      await ethers.provider.send("evm_increaseTime", [86400 * 9]);
      await ethers.provider.send("evm_mine");

      await geniusCalendar.connect(bob).makeGeniusDaySummary(9);
      expect(await genius.balanceOf(bob.address)).to.equal("90000000000000");

      console.log(
        "currentgeniusDay after 9 day forward: ",
        await geniusCalendar.getCurrentGeniusDay()
      );

      await geniusCalendar.connect(bob).makeGenius10DaySummary(5);
      expect(await genius.balanceOf(bob.address)).to.equal("100000000000000");
      console.log(
        "genius 10 day summary 1 : ",
        await geniusCalendar.get10DaySummary(0)
      );

      expect(await geniusCalendar.geniusDay()).to.equal("10");
      expect(await geniusCalendar.getCurrentGeniusDay()).to.equal("10");
    });

    it("summarizes first 40 day periods", async () => {
      expect(await geniusCalendar.geniusDay()).to.equal("10");
      expect(await geniusCalendar.getCurrentGeniusDay()).to.equal("10");

      await ethers.provider.send("evm_increaseTime", [86400 * 20]);
      await ethers.provider.send("evm_mine");

      expect(await geniusCalendar.getCurrentGeniusDay()).to.equal("30");

      await geniusCalendar.connect(alice).makeGeniusDaySummary(40);
      expect(await genius.balanceOf(alice.address)).to.equal("200000000000000");

      await geniusCalendar.connect(alice).makeGenius10DaySummary(6);
      expect(await genius.balanceOf(alice.address)).to.equal("220000000000000");
      for (i = 10; i < 20; i++) {
        console.log(
          "genius day summary " + i + " : ",
          await geniusCalendar.getDaySummary(i)
        );
      }
      console.log(
        "genius 10 day summary 2: ",
        await geniusCalendar.get10DaySummary(1)
      );
      console.log(
        "genius 10 day summary 3: ",
        await geniusCalendar.get10DaySummary(2)
      );

      await ethers.provider.send("evm_increaseTime", [86400 * 20]);
      await ethers.provider.send("evm_mine");

      await geniusCalendar.connect(alice).makeGeniusDaySummary(40);
      expect(await genius.balanceOf(alice.address)).to.equal("420000000000000");

      await geniusCalendar.connect(alice).makeGenius10DaySummary(6);
      expect(await genius.balanceOf(alice.address)).to.equal("440000000000000");

      console.log(
        "genius 10 day summary 4: ",
        await geniusCalendar.get10DaySummary(3)
      );
      console.log(
        "genius 10 day summary 5: ",
        await geniusCalendar.get10DaySummary(4)
      );
    });

    it("summarizes for first 100 day period", async () => {
      expect(await geniusCalendar.getCurrentGeniusDay()).to.equal("50");

      await ethers.provider.send("evm_increaseTime", [86400 * 50]);
      await ethers.provider.send("evm_mine");

      await geniusCalendar.makeGeniusDaySummary(50);
      expect(await geniusCalendar.getCurrentGeniusDay()).to.equal("100");

      await geniusCalendar.makeGenius10DaySummary(10);

      expect(await geniusCalendar.current10DayPeriod()).to.equal("10");
      console.log(
        "10 day period 10 : ",
        await geniusCalendar.get10DaySummary(10)
      );

      await geniusCalendar.makeGenius100DaySummary(5);

      console.log(
        "100 period summary 1: ",
        await geniusCalendar.get100DaySummary(0)
      );
    });

    it("summarizes for first 10 100 day periods", async () => {
      expect(await geniusCalendar.getCurrentGeniusDay()).to.equal("100");

      await ethers.provider.send("evm_increaseTime", [86400 * 900]);
      await ethers.provider.send("evm_mine");

      await geniusCalendar.makeGeniusDaySummary(1000);

      console.log("geniusDay : ", await geniusCalendar.geniusDay());
      console.log(
        "currentGeniusDay : ",
        await geniusCalendar.getCurrentGeniusDay()
      );
      await geniusCalendar.makeGenius10DaySummary(90);

      await expect(
        geniusCalendar.makeGenius1000DaySummary(0)
      ).to.be.revertedWith("previous 100 day summaries not completed");

      await geniusCalendar.makeGenius100DaySummary(10);

      console.log(
        "genius 100 day summary 8: ",
        await geniusCalendar.get100DaySummary(8)
      );

      console.log(
        "genius 100 day summary 9: ",
        await geniusCalendar.get100DaySummary(9)
      );
      console.log(
        "genius 100 day summary 10 : ",
        await geniusCalendar.get100DaySummary(10)
      );

      await geniusCalendar.makeGenius1000DaySummary(5);

      console.log(
        "Genius 1000 day summary 1: ",
        await geniusCalendar.get1000DaySummary(0)
      );
    });
  });
});
