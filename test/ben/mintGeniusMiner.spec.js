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
  const genius = await deployContract("Genius", [deployer, deployer, legacyGenius.address]);
  const latestBlock = await hre.ethers.provider.getBlock("latest");
  

  return { genius, legacyGenius };
};

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 12));
};

describe("mintGeniusMiner", async () => {
  let deployer;
  let alice;

  beforeEach(async function () {
    [deployer, alice] = await ethers.getSigners();

    ({ genius, legacyGenius } = await deployContracts(
      deployer.address,
      alice.address
    ));
  });

  it("Should revert on faulty conditions", async () => {
    // !-- _geniPrinciple checks --!
    //need to ask about these
    await expect(genius.mintGeniusMiner(0, 10)).to.be.revertedWith(
      "Not enough promise days"
    );
    await expect(genius.mintGeniusMiner(0, 90)).to.be.revertedWith(
      "Not enough legacy Genius"
    );
  });
  it("Should create and store the new miner correctly", async () => {
    await legacyGenius.approve(
      genius.address,
      ethers.utils.parseUnits((100000).toString(), 18)
    );

    await genius.mintGeniusMiner(
      ethers.utils.parseUnits((100000).toString(), 18),
      500
    );

    const miner = await genius.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[0].rewardShares)).to.equal(51.291151527846);
    expect(miner[0].principal).to.equal("100000000000000000");
    // TODO start day correct?
    expect(miner[0].promiseDays).to.equal(500);
    expect(await genius.minerPopulation(17)).to.equal("1");
  });
  it("Should burn input legacy genius tokens", async () => {
    await legacyGenius.approve(
      genius.address,
      ethers.utils.parseUnits((100000).toString(), 18)
    );

    await genius.mintGeniusMiner(
      ethers.utils.parseUnits((100000).toString(), 18),
      500
    );

    expect(
      await legacyGenius.balanceOf("0x0000000000000000000000000000000000000000")
    ).to.equal(ethers.utils.parseUnits((100000).toString(), 18));
  });
});
