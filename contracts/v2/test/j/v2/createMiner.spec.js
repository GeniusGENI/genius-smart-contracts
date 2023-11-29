const {expect} = require('chai');
const {parse, beginCollateral} = require('../../../utils');
const hre = require('hardhat');

const MIN = '1';
const MAX = '120892581961462';
const LEGACY_MIN = '.0000000001';
const APPROVAL_LIMIT = '240000000000000000000';

describe('Create Miner', async () => {

  // let LGenius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, deployer, alice, bob, Dai, Weth;

  // beforeEach(async () => {
  //   // await hre.ethers.provider.send("hardhat_reset");
  //   // [deployer, alice, bob] = await hre.ethers.getSigners();
  //   // const key = deployer.address;

  //   // Genius = await (await hre.ethers.getContractFactory('contracts/v2/contracts/Genius.sol:Genius')).deploy(key, key); 

  //   // LGenius = await (await hre.ethers.getContractFactory('LegacyGenius')).deploy();
  //   // await LGenius.deployed();

  //   // StabilityPool = await (await hre.ethers.getContractFactory('StabilityPool')).deploy(Genius.address, key, key);
  //   // AuctionHouse = await (await hre.ethers.getContractFactory('GeniusAuctionHouse')).deploy(Genius.address);
  //   // Calendar = await (await hre.ethers.getContractFactory('Calendar')).deploy(Genius.address, AuctionHouse.address);
  //   // Penalty = await (await hre.ethers.getContractFactory('PenaltyCounter')).deploy(Genius.address, Calendar.address, AuctionHouse.address);
  //   // Miners = await (await hre.ethers.getContractFactory('Miners')).deploy(Genius.address, Penalty.address,
  //   //   Calendar.address, StabilityPool.address, AuctionHouse.address, LGenius.address);

  //   // await Genius.setStabilityPoolAddress(StabilityPool.address);
  //   // await Genius.setAuctionContract(AuctionHouse.address);
  //   // await Genius.setCalendarContract(Calendar.address);
  //   // await Genius.setPenaltyContract(Penalty.address);
  //   // await Genius.setMinersContract(Miners.address);
  //   // await Genius.connect(alice).approve(Miners.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT.toString(), 18));

  //   // Dai = await hre.ethers.getContractFactory("Dai");
  //   // Dai = await Dai.deploy();

  //   // Weth = await hre.ethers.getContractFactory("WrappedEther");
  //   // Weth = await Weth.deploy();

  //   // await beginCollateral(StabilityPool, [
  //   //   {
  //   //     address: Dai.address,
  //   //     rate: 1400000000000000
  //   //   },
  //   //   {
  //   //     address: Weth.address,
  //   //     rate: 638103919800000
  //   //   },
  //   // ]);

  //   // await Dai.connect(deployer).approve(StabilityPool.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT, 18));
  //   // await Weth.connect(deployer).approve(StabilityPool.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT, 18));
  // });

    describe('Create a miner with promise days', async () => {
        it('Should always revert if promise days > 4445', async () => {});
        it('Should always revert if promise days < 1', async () => {});
        it("Should successfully create a miner with correct promise days", async () => {});
    });

    describe('Create a miner with Genius', async () => {
      it('Should always revert miner.genius < 0 ', async () => {});
      it('Should always revert miner.genius == 0 ', async () => {});
      it('Should successfully create a miner if miner.genius > 0', async () => {});  
    });

    describe('Create a miner with shares', async () => {
      it('Should always revert if miner.shares == 0', async () => {});
      it('Should always revert if share amount flag is not set', async () => {});
      // are these two independent? ie; if the flag is set, but miner.shares is 0, should it still revert?
      it('Should successfully create a miner if miner.shares > 0 and the share flag is set', async () => {});
    });

    describe('Create an advanced miner', async () => {
      // what if miner.shares is set, or miner.policy is set, but not both?
      it('Should revert if miner.shares and miner.policy are both set, but the promise days is less than 90 days', async () => {})
    });

    describe('Create a miner via Issue Genius Credits', async () => {
      it('Should always revert if the miner is not an advanced miner', async () => {});
      it('Should always revert if the credit flag is not set', async () => {});
      it('Should always revert if the miner shares flag is not set', async () => {});
      it('Should always revert if the miner policy flag is not set', async () => {});
      // what do we do about promise days here? would this fail if the promise days is less than 90 days?
      it('Should successfully create a miner if shares, policy, and credit flags are set', async () => {});
    });

    // this should be an exhaustive list of all the different tokens that can be used to create a miner
    describe('Create a miner with LGENI, GIFT, etc', async () => {
      it("Should always revert if the v1 token is used to attempt to create a miner", async () => {});
      it("Should always revert if the policy is not set", async () => {});
      it("Should always revert if promise days is less than 90 days", async () => {});
      it("Should successfully create a miner with LGENI", async () => {});
      it("Should successfully create a miner with GIFT", async () => {});
    });
})
