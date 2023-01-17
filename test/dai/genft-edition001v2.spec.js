const {expect} = require('chai');
const {parse, beginCollateral} = require('../../utils');
const hre = require('hardhat');

const MIN = '1';
const MAX = '120892581961462';
const LEGACY_MIN = '.0000000001';
const APPROVAL_LIMIT = '240000000000000000000';

describe('Edition001 V2 Test Cases', async () => {

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, Genft, Edition, Royalty, EditionV2, deployer, alice, bob, Dai, Weth;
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

    // Deploy RoyaltyReceiver
    Royalty = await (await hre.ethers.getContractFactory('RoyaltyReceiver')).deploy(
        Genius.address
    );
    // Deploy Edition
    const baseURI = "ipfs://ipfs-cid";
    Edition = await (await hre.ethers.getContractFactory('Edition001')).deploy(
        Genius.address,
        Genft.address,
        StabilityPool.address,
        baseURI
    );

    // Deploy Edition V2
    EditionV2 = await (await hre.ethers.getContractFactory('Edition001V2')).deploy(
        Genius.address,
        Genft.address,
        StabilityPool.address,
        Royalty.address,
        Edition.address,
        baseURI
    );

    await Genft.connect(signer).newEdition(Edition.address);
    BOOSTER_TOKEN_ID = await Edition.BOOSTER_TOKEN_ID();
    ULTIMATE_TOKEN_ID = await Edition.ULTIMATE_TOKEN_ID();
    /** End Deploy Genft, Edition001 */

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

    // GENFT distribution
    await Edition.defineUserMints(
        ethers.constants.AddressZero,
        hre.ethers.utils.parseEther('0.1'),
        hre.ethers.utils.parseEther('0.2')
    );
    console.log("MintSetting: ", await Edition.listMintCollaterals(0));

    // transfer Genius token to the user
    await Genius.transferToTest(alice.address, parse(10_000_000, 9));
    // Define mintSetting to Genius as the payment token
    await Edition.defineUserMints(
        Genius.address,
        parse(1_000_000, 9),
        parse(2_000_000, 9)
    );
    // The end user allows Edition contract to access to his Genius token asset
    await Genius.connect(alice).approve(Edition.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT.toString(), 18));
    let tx = Edition.connect(alice).userMintBooster(Genius.address, 2);
    await tx;
  });

  describe('Booster Tests', async () => {
    it('defineUserMints has not been set', async () => {
        const tx = EditionV2.connect(alice).userMintBooster(ethers.constants.AddressZero, 1);
        await expect(tx).to.be.revertedWith(`ErrorNonMintSetting`);
        await EditionV2.defineUserMints(
            ethers.constants.AddressZero,
            hre.ethers.utils.parseEther('0.1'),
            hre.ethers.utils.parseEther('0.2')
        );
        console.log("MintSetting: ", await Edition.listMintCollaterals(0));
        await EditionV2.removeUserMint(ethers.constants.AddressZero);
        await EditionV2.defineUserMints(
            ethers.constants.AddressZero,
            hre.ethers.utils.parseEther('0.1'),
            hre.ethers.utils.parseEther('0.2')
        );
    });

    it('alice can mint Booster NFT with Native', async () => {
        let tx = EditionV2.connect(alice).userMintBooster(ethers.constants.AddressZero, 1);
        await expect(tx).to.be.revertedWith(`ErrorInsufficientDeposit`);
        console.log("Royalty Address:", await EditionV2.royaltyAddress());
        await EditionV2.connect(alice).userMintBooster(ethers.constants.AddressZero, 1, 
            { value: ethers.utils.parseEther("0.2") });
        // Verify token balance
        const userTokens = await EditionV2.tokensByAccount(alice.address);
        expect(BOOSTER_TOKEN_ID).to.be.equal(userTokens[0]);
        
        const tokenUsers = await EditionV2.accountsByToken(userTokens[0]);
        expect(alice.address).to.be.equal(tokenUsers[0]);

        const aliceBal = await EditionV2.balanceOf(alice.address, BOOSTER_TOKEN_ID);
        expect(aliceBal).to.be.equal(1);

        // Checking Royalty Native balance
        const contractNativeBalance = await hre.ethers.provider.getBalance(Royalty.address);
        expect(contractNativeBalance).to.be.equal(ethers.utils.parseEther("0.2"));
    });

    it('Alice can mint Booster NFT with Genius Token', async () => {
        // transfer Genius token to the user
        await Genius.transferToTest(alice.address, parse(10_000_000, 9));
        // Define mintSetting to Genius as the payment token
        await EditionV2.defineUserMints(
            Genius.address,
            parse(1_000_000, 9),
            parse(2_000_000, 9)
        );
        // The end user allows Edition contract to access to his Genius token asset
        await Genius.connect(alice).approve(EditionV2.address, hre.ethers.utils.parseUnits(APPROVAL_LIMIT.toString(), 18));
        
        let tx = EditionV2.connect(alice).userMintBooster(Genius.address, 1);
        await tx;

        const userTokens = await EditionV2.tokensByAccount(alice.address);
        expect(BOOSTER_TOKEN_ID).to.be.equal(userTokens[0]);
        
        const tokenUsers = await EditionV2.accountsByToken(userTokens[0]);
        expect(alice.address).to.be.equal(tokenUsers[0]);

        const aliceBal = await EditionV2.balanceOf(alice.address, BOOSTER_TOKEN_ID);
        expect(aliceBal).to.be.equal(2);
    });

    it('Alice can convert V1 to V2', async () => {

        expect(await Edition.balanceOf(alice.address, BOOSTER_TOKEN_ID)).to.be.equal(2);

        await Edition.connect(alice).setApprovalForAll(EditionV2.address, true);
        await EditionV2.connect(alice).convert();

        expect(await Edition.balanceOf(alice.address, BOOSTER_TOKEN_ID)).to.be.equal(0);
        // 5 = existing v2 tokens: 2 + converted v2 tokens: 2 + bonus for conversion: 1
        expect(await EditionV2.balanceOf(alice.address, BOOSTER_TOKEN_ID)).to.be.equal(5);
    });
});
})
