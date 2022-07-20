const { expect } = require("chai");
const { ethers } = require("hardhat");
const { format, parse } = require("../../utils");

describe("newGeniusMiner function tests", async () => {
    let deployer, addrs;

    beforeEach(async function () {
      [deployer, ...addrs] = await ethers.getSigners();

      legacy = await ethers.getContractFactory("LegacyGenius");
      legacy = await legacy.deploy()
  
      genius = await ethers.getContractFactory("Genius");
  
      genius = await genius.deploy(
        deployer.address,
        deployer.address,
        legacy.address
      );
  
      genius.transferToTest(deployer.address, parse('100000000', 9))
    });
    it("Should revert on faulty conditions", async () => {
        // !-- _geniPrincipal checks --!
        await expect(genius.mintGeniusMiner(0, 10)).to.be.revertedWith(
          "Not enough promise days"
        );
        await expect(genius.mintGeniusMiner(0, 90)).to.be.revertedWith(
          "Not enough legacy Genius"
        );
      });
      it("Should create and store the new miner correctly", async () => {
        await legacy.approve(
          genius.address,
          parse('100000', 18)
        );
    
        const currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(0);
    
        await genius.mintGeniusMiner(
            parse('100000', 18),
          500
        );
    
        const miner = await genius.getGeniusMiner(deployer.address, 0);
    
        expect(format(miner.rewardShares, 9)).to.equal(51.291152);
        expect(format(miner.principal, 9)).to.equal(100_000_000);
        // TODO start day correct?
        expect(miner.promiseDays).to.equal(500);
      });
      it("Should burn input legacy genius tokens", async () => {
        await legacy.approve(
            genius.address,
            parse('100000', 18)
          );
    
        await genius.mintGeniusMiner(
            parse('100000', 18),
          500
        );
        // TODO check user balance for burn
      });
      it("Should output correct amounts for days 0-4", async () => {
        await legacy.approve(
          genius.address,
          parse('100000000000', 18)
        );
        let currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(0);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        let miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[0].principal, 9)).to.equal(1_000_000);
    
        // fast forward to day 1
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(1);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[1].principal, 9)).to.equal(1_000_000);
    
        // fast forward to day 2
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(2);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[2].principal, 9)).to.equal(1_000_000);
    
        // fast forward to day 3
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(3);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[3].principal)).to.equal(1_000_000);
    
        // fast forward to day 4
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(4);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[4].principal, 9)).to.equal(864_400);
    
        // fast forward to day 5
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(5);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[5].principal, 9)).to.equal(864_400);
    
        // fast forward to day 6
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(6);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[6].principal, 9)).to.equal(864_400);
    
        // fast forward to day 7
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(7);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[7].principal, 9)).to.equal(864_400);
    
        // fast forward to day 8
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(8);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[8].principal, 9)).to.equal(728_800);
    
        // fast forward to day 9
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(9);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[9].principal, 9)).to.equal(728_800);
    
        // fast forward to day 10
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(10);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[10].principal, 9)).to.equal(728_800);
    
        // fast forward to day 11
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(11);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[11].principal, 9)).to.equal(728_800);
    
        // fast forward to day 12
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(12);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[12].principal, 9)).to.equal(593_200);
    
        // fast forward to day 13
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(13);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[13].principal, 9)).to.equal(593_200);
    
        // fast forward to day 14
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(14);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[14].principal, 9)).to.equal(593_200);
    
        // fast forward to day 15
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(15);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[15].principal, 9)).to.equal(593_200);
    
        // fast forward to day 16
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(16);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[16].principal, 9)).to.equal(457_600);
    
        // fast forward to day 17
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(17);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[17].principal, 9)).to.equal(457_600);
    
        // fast forward to day 18
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(18);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[18].principal, 9)).to.equal(457_600);
    
        // fast forward to day 19
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(19);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[19].principal)).to.equal(457_600);
    
        // fast forward to day 20
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(20);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[20].principal, 9)).to.equal(322_000);
    
        // fast forward to day 21
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(21);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[21].principal, 9)).to.equal(322_000);
    
        // fast forward to day 22
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(22);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[22].principal, 9)).to.equal(322_000);
    
        // fast forward to day 23
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(23);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[23].principal, 9)).to.equal(322_000);
    
        // fast forward to day 24
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(24);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[24].principal, 9)).to.equal(186_400);
    
        // fast forward to day 25
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(25);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[25].principal, 9)).to.equal(186_400);
    
        // fast forward to day 26
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(26);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[26].principal, 9)).to.equal(186_400);
    
        // fast forward to day 27
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(27);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[27].principal, 9)).to.equal(186_400);
    
        // fast forward to day 28
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(28);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[28].principal, 9)).to.equal(50_800);
    
        // fast forward to day 29
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(29);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[29].principal, 9)).to.equal(50_800);
    
        // fast forward to day 30
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(30);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[30].principal, 9)).to.equal(50_800);
    
        // fast forward to day 31
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(31);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[31].principal, 9)).to.equal(50_800);
    
        // fast forward to day 32
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(32);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[32].principal, 9)).to.equal(16_900);
    
        // fast forward to day 33
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(33);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[33].principal, 9)).to.equal(16_900);
    
        // fast forward to day 34
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(34);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[34].principal, 9)).to.equal(16_900);
    
        // fast forward to day 35
        await network.provider.send("evm_increaseTime", [86400]);
        await network.provider.send("evm_mine");
    
        currentDay = await genius.getCurrentGeniusDay();
        expect(Number(currentDay)).to.equal(35);
    
        await genius.mintGeniusMiner(
          parse('1000', 18),
          500
        );
    
        miner = await genius.getGeniusMiners(deployer.address);
    
        expect(format(miner[35].principal, 9)).to.equal(16_900);
      });

});