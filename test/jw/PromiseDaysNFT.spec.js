const {ethers} = require('hardhat');
const {expect} = require('chai');
const {parse} = require('../../utils');
const hre = require('hardhat');

describe('PromiseDaysNFT', async () => {

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, PromiseDaysNFT, deployer, alice, bob;

  beforeEach(async () => {
    await hre.ethers.provider.send("hardhat_reset");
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
    PromiseDaysNFT = await (await hre.ethers.getContractFactory('PromiseDaysNFT')).deploy(Miners.address);

    await Genius.setStabilityPoolAddress(StabilityPool.address);
    await Genius.setAuctionContract(AuctionHouse.address);
    await Genius.setCalendarContract(Calendar.address);
    await Genius.setPenaltyContract(Penalty.address);
    await Genius.setMinersContract(Miners.address, PromiseDaysNFT.address);

  });

  it('should mint if promiseDays >= 4444', async () => {
    await Genius.transferToTest(alice.address, parse(10000000, 9));
    await Miners.connect(alice).newGeniusMiner(parse(100, 9), 0, 4444);
    const balance = await PromiseDaysNFT.balanceOf(alice.address);
    expect(balance).to.equal(1);
  });


});
