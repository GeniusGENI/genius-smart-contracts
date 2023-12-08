const { ethers } = require("hardhat");
const { expect } = require("chai");
const { format } = require("../../../../utils");


describe("mintSummary", function () {
  let geniusMock

  beforeEach(async function () {
    [deployer] = await ethers.getSigners();

    geniusMock = await ethers.getContractFactory("GeniusMock");
    geniusMock = await geniusMock.deploy();
  });
  it("Should correctly calculate penalty multiplier, blackout period, and blackout days", async () => {
    await geniusMock.setPenaltyCounter(1);
    let pm = await geniusMock.callStatic._penaltyMultiplier(0)
    let bop = await geniusMock.callStatic._blackOutPeriod(pm)
    let bod = await geniusMock.callStatic._blackOutDays(108, bop)

    expect(format(pm, 21)).to.equal(1.09017)
    expect(format(bop, 21)).to.equal(0.1)
    expect(Number(bod)).to.equal(9)

    await geniusMock.setPenaltyCounter(10);
    pm = await geniusMock.callStatic._penaltyMultiplier(1)
    bop = await geniusMock.callStatic._blackOutPeriod(pm)
    bod = await geniusMock.callStatic._blackOutDays(108, bop)

    expect(format(pm, 21)).to.equal(1.811529)
    expect(format(bop, 21)).to.equal(0.1)
    expect(Number(bod)).to.equal(9)

    await geniusMock.setPenaltyCounter(100);
    pm = await geniusMock.callStatic._penaltyMultiplier(10)
    bop = await geniusMock.callStatic._blackOutPeriod(pm)
    bod = await geniusMock.callStatic._blackOutDays(108, bop)

    expect(format(pm, 21)).to.equal(9.115295)
    expect(format(bop, 21)).to.equal(0.169166)
    expect(Number(bod)).to.equal(17)

    await geniusMock.setPenaltyCounter(57);
    pm = await geniusMock.callStatic._penaltyMultiplier(2)
    bop = await geniusMock.callStatic._blackOutPeriod(pm)
    bod = await geniusMock.callStatic._blackOutDays(50, bop)

    expect(format(pm, 21)).to.equal(5.959347)
    expect(format(bop, 21)).to.equal(0.110597)
    expect(Number(bod)).to.equal(4)
  })
})
