const { expect } = require("chai");
const { ethers } = require("hardhat");

const deployContract = async (contract, params) => {
  let c = await ethers.getContractFactory(contract);
  if (params) c = await c.deploy(...params);
  else c = await c.deploy();
  return await c.deployed();
};

const deployContracts = async (deployer, alice) => {
  const legacyGenius = await deployContract("LegacyGenius");
  const genius = await deployContract("Genius", [deployer, deployer, deployer]);
  const latestBlock = await hre.ethers.provider.getBlock("latest");
  const geniusMock = await deployContract("GeniusMock", [
    deployer,
    deployer,
    legacyGenius.address,
    alice,
    latestBlock.timestamp,
  ]);

  return { genius, geniusMock, legacyGenius };
};

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("newGeniusMiner", async () => {
  let deployer;
  let alice;

  beforeEach(async function () {
    [deployer, alice] = await ethers.getSigners();

    ({ genius, geniusMock, legacyGenius } = await deployContracts(
      deployer.address,
      alice.address
    ));
  });

  it("Should revert on faulty conditions", async () => {
    // !-- _geniPrincipal checks --!
    await expect(geniusMock.mintGeniusMiner(0, 10)).to.be.revertedWith(
      "Not enough promise days"
    );
    await expect(geniusMock.mintGeniusMiner(0, 90)).to.be.revertedWith(
      "Not enough legacy Genius"
    );
  });
  it("Should create and store the new miner correctly", async () => {
    await legacyGenius.approve(
      geniusMock.address,
      ethers.utils.parseUnits((100000).toString(), 18)
    );

    const currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(0)

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseUnits((100000).toString(), 18),
      500
    );

    const miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[0].rewardShares)).to.equal(51.291151527);
    expect(formatGenius(miner[0].principal)).to.equal(100000000);
    // TODO start day correct?
    expect(miner[0].promiseDays).to.equal(500);
  });
  it("Should burn input legacy genius tokens", async () => {
    await legacyGenius.approve(
      geniusMock.address,
      ethers.utils.parseUnits((100000).toString(), 18)
    );

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseUnits((100000).toString(), 18),
      500
    );

    // TODO check user balance for burn
  });
  it("Should output correct amounts for days 0-4", async () => {
    await legacyGenius.approve(
      geniusMock.address,
      ethers.utils.parseUnits((100000000000).toString(), 18)
    );
    let currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(0)

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    let miner = await geniusMock.getGeniusMiners(deployer.address);
    
    expect(formatGenius(miner[0].principal)).to.equal(1_000_000)
    
    // fast forward to day 1
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(1)

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);
    
    expect(formatGenius(miner[1].principal)).to.equal(1_000_000)

    // fast forward to day 2
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(2)

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);
    
    expect(formatGenius(miner[2].principal)).to.equal(1_000_000)

    // fast forward to day 3
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(3)

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);
    
    expect(formatGenius(miner[3].principal)).to.equal(1_000_000)

    // fast forward to day 4
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(4)

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);
    
    expect(formatGenius(miner[4].principal)).to.equal(864_400)
  })
});
