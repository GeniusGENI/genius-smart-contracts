const {ethers} = require('hardhat');
const {expect} = require('chai');
const {parse} = require('../../utils');

const REGISTRATION_BASE_FEE = 5555444400000;

describe.only('Hexodus', async () => {

  let hexodus, genius, deployer, alice, bob;

  beforeEach(async () => {
    [deployer, alice, bob] = await ethers.getSigners();
    genius = await (await ethers.getContractFactory('Genius')).deploy(
      deployer.address,
      deployer.address,
    )
    hexodus = await (await ethers.getContractFactory('Hexodus')).deploy(genius.address);
  });


  describe('register', async () => {
    it('should revert due to insufficient balance', async () => {
      await expect(hexodus.register(100, 1, 10000, 500)).to.be.revertedWith('b');
    });

    it('should register a hexodus request', async () => {
      await genius.transferToTest(alice.address, parse('10000000', 9));
      await genius.connect(alice).approve(hexodus.address, parse('10000000', 9));
      await hexodus.connect(alice).register(100, 1, 10000, 500);
      expect((await genius.balanceOf(alice.address)).toString()).to.equal('9994444555600000');
      expect((await genius.balanceOf(hexodus.address))).to.equal(REGISTRATION_BASE_FEE);
      const requestsCount = await hexodus.getHexodusRequestsCount();
      const requests = await hexodus.getHexodusRequests(0, requestsCount);
      expect(requests.length).to.equal(1);
      expect(requests[0].status).to.equal(-1);
      expect(requests[0].promiseDays).to.equal(100);
    });

  });

  describe('deny', async () => {

    beforeEach(async () => {
      await genius.transferToTest(alice.address, parse('10000000', 9));
      await genius.connect(alice).approve(hexodus.address, parse('10000000', 9));
      await hexodus.connect(alice).register(100, 1, 10000, 500);
    });

    it('should revert if not oaGrantor', async () => {
      await expect(hexodus.connect(bob).deny(alice.address, 0)).to.be.revertedWith('u');
    });

    it('should deny and update store', async () => {
      await hexodus.deny(alice.address, 0);
      const requestsCount = await hexodus.getHexodusRequestsCount();
      const requests = await hexodus.getHexodusRequests(0, requestsCount);
      expect(requests[0].status).to.equal(0);
    });

  });

  describe('grant', async () => {

    beforeEach(async () => {
      await genius.transferToTest(alice.address, parse('10000000', 9));
      await genius.connect(alice).approve(hexodus.address, parse('10000000', 9));
      await hexodus.connect(alice).register(100, 1, 10000, 500);
    });

    it('should revert if not oaGrantor', async () => {
      await expect(hexodus.connect(bob).deny(alice.address, 0)).to.be.revertedWith('u');
    });

    it('should grant, update store, and create miner', async () => {
      await hexodus.grant(alice.address, 0, 10000000);
      const requestsCount = await hexodus.getHexodusRequestsCount();
      const requests = await hexodus.getHexodusRequests(0, requestsCount);
      expect(requests[0].status).to.equal(1);
    });

  });

});
