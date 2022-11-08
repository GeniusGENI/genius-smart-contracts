const {ethers} = require('hardhat');
const hre = require('hardhat');
const {expect} = require('chai');
const {parse} = require('../../utils');
const {getPermitSignature} = require('./permit.spec');

/*
* can you build a testcase tonight testing issue / settle / clear Genius debt
* for someone with 100% of the pool … and issue/settle/clear for another miner
* that has some other % of the pool due to another account issuing miner debt?
* all with Genius itself as collateral?

* */

describe.only('Collateral', async () => {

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
    await AuctionHouse.setStabilityContract(StabilityPool.address);

  });

  describe.only('Geni', () => {

    describe('100% of pool', async () => {

      it('should issue debt', async () => {
        await Genius.transferToTest(alice.address, parse(10000, 9));
        const {v, r, s} = await getPermitSignature(alice, Genius, StabilityPool.address, parse(10000, 9));
        await StabilityPool.connect(alice).issueGeniusDebtWithPermit(Genius.address, parse(10000, 9), 90, false, v, r, s);
        let miners = await Miners.getMiners(alice.address);
        const {principal} = miners[0];
        expect(principal.toString()).to.equal('10000000000000');
      });

      it.only('should settle debt', async () => {
        const amount = parse(10000, 9);
        let contractBalance = await Genius.balanceOf(StabilityPool.address);
        expect(contractBalance.toString()).to.equal('0');
        await Genius.transferToTest(alice.address, amount);

        let aliceBalance = await Genius.balanceOf(alice.address);
        expect(aliceBalance.toString()).to.equal(amount);


        const {v: v1, r: r1, s: s1} = await getPermitSignature(alice, Genius, StabilityPool.address, amount);
        await StabilityPool.connect(alice).issueGeniusDebtWithPermit(Genius.address, amount, 90, false, v1, r1, s1);
        let miners = await Miners.getMiners(alice.address);
        const {principal} = miners[0];
        expect(principal.toString()).to.equal(amount);

        contractBalance = await Genius.balanceOf(StabilityPool.address);
        expect(contractBalance.toString()).to.equal('10000000000000');

        aliceBalance = await Genius.balanceOf(alice.address);
        expect(aliceBalance.toString()).to.equal('0');

        const {v: v2, r: r2, s: s2} = await getPermitSignature(alice, Genius, StabilityPool.address, amount);
        await StabilityPool.connect(alice).settleGeniusDebtWithPermit(alice.address, Genius.address, amount, 90, amount, v2, r2, s2);
        aliceBalance = await Genius.balanceOf(alice.address);
      });

    });


  });

});
