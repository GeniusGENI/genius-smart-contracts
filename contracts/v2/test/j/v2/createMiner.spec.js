const { expect } = require("chai");
const { beginCollateral } = require("../../../utils");
const config = require("../../../scripts/config/deploy-config")
const hre = require("hardhat");
const { getNewMinerFlags, packNewGeniusMiner } = require("../utils")

describe("Create Miner", async () => {
  let LGenius, GeniusV1, StabilityPoolV1, AuctionHouseV1, CalendarV1, PenaltyV1, MinersV1, HexodusV1,GenftV1, Dai, GeniusLib, Migration, GeniusV2, VaultV2, CalendarV2, AuctionHouseV2, Gift, MinersV2, GenftV2, owner;

  before(async () => {
    [owner, user1, user2, user3, user4, user5, user6, user7, user8, user9] = await hre.ethers.getSigners();
    const {GENIUS_OA} = process.env;

    LGenius = await hre.ethers.getContractFactory("LegacyGenius");
    LGenius = await LGenius.deploy();
    await LGenius.deployed();

    GeniusV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Genius.sol:Genius");
    GeniusV1 = await GeniusV1.deploy(GENIUS_OA, GENIUS_OA);
    await GeniusV1.deployed();

    StabilityPoolV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/StabilityPool.sol:StabilityPool");
    StabilityPoolV1 = await StabilityPoolV1.deploy(GeniusV1.address, GENIUS_OA, GENIUS_OA);
    await StabilityPoolV1.deployed();

    AuctionHouseV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Auction.sol:GeniusAuctionHouse");
    AuctionHouseV1 = await AuctionHouseV1.deploy(GeniusV1.address);
    await AuctionHouseV1.deployed();

    CalendarV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Calendar.sol:Calendar");
    CalendarV1 = await CalendarV1.deploy(GeniusV1.address, AuctionHouseV1.address);
    await CalendarV1.deployed();

    PenaltyV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Penalty.sol:PenaltyCounter");
    PenaltyV1 = await PenaltyV1.deploy(GeniusV1.address, CalendarV1.address, AuctionHouseV1.address);
    await PenaltyV1.deployed();

    MinersV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Miners.sol:Miners");
    MinersV1 = await MinersV1.deploy(GeniusV1.address, PenaltyV1.address,
      CalendarV1.address, StabilityPoolV1.address, AuctionHouseV1.address, LGenius.address);
    await MinersV1.deployed();

    HexodusV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/Hexodus.sol:Hexodus");
    HexodusV1 = await HexodusV1.deploy(GeniusV1.address, MinersV1.address, CalendarV1.address);
    await HexodusV1.deployed();

    GenftV1 = await hre.ethers.getContractFactory("contracts/v1/contracts/nft/Controller.sol:Genft");
    GenftV1 = await GenftV1.deploy(GeniusV1.address,
      AuctionHouseV1.address,
      CalendarV1.address,
      MinersV1.address,
      StabilityPoolV1.address,
      PenaltyV1.address
    );
    await GenftV1.deployed();

    await GeniusV1.setStabilityPoolAddress(StabilityPoolV1.address);
    await GeniusV1.setAuctionContract(AuctionHouseV1.address);
    await GeniusV1.setCalendarContract(CalendarV1.address);
    await GeniusV1.setPenaltyContract(PenaltyV1.address);
    await GeniusV1.setMinersContract(MinersV1.address);
    await GeniusV1.setHexodusContract(HexodusV1.address);
    await GeniusV1.setGnftContract(GenftV1.address);
    await AuctionHouseV1.setStabilityContract(StabilityPoolV1.address);

    Dai = await hre.ethers.getContractFactory("Dai");
    Dai = await Dai.deploy();

    console.log("Legacy Genius deployed to:", LGenius.address);
    console.log("Dai deployed to: ", Dai.address);

    console.log('--------------------------------------------');
    console.log('V1 Contracts');
    console.log('--------------------------------------------');
    console.log("[V1] LegacyGenius deployed to: ", LGenius.address);
    console.log("[V1] Genius deployed to: ", GeniusV1.address);
    console.log("[V1] Calendar deployed to: ", CalendarV1.address);
    console.log("[V1] Auction House deployed to: ", AuctionHouseV1.address);
    console.log("[V1] Stability Pool deployed to: ", StabilityPoolV1.address);
    console.log("[V1] Penalty Counter deployed to: ", PenaltyV1.address);
    console.log("[V1] Miners deployed to: ", MinersV1.address);
    console.log("[V1] Hexodus deployed to: ", HexodusV1.address);
    console.log("[V1] GNFT deployed to: ", GenftV1.address);

    await beginCollateral(StabilityPoolV1, [
      {
        address: Dai.address,
        rate: 1400000000000000
      },
      {
        address: GeniusV1.address,
        rate: 1098039216000
      },
      {
        address: ethers.constants.AddressZero,
        rate: 1098039216000
      },
    ]);

    GeniusLib = await hre.ethers.getContractFactory("LibGenius");
    GeniusLib = await GeniusLib.deploy();
    await GeniusLib.deployed();

    AuctionHouseV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Auctions.sol:Auctions");
    AuctionHouseV2 = await AuctionHouseV2.deploy();
    await AuctionHouseV2.deployed();

    Migration = await hre.ethers.getContractFactory("Migration");
    Migration = await Migration.deploy();
    await Migration.deployed();

    GeniusV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius");
    GeniusV2 = await GeniusV2.deploy(GENIUS_OA, GENIUS_OA);
    await GeniusV2.deployed();

    VaultV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Vault.sol:Vault");
    VaultV2 = await VaultV2.deploy();
    await VaultV2.deployed();

    CalendarV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Calendar.sol:Calendar");
    CalendarV2 = await CalendarV2.deploy();
    await CalendarV2.deployed();

    Gift = await hre.ethers.getContractFactory("contracts/v2/contracts/Gift.sol:Gift");
    Gift = await Gift.deploy();
    await Gift.deployed();

    MinersV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners");
    MinersV2 = await MinersV2.deploy();
    await MinersV2.deployed();

    GenftV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/nft/Controller.sol:NftController");
    GenftV2 = await GenftV2.deploy();

    console.log('--------------------------------------------');
    console.log("GeniusLib deployed to:", GeniusLib.address);
    console.log("Migration deployed to:", Migration.address);
    console.log('--------------------------------------------');
    console.log('V2 Contracts');
    console.log('--------------------------------------------');
    console.log("[V2] Genius deployed to:", GeniusV2.address);
    console.log("[V2] Calendar deployed to:", CalendarV2.address);
    console.log("[V2] Auction House deployed to:", AuctionHouseV2.address);
    console.log("[V2] DAI deployed to: ", Dai.address);
    console.log("[V2] Vault deployed to: ", VaultV2.address);
    console.log("[V2] Gift deployed to: ", Gift.address);
    console.log("[V2] Miners deployed to: ", MinersV2.address);
    console.log("[V2] GNFT deployed to: ", GenftV2.address);
    console.log('--------------------------------------------');

    // await beginCollateral(VaultV2, [
    //   {
    //     address: Dai.address,
    //     rate: 1400000000000000
    //   },
    //   {
    //     address: GeniusV2.address,
    //     rate: 1098039216000
    //   },
    //   {
    //     address: ethers.constants.AddressZero,
    //     rate: 1098039216000
    //   },
    // ]);

    console.log('--------------------------------------------');


    await GeniusV2.mintFree();
    await Gift.mintFree();
    await GeniusV1.mintFree();

    console.log('Deploy Complete');
    // transfer 1000 genius to user1
    await GeniusV2.transfer(user1.address, 2000n);
  });

  describe("Create Miner promise days checks", async () => {
    it("Should always revert if promise days are greater than 4444", async () => {
      const params = {
        token: GeniusV2.address,
        amount: ethers.BigNumber.from(10),
        beneficiary: ethers.constants.AddressZero,  
        flags: ethers.BigNumber.from(0),
        promiseDays: ethers.BigNumber.from(4445),
        unused1: ethers.BigNumber.from(0),
        coAccess: ethers.constants.AddressZero,
        unused2: ethers.BigNumber.from(0),
      }
    
      await expect(
        MinersV2.newGeniusMiner(
          params,
          owner.address,  
          ethers.BigNumber.from(0)
        )
      ).to.be.revertedWith("EPromiseDays");
    });
    it("Should always revert if promise days is less than 1", async () => {

      const params = {
        token: GeniusV2.address,
        amount: ethers.BigNumber.from(10), 
        beneficiary: ethers.constants.AddressZero,
        flags: ethers.BigNumber.from(0),
        promiseDays: ethers.BigNumber.from(0),
        unused1: ethers.BigNumber.from(0),
        coAccess: ethers.constants.AddressZero,
        unused2: ethers.BigNumber.from(0)
      }
    
      await expect(
        MinersV2.newGeniusMiner(params, owner.address, ethers.BigNumber.from(0))
      ).to.be.revertedWith("EPromiseDays");
    
    });

  describe("Create a miner with Genius", async () => {
    it("Should always revert if zero genius is sent", async () => {
      const params = {
        token: GeniusV2.address,
        amount: ethers.BigNumber.from(0),
        beneficiary: ethers.constants.AddressZero,
        flags: ethers.BigNumber.from(0),
        promiseDays: ethers.BigNumber.from(1),
        unused1: ethers.BigNumber.from(0), 
        coAccess: ethers.constants.AddressZero,
        unused2: ethers.BigNumber.from(0)
      }
    
      await expect(
        MinersV2.newGeniusMiner(params, owner.address, ethers.BigNumber.from(0))
      ).to.be.revertedWith("EInvalidGeniusMiner");
    });
    it("Should successfully create a miner with correct promise days and sufficient genius", async () => {
      const params = {
        token: GeniusV2.address,
        amount: ethers.BigNumber.from(1000),
        beneficiary: ethers.constants.AddressZero,
        flags: ethers.BigNumber.from(0),
        promiseDays: ethers.BigNumber.from(4444),
        unused1: ethers.BigNumber.from(0),
        coAccess: ethers.constants.AddressZero,
        unused2: ethers.BigNumber.from(0)
      }
    
      await MinersV2.newGeniusMiner(params, user1.address, ethers.BigNumber.from(0));
      
      const miner = (await MinersV2.getMiners(owner.address, 0, 1))[0];
    
      expect(miner.promiseDays).to.equal(4444);
      expect(miner.genius).to.equal(1000); 
      expect(miner.state).to.equal(0);

    });
    it("Should always revert miner.shares is set, but the genius token is used", async () => {

      const flags = ethers.BigNumber.from(16384); // bit 14 set for Released Shares
    
      const params = {
        token: GeniusV2.address, 
        amount: ethers.BigNumber.from(1000),
        beneficiary: ethers.constants.AddressZero,
        flags: flags,
        promiseDays: ethers.BigNumber.from(30),
        unused1: ethers.BigNumber.from(0),
        coAccess: ethers.constants.AddressZero,
        unused2: ethers.BigNumber.from(0)
      }
    
      await expect(
        MinersV2.newGeniusMiner(params, owner.address, ethers.BigNumber.from(0))
      ).to.be.revertedWith("ECannotBeCredit");
    });
  });

  describe("Create a miner with legacy tokens (LGENI)", () => {

    it("Should always revert miner.shares is set, but the legacy token is used", async () => {
      const flags = ethers.BigNumber.from(16384); 
  
      const params = {
        token: LGenius.address,
        amount: ethers.BigNumber.from(1000),
        beneficiary: ethers.constants.AddressZero,
        flags: flags,
        promiseDays: ethers.BigNumber.from(30),  
        unused1: ethers.BigNumber.from(0),
        coAccess: ethers.constants.AddressZero,
        unused2: ethers.BigNumber.from(0)
      }
  
      await expect(
        MinersV2.newGeniusMiner(params, owner.address, ethers.BigNumber.from(0))
      ).to.be.revertedWith("ECannotBeCredit");
  
    });
  
    it("Should fail if more than MAX_LEGACY is sent", async () => {
      const maxLegacy = ethers.BigNumber.from("4444001000000000000000000");
      
      const params = {
        token: LGenius.address,
        amount: maxLegacy,
        beneficiary: ethers.constants.AddressZero,  
        flags: ethers.BigNumber.from(0),
        promiseDays: ethers.BigNumber.from(30),
        unused1: ethers.BigNumber.from(0),
        coAccess: ethers.constants.AddressZero,
        unused2: ethers.BigNumber.from(0)
      }
  
      await expect(
        MinersV2.newGeniusMiner(params, owner.address, ethers.BigNumber.from(0))
      ).to.be.revertedWith("EOverLegacyMaximum");
  
    });
  
    it("Should fail if legacy is used, but the miner is not advanced", async() => {
      const flags = ethers.BigNumber.from(32768); // bit 15 set for advanced
  
      const params = {
        token: LGenius.address,
        amount: ethers.BigNumber.from(4444000),
        beneficiary: ethers.constants.AddressZero,
        flags: flags,
        promiseDays: ethers.BigNumber.from(30),
        unused1: ethers.BigNumber.from(0),  
        coAccess: ethers.constants.AddressZero,
        unused2: ethers.BigNumber.from(0)
      }
  
      await expect(
        MinersV2.newGeniusMiner(params, owner.address, ethers.BigNumber.from(0))
      ).to.be.revertedWith("EMustBeAdvanced");
  
    });
  });

  describe("Create an advanced miner", async () => {
    it("Should always fail to create an advanced miner if there are less than 90 promise days", async () => {
      const flags = ethers.BigNumber.from(32768); // bit 15 set for advanced
  
      const params = {
        token: GeniusV2.address,
        amount: ethers.BigNumber.from(1000),
        beneficiary: ethers.constants.AddressZero,
        flags: flags,
        promiseDays: ethers.BigNumber.from(30),  
        unused1: ethers.BigNumber.from(0),
        coAccess: ethers.constants.AddressZero,
        unused2: ethers.BigNumber.from(0)
      }
  
      await expect(
        MinersV2.newGeniusMiner(params, owner.address, ethers.BigNumber.from(0))
      ).to.be.revertedWith("EPromiseDays");
    });
  });

  describe("Create a miner with the collateral contract (VAULT)", async () => {

    it("Should revert if collateral amount is zero", async () => {
      const params = {
        token: GeniusV2.address, 
        amount: ethers.BigNumber.from(0),
        beneficiary: ethers.constants.AddressZero,
        flags: ethers.BigNumber.from(0),
        promiseDays: ethers.BigNumber.from(30),
        unused1: ethers.BigNumber.from(0),
        coAccess: ethers.constants.AddressZero,    
        unused2: ethers.BigNumber.from(0)
      }
  
      await expect(
        VaultV2.issueGeniusCredit(params)  
      ).to.be.revertedWith("EInvalidTokenAmount");
    });
    it("Should revert if miner policy is not set", async () => {
      const params = {
       token: GeniusV2.address,
       amount: ethers.BigNumber.from(1000),
       beneficiary: ethers.constants.AddressZero,
       flags: ethers.BigNumber.from(0),
       promiseDays: ethers.BigNumber.from(30),
       unused1: ethers.BigNumber.from(0),
       coAccess: ethers.constants.AddressZero,   
       unused2: ethers.BigNumber.from(0)
      }
  
      await expect(
        VaultV2.connect(user1).issueGeniusCredit(params)
      ).to.be.revertedWith("EMustBeAdvancedCredit");
    });
  });

  // describe("Create a miner via Issue Genius Credits", async () => {
  //   it("Should always revert if the miner is not an advanced miner", async () => {});
  //   it("Should always revert if the credit flag is not set", async () => {});
  //   it("Should always revert if the miner shares flag is not set", async () => {});
  //   it("Should always revert if the miner policy flag is not set", async () => {});
  //   // what do we do about promise days here? would this fail if the promise days is less than 90 days?
  //   it("Should successfully create a miner if shares, policy, and credit flags are set", async () => {});
  // });

  // // this should be an exhaustive list of all the different tokens that can be used to create a miner
  // describe("Create a miner with LGENI, GIFT, etc", async () => {
  //   it("Should always revert if the v1 token is used to attempt to create a miner", async () => {});
  //   it("Should always revert if the policy is not set", async () => {});
  //   it("Should always revert if promise days is less than 90 days", async () => {});
  //   it("Should successfully create a miner with LGENI", async () => {});
  //   it("Should successfully create a miner with GIFT", async () => {});
  });
});
