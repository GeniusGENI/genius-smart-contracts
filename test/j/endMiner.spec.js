const { ethers } = require("hardhat");
const { expect } = require("chai");

const parse = (num, dec) => {
  return ethers.utils.parseUnits(Number(num).toString(), Number(dec));
};

const format = (num, dec) => {
  return Number(ethers.utils.formatUnits(num, Number(dec)));
};

describe("AuctionHouse", function () {
  let deployer;

  const penaltyCounters = [
    {
      penalty: 1,
      minerPenaltyDelta: 0,
      output: 1.090169943,
      blackoutPeriod: 0.1,
    },
    {
      penalty: 10,
      minerPenaltyDelta: 1,
      output: 1.811529494,
      blackoutPeriod: 0.1,
    },
    {
      penalty: 100,
      minerPenaltyDelta: 10,
      output: 9.115294937,
      blackoutPeriod: 0.1691663522,
    },
    {
      penalty: 15,
      minerPenaltyDelta: 3,
      output: 2.082039325,
      blackoutPeriod: 0.1,
    },
    {
      penalty: 37,
      minerPenaltyDelta: 12,
      output: 3.254248594,
      blackoutPeriod: 0.1,
    },
  ];

  beforeEach(async function () {
    [deployer] = await ethers.getSigners();
    const latestBlock = await hre.ethers.provider.getBlock("latest");

    geniusMock = await ethers.getContractFactory("GeniusMock");
    auctionHouse = await ethers.getContractFactory("GeniusAuctionHouse");

    geniusMock = await geniusMock.deploy(
      deployer.address,
      deployer.address,
      deployer.address,
      deployer.address,
      latestBlock.timestamp
    );

    auctionHouse = await auctionHouse.deploy(geniusMock.address);

    await geniusMock.setAuctionContract(auctionHouse.address);

    await geniusMock.approve(geniusMock.address, parse(10000000, 9));
  });
  it("Should revert if auction is active", async () => {
    await geniusMock.newGeniusMiner(parse(1_000, 9), false, 90);

    await network.provider.send("evm_increaseTime", [100 * 86400]);
    await network.provider.send("evm_mine");

    await geniusMock._summarizeGeniusDay();

    /** add to auction and BID */
    /*
    await expect(
      geniusMock.endMiner(deployer.address, 0, false)
    ).to.be.revertedWith("");
    */
  }),
    it("Should remove auction from auction pool if auction has no bids", async () => {}),
    it("_extractPPS", async () => {
      const data = [
        {
          policy: 0,
          day: 5,
          summary: {
            newInflation: 0,
            redistribution: 0,
            simpleShares: 0,
            advShares: 0,
          },
        },
      ];
    });
  it("_penaltyMultiplier, _blackOutPeriod, _blackOutDays", async () => {
    await geniusMock.newGeniusMiner(parse(1_000, 9), true, 90);

    const miner = await geniusMock.getGeniusMiner(deployer.address, 0);

    for await (const data of penaltyCounters) {
      console.log("const iter");
      await geniusMock.setPenalty(data.penalty);
      await geniusMock.setMinerPenaltyData(
        deployer.address,
        0,
        data.minerPenaltyDelta
      );

      const miner = await geniusMock.getGeniusMiner(deployer.address, 0);
      expect(Number(miner.penaltyDelta)).to.equal(data.minerPenaltyDelta);
      expect(await geniusMock.penaltyCounter()).to.equal(data.penalty);

      expect(
        format(
          await geniusMock._penaltyMultiplier(miner.penaltyDelta),
          9
        ).toFixed(6)
      ).to.be.equal(Number(data.output).toFixed(6));

      /*
      expect(format(await geniusMock._blackOutPeriod(await geniusMock._penaltyMultiplier(miner.penaltyDelta)), 9)).to.equal(
        data.blackoutPeriod
      );
      */
    }
  });
  it("_blackOutPeriod", async () => {});
});
