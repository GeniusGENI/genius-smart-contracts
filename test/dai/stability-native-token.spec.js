const { expect } = require('chai');
const hre = require('hardhat');
const { utils, ethers } = require('ethers');
const { parse, beginCollateral } = require('../../utils');
const { posE, negE } = require('./utils');


const MIN = '1';
const MAX = '120892581961462';
const LEGACY_MIN = '.0000000001';
const APPROVAL_LIMIT = '240000000000000000000';

describe('Stability Pool with Native token deposit', async () => {

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, deployer, alice, bob, Dai, Weth;

  beforeEach(async () => {
    await hre.ethers.provider.send("hardhat_reset");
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

  describe('IssueGeniusDebt tests', async () => {
    const address0 = ethers.constants.AddressZero;
    const isData = [
      {
        collateralAmount: posE(1, 18), // 1 ETH
        promiseDays: 90,
        nonTransferable: false
      },
      {
        collateralAmount: posE(10, 18), // 10 ETH
        promiseDays: 90,
        nonTransferable: false
      },      
    ];
    beforeEach(async () => {
      await beginCollateral(StabilityPool, [
        {
          address: address0,
          rate: posE(1, 18)
        },
      ]);
    });

    it('can begin collateral', async () => {
      expect(await StabilityPool.existingCollaterals(address0)).to.equals(true);
      expect(await StabilityPool.activeCollaterals(address0)).to.equals(true);
      expect(await StabilityPool.collateralPool(3)).to.equals(address0);
    });

    it('can not issue genius debt without native token deposit', async () => {
      await expect(
        StabilityPool.issueGeniusDebt(address0, isData[0].collateralAmount, isData[0].promiseDays, isData[0].nonTransferable)
      ).to.be.revertedWith('5');
    });

    it('can not issue genius debt with insufficient amount', async () => {
      await expect(
        StabilityPool.issueGeniusDebt(address0, isData[0].collateralAmount, isData[0].promiseDays, isData[0].nonTransferable,
          { value: ethers.utils.parseEther("0.1") }
        )
      ).to.be.revertedWith('5');
    });

    it('can issue genius debt with callateral amount', async () => {
      await expect(
        StabilityPool.issueGeniusDebt(address0, isData[0].collateralAmount, isData[0].promiseDays, isData[0].nonTransferable,
          { value: ethers.utils.parseEther("1") }
        )
      ).not.reverted;
    });

  });

});
