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

  describe('Gas Estimation for newGeniusMiner', async () => {
    it('Promise days (1 or 90)', async () => {
      let day = await Calendar.getCurrentGeniusDay();
      expect(day.toString()).to.equal('0');
      await Genius.transferToTest(alice.address, parse(10000000, 9));
      const gas = await Miners.connect(alice).estimateGas.newGeniusMiner(parse(MIN, 9), 0, 50, false);
      console.log("Gas Test 1 (After bit packing):", gas);
    });
    
    it('Promise days Max 4444', async () => {
      let day = await Calendar.getCurrentGeniusDay();
      await Genius.transferToTest(alice.address, parse(10000000, 9));
      const gas =  await Miners.connect(alice).estimateGas.newGeniusMiner(parse(MIN, 9), 0, 4444, false);
      console.log("Gas Test 2 (After bit packing):", gas);
    });

  });
})
