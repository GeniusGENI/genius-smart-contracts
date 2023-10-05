const {expect} = require('chai');
const hre = require('hardhat');

const APPROVAL_LIMIT = '240000000000000000000';

describe('Edition001 Test Cases', async () => {

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, Genft, Edition, deployer, alice, bob, Dai, Weth;
  before(async () => {
    await hre.ethers.provider.send("hardhat_reset");
    [deployer, alice, bob] = await hre.ethers.getSigners();
    const key = deployer.address;

    Genius = await (await hre.ethers.getContractFactory('GeniusMock')).deploy(key, key);
    await Genius.deployed();

    LGenius = await (await hre.ethers.getContractFactory('LegacyGenius')).deploy();
    await LGenius.deployed();

    StabilityPool = await (await hre.ethers.getContractFactory('StabilityPool')).deploy(Genius.address, key, key);
    AuctionHouse = await (await hre.ethers.getContractFactory('GeniusAuctionHouse')).deploy(Genius.address);
    Calendar = await (await hre.ethers.getContractFactory('CalendarMock')).deploy(Genius.address, AuctionHouse.address);
    Penalty = await (await hre.ethers.getContractFactory('PenaltyCounter')).deploy(Genius.address, Calendar.address, AuctionHouse.address);
    Miners = await (await hre.ethers.getContractFactory('Miners')).deploy(Genius.address, Penalty.address,
      Calendar.address, StabilityPool.address, AuctionHouse.address, LGenius.address);

    await Genius.setStabilityPoolAddress(StabilityPool.address);
    await Genius.setAuctionContract(AuctionHouse.address);
    await Genius.setCalendarContract(Calendar.address);
    await Genius.setPenaltyContract(Penalty.address);
    await Genius.setMinersContract(Miners.address);
    await Genius.connect(alice).approve(Miners.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT.toString(), 18));
    await Genius.connect(bob).approve(Miners.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT.toString(), 18));

    /** Deploy Genft, Edition001 */
    // Deploy Genft controller
    Genft = await (await hre.ethers.getContractFactory('Genft')).deploy(
        Genius.address,
        AuctionHouse.address,
        Calendar.address,
        Miners.address,
        StabilityPool.address
    );
    const signer = await hre.ethers.getSigner(await Genius.oaGrantor());
    console.log(signer.address);
    await Genius.connect(signer).setGnftContract(Genft.address);

    // Deploy Edition
    const baseURI = "ipfs://ipfs-cid";
    Edition = await (await hre.ethers.getContractFactory('Edition001')).deploy(
        Genius.address,
        Genft.address,
        StabilityPool.address,
        baseURI
    );
    await Genft.connect(signer).newEdition(Edition.address);
  });

  describe('Nft Controller Tests', async () => {
    it('boilerplate for now', async () => {});
  });
})
