const {expect} = require('chai');
const {beginCollateral} = require('../../../utils');
const hre = require('hardhat');

describe('Events', async () => {
  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, deployer, alice, bob, Dai, Weth;

  beforeEach(async () => {
    await hre.ethers.provider.send('hardhat_reset', []);
    [deployer, alice, bob] = await hre.ethers.getSigners();
    const key = deployer.address;

    Genius = await (await hre.ethers.getContractFactory('Genius')).deploy(key, key);
    await Genius.deployed();

    LGenius = await (await hre.ethers.getContractFactory('LegacyGenius')).deploy();
    await LGenius.deployed();

    StabilityPool = await (await hre.ethers.getContractFactory('StabilityPool')).deploy(Genius.address, key, key);
    AuctionHouse = await (await hre.ethers.getContractFactory('GeniusAuctionHouse')).deploy(Genius.address);
    Calendar = await (await hre.ethers.getContractFactory('Calendar')).deploy(Genius.address, AuctionHouse.address);
    Penalty = await (await hre.ethers.getContractFactory('PenaltyCounter')).deploy(Genius.address, Calendar.address, AuctionHouse.address);
    Miners = await (await hre.ethers.getContractFactory('Miners')).deploy(Genius.address, Penalty.address, Calendar.address, StabilityPool.address, AuctionHouse.address, LGenius.address);
    await Genius.setStabilityPoolAddress(StabilityPool.address);
    await Genius.setAuctionContract(AuctionHouse.address);
    await Genius.setCalendarContract(Calendar.address);
    await Genius.setPenaltyContract(Penalty.address);
    await Genius.setMinersContract(Miners.address);
    Dai = await hre.ethers.getContractFactory('Dai');
    Dai = await Dai.deploy();
    Weth = await hre.ethers.getContractFactory('WrappedEther');
    Weth = await Weth.deploy();

    await beginCollateral(StabilityPool, [
      {
        address: Dai.address,
        rate: '1400000000000000'
      },
      {
        address: Weth.address,
        rate: '638103919800000'
      },
    ]);

    await Genius.connect(alice).approve(Miners.address, '10000000000000');

  });

  describe('MintSummaryReward', async () => {
    it('should emit recipient, amount, basicLockedSupply, advancedLockedSupply', async () => {
      await hre.ethers.provider.send('evm_increaseTime', [86400]);
      await hre.ethers.provider.send('evm_mine', []);
      // summarize a day
      let tx = await Calendar.connect(alice).makeGeniusDaySummary(1);
      const abi = ['event MintSummaryReward(address indexed recipient, uint256 amount, uint256 basicLockedSupply, uint256 advLockedSupply)'];
      const iFace = new hre.ethers.utils.Interface(abi)
      let logs = await hre.ethers.provider.getLogs(tx);
      logs = iFace.parseLog(logs[1]);
      expect(logs.name).to.equal('MintSummaryReward');
      expect(logs.args[0]).to.equal(alice.address);
      expect(logs.args[1].toString()).to.equal('10000000000000');
      // basic locked
      expect(logs.args[2].toString()).to.equal('0');
      // advanced locked
      expect(logs.args[3].toString()).to.equal('0');
      // check if correctly received reward
      const balance = await Genius.balanceOf(alice.address);
      expect(balance).to.equal('10000000000000');
      // newGeniusMiner from reward
      await Miners.newGeniusMiner(hre.ethers.utils.parseUnits('100', 9), false, 100);
      await hre.ethers.provider.send('evm_increaseTime', [86400]);
      await hre.ethers.provider.send('evm_mine', []);
      tx = await Calendar.connect(alice).makeGeniusDaySummary(1);
      // summarize day
      logs = await hre.ethers.provider.getLogs(tx);
      logs = iFace.parseLog(logs[1]);

      expect(logs.args[2].toString()).to.equal('100000000000');
      expect(logs.args[3].toString()).to.equal('0');
    });
  });

});
