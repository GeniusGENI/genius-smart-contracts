const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse } = require("../../utils");

describe("End Miner", function () {
  let deployer, alice;

  /*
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
  */

  beforeEach(async function () {
    [deployer, alice] = await ethers.getSigners();

    genius = await ethers.getContractFactory("Genius");
    auctionHouse = await ethers.getContractFactory("GeniusAuctionHouse");

    genius = await genius.deploy(
      deployer.address,
      deployer.address,
      deployer.address
    );

    auctionHouse = await auctionHouse.deploy(genius.address);

    await genius.setAuctionContract(auctionHouse.address);

    await genius.approve(genius.address, parse("10000000", 9));

    await genius.transferToTest(deployer.address, parse("100000000", 9));
    await genius.transferToTest(alice.address, parse("100000000", 9));
  });
  it("Should revert if auction is active", async () => {
    await genius.newGeniusMiner(parse("1000", 9), false, 90);

    await network.provider.send("evm_increaseTime", [80 * 86400]);
    await network.provider.send("evm_mine");

    await auctionHouse.startGeniusAuction(0);

    let auction = await auctionHouse.getGeniusAuction(deployer.address, 0);

    expect(auction.active).to.equal(true);
    expect(auction.highestBid).to.equal(0);

    await auctionHouse
      .connect(alice)
      .auctionBid(deployer.address, 0, parse("100", 9));

    await expect(
      genius.endMiner(deployer.address, 0, false)
    ).to.be.revertedWith("Auctioned");
  }),
    it("Should remove auction from auction pool if auction has no bids", async () => {
      await genius.newGeniusMiner(parse("1000", 9), false, 90);

      await network.provider.send("evm_increaseTime", [80 * 86400]);
      await network.provider.send("evm_mine");

      await auctionHouse.startGeniusAuction(0);

      let auction = await auctionHouse.getGeniusAuction(deployer.address, 0);

      expect(auction.active).to.equal(true);
      expect(auction.highestBid).to.equal(0);

      await genius.endMiner(deployer.address, 0, false);

      await expect(auctionHouse._auctionPool(0)).to.be.reverted;
    }),
    it("Should cancel simple miner end if within blackout period", async () => {
      await genius.newGeniusMiner(parse("1000", 9), false, 108);

      await network.provider.send("evm_increaseTime", [6 * 86400]);
      await network.provider.send("evm_mine");

      await expect(
        genius.endMiner(deployer.address, 0, false)
      ).to.be.revertedWith("Blackout Days");
    });

  /* sub function tests need to go elsewhere with the mock contract
  it("_penaltyMultiplier, _blackOutPeriod, _blackOutDays", async () => {
    await genius.newGeniusMiner(parse(1_000, 9), true, 90);

    const miner = await genius.getGeniusMiner(deployer.address, 0);

    for await (const data of penaltyCounters) {
      await genius.setPenalty(data.penalty);
      await genius.setMinerPenaltyData(
        deployer.address,
        0,
        data.minerPenaltyDelta
      );

      const miner = await genius.getGeniusMiner(deployer.address, 0);
      expect(Number(miner.penaltyDelta)).to.equal(data.minerPenaltyDelta);
      expect(await genius.penaltyCounter()).to.equal(data.penalty);

      expect(
        format(
          await genius._penaltyMultiplier(miner.penaltyDelta),
          9
        ).toFixed(6)
      ).to.be.equal(Number(data.output).toFixed(6));

      /*
      expect(format(await genius._blackOutPeriod(await genius._penaltyMultiplier(miner.penaltyDelta)), 9)).to.equal(
        data.blackoutPeriod
      );
    }
  });
  */
});
