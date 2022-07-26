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
  return Number(ethers.utils.formatUnits(amount, 12));
};

describe("newGeniusMiner function tests", async () => {
  let deployer;
  let alice;

  beforeEach(async function () {
    [deployer, alice, bob, sally] = await ethers.getSigners();

    ({ genius, geniusMock } = await deployContracts(
      deployer.address,
      alice.address
    ));

    auction = await (
      await ethers.getContractFactory("GeniusAuctionHouse")
    ).deploy(genius.address);
  });

  //   it("Should Revert when Genius Day is less than Promise End Day", async () => {
  //     await genius.transferToTest(alice.address, 2000000000000);

  //     await genius.connect(alice).newGeniusMiner(1000, false, 100);
  //     await genius.connect(alice).newGeniusMiner(1000, true, 100);
  //     // !-- _geniPrincipal checks --!
  //     await expect(genius.releaseShares(alice.address, 0)).to.be.revertedWith(
  //       "e:releaseShares:notEnoughDays"
  //     );

  //     await expect(genius.releaseShares(alice.address, 1)).to.be.revertedWith("e:releaseShares:notEnoughDays");
  //   });

  //   it("Should revert on a simple miner but not on an advanced miner", async () => {
  //     await genius.transferToTest(alice.address, 2000000000000);

  //     await genius.connect(alice).newGeniusMiner(1000, false, 270);
  //     await genius.connect(alice).newGeniusMiner(1000, true, 270);

  //     // for(var i = 0; i <= 269; i++){
  //     //   await ethers.provider.send("evm_increaseTime", [86400]);
  //     //   await ethers.provider.send("evm_mine");

  //     //   await genius._summarizeGeniusDay();
  //     // }

  //     let geniusDay = await genius.geniusDay();

  //     // expect(geniusDay).to.be.equal("269");

  //     // !-- _geniPrincipal checks --!
  //     await expect(genius.releaseShares(alice.address, 0)).to.be.revertedWith("e:releaseShares:notEnoughDays");

  //     await expect(genius.releaseShares(alice.address, 1)).to.be.revertedWith("e:releaseShares:notEnoughDays");
  //   });

<<<<<<< HEAD
  //   it("Should run for simple miner after 433 days after promise end day, but not for advanced miner", async () => {
  //     expect(formatGenius(await geniusMock._genitoSizeBonus(ethers.utils.parseUnits((100000).toString(), 9)))).to.equal(10);

  //     expect(
  //       formatGenius(
  //         await genius._promiseDayBonus(
  //           ethers.utils.parseUnits((32132).toString(), 9),
  //           500
  //         )
  //       )
  //     ).to.equal(11012.271978021);

  //     expect(
  //       formatGenius(
  //         await genius._promiseDayBonus(
  //           ethers.utils.parseUnits((2095172).toString(), 9),
  //           300
  //         )
  //       )
  //     ).to.equal(430258.535714285);
  //   });

  //   it("Should calculate reward shares correctly", async () => {
  //     expect(
  //       formatGenius(
  //         await genius._calculateRewardShares(
  //           ethers.utils.parseUnits((100000).toString(), 9),
  //           500
  //         )
  //       )
  //     ).to.equal(51.291151527);
  //     expect(
  //       formatGenius(
  //         await genius._calculateRewardShares(
  //           ethers.utils.parseUnits((2095172).toString(), 9),
  //           300
  //         )
  //       )
  //     ).to.equal(966.305362075);
  //   });
=======
    it("Should run for simple miner after 433 days after promise end day, but not for advanced miner", async () => {
      expect(formatGenius(await geniusMock._geniusSizeBonus(ethers.utils.parseUnits((100000).toString(), 9)))).to.equal(10);

      expect(
        formatGenius(
          await genius._promiseDayBonus(
            ethers.utils.parseUnits((32132).toString(), 9),
            500
          )
        )
      ).to.equal(11012.271978021);

      expect(
        formatGenius(
          await genius._promiseDayBonus(
            ethers.utils.parseUnits((2095172).toString(), 9),
            300
          )
        )
      ).to.equal(430258.535714285);
    });

    it("Should calculate reward shares correctly", async () => {
      expect(
        formatGenius(
          await genius._calculateRewardShares(
            ethers.utils.parseUnits((100000).toString(), 9),
            500
          )
        )
      ).to.equal(51.291151527);
      expect(
        formatGenius(
          await genius._calculateRewardShares(
            ethers.utils.parseUnits((2095172).toString(), 9),
            300
          )
        )
      ).to.equal(966.305362075);
    });
>>>>>>> main

  it("Should create and store the new miner correctly", async () => {
    await genius.transferToTest(alice.address, 100000000000000);
    expect(await genius.balanceOf(alice.address)).to.equal("100000000000000");

    await genius
      .connect(alice)
      .newGeniusMiner(ethers.utils.parseUnits((100000).toString(), 9), 0, 500);

    const miner = await genius.getGeniusMiners(alice.address);
    console.log("alice miner: ", miner[0]);

    expect(formatGenius(miner[0].rewardShares)).to.equal(51.29115154252);

    expect(miner[0].principal).to.equal(100000000000000);
    // TODO start day correct?
    expect(miner[0].promiseDays).to.equal(500);
  });

  it("should create a new miner for simple miner", async () => {
    await genius.transferToTest(bob.address, 100000000000000);
    expect(await genius.balanceOf(bob.address)).to.equal("100000000000000");

    

    await genius.connect(bob).newGeniusMiner(100000000000000, 0, 30);

    let newMiner = await genius.getGeniusMiners(bob.address);
    console.log("geniusDay BLAH : ", await genius.geniusDay());

    for(i = 0; i <= 20; i++) {
        await ethers.provider.send("evm_increaseTime", [600 * 6]);
        await ethers.provider.send("evm_mine");
        await genius.connect(bob)._summarizeGeniusDay();
      }

    console.log("geniusDay BLAhx2: ", await genius.geniusDay());

    console.log("bob miner : ", newMiner);
  })
  //   it("Should burn input genius tokens, update the burned supply and total supply", async () => {

  //     await geniusMock
  //       .connect(alice)
  //       .newGeniusMiner(ethers.utils.parseUnits((10).toString(), 9), 0, 90);

  //     expect(formatGenius(await geniusMock.callStatic.burnedSupply())).to.equal(
  //       10
  //     );
  //   });

  //   it("Should releaseShares() for simple miner", async () => {
  //     await genius.setAuctionContract(auction.address);
  //     await genius.transferToTest(alice.address, 5000000000000000);
  //     expect(await genius.balanceOf(alice.address)).to.equal("5000000000000000");

  //     // await ethers.provider.send("evm_increaseTime", [86400]);
  //     // await ethers.provider.send("evm_mine");
  //     // await genius.connect(bob)._summarizeGeniusDay();

  //     console.log("geniusDay : ", await genius.geniusDay());

  //     await genius
  //       .connect(alice)
  //       .newGeniusMiner(ethers.utils.parseUnits((5000000).toString(), 9), 1, 90);

  //     let miners = await genius.getGeniusMiners(alice.address);
  //     console.log("alice miner: ", miners[0]);

  //     // for(i = 0; i <= 16; i++) {
  //     //   await ethers.provider.send("evm_increaseTime", [86400]);
  //     //   await ethers.provider.send("evm_mine");
  //     //   await genius.connect(bob)._summarizeGeniusDay();
  //     // }

  //     // console.log("geniusDay after forward: ", await genius.geniusDay());
  //     // console.log("sally balance before release: ", await genius.balanceOf(sally.address));
  //     // let tx = await genius.connect(sally).releaseShares(alice.address, 0);
  //     // console.log("sally balance after release: ", await genius.balanceOf(sally.address));

  //     // console.log("reciept :", tx);

  //     // miners = await genius.getGeniusMiners(alice.address);

  //     // console.log("alice miner after release: ", miners[0]);

  //   });

  it("calculateRewardShares", async () => {

    let rewardShares = await genius._calculateRewardShares(
      ethers.utils.parseUnits((5000000).toString(), 9),
      90
    );

    console.log("rewardShares: ", rewardShares);

  });
});
