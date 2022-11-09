const { expect } = require('chai');
const hre = require('hardhat');
const { utils, ethers } = require('ethers');
const { parse, beginCollateral } = require('../../utils');
const { posE, negE, addDays } = require('./utils');
const { BigNumber} = require("ethers");

const MIN = '1';
const MAX = '120892581961462';
const LEGACY_MIN = '.0000000001';
const APPROVAL_LIMIT = '240000000000000000000';

describe('Stability Pool with Native token deposit', async () => {
  const log = async(title = "") => {
    console.log(" ++++++++++++++++++++++++++++++++++++++++++++++++ ");
    console.log(" II          %s         ", title);
    console.log(" ++++++++++++++++++++++++++++++++++++++++++++++++ ");
    console.log("Current Genius Day:               ", await Genius.getCurrentGeniusDay());
    console.log("10^9 Precision:                   ", BigNumber.from(posE(1)));
    
    console.log("Stability ->  GENI Balance:       ", await Genius.balanceOf(StabilityPool.address));
    console.log("Stability ->  Native Balance:     ", await hre.ethers.provider.getBalance(StabilityPool.address));
    console.log("Miner A   ->  GENI Balance:       ", await Genius.balanceOf(minerA.address));
    console.log("Miner A   ->  Native Balance:     ", await hre.ethers.provider.getBalance(minerA.address));
  }

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, deployer, alice, bob, minerA, minerB, minerC, Dai, Weth;
  const address0 = ethers.constants.AddressZero;

  before(async () => {
    await hre.ethers.provider.send("hardhat_reset");
    [deployer, alice, bob, minerA, minerB, minerC] = await hre.ethers.getSigners();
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

    const isData = [
      {
        collateralAmount: posE(10, 18), // 10 ETH
        promiseDays: 90,
        nonTransferable: false
      },
      {
        collateralAmount: posE(10, 18), // 10 ETH
        promiseDays: 90,
        nonTransferable: false
      },
      {
        collateralAmount: posE(10, 18), // 10 ETH
        promiseDays: 90,
        nonTransferable: false
      },
    ];
    before(async () => {
      console.log("StabilityPool.address", StabilityPool.address);
      await beginCollateral(StabilityPool, [
        {
          address: address0,
          rate: posE(1, 18)
        },
      ]);
      await log("Starting tests");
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
      await StabilityPool.connect(minerA).issueGeniusDebt(address0, isData[0].collateralAmount, isData[0].promiseDays, isData[0].nonTransferable,
          { value: ethers.utils.parseEther("10") }
        );
      await StabilityPool.connect(minerB).issueGeniusDebt(address0, isData[1].collateralAmount, isData[1].promiseDays, isData[1].nonTransferable,
          { value: ethers.utils.parseEther("10") }
        );
      await StabilityPool.connect(minerC).issueGeniusDebt(address0, isData[2].collateralAmount, isData[2].promiseDays, isData[2].nonTransferable,
          { value: ethers.utils.parseEther("10") }
        );
      expect(await hre.ethers.provider.getBalance(StabilityPool.address)).to.be.equals(posE(30,18));
    });

    it('can settle genius debt', async() => {
      /**
       * address beneficiary, address colToken, uint256 settleAmount, uint256 settleFeeDays
       */
      await log("settleGeniusDebt Before");

      await StabilityPool.connect(minerA).settleGeniusDebt(minerA.address, address0, posE(110000), 90);
      await log("settleGeniusDebt After");
    });

    it('can end collateral', async() => {
      await log("End Collateral");
      await StabilityPool.endCollateral(address0);
      await StabilityPool.connect(minerA).settleGeniusDebt(minerA.address, address0, posE(100000), 90);
    });

    it('can not issue after end collateral', async() => {
      await log("End Collateral");
      await StabilityPool.endCollateral(address0);
      await StabilityPool.connect(minerA).settleGeniusDebt(minerA.address, address0, posE(110000), 90);
    });
    
    it('can not issue after end collateral', async() => {
      await StabilityPool.connect(minerB).settleGeniusDebt(minerB.address, address0, posE(110000), 90);
    });
  });

});
