const { expect } = require("chai");
const { beginCollateral } = require("../../../utils");
const config = require("../../../scripts/config/deploy-config");
const hre = require("hardhat");
const { getMinerParams, getShareBit } = require("./utils");

async function expectMinerRevert(params, contract, owner, reason) {
  await expect(
    contract.newGeniusMiner(params, owner.address, 0),
  ).to.be.revertedWith(reason);
}

async function expectVaultRevert(params, contract, reason) {
  await expect(contract.issueGeniusCredit(params)).to.be.revertedWith(reason);
}

describe("Create Miner", async () => {
  let LGenius,
    GeniusV1,
    StabilityPoolV1,
    AuctionHouseV1,
    CalendarV1,
    PenaltyV1,
    MinersV1,
    HexodusV1,
    GenftV1,
    Dai,
    GeniusLib,
    Migration,
    GeniusV2,
    VaultV2,
    CalendarV2,
    AuctionHouseV2,
    Gift,
    MinersV2,
    GenftV2,
    owner;

  before(async () => {
    [owner, user1, user2, user3, user4, user5, user6, user7, user8, user9] =
      await hre.ethers.getSigners();
    const { GENIUS_OA } = process.env;

    LGenius = await hre.ethers.getContractFactory("LegacyGenius");
    LGenius = await LGenius.deploy();
    await LGenius.deployed();

    GeniusV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Genius.sol:Genius",
    );
    GeniusV1 = await GeniusV1.deploy(GENIUS_OA, GENIUS_OA);
    await GeniusV1.deployed();

    StabilityPoolV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/StabilityPool.sol:StabilityPool",
    );
    StabilityPoolV1 = await StabilityPoolV1.deploy(
      GeniusV1.address,
      GENIUS_OA,
      GENIUS_OA,
    );
    await StabilityPoolV1.deployed();

    AuctionHouseV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Auction.sol:GeniusAuctionHouse",
    );
    AuctionHouseV1 = await AuctionHouseV1.deploy(GeniusV1.address);
    await AuctionHouseV1.deployed();

    CalendarV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Calendar.sol:Calendar",
    );
    CalendarV1 = await CalendarV1.deploy(
      GeniusV1.address,
      AuctionHouseV1.address,
    );
    await CalendarV1.deployed();

    PenaltyV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Penalty.sol:PenaltyCounter",
    );
    PenaltyV1 = await PenaltyV1.deploy(
      GeniusV1.address,
      CalendarV1.address,
      AuctionHouseV1.address,
    );
    await PenaltyV1.deployed();

    MinersV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Miners.sol:Miners",
    );
    MinersV1 = await MinersV1.deploy(
      GeniusV1.address,
      PenaltyV1.address,
      CalendarV1.address,
      StabilityPoolV1.address,
      AuctionHouseV1.address,
      LGenius.address,
    );
    await MinersV1.deployed();

    HexodusV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Hexodus.sol:Hexodus",
    );
    HexodusV1 = await HexodusV1.deploy(
      GeniusV1.address,
      MinersV1.address,
      CalendarV1.address,
    );
    await HexodusV1.deployed();

    GenftV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/nft/Controller.sol:Genft",
    );
    GenftV1 = await GenftV1.deploy(
      GeniusV1.address,
      AuctionHouseV1.address,
      CalendarV1.address,
      MinersV1.address,
      StabilityPoolV1.address,
      PenaltyV1.address,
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

    console.log("--------------------------------------------");
    console.log("V1 Contracts");
    console.log("--------------------------------------------");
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
        rate: 1400000000000000,
      },
      {
        address: GeniusV1.address,
        rate: 1098039216000,
      },
      {
        address: ethers.constants.AddressZero,
        rate: 1098039216000,
      },
    ]);

    GeniusLib = await hre.ethers.getContractFactory("LibGenius");
    GeniusLib = await GeniusLib.deploy();
    await GeniusLib.deployed();

    AuctionHouseV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Auctions.sol:Auctions",
    );
    AuctionHouseV2 = await AuctionHouseV2.deploy();
    await AuctionHouseV2.deployed();

    Migration = await hre.ethers.getContractFactory("Migration");
    Migration = await Migration.deploy();
    await Migration.deployed();

    GeniusV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Genius.sol:Genius",
    );
    GeniusV2 = await GeniusV2.deploy(GENIUS_OA, GENIUS_OA);
    await GeniusV2.deployed();

    VaultV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Vault.sol:Vault",
    );
    VaultV2 = await VaultV2.deploy();
    await VaultV2.deployed();

    CalendarV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Calendar.sol:Calendar",
    );
    CalendarV2 = await CalendarV2.deploy();
    await CalendarV2.deployed();

    Gift = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Gift.sol:Gift",
    );
    Gift = await Gift.deploy();
    await Gift.deployed();

    MinersV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Miners.sol:Miners",
    );
    MinersV2 = await MinersV2.deploy();
    await MinersV2.deployed();

    GenftV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/nft/Controller.sol:NftController",
    );
    GenftV2 = await GenftV2.deploy();

    console.log("--------------------------------------------");
    console.log("GeniusLib deployed to:", GeniusLib.address);
    console.log("Migration deployed to:", Migration.address);
    console.log("--------------------------------------------");
    console.log("V2 Contracts");
    console.log("--------------------------------------------");
    console.log("[V2] Genius deployed to:", GeniusV2.address);
    console.log("[V2] Calendar deployed to:", CalendarV2.address);
    console.log("[V2] Auction House deployed to:", AuctionHouseV2.address);
    console.log("[V2] DAI deployed to: ", Dai.address);
    console.log("[V2] Vault deployed to: ", VaultV2.address);
    console.log("[V2] Gift deployed to: ", Gift.address);
    console.log("[V2] Miners deployed to: ", MinersV2.address);
    console.log("[V2] GNFT deployed to: ", GenftV2.address);
    console.log("--------------------------------------------");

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

    console.log("--------------------------------------------");

    await GeniusV2.mintFree();
    await Gift.mintFree();
    await GeniusV1.mintFree();

    console.log("Deploy Complete");
    // transfer 1000 genius to user1
    await GeniusV2.transfer(user1.address, 2000n);
  });

  describe("Miner creation tests", async () => {
    describe("Create a miner with Genius", async () => {
      it("Should always revert if zero genius is sent", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          amount: ethers.BigNumber.from(0),
        });
        await expectMinerRevert(params, MinersV2, owner, "EInvalidGeniusMiner");
      });
      it("Should successfully create a miner with correct promise days and sufficient genius", async () => {
        const params = getMinerParams({ token: GeniusV2.address });
        await MinersV2.newGeniusMiner(
          params,
          user1.address,
          ethers.BigNumber.from(0),
        );
        const miner = (await MinersV2.getMiners(owner.address, 0, 1))[0];

        expect(miner.promiseDays).to.equal(365);
        expect(miner.genius).to.equal(10);
        expect(miner.state).to.equal(0);
      });
      it("Should always revert miner.shares is set, but the genius token is used", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          flags: ethers.BigNumber.from(16384),
        });
        await expectMinerRevert(params, MinersV2, owner, "DevCannotBeCredit");
      });
    });

    describe("Create a miner with legacy tokens (LGENI)", () => {
      it("Should always revert miner.shares is set, but the legacy token is used", async () => {      
        const params = getMinerParams({
          token: LGenius.address,
          flags: ethers.BigNumber.from(16384),
        });
        await expectMinerRevert(params, MinersV2, owner, "DevCannotBeCredit");
      });

      it("Should fail if more than MAX_LEGACY is sent", async () => {
        const params = getMinerParams({
          token: LGenius.address,
          amount: ethers.BigNumber.from("4444001000000000000000001"),
        });
        await expectMinerRevert(params, MinersV2, owner, "EOverLegacyMaximum");
      });

      it("Should fail if legacy is used, but the miner is not advanced", async () => {
        const params = getMinerParams({
          token: LGenius.address
        });
        await expectMinerRevert(params, MinersV2, owner, "DevMustBeAdvanced");
      });
      it("Should successfully create a miner with legacy tokens", async () => {
        const params = getMinerParams({ token: LGenius.address, amount: ethers.BigNumber.from(100000000), flags: ethers.BigNumber.from(32768) });
        await LGenius.approve(MinersV2.address, ethers.BigNumber.from(100000000));
        await MinersV2.newGeniusMiner(
          params,
          owner.address,
          ethers.BigNumber.from(0),
        );
        const miner = (await MinersV2.getMiners(owner.address, 0, 1))[0];

        // Test getShareBit utility
        const bit85Released = getShareBit(miner.share, 85); 
        expect(bit85Released).to.be.false; // Not released yet

        expect(miner.promiseDays).to.equal(365);
        expect(miner.genius).to.equal(10);
        expect(miner.state).to.equal(0);
      });
    });

    describe("Create an advanced miner", async () => {
      it("Should always fail to create an advanced miner if there are less than 90 promise days", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          flags: ethers.BigNumber.from(32768),
          promiseDays: ethers.BigNumber.from(89),
        });
        await expectMinerRevert(params, MinersV2, owner, "EPromiseDays");
      });
    });

    describe("Create a miner with the collateral contract (VAULT)", async () => {
      it("Should revert if collateral amount is zero", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          amount: ethers.BigNumber.from(0),
        });
        await expectVaultRevert(params, VaultV2, "EInvalidTokenAmount");
      });
      it("Should revert if miner policy is not set", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          flags: ethers.BigNumber.from(32768),
        });
        await expectVaultRevert(params, VaultV2, "DevMustBeAdvancedCredit");
      });
      it("Should revert if the credit policy is not set", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          flags: ethers.BigNumber.from(16384),
        });
        await expectVaultRevert(params, VaultV2, "DevMustBeAdvancedCredit");
      });
      it("Should succesfully create a miner with the collateral contract", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          flags: ethers.BigNumber.from(49152)
        });
        await GeniusV2.approve(VaultV2.address, ethers.BigNumber.from(100000000));
        await VaultV2.issueGeniusCredit(params);
      });
    });

    describe("Create a miner with the gift contract", async () => {
      it("Should always revert if the gift contract is used, but the credit flag is set", async () => {
        const params = getMinerParams({
          token: Gift.address,
          flags: ethers.BigNumber.from(16384),
        });
        await expectMinerRevert(params, MinersV2, owner, "DevCannotBeCredit");
      });
      it("Should always revert if the gift contract is used, but the credit policy is not set", async () => {
        const params = getMinerParams({
          token: Gift.address
        });
        await expectMinerRevert(params, MinersV2, owner, "DevMustBeAdvanced");
      });
      it("Should successfully create a miner with the gift contract", async () => {
        // test fails if amount is =< 100000
        const params = getMinerParams({
          token: Gift.address,
          amount: ethers.BigNumber.from(1000000),
          flags: ethers.BigNumber.from(32768),
        });
        await Gift.approve(MinersV2.address, ethers.BigNumber.from(1000000));
        await MinersV2.newGeniusMiner(
          params,
          owner.address,
          0,
        );
      });
    });

    describe("Create a miner with a non authorized token", async () => {
      it("Should always revert if the token is not authorized", async () => {
        const params = getMinerParams({
          token: Dai.address,
        });
        await expectMinerRevert(params, MinersV2, owner, "EUnauthorized");
      });
    });

    describe("Miner internal tests", async () => {
      it("_newGeniusMiner: Should always revert if promise days are greater than 4444", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          promiseDays: ethers.BigNumber.from(4445),
        });
        await expectMinerRevert(params, MinersV2, owner, "EPromiseDays");
      });
      it("_newGeniusMiner: Should always revert if promise days is less than 1", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          promiseDays: ethers.BigNumber.from(0),
        });
        await expectMinerRevert(params, MinersV2, owner, "EPromiseDays");
      });
      it("_newGeniusMiner: Should always revert if the exodus flag is set", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          flags: ethers.BigNumber.from(64),
        });
        await expectMinerRevert(params, MinersV2, owner, "EInvalidMinerFlags");
      });
      it("_newGeniusMiner: Should always revert if the exodus flag is set", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          flags: ethers.BigNumber.from(8192),
        });
        await expectMinerRevert(params, MinersV2, owner, "EInvalidMinerFlags");
      });
      it("_newGeniusMiner: Should always revert if policy is set and promise days are less than 90", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          flags: ethers.BigNumber.from(32768),
          promiseDays: ethers.BigNumber.from(89),
        });
        await expectMinerRevert(params, MinersV2, owner, "EPromiseDays");
      });
      it("_newGeniusMiner: Should always revert if genius is zero", async () => {
        const params = getMinerParams({
          token: GeniusV2.address,
          amount: ethers.BigNumber.from(0),
        });
        await expectMinerRevert(params, MinersV2, owner, "EInvalidGeniusMiner");
      });
      // it("_newGeniusMiner: Should always revert if more than max genius is sent", async () => {
      //   const params = getMinerParams({
      //     token: GeniusV2.address,
      //     amount: ethers.utils.parseUnits("4444000001", 9),
      //   });
      //   await expectMinerRevert(params, MinersV2, owner, "EInvalidGeniusMiner");
      // });
    });
  });
});
