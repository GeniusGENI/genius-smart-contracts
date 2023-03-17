const {expect} = require('chai');
const {parse, beginCollateral} = require('../../utils');
const hre = require('hardhat');
const { addDays } = require('../../scripts/helpers/misc-utils');

const MIN = '1';
const MAX = '120892581961462';
const LEGACY_MIN = '.0000000001';
const APPROVAL_LIMIT = '240000000000000000000';

describe('Edition001 Test Cases', async () => {

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, Genft, Edition, deployer, alice, bob, Dai, Weth;
  let BOOSTER_TOKEN_ID, ULTIMATE_TOKEN_ID;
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
        StabilityPool.address,
        Penalty.address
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
    BOOSTER_TOKEN_ID = await Edition.BOOSTER_TOKEN_ID();
    ULTIMATE_TOKEN_ID = await Edition.ULTIMATE_TOKEN_ID();
    /** End Deploy Genft, Edition001 */

    Dai = await hre.ethers.getContractFactory("Dai");
    const chainId = (await hre.ethers.provider.getNetwork()).chainId;
    Dai = await Dai.deploy(chainId);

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
      {
        address: Genius.address,
        rate: 1_000_000_000
      },
      {
        address: ethers.constants.AddressZero,
        rate: 1000000000
      },
    ]);

    await Dai.connect(deployer).approve(StabilityPool.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT, 18));
    await Weth.connect(deployer).approve(StabilityPool.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT, 18));
  });

  describe('Booster Tests', async () => {
    it('defineUserMints has not been set', async () => {
        const tx = Edition.connect(alice).userMintBooster(ethers.constants.AddressZero, 2);
        await expect(tx).to.be.revertedWith(`ErrorNonMintSetting`);
        await Edition.defineUserMints(
            ethers.constants.AddressZero,
            hre.ethers.utils.parseEther('0.1'),
            hre.ethers.utils.parseEther('0.2')
        );
        console.log("MintSetting: ", await Edition.listMintCollaterals(0));
    });
    it('makeDaySummarize with nft false', async() => {
        await addDays(10);
        console.log("Calendar address", Calendar.address);
        console.log("Genius address", Genius.address);
        console.log("Genft address", Genft.address);
        console.log("Edition address", Edition.address);
        console.log(await (await Calendar.makeGeniusDaySummary(3, true)).wait(1));
        // console.log(await Calendar.makeGeniusDaySummary(3, false));
    });
  });
})
