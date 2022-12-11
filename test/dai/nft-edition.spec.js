const {expect} = require('chai');
const {parse, beginCollateral} = require('../../utils');
const hre = require('hardhat');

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

    it('alice can not mint Booster NFT on hardhat ETH', async () => {
        let tx = Edition.connect(alice).userMintBooster(ethers.constants.AddressZero, 2);
        await expect(tx).to.be.revertedWith(`ErrorInsufficientDeposit`);
        console.log("Stability Address:", await Edition.stabilityAddress());
        tx = Edition.connect(alice).userMintBooster(ethers.constants.AddressZero, 2, 
            { value: ethers.utils.parseEther("0.4") });
        //NOTE: The transaction is reverted with Unknown error, where sending ETH to stability pool.
        // Reason:
        //// Harthat test enviroment doesn't support transferring funds to contract address deployed.
        //// It just allows to transfer ETH only to the accounts existing on hardhat local network.
        // Solution:
        //// Tested on Remix
        //// Hardhat local networks don't allow to send ETH to the contract
        //// It works inject web3 env.
        await expect(tx).to.be.revertedWith(`ErrorUnknown`);
    });

    it('Alice can mint Booster NFT with Genius Token', async () => {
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

        const userTokens = await Edition.tokensByAccount(alice.address);
        expect(BOOSTER_TOKEN_ID).to.be.equal(userTokens[0]);
        
        const tokenUsers = await Edition.accountsByToken(userTokens[0]);
        expect(alice.address).to.be.equal(tokenUsers[0]);
    });

    it('Checking alice Booster balance', async () => {
        const aliceBal = await Edition.balanceOf(alice.address, BOOSTER_TOKEN_ID);
        expect(aliceBal).to.be.equal(2);
    });

    it('Alice can transfer Booster NFT to bob', async () => {
        await Edition.connect(alice).safeTransferFrom(
            alice.address,
            bob.address,
            BOOSTER_TOKEN_ID,
            1,
            "0x00"
        );
    });

    it('Checking Booster balances after alice sent one token to bob', async () => {
        const aliceBal = await Edition.balanceOf(alice.address, BOOSTER_TOKEN_ID);
        expect(aliceBal).to.be.equal(1);

        const bobBal = await Edition.balanceOf(bob.address, BOOSTER_TOKEN_ID);
        expect(bobBal).to.be.equal(1);
    });

    it('Checking Booster Token Ownership by Accounts after transferred', async () => {
        const aliceTokens = await Edition.tokensByAccount(alice.address);
        expect(BOOSTER_TOKEN_ID).to.be.equal(aliceTokens[0]);

        const bobTokens = await Edition.tokensByAccount(bob.address);
        expect(BOOSTER_TOKEN_ID).to.be.equal(bobTokens[0]);

    });

    it('Checking Accounts by Booster Token ID after transferred', async () => {
        const tokenUsers = await Edition.accountsByToken(BOOSTER_TOKEN_ID);
        expect(alice.address).to.be.equal(tokenUsers[0]);
        expect(bob.address).to.be.equal(tokenUsers[1]);
    });

  });

  describe('Ultimate Tests', async () => {

    it('alice can not mint Ultimate NFT on hardhat ETH', async () => {
        let tx = Edition.connect(alice).userMintUltimate(ethers.constants.AddressZero, 2);
        await expect(tx).to.be.revertedWith(`ErrorInsufficientDeposit`);
        console.log("Stability Address:", await Edition.stabilityAddress());
        tx = Edition.connect(alice).userMintUltimate(ethers.constants.AddressZero, 2, 
            { value: ethers.utils.parseEther("0.2") });
        //NOTE: The transaction is reverted with Unknown error, where sending ETH to stability pool.
        // Reason:
        //// Harthat test enviroment doesn't support transferring funds to contract address deployed.
        //// It just allows to transfer ETH only to the accounts existing on hardhat local network.
        // Solution:
        //// Tested on Remix
        //// Hardhat local networks don't allow to send ETH to the contract
        //// It works inject web3 env.
        await expect(tx).to.be.revertedWith(`ErrorUnknown`);
    });

    it('Alice can mint Ultimate NFT with Genius Token', async () => {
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
        
        let tx = Edition.connect(alice).userMintUltimate(Genius.address, 2);
        await tx;

        const userTokens = await Edition.tokensByAccount(alice.address);
        expect(ULTIMATE_TOKEN_ID).to.be.equal(userTokens[1]);
        
        const tokenUsers = await Edition.accountsByToken(ULTIMATE_TOKEN_ID);
        expect(alice.address).to.be.equal(tokenUsers[0]);
    });

    it('Checking alice Ultimate balance', async () => {
        const aliceBal = await Edition.balanceOf(alice.address, ULTIMATE_TOKEN_ID);
        expect(aliceBal).to.be.equal(2);
    });

    it('Alice can transfer Ultimate NFT to bob', async () => {
        await Edition.connect(alice).safeTransferFrom(
            alice.address,
            bob.address,
            ULTIMATE_TOKEN_ID,
            1,
            "0x00"
        );
    });

    it('Checking Ultimate balances after alice sent one token to bob', async () => {
        const aliceBal = await Edition.balanceOf(alice.address, ULTIMATE_TOKEN_ID);
        expect(aliceBal).to.be.equal(1);

        const bobBal = await Edition.balanceOf(bob.address, ULTIMATE_TOKEN_ID);
        expect(bobBal).to.be.equal(1);
    });

    it('Checking Ultimate Token Ownership by Accounts after transferred', async () => {
        const aliceTokens = await Edition.tokensByAccount(alice.address);
        expect(ULTIMATE_TOKEN_ID).to.be.equal(aliceTokens[1]);

        const bobTokens = await Edition.tokensByAccount(bob.address);
        expect(ULTIMATE_TOKEN_ID).to.be.equal(bobTokens[1]);

    });

    it('Checking Accounts by Ultimate Token ID after transferred', async () => {
        const tokenUsers = await Edition.accountsByToken(ULTIMATE_TOKEN_ID);
        expect(alice.address).to.be.equal(tokenUsers[0]);
        expect(bob.address).to.be.equal(tokenUsers[1]);
    });

  });
})
