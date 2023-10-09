const {expect} = require('chai');
const hre = require('hardhat');

const APPROVAL_LIMIT = '240000000000000000000';
const ZERO_ADDRESS = '0x0000000000000000000000000000000000000000'

describe('Edition001 Test Cases', async () => {

  let LGenius, Genius, StabilityPool, AuctionHouse, Calendar, Penalty, Miners, Genft, Edition, deployer, alice, bob, geniSigner, editionV1Address;
  before(async () => {
    await hre.ethers.provider.send("hardhat_reset");
    [deployer, alice, bob, editionV1Address] = await hre.ethers.getSigners();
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

    geniSigner = await hre.ethers.getSigner(await Genius.oaGrantor());
    /** Deploy Genft, Edition001 */
    // Deploy Genft controller

    const editionStorage = {
      editionAddress: editionV1Address.address, 
      startTime: 50,
      reserved: 1
    }

    Genft = await (await hre.ethers.getContractFactory('Genft')).deploy(
        Genius.address,
        AuctionHouse.address,
        Calendar.address,
        geniSigner.address, // done so that the test passes
        StabilityPool.address,
        editionV1Address.address,
        editionStorage
    );
    const baseURI = "ipfs://ipfs-cid";
    Edition = await (await hre.ethers.getContractFactory('Edition001')).deploy(
        Genius.address,
        Genft.address,
        StabilityPool.address,
        baseURI
    );
  });

  describe('Nft Controller Tests', async () => {
    it('initializes state properly', async () => {
      const firstEdition = await Genft.historicalEditions(0);
      expect(firstEdition).to.equal(editionV1Address.address);
    
      const storedEdition = await Genft.editionStorage(editionV1Address.address);
      expect(storedEdition.editionAddress).to.equal(editionV1Address.address);
      expect(storedEdition.startTime).to.equal(50); 
      expect(storedEdition.reserved).to.equal(1);
    });
    it('create a new edition', async () => {
        await Genft.connect(geniSigner).newEdition(Edition.address);
    });
    it('mint a new token', async () => {
        // recipient will be alice
        // salt will be a random number
        await Genft.connect(geniSigner).mintNft(alice.address, 123);
    });
    it('can expel edition', async () => {
      await Genft.connect(geniSigner).expelEdition(editionV1Address.address);
    
      const storedEdition = await Genft.editionStorage(editionV1Address.address);
      expect(storedEdition.editionAddress).to.equal(ZERO_ADDRESS);
      expect(storedEdition.startTime).to.equal(0); 
      expect(storedEdition.reserved).to.equal(0);
    });
  });

  describe('Booster Tests', async () => {
    // a redo of integration tests found in v1/test/dai/nft-edition.spec.js will be done here, after controller contract changes are implemented and tested
    // to ensure that the new controller changes don't introduce any bugs
    // note that if there are any devs working on Edition001, these tests will need to be updated
  });
  describe('Ultimate Tests', async () => {
    // a redo of integration tests found in v1/test/dai/nft-edition.spec.js will be done here, after controller contract changes are implemented and tested
    // to ensure that the new controller changes don't introduce any bugs
    // note that if there are any devs working on Edition001, these tests will need to be updated
  })
})
