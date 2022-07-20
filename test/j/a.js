const { expect } = require("chai");
const { ethers } = require("hardhat");
const { format, parse, randomAddress, genMTree } = require("../../utils");

const testData = [
  {
    geniusPrincipal: 100000,
    promiseDays: 500,
    policy: 1,
    promiseDayBonus: 34271.98,
    sizeBonus: 10,
    rewardShares: 51.29,
  },
  {
    geniusPrincipal: 32132,
    promiseDays: 500,
    policy: 0,
    promiseDayBonus: 11012.27,
    sizeBonus: 1.03,
    effectiveGenius: 16.48,
  },
  {
    geniusPrincipal: 2095172,
    promiseDays: 300,
    policy: 1,
    promiseDayBonus: 430258.54,
    sizeBonus: 4389.75,
    effectiveGenius: 966.31,
  },
];

describe("newGeniusMiner function tests", async () => {
  let deployer, addrs;
  beforeEach(async function () {
    [deployer, ...addrs] = await ethers.getSigners();

    genius = await ethers.getContractFactory("Genius");

    genius = await genius.deploy(
      deployer.address,
      deployer.address,
      deployer.address
    );

    genius.transferToTest(deployer.address, parse('100000000', 9))
  });
  it("Should verify ability to claim on chain, and then claim", async () => {
    it("Should revert on faulty conditions", async () => {
      // !-- _geniPrincipal checks --!
      await expect(genius.newGeniusMiner(0, 0, 1)).to.be.revertedWith(
        "Not Enough GENI"
      );

      // !-- _promiseDays checks --!
      // _promiseDays = 0
      await expect(
        genius
          .connect(alice)
          .newGeniusMiner(ethers.utils.parseUnits((100).toString(), 9), 0, 0)
      ).to.be.revertedWith("Max Promise Days");

      // _promiseDays = 5000
      await expect(
        genius
          .connect(alice)
          .newGeniusMiner(ethers.utils.parseUnits((1).toString(), 9), 0, 5000)
      ).to.be.revertedWith("Max Promise Days");

      // !-- advanced policy (1) minimum of 90 promiseDays check --!
      await expect(
        genius
          .connect(alice)
          .newGeniusMiner(ethers.utils.parseUnits((10).toString(), 9), 1, 50)
      ).to.be.revertedWith("Too Few Days");
    });
  });
  it("Should create and store the new miner correctly", async () => {

    await genius
      .approve(
        genius.address,
        parse('100000', 9)
      );

    await genius
      .newGeniusMiner(parse('100000', 9), 0, 500);

    const miner = await genius.getGeniusMiner(deployer.address, 0);

    console.log(miner)

    expect(format(miner.rewardShares, 9)).to.equal(51.291152);
    expect(format(miner.principal, 9)).to.equal(100000);
    expect(miner.promiseDays).to.equal(500);
  });
  it("Should burn input genius tokens, update the burned supply and total supply", async () => {
    await genius
      .approve(
        genius.address,
        parse('100000', 9)
      );

    await genius
      .newGeniusMiner(parse('100000', 9), 0, 90);

    expect(format(await genius.callStatic.burnedSupply(), 9)).to.equal(
        100000
    );
  });
});
