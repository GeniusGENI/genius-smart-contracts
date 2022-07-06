const { expect } = require("chai");
const { ethers } = require("hardhat");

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

const deployContract = async (contract, params) => {
  let c = await ethers.getContractFactory(contract);
  if (params) c = await c.deploy(...params);
  else c = await c.deploy();
  return await c.deployed();
};

const deployContracts = async (deployer, alice) => {
  const genius = await deployContract("Genius", [deployer, deployer, deployer]);
  const latestBlock = await hre.ethers.provider.getBlock("latest");
  const geniusMock = await deployContract("GeniusMock", [
    deployer,
    deployer,
    deployer,
    alice,
    latestBlock.timestamp,
  ]);

  return { genius, geniusMock };
};

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("newGeniusMiner function tests", async () => {
  let deployer;
  let alice;

  beforeEach(async function () {
    [deployer, alice] = await ethers.getSigners();

    ({ genius, geniusMock } = await deployContracts(
      deployer.address,
      alice.address
    ));
  });

  it("Should revert on faulty conditions", async () => {
    // !-- _geniPrinciple checks --!
    await expect(geniusMock.newGeniusMiner(0, 0, 1)).to.be.revertedWith(
      "Not Enough GENI"
    );

    // !-- _promiseDays checks --!
    // _promiseDays = 0
    await expect(
      geniusMock
        .connect(alice)
        .newGeniusMiner(ethers.utils.parseUnits((100).toString(), 9), 0, 0)
    ).to.be.revertedWith("Max Promise Days");
    // _promiseDays = 5000
    await expect(
      geniusMock
        .connect(alice)
        .newGeniusMiner(ethers.utils.parseUnits((1).toString(), 9), 0, 5000)
    ).to.be.revertedWith("Max Promise Days");

    // !-- advanced policy (1) minimum of 90 promiseDays check --!
    await expect(
      geniusMock
        .connect(alice)
        .newGeniusMiner(ethers.utils.parseUnits((10).toString(), 9), 1, 50)
    ).to.be.revertedWith("Too Few Days");
  });
  it("Should calculate size bonus correctly", async () => {
    expect(
      formatGenius(
        await geniusMock._geniusSizeBonus(
          ethers.utils.parseUnits((100000).toString(), 9)
        )
      )
    ).to.equal(10);

    expect(
      formatGenius(
        await geniusMock._geniusSizeBonus(
          ethers.utils.parseUnits((2095172).toString(), 9)
        )
      )
    ).to.equal(4389.745709584);

    expect(
      formatGenius(
        await geniusMock._geniusSizeBonus(
          ethers.utils.parseUnits((32132).toString(), 9)
        )
      )
    ).to.equal(1.032465424);
  });
  it("Should calculate promise day bonus correctly", async () => {
    expect(
      formatGenius(
        await geniusMock._promiseDayBonus(
          ethers.utils.parseUnits((100000).toString(), 9),
          500
        )
      )
    ).to.equal(34271.978021978);

    expect(
      formatGenius(
        await geniusMock._promiseDayBonus(
          ethers.utils.parseUnits((32132).toString(), 9),
          500
        )
      )
    ).to.equal(11012.271978021);

    expect(
      formatGenius(
        await geniusMock._promiseDayBonus(
          ethers.utils.parseUnits((2095172).toString(), 9),
          300
        )
      )
    ).to.equal(430258.535714285);
  });
  it("Should calculate reward shares correctly", async () => {
    expect(
      formatGenius(
        await geniusMock._calculateRewardShares(
          ethers.utils.parseUnits((100000).toString(), 9),
          500
        )
      )
    ).to.equal(51.291229673);
    expect(
      formatGenius(
        await geniusMock._calculateRewardShares(
          ethers.utils.parseUnits((2095172).toString(), 9),
          300
        )
      )
    ).to.equal(966.306834308);
  });
  it("Should create and store the new miner correctly", async () => {
    await geniusMock
      .connect(alice)
      .approve(
        geniusMock.address,
        ethers.utils.parseUnits((100000).toString(), 9)
      );

    await geniusMock
      .connect(alice)
      .newGeniusMiner(ethers.utils.parseUnits((100000).toString(), 9), 0, 500);

    const miner = await geniusMock.getGeniusMiners(alice.address);

    expect(formatGenius(miner[0].rewardShares)).to.equal(51.291229673);
    expect(formatGenius(miner[0].principal)).to.equal(100000);
    // TODO start day correct?
    expect(miner[0].promiseDays).to.equal(500);
  });
  it("Should burn input genius tokens, update the burned supply and total supply", async () => {
    await geniusMock
      .connect(alice)
      .approve(
        geniusMock.address,
        ethers.utils.parseUnits((10000000).toString(), 9)
      );

    await geniusMock
      .connect(alice)
      .newGeniusMiner(ethers.utils.parseUnits((10).toString(), 9), 0, 90);

    expect(formatGenius(await geniusMock.callStatic._burnedSupply())).to.equal(
      10
    );
    expect(formatGenius(await geniusMock.callStatic._totalSupply())).to.equal(
      239999999990
    );
  });
});
