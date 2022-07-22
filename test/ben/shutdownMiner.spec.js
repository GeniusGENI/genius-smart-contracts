const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 12));
};

describe("genius.sol - shutDownMiner()", async () => {
  describe("shutDownMiner()", function () {
    let deployer;
    let genius;
    let geniusMock;
    let alice;
    let bob;
    let origin;
    let legacyGenius;
    let originPrivileged;
    let sally;

    it("deploys contracts", async () => {
      [deployer, alice, origin, originPrivileged, bob, sally] =
        await ethers.getSigners();
      // deploy token contract

      legacyGenius = await (
        await ethers.getContractFactory("LegacyGenius")
      ).deploy();

      genius = await (
        await ethers.getContractFactory("Genius")
      ).deploy(originPrivileged.address, origin.address, legacyGenius.address);

          auction = await (await ethers.getContractFactory("GeniusAuctionHouse")).deploy(genius.address);
          // await ethers.provider.send("evm_increaseTime", [86400]);
          // await ethers.provider.send("evm_mine");
          // await genius.connect(alice)._summarizeGeniusDay();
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
      
          expect(formatGenius(miner[0].rewardShares)).to.equal(51.29115154252);
          expect(miner[0].principal).to.equal('100000000000000000');
          // TODO start day correct?
          expect(miner[0].promiseDays).to.equal(500);
        });
         // multiplier = 1000
        it("should do something", async () => {
          expect(await genius._geniusBonusMultiplier(1)).to.equal(10000);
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

          await genius.connect(sally).newGeniusMiner(100000000000000, 0, 500);
          let newMiner = await genius.getGeniusMiners(sally.address);
          expect(formatGenius(newMiner[0].rewardShares)).to.equal(51.29115154252);
          expect(newMiner[0].principal).to.equal('100000000000000');

      const miner = await genius.getGeniusMiners(deployer.address);


      expect(formatGenius(miner[0].rewardShares)).to.equal(51.291151527);
      expect(formatGenius(miner[0].principal)).to.equal(100000000);
      // TODO start day correct?
      expect(miner[0].promiseDays).to.equal(500);
    });
    // multiplier = 1000
    it("shoudl do something", async () => {
      expect(await genius._geniusBonusMultiplier(1)).to.equal(10000);
    });

    it("shutDownMiner()", async () => {
      await genius
        .connect(originPrivileged)
        .setAuctionContract(auction.address);
      await genius.transferToTest(sally.address, 100000000000000);
      expect(await genius.balanceOf(sally.address)).to.equal("100000000000000");

      await genius.connect(sally).newGeniusMiner(100000000000000, 0, 500);
      let newMiner = await genius.getGeniusMiners(sally.address);
      expect(formatGenius(newMiner[0].rewardShares)).to.equal(51.291151527);
      expect(formatGenius(newMiner[0].principal)).to.equal(100000);

      for (i = 0; i <= 940; i++) {
        await ethers.provider.send("evm_increaseTime", [86400]);
        await ethers.provider.send("evm_mine");
        await genius._summarizeGeniusDay();
      }

      // let options = { gasPrice: 1000000000, gasLimit: 8000000, nonce: 4, value: 0 };
      await genius.shutdownMiner(sally.address, 0);
    });
  });
});
