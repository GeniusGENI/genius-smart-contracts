const {ethers} = require('hardhat');
const {expect} = require('chai');
const {parse} = require('../../utils');
const hre = require('hardhat');


const logEndResult = () => {
  console.log('---------- END RESULT ----------');
  console.log('Principal ...........')
  console.log('Rewards ...........')
  console.log('LEM Claim Penalty ...........')
  console.log('LEM Principal Penalty ...........')
  console.log('LEM Rewards Penalty ...........')
  console.log('EEM Principal Penalty ...........')
  console.log('EEM Rewards Penalty ...........')
  console.log('Payout to Miner Owner ...........')
  console.log('Payout to Message Sender (Release Shares) ...........')
  console.log('Payout to Message Sender (Shutdown Miner) ...........')
  console.log('Payout to OA Beneficiary ...........')
  console.log('Daily Penalties increase (this is the payout to all Advanced Miners) ...........')
  console.log('Amount that will remain burned (no accounting changes) ...........')
}

const MIN = '1';
const MAX = '120892581961462';

describe.only('End Miner', async () => {

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, deployer, alice, bob;

  beforeEach(async () => {
    [deployer, alice, bob] = await ethers.getSigners();
    const key = deployer.address;

    Genius = await (await hre.ethers.getContractFactory('Genius')).deploy(key, key);
    await Genius.deployed();

    LGenius = await (await hre.ethers.getContractFactory('LegacyGenius')).deploy();
    await LGenius.deployed();

    StabilityPool = await (await hre.ethers.getContractFactory('StabilityPool')).deploy(Genius.address, key, key);
    AuctionHouse = await (await hre.ethers.getContractFactory('GeniusAuctionHouse')).deploy(Genius.address);
    Calendar = await (await hre.ethers.getContractFactory('Calendar')).deploy(Genius.address, AuctionHouse.address);
    Penalty = await (await hre.ethers.getContractFactory('PenaltyCounter')).deploy(Genius.address, Calendar.address, AuctionHouse.address);
    Miners = await (await hre.ethers.getContractFactory('Miners')).deploy(Genius.address, Penalty.address,
      Calendar.address, StabilityPool.address, AuctionHouse.address, LGenius.address);

    await Genius.setStabilityPoolAddress(StabilityPool.address);
    await Genius.setAuctionContract(AuctionHouse.address);
    await Genius.setCalendarContract(Calendar.address);
    await Genius.setPenaltyContract(Penalty.address);
    await Genius.setMinersContract(Miners.address);
    await Genius.connect(alice).approve(Miners.address, '240000000000000000000');
  });

  afterEach(async () => {
    await ethers.provider.send("hardhat_reset");
  })

  describe('Basic Miner', async () => {

    describe('Ends Early (or attempted to end early)', async () => {

      describe('Minimum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 50);
          await expect(Genius.connect(alice).endMiner(0, false)).to.be.revertedWith('D');
        });

        it.only('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 1);
          await ethers.provider.send("evm_increaseTime", [86400 * 2]);
          await ethers.provider.send("evm_mine");
          await Genius.connect(alice).endMiner(0, false)
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);
          await expect(Genius.connect(alice).endMiner(0, false)).to.be.revertedWith('D');
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          const day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].promiseDays).to.equal('4445')
          await expect(Genius.connect(alice).endMiner(0, false)).to.be.revertedWith('D');
        });

      });

      describe('Maximum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 50);
          await expect(Genius.connect(alice).endMiner(0, false)).to.be.revertedWith('D');
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);
          await expect(Genius.connect(alice).endMiner(0, false)).to.be.revertedWith('D');
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          const day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].promiseDays).to.equal('4445')
          await expect(Genius.connect(alice).endMiner(0, false)).to.be.revertedWith('D');
        });
      });


    });

    describe('Ends On Time (within the 7 day grace period)', async () => {

      describe('Minimum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 50);
          await ethers.provider.send("evm_increaseTime", [86400 * 51]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(51);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('51');
          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);
          await ethers.provider.send("evm_increaseTime", [86400 * 4445]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4445);
          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);
          await ethers.provider.send("evm_increaseTime", [86400 * 4445]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4445);
          let miners = await Miners.getMiners(alice.address);
          expect(miners[0].promiseDays).to.equal('4445')
          await Genius.connect(alice).endMiner(0, false);
          miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

      });

      describe('Maximum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 50);
          await ethers.provider.send("evm_increaseTime", [86400 * 51]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(51);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('51');
          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);
          await ethers.provider.send("evm_increaseTime", [86400 * 4445]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4445);
          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);
          await ethers.provider.send("evm_increaseTime", [86400 * 4445]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4445);
          let miners = await Miners.getMiners(alice.address);
          expect(miners[0].promiseDays).to.equal('4445')
          await Genius.connect(alice).endMiner(0, false);
          miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });
      });

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

      describe('Minimum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 50);
          await ethers.provider.send("evm_increaseTime", [86400 * 51]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(51);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('51');
          await Genius.connect(alice).releaseShares(alice.address, 0);
          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);
          await ethers.provider.send("evm_increaseTime", [86400 * 4445]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4445);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);
          await ethers.provider.send("evm_increaseTime", [86400 * 4445]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4445);
          let miners = await Miners.getMiners(alice.address);
          expect(miners[0].promiseDays).to.equal('4445');
          await Genius.connect(alice).releaseShares(alice.address, 0);
          await Genius.connect(alice).endMiner(0, false);
          miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

      });

      describe('Maximum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 50);
          await ethers.provider.send("evm_increaseTime", [86400 * 51]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(51);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('51');
          await Genius.connect(alice).releaseShares(alice.address, 0);
          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);
          await ethers.provider.send("evm_increaseTime", [86400 * 4445]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4445);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);
          await ethers.provider.send("evm_increaseTime", [86400 * 4445]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4445);
          let miners = await Miners.getMiners(alice.address);
          expect(miners[0].promiseDays).to.equal('4445');
          await Genius.connect(alice).releaseShares(alice.address, 0);
          await Genius.connect(alice).endMiner(0, false);
          miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });
      });
    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed 3 days prior', async () => {
      describe('Minimum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 50);

          await ethers.provider.send("evm_increaseTime", [86400 * 51]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(51);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('51');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('54');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");

          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4446]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4447);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4447');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4450');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4446]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4446);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4446');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4449');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

      });

      describe('Maximum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 50);

          await ethers.provider.send("evm_increaseTime", [86400 * 51]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(51);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('51');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('54');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");

          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4446]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4447);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4447');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4450');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4446]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4446);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4446');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4449');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });
      });
    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {
      describe('Minimum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 50);

          await ethers.provider.send("evm_increaseTime", [86400 * 100]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(100);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('100');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");

          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4600]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4600);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4601');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4600]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4600);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4600');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

      });

      describe('Maximum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 50);

          await ethers.provider.send("evm_increaseTime", [86400 * 100]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(100);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('100');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");

          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4600]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4600);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4601');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4600]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4600);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4600');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });
      });
    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed 3 days prior (during the non-late period)', async () => {
      describe('Minimum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 50);

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Genius.connect(alice).releaseShares(alice.address, 0);
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('3');

          await ethers.provider.send("evm_increaseTime", [86400 * 100]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(100);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('103');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");

          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4446]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4447);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4447');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4450');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4446]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4446);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4446');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4449');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

      });

      describe('Maximum', async () => {
        it('The length of the miner is the minimum number of promise days (1 or 90)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 50);

          await ethers.provider.send("evm_increaseTime", [86400 * 51]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(51);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('51');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('54');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The length of the miner is the max 4444 promise days', async () => {
          await ethers.provider.send("evm_increaseTime", [86400 * 1]);
          await ethers.provider.send("evm_mine");

          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('1');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4446]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4447);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4447');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4450');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });

        it('The miner starts on day 0 (created at the very beginning ... therefore, it\'ll actually run for +1 extra promise day)', async () => {
          let day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('0');
          await Genius.transferToTest(alice.address, parse(10000000, 9));
          await Miners.connect(alice).newGeniusMiner(MAX, 0, 4444);

          await ethers.provider.send("evm_increaseTime", [86400 * 4446]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(4446);
          await Genius.connect(alice).releaseShares(alice.address, 0);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4446');

          await ethers.provider.send("evm_increaseTime", [86400 * 3]);
          await ethers.provider.send("evm_mine");
          await Calendar.makeGeniusDaySummary(3);
          day = await Calendar.getCurrentGeniusDay();
          expect(day.toString()).to.equal('4449');

          await Genius.connect(alice).endMiner(0, false);
          const miners = await Miners.getMiners(alice.address);
          expect(miners[0].ended).to.equal(true);
        });
      });
    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed 3 days prior (during the late period)', async () => {

    });

  });

  ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  describe('Advanced Miner', async () => {

    describe('Ends Early (or attempted to end early)', async () => {

    });

    describe('Ends On Time (within the 7 day grace period)', async () => {

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed 3 days prior', async () => {

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed 3 days prior', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed 3 days prior (during the non-late period)', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed 3 days prior (during the late period)', async () => {

    });

  });

  ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  describe('Collateral Miner (owes 100% debt — 0% has been paid so far)', async () => {

    describe('Ends Early (or attempted to end early)', async () => {

    });

    describe('Ends On Time (within the 7 day grace period)', async () => {

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed 3 days prior', async () => {

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed 3 days prior', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed 3 days prior (during the non-late period)', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed 3 days prior (during the late period)', async () => {

    });

  });

  ////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

  describe('Collateral Miner (owes whatever amount of debt, but 25% has been paid for so far)', async () => {

    describe('Ends Early (or attempted to end early)', async () => {

    });

    describe('Ends On Time (within the 7 day grace period)', async () => {

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed 3 days prior', async () => {

    });

    describe('Ends On Time (within the 7 day grace period), and the Release Shares function was executed 3 days prior', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed on the same day', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed 3 days prior (during the non-late period)', async () => {

    });

    describe('Ends Late (beyond the 7 day grace period), and the Release Shares function was executed 3 days prior (during the late period)', async () => {

    });

  });
})
