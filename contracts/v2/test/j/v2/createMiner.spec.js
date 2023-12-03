const { expect } = require("chai");
const { beginCollateral } = require("../../../utils");
const config = require("../../../scripts/config/deploy-config")
const hre = require("hardhat");

describe("Create Miner", async () => {
  let LGenius,
    GeniusV1,
    StabilityPoolV1,
    AuctionHouseV1,
    CalendarV1,
    // PenaltyV1,
    MinersV1,
    // HexodusV1,
    GenftV1,
    Dai,
    // GeniusLib,
    // Migration,
    GeniusV2,
    VaultV2,
    CalendarV2,
    AuctionHouseV2,
    Gift,
    MinersV2,
    GenftV2,
    owner;

    // core: {
    //   V1_GENIUS_CONTRACT_NFT_CONTROLLER: '0x2279B7A0a67DB372996a5FaB50D91eAA73d2eBe6',
    //   V1_GENIUS_CONTRACT_AUCTIONS: '0xCf7Ed3AccA5a467e9e704C703E8D87F634fB0Fc9',
    //   V1_GENIUS_CONTRACT_CALENDAR: '0xDc64a140Aa3E981100a9becA4E685f962f0cF6C9',
    //   V1_GENIUS_CONTRACT_COLLATERAL_VAULT: '0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0',
    //   V1_GENIUS_CONTRACT_TOKEN: '0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512',
    //   V1_GENIUS_HEXODUS_CONTRACT: '0xa513E6E4b8f2a923D98304ec87F64353C4D5C853',
    //   V1_GENIUS_CONTRACT_MINERS: '0x0165878A594ca255338adfa4d48449f69242Eb8F',
    // },
    // lib: {
    //   GENIUS_CONTRACT_LEGACY: '0x5FbDB2315678afecb367f032d93F642f64180aa3',
    //   GENIUS_CONTRACT_AUCTIONS: '0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1',
    //   GENIUS_CONTRACT_CALENDAR: '0x7a2088a1bFc9d81c55368AE168C2C02570cB814F',
    //   GENIUS_CONTRACT_COLLATERAL_AUCTIONS: '0x0165878A594ca255338adfa4d48449f69242Eb8F',
    //   GENIUS_CONTRACT_COLLATERAL_VAULT: '0x4A679253410272dd5232B3Ff7cF5dbB88f295319',
    //   GENIUS_CONTRACT_GIFT_TOKEN: '0x0165878A594ca255338adfa4d48449f69242Eb8F',
    //   GENIUS_CONTRACT_MINERS: '0xc5a5C42992dECbae36851359345FE25997F5C42d',
    //   GENIUS_CONTRACT_NFT_CONTROLLER: '0x67d269191c92Caf3cD7723F116c85e6E9bf55933',
    //   GENIUS_CONTRACT_NFT_EDITION: '0x0165878A594ca255338adfa4d48449f69242Eb8F',
    //   GENIUS_CONTRACT_NFT_ROYALTIES: '0x0165878A594ca255338adfa4d48449f69242Eb8F',
    //   GENIUS_CONTRACT_PREMIUM: '0x0165878A594ca255338adfa4d48449f69242Eb8F',
    //   GENIUS_CONTRACT_REWARDS: '0x0165878A594ca255338adfa4d48449f69242Eb8F',
    //   GENIUS_CONTRACT_TOKEN: '0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f',
    // }

  before(async () => {
    [owner, user1, user2, user3, user4, user5, user6, user7, user8, user9] =
      await hre.ethers.getSigners();
    const { GENIUS_OA } = process.env;

    const configLib = config.hardhat.lib;
    const configCore = config.hardhat.core;

    LGenius = await hre.ethers.getContractFactory("LegacyGenius");
    LGenius = LGenius.attach(configLib.GENIUS_CONTRACT_LEGACY);

    GeniusV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Genius.sol:Genius",
    );
    GeniusV1 = GeniusV1.attach(configCore.V1_GENIUS_CONTRACT_TOKEN);

    // TODO: verify this is the right contract
    // V1_GENIUS_CONTRACT_COLLATERAL_VAULT == stability pool ???
    StabilityPoolV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/StabilityPool.sol:StabilityPool",
    );
    StabilityPoolV1 = StabilityPoolV1.attach(configCore.V1_GENIUS_CONTRACT_COLLATERAL_VAULT);

    AuctionHouseV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Auction.sol:GeniusAuctionHouse",
    );
    AuctionHouseV1 = AuctionHouseV1.attach(configCore.V1_GENIUS_CONTRACT_AUCTIONS)

    CalendarV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Calendar.sol:Calendar",
    );
    CalendarV1 = CalendarV1.attach(configCore.V1_GENIUS_CONTRACT_CALENDAR);

    // PenaltyV1 = await hre.ethers.getContractFactory(
    //   "contracts/v1/contracts/Penalty.sol:PenaltyCounter",
    // );
    // PenaltyV1 = PenaltyV1.attach(configCore.V);

    MinersV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/Miners.sol:Miners",
    );
    MinersV1 = MinersV1.attach(configCore.V1_GENIUS_CONTRACT_MINERS);

    // HexodusV1 = await hre.ethers.getContractFactory(
    //   "contracts/v1/contracts/Hexodus.sol:Hexodus",
    // );
    // HexodusV1 = HexodusV1.attach(configCore.V1_GENIUS_CONTRACT_HEXODUS);

    GenftV1 = await hre.ethers.getContractFactory(
      "contracts/v1/contracts/nft/Controller.sol:Genft",
    );
    GenftV1 = GenftV1.attach(configCore.V1_GENIUS_CONTRACT_NFT_CONTROLLER);

    await GeniusV1.setStabilityPoolAddress(StabilityPoolV1.address);
    await GeniusV1.setAuctionContract(AuctionHouseV1.address);
    await GeniusV1.setCalendarContract(CalendarV1.address);
    // await GeniusV1.setPenaltyContract(PenaltyV1.address);
    await GeniusV1.setMinersContract(MinersV1.address);
    // await GeniusV1.setHexodusContract(HexodusV1.address);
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
    // console.log("[V1] Penalty Counter deployed to: ", PenaltyV1.address);
    console.log("[V1] Miners deployed to: ", MinersV1.address);
    // console.log("[V1] Hexodus deployed to: ", HexodusV1.address);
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

    // GeniusLib = await hre.ethers.getContractFactory("LibGenius");
    // GeniusLib = GeniusLib.attach(configLib.GENIUS_CONTRACT_LIB);

    AuctionHouseV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Auctions.sol:Auctions",
    );
    AuctionHouseV2 = AuctionHouseV2.attach(configLib.GENIUS_CONTRACT_AUCTIONS)

    // Migration = await hre.ethers.getContractFactory("Migration");
    // Migration = Migration.attach(configLib.GENIUS_CONTRACT_MIGRATION);

    GeniusV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Genius.sol:Genius",
    );
    GeniusV2 = GeniusV2.attach(configLib.GENIUS_CONTRACT_TOKEN);

    VaultV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Vault.sol:Vault",
    );
    VaultV2 = VaultV2.attach(configLib.GENIUS_CONTRACT_COLLATERAL_VAULT);

    CalendarV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/Calendar.sol:Calendar",
    );
    CalendarV2 = CalendarV2.attach(configLib.GENIUS_CONTRACT_CALENDAR);

    // Gift = await hre.ethers.getContractFactory(
    //   "contracts/v2/contracts/Gift.sol:Gift",
    // );
    // Gift = Gift.attach(configLib.GENIUS_CONTRACT_GIFT_TOKEN);

    // MinersV2 = await hre.ethers.getContractFactory(
    //   "contracts/v2/contracts/Miners.sol:Miners",
    // );
    // MinersV2 = MinersV2.attach(configLib.GENIUS_CONTRACT_MINERS);

    MinersV2 = await hre.ethers.getContractAt("contracts/v2/contracts/Miners.sol:Miners", configLib.GENIUS_CONTRACT_MINERS)

    GenftV2 = await hre.ethers.getContractFactory(
      "contracts/v2/contracts/nft/Controller.sol:NftController",
    );
    GenftV2 = GenftV2.attach(configLib.GENIUS_CONTRACT_NFT_CONTROLLER);

    console.log("--------------------------------------------");
    // console.log("GeniusLib deployed to:", GeniusLib.address);
    // console.log("Migration deployed to:", Migration.address);
    console.log("--------------------------------------------");
    console.log("V2 Contracts");
    console.log("--------------------------------------------");
    console.log("[V2] Genius deployed to:", GeniusV2.address);
    console.log("[V2] Calendar deployed to:", CalendarV2.address);
    console.log("[V2] Auction House deployed to:", AuctionHouseV2.address);
    console.log("[V2] DAI deployed to: ", Dai.address);
    console.log("[V2] Vault deployed to: ", VaultV2.address);
    // console.log("[V2] Gift deployed to: ", Gift.address);
    console.log("[V2] Miners deployed to: ", MinersV2.address);
    console.log("[V2] GNFT deployed to: ", GenftV2.address);
    console.log("--------------------------------------------");

    await beginCollateral(VaultV2, [
      {
        address: Dai.address,
        rate: 1400000000000000,
      },
      {
        address: GeniusV2.address,
        rate: 1098039216000,
      },
      {
        address: ethers.constants.AddressZero,
        rate: 1098039216000,
      },
    ]);

    console.log("--------------------------------------------");

    await GeniusV2.mintFree();
    // await Gift.mintFree();
    await GeniusV1.mintFree();

    console.log("Deploy Complete");
    // transfer 1000 genius to user1
    await GeniusV2.transfer(user1.address, 1000n);
  });

  describe("Create a miner with promise days", async () => {
    it("Should always revert if promise days are greater than 4444", async () => {
      await MinersV2.newGeniusMiner(
        {
          genius: 0,
          promiseDays: 4446,
          flags: 0,
          coAccess: ethers.constants.AddressZero,
          beneficiary: ethers.constants.AddressZero,
          legacyAmount: 0n,
          token: GeniusV2.address,
          collateralAmount: 0n,
        },
        owner.address,
      );
    });
  //   it("Should always revert if promise days is less than 1", async () => {
  //     await expect(
  //       MinersV2.newGeniusMiner(
  //         {
  //           genius: 1000n,
  //           promiseDays: 0,
  //           flags: 0,
  //           coAccess: ethers.constants.AddressZero,
  //           beneficiary: ethers.constants.AddressZero,
  //           legacyAmount: 0n,
  //           token: GeniusV2.address,
  //           collateralAmount: 0n,
  //         },
  //         owner.address,
  //       ),
  //     ).to.be.revertedWith("EPromiseDays()");
  //   });
  // });

  // describe("Create a miner with Genius", async () => {
  //   it("Should always revert for a zero or less genius miner ", async () => {
  //     await expect(
  //       MinersV2.newGeniusMiner(
  //         {
  //           genius: 0,
  //           promiseDays: 1,
  //           flags: 0,
  //           coAccess: ethers.constants.AddressZero,
  //           beneficiary: ethers.constants.AddressZero,
  //           legacyAmount: 0n,
  //           token: GeniusV2.address,
  //           collateralAmount: 0n,
  //         },
  //         owner.address,
  //       ),
  //     ).to.be.revertedWith("EInvalidGeniusMiner()");
  //   });
  //   it("Should successfully create a miner with correct promise days and sufficient genius", async () => {
  //     const geniusBalanceBefore = await GeniusV2.balanceOf(user1.address);
  //     await MinersV2.connect(user1).newGeniusMiner(
  //       {
  //         genius: 1000n,
  //         promiseDays: 4444,
  //         flags: 0,
  //         coAccess: ethers.constants.AddressZero,
  //         beneficiary: ethers.constants.AddressZero,
  //         legacyAmount: 0n,
  //         token: GeniusV2.address,
  //         collateralAmount: 0n,
  //       },
  //       owner.address,
  //     );
  //     const geniusBalanceAfter = await GeniusV2.balanceOf(user1.address);
  //     console.log(geniusBalanceBefore, geniusBalanceAfter)

  //     expect(geniusBalanceBefore - geniusBalanceAfter).to.equal(1000n);

  //     let miner = await MinersV2.getMiners(owner.address, 0, 1);
  //     miner = miner[0];

  //     expect(miner.promiseDays).to.equal(4444);
  //     expect(miner.genius).to.equal(1000n);
  //     expect(miner.state).to.equal(0);
  //   });
  });

  describe("Create a miner with shares", async () => {
    it("Should always revert if miner.shares == 0", async () => {});
    it("Should always revert if share amount flag is not set", async () => {});
    // are these two independent? ie; if the flag is set, but miner.shares is 0, should it still revert?
    it("Should successfully create a miner if miner.shares > 0 and the share flag is set", async () => {});
  });

  describe("Create an advanced miner", async () => {
    // what if miner.shares is set, or miner.policy is set, but not both?
    it("Should revert if miner.shares and miner.policy are both set, but the promise days is less than 90 days", async () => {});
  });

  describe("Create a miner via Issue Genius Credits", async () => {
    it("Should always revert if the miner is not an advanced miner", async () => {});
    it("Should always revert if the credit flag is not set", async () => {});
    it("Should always revert if the miner shares flag is not set", async () => {});
    it("Should always revert if the miner policy flag is not set", async () => {});
    // what do we do about promise days here? would this fail if the promise days is less than 90 days?
    it("Should successfully create a miner if shares, policy, and credit flags are set", async () => {});
  });

  // this should be an exhaustive list of all the different tokens that can be used to create a miner
  describe("Create a miner with LGENI, GIFT, etc", async () => {
    it("Should always revert if the v1 token is used to attempt to create a miner", async () => {});
    it("Should always revert if the policy is not set", async () => {});
    it("Should always revert if promise days is less than 90 days", async () => {});
    it("Should successfully create a miner with LGENI", async () => {});
    it("Should successfully create a miner with GIFT", async () => {});
  });
});
