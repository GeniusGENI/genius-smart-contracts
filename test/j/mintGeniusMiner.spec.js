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
    expect(Number(currentDay)).to.equal(0);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseUnits((100000).toString(), 18),
      500
    );

    const miner = await geniusMock.getGeniusMiners(deployer.address);
    console.log(miner);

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
    expect(Number(currentDay)).to.equal(0);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    let miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[0].principal)).to.equal(1_000_000);

    // fast forward to day 1
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(1);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[1].principal)).to.equal(1_000_000);

    // fast forward to day 2
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(2);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[2].principal)).to.equal(1_000_000);

    // fast forward to day 3
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(3);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[3].principal)).to.equal(1_000_000);

    // fast forward to day 4
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(4);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[4].principal)).to.equal(864_400);

    // fast forward to day 5
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(5);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[5].principal)).to.equal(864_400);

    // fast forward to day 6
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(6);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[6].principal)).to.equal(864_400);

    // fast forward to day 7
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(7);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[7].principal)).to.equal(864_400);

    // fast forward to day 8
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(8);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[8].principal)).to.equal(728_800);

    // fast forward to day 9
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(9);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[9].principal)).to.equal(728_800);

    // fast forward to day 10
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(10);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[10].principal)).to.equal(728_800);

    // fast forward to day 11
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(11);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[11].principal)).to.equal(728_800);

    // fast forward to day 12
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(12);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[12].principal)).to.equal(593_200);

    // fast forward to day 13
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(13);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[13].principal)).to.equal(593_200);

    // fast forward to day 14
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(14);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[14].principal)).to.equal(593_200);

    // fast forward to day 15
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(15);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[15].principal)).to.equal(593_200);

    // fast forward to day 16
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(16);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[16].principal)).to.equal(457_600);

    // fast forward to day 17
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(17);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[17].principal)).to.equal(457_600);

    // fast forward to day 18
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(18);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[18].principal)).to.equal(457_600);

    // fast forward to day 19
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(19);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[19].principal)).to.equal(457_600);

    // fast forward to day 20
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(20);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[20].principal)).to.equal(322_000);

    // fast forward to day 21
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(21);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[21].principal)).to.equal(322_000);

    // fast forward to day 22
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(22);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[22].principal)).to.equal(322_000);

    // fast forward to day 23
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(23);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[23].principal)).to.equal(322_000);

    // fast forward to day 24
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(24);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[24].principal)).to.equal(186_400);

    // fast forward to day 25
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(25);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[25].principal)).to.equal(186_400);

    // fast forward to day 26
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(26);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[26].principal)).to.equal(186_400);

    // fast forward to day 27
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(27);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[27].principal)).to.equal(186_400);

    // fast forward to day 28
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(28);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[28].principal)).to.equal(50_800);

    // fast forward to day 29
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(29);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[29].principal)).to.equal(50_800);

    // fast forward to day 30
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(30);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[30].principal)).to.equal(50_800);

    // fast forward to day 31
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(31);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[31].principal)).to.equal(50_800);

    // fast forward to day 32
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(32);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[32].principal)).to.equal(16_900);

    // fast forward to day 33
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(33);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[33].principal)).to.equal(16_900);

    // fast forward to day 34
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(34);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[34].principal)).to.equal(16_900);

    // fast forward to day 35
    await network.provider.send("evm_increaseTime", [86400]);
    await network.provider.send("evm_mine");

    currentDay = await geniusMock.getCurrentGeniusDay();
    expect(Number(currentDay)).to.equal(35);

    await geniusMock.mintGeniusMiner(
      ethers.utils.parseEther((1000).toString()),
      500
    );

    miner = await geniusMock.getGeniusMiners(deployer.address);

    expect(formatGenius(miner[35].principal)).to.equal(16_900);
  });
});
