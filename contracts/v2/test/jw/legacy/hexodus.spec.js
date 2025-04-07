const {ethers} = require('hardhat');
const {expect} = require('chai');
const {parse} = require('../../../utils');
const hre = require('hardhat');

const REGISTRATION_BASE_FEE = 5555444400000;
const hexodusReserve = 1200000000000000000;

describe.only('Hexodus', async () => {

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, Hexodus, deployer, alice, bob;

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
    Hexodus = await (await ethers.getContractFactory('Hexodus')).deploy(Genius.address, Miners.address, Calendar.address);

    await Genius.setStabilityPoolAddress(StabilityPool.address);
    await Genius.setAuctionContract(AuctionHouse.address);
    await Genius.setCalendarContract(Calendar.address);
    await Genius.setPenaltyContract(Penalty.address);
    await Genius.setMinersContract(Miners.address);
    await Genius.setHexodusContract(Hexodus.address);

  });


  describe('register', async () => {
    it('should revert due to insufficient balance', async () => {
      await expect(Hexodus.connect(bob).register(1, 10000, 500)).to.be.revertedWith('b');
    });

    it('should register a hexodus request', async () => {
      await Genius.transferToTest(alice.address, parse('10000000', 9));
      await Genius.connect(alice).approve(Hexodus.address, parse('10000000', 9));
      await Hexodus.connect(alice).register(1, 10000, 500);
      expect((await Genius.balanceOf(alice.address)).toString()).to.equal('9994444555600000');
      // expect((await Genius.balanceOf(Hexodus.address))).to.equal(REGISTRATION_BASE_FEE); THIS IS NOW BURNED
      let requests = await Hexodus.getRequests();
      console.log("requests", requests);
      console.log("requests length", requests.length);
      const requestsCount = requests.length;
      request = await Hexodus.getRequest(alice.address, requestsCount - 1);
      expect(requestsCount).to.equal(1);
      expect(request.status).to.equal(-1);
    });

  });

  describe('deny', async () => {

    beforeEach(async () => {
      await Genius.transferToTest(alice.address, parse('10000000', 9));
      await Genius.connect(alice).approve(Hexodus.address, parse('10000000', 9));
      await Hexodus.connect(alice).register(1, 10000, 500);
    });

    it('should revert if not oaGrantor', async () => {
      await expect(Hexodus.connect(bob).deny(alice.address, 0)).to.be.revertedWith('u');
    });

    it('should deny and update store', async () => {
      await Hexodus.deny(alice.address, 0);
      const requests = await Hexodus.getRequest(alice.address, 0);
      expect(requests.status).to.equal(0);
    });

  });

  describe('grant', async () => {

    beforeEach(async () => {
      await Genius.transferToTest(alice.address, parse('6000', 9));
      await Genius.connect(alice).approve(Hexodus.address, parse('6000', 9));
      await Hexodus.connect(alice).register(1, 100000000, 1000000);
    });

    // it('calculatePrincipalFromNukedHex', async () => {
    //   const principal = await Hexodus.calculatePrincipalFromNukedHex(100000000);
    //   expect(principal).to.equal(1618033988);
    // });

    it('should revert if not oaGrantor', async () => {
      await expect(Hexodus.connect(bob).deny(alice.address, 0)).to.be.revertedWith('u');
    });

    it('grant', async () => {
      let balance = await Genius.balanceOf(Genius.address);
      expect(balance.toString()).to.equal('240000000000000000000');
      await Hexodus.grant(alice.address, 0);
      expect(await Genius.balanceOf(alice.address)).to.equal(444555600000);
    });

    it('mintExodusMiner', async () => {
      let balance = await Genius.balanceOf(Genius.address);
      expect(balance.toString()).to.equal('240000000000000000000');
      await Hexodus.grant(alice.address, 0);
      await Miners.connect(alice).mintHexodusMiner(0, 100);
      const miners = await Miners.getMiners(alice.address);
      const reserve = await Miners.hexodusReserve();
      expect(miners[0].policy).to.equal(true);
      expect(miners[0].principal).to.equal('1601853648');
      expect(await Miners.hexodusReserve()).to.equal('1199999998398146352');
      expect(miners[0].promiseDays).to.equal('100');
    });

  });

});
