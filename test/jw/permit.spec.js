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

describe.only('Permit', async () => {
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
  });

  describe.only('NewGeniusMinerWithPermit', async () => {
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

});
