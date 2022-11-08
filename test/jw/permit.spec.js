const {expect} = require('chai');
const {parse, beginCollateral} = require('../../utils');
const hre = require('hardhat');

const getPermitSignature = async (signer, token, spender, value) => {
  const owner = await signer.getAddress()
  const [nonce, name, version, chainId] = await Promise.all([
    token.nonces(owner),
    token.name(),
    '1',
    signer.getChainId(),
  ]);
  return hre.ethers.utils.splitSignature(
    await signer._signTypedData(
      {
        name,
        version,
        chainId,
        verifyingContract: token.address,
      },
      {
        Permit: [
          {
            name: "owner",
            type: "address",
          },
          {
            name: "spender",
            type: "address",
          },
          {
            name: "value",
            type: "uint256",
          },
          {
            name: "nonce",
            type: "uint256",
          },
          {
            name: "deadline",
            type: "uint256",
          },
        ],
      },
      {
        owner,
        spender,
        value,
        nonce,
        deadline: hre.ethers.constants.MaxInt256,
      }
    )
  )
}

module.exports = {
  getPermitSignature
}

describe('Permit', async () => {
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
    Dai = await hre.ethers.getContractFactory("Dai");
    Dai = await Dai.deploy();
    Weth = await hre.ethers.getContractFactory("WrappedEther");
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

    await Dai.connect(deployer).approve(StabilityPool.address, hre.ethers.utils.parseUnits('240000000000000000000', 18));
  });

  describe('newGeniusMinerWithPermit', async () => {
    it('should permit', async () => {
      await Genius.transferToTest(alice.address, parse(2000, 9));
      const {v, r, s} = await getPermitSignature(alice, Genius, Miners.address, parse(2000, 9));
      await Miners.connect(alice).newGeniusMinerWithPermit(parse(1000, 9), false, 100, parse(2000, 9), v, r, s);
      const miners = await Miners.getMiners(alice.address);
      expect(miners.length).to.equal(1);
      const allowance = (await Genius.allowance(alice.address, Miners.address)).toString();
      expect(allowance).to.equal(parse(2000, 9));
    });
  });

  describe('auctionBidWithPermit', async () => {
    it('should permit', async () => {
      await Genius.transferToTest(alice.address, parse(2000, 9));
      await Genius.transferToTest(bob.address, parse(2000, 9));
      const bobSignature = await getPermitSignature(bob, Genius, Miners.address, parse(2000, 9));
      await Miners.connect(bob).newGeniusMinerWithPermit(parse(1000, 9), false, 100, parse(2000, 9), bobSignature.v, bobSignature.r, bobSignature.s);
      let miners = await Miners.getMiners(bob.address);
      expect(miners.length).to.equal(1);
      await AuctionHouse.connect(bob).startGeniusAuction(0);
      miners = await Miners.getMiners(bob.address);
      expect(miners[0].auctioned).to.equal(true);
      const auctions = await AuctionHouse.getGeniusAuctionPool(0, 1);
      const {firstBid} = auctions[0];
      const aliceSignature = await getPermitSignature(alice, Genius, AuctionHouse.address, firstBid);
      await AuctionHouse.connect(alice).auctionBidWithPermit(bob.address, 0, firstBid, aliceSignature.v, aliceSignature.r, aliceSignature.s);
    });
  });

  describe('startSettleGeniusDebtWithPermit', async () => {
    it('should permit', async () => {
      await Genius.transferToTest(alice.address, parse(2000, 9));
      await StabilityPool.connect(deployer).issueGeniusDebt(Dai.address, parse(1000, 18), 90);
      const {v, r, s} = await getPermitSignature(alice, Genius, StabilityPool.address, parse(200, 9));
      await StabilityPool.connect(alice).settleGeniusDebtWithPermit(alice.address, Dai.address, parse(100, 9), 90, parse(200, 9), v, r, s);
      const balance = await Dai.balanceOf(alice.address);
      expect(balance).to.equal('137414245572425713');
    });
  });

});
