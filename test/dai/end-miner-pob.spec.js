const {expect} = require('chai');
const {parse, beginCollateral} = require('../../utils');
const hre = require('hardhat');

const MIN = '1';
const MAX = '120892581961462';
const LEGACY_MIN = '.0000000001';
const APPROVAL_LIMIT = '240000000000000000000';

describe('End Miner', async () => {

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, deployer, alice, bob, Dai, Weth;

  before(async () => {
    await hre.ethers.provider.send("hardhat_reset");
    [deployer, alice, bob] = await hre.ethers.getSigners();
    const key = deployer.address;

    Genius = await (await hre.ethers.getContractFactory('GeniusMock')).deploy(key, key);
    await Genius.deployed();

    LGenius = await (await hre.ethers.getContractFactory('LegacyGenius')).deploy();
    await LGenius.deployed();

    StabilityPool = await (await hre.ethers.getContractFactory('StabilityPool')).deploy(Genius.address, key, key);
    AuctionHouse = await (await hre.ethers.getContractFactory('GeniusAuctionHouse')).deploy(Genius.address);
    Calendar = await (await hre.ethers.getContractFactory('CalendarMock')).deploy(Genius.address, AuctionHouse.address);
    Penalty = await (await hre.ethers.getContractFactory('PenaltyCounter')).deploy(Genius.address, Calendar.address, AuctionHouse.address);
    Miners = await (await hre.ethers.getContractFactory('Miners')).deploy(Genius.address, Penalty.address,
      Calendar.address, StabilityPool.address, AuctionHouse.address, LGenius.address);

    await Genius.setStabilityPoolAddress(StabilityPool.address);
    await Genius.setAuctionContract(AuctionHouse.address);
    await Genius.setCalendarContract(Calendar.address);
    await Genius.setPenaltyContract(Penalty.address);
    await Genius.setMinersContract(Miners.address);
    await Genius.connect(alice).approve(Miners.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT.toString(), 18));
    await Genius.connect(bob).approve(Miners.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT.toString(), 18));

    Dai = await hre.ethers.getContractFactory("Dai");
    Dai = await Dai.deploy();

    Weth = await hre.ethers.getContractFactory("WrappedEther");
    Weth = await Weth.deploy();

    await beginCollateral(StabilityPool, [
      {
        address: Dai.address,
        rate: 1400000000000000
      },
      {
        address: Weth.address,
        rate: 638103919800000
      },
    ]);

    await Dai.connect(deployer).approve(StabilityPool.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT, 18));
    await Weth.connect(deployer).approve(StabilityPool.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT, 18));
  });

  describe('Review Proof of Benevolence ', async () => {
    it('alice can create a new miner', async () => {
        let day = await Calendar.getCurrentGeniusDay();
        expect(day.toString()).to.equal('0');
        await Genius.transferToTest(alice.address, parse(10000000, 9));
        await Miners.connect(alice).newGeniusMiner(parse(MIN, 9), 0, 50);
    });
    it('the other can not end alice\'s miner', async () => {
        await expect(Genius.connect(bob).endMiner(0, false)).to.be.reverted;
        await expect(Genius.connect(bob).endMiner(0, true)).to.be.reverted;
    });
    it('bob can create a new miner', async () => {
        let day = await Calendar.getCurrentGeniusDay();
        expect(day.toString()).to.equal('0');
        await Genius.transferToTest(bob.address, parse(10000000, 9));
        await Miners.connect(bob).newGeniusMiner(parse(MIN, 9), 0, 50);
    });
    it('alice can not end his miner if already auctioned', async () => {
        // passing 1 day, the first day
        await hre.ethers.provider.send("evm_increaseTime", [86400 * 1]);
        await hre.ethers.provider.send("evm_mine");
        await Calendar.makeGeniusDaySummary(1);
        day = await Calendar.getCurrentGeniusDay();
        expect(day.toString()).to.equal('1');

        await AuctionHouse.connect(alice).startGeniusAuction(0);
        const miner = await Miners.minerStore(alice.address, 0);
        expect(miner.auctioned).to.be.equals(true);
        let tx = Genius.connect(alice).endMiner(0, true);
        await expect(tx).to.be.revertedWith('A');
    });
    it('bob can not end his miner if already ended', async () => {
        // passing 50 day, the 51th day
        await hre.ethers.provider.send("evm_increaseTime", [86400 * 50]);
        await hre.ethers.provider.send("evm_mine");
        await Calendar.makeGeniusDaySummary(50);
        day = await Calendar.getCurrentGeniusDay();
        expect(day.toString()).to.equal('51');
        // the miner can be ended
        let tx = Genius.connect(bob).endMiner(0, true);
        await tx;
        // already ended above
        const miner = await Miners.minerStore(bob.address, 0);
        expect(Number(miner.ended)).to.be.greaterThan(0);
        tx = Genius.connect(bob).endMiner(0, true);
        await expect(tx).to.be.revertedWith('f');
    });

  });
})
