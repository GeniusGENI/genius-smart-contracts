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

  it("Should Should Revert when Genius Day is less than Promise End Day", async () => {
    await genius.connect(alice).newGeniusMiner(1000, false, 100);
    await genius.connect(alice).newGeniusMiner(1000, true, 100);
    // !-- _geniPrincipal checks --!
    await expect(genius.releaseShares(alice.address, 0)).to.be.revertedWith(
      "e:releaseShares:notEnoughDays"
    );

    await expect(genius.releaseShares(alice.address, 1)).to.be.revertedWith("e:releaseShares:notEnoughDays");
  });

  it("Should revert on a simple miner but not on an advanced miner", async () => {
    await genius.connect(alice).newGeniusMiner(1000, false, 270);
    await genius.connect(alice).newGeniusMiner(1000, true, 270);

    // for(var i = 0; i <= 269; i++){
    //   await ethers.provider.send("evm_increaseTime", [86400]);
    //   await ethers.provider.send("evm_mine");

    //   await genius._summarizeGeniusDay();
    // }

    let geniusDay = await genius._geniusDay();

    // expect(geniusDay).to.be.equal("269");

    // !-- _geniPrincipal checks --!
    await expect(genius.releaseShares(alice.address, 0)).to.be.revertedWith("e:releaseShares:notEnoughDays");

    await expect(genius.releaseShares(alice.address, 1)).to.be.revertedWith("e:releaseShares:notEnoughDays");
  });


  // it("Should run for simple miner after 433 days after promise end day, but not for advanced miner", async () => {
  //   expect(formatGenius(await geniusMock._geniusSizeBonus(ethers.utils.parseUnits((100000).toString(), 9)))).to.equal(10);

  //   expect(
  //     formatGenius(
  //       await genius._promiseDayBonus(
  //         ethers.utils.parseUnits((32132).toString(), 9),
  //         500
  //       )
  //     )
  //   ).to.equal(11012.271978021);

  //   expect(
  //     formatGenius(
  //       await genius._promiseDayBonus(
  //         ethers.utils.parseUnits((2095172).toString(), 9),
  //         300
  //       )
  //     )
  //   ).to.equal(430258.535714285);
  // });

  // it("Should calculate reward shares correctly", async () => {
  //   expect(
  //     formatGenius(
  //       await genius._calculateRewardShares(
  //         ethers.utils.parseUnits((100000).toString(), 9),
  //         500
  //       )
  //     )
  //   ).to.equal(51.291151527);
  //   expect(
  //     formatGenius(
  //       await genius._calculateRewardShares(
  //         ethers.utils.parseUnits((2095172).toString(), 9),
  //         300
  //       )
  //     )
  //   ).to.equal(966.305362075);
  // });

  it("Should create and store the new miner correctly", async () => {
    await genius.transferToTest(alice.address, 100000000000000);
    expect(await genius.balanceOf(alice.address)).to.equal("100000000000000");

    await genius
      .connect(alice)
      .newGeniusMiner(ethers.utils.parseUnits((100000).toString(), 9), 0, 500);

    const miner = await genius.getGeniusMiners(alice.address);
    console.log("rewardShares raw : ", miner[0].rewardShares);

    expect(formatGenius(miner[0].rewardShares)).to.equal(51.291151527);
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
  });
});