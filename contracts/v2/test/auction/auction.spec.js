// yarn hardhat test --grep "offerMiner" contracts/v2/test/auction/auction.spec.js

const { expect } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");

describe("Auction", function () {
  let contracts = {};
  let snapshotId;
  let nftId = 1;
  let minersV2,
    geniusV2,
    auctionsV2,
    editionContractV2,
    minerOwner,
    bidder,
    lowestMinerId;

  before(async function () {
    // deploy all contracts
    const deployments = await deployAllContracts({ verbose: true });
    contracts = deployments.contracts;
    // Take a snapshot after deployment
    snapshotId = await ethers.provider.send("evm_snapshot", []);
  });

  beforeEach(async function () {
    minersV2 = contracts.MinersV2.contract;
    geniusV2 = contracts.GeniusV2.contract;
    auctionsV2 = contracts.AuctionHouseV2.contract;
    editionContractV2 = contracts.Editions.contract;
    [minerOwner, bidder] = await ethers.getSigners();

    try {
      const tx = await editionContractV2.connect(minerOwner)
        .freeMint(minerOwner.address, nftId, 3);
      await tx.wait();
      console.log(
        `freeMint successful: ${minerOwner.address} minted 3 NFTs of ID ${nftId}`
      );
    }
    catch (err) {
      console.error("freeMint failed:", err);
    }

    // Get GENI tokens from faucet for both accounts
    await geniusV2.connect(minerOwner).mintFree();
    await geniusV2.connect(bidder).mintFree();

    function randomInt(min, max) {
      return Math.floor(Math.random() * (max - min + 1)) + min;
    }

    lowestMinerId = null;

    // 1) Creating the lowest miner up front ---
    {
      const params = {
        token: geniusV2.address,
        amount: ethers.utils.parseUnits("1", 9), // 1 GENI
        beneficiary: ethers.constants.AddressZero,
        flags: 0,
        promiseDays: 1, // 1 day
        unused1: 0,
        coAccess: ethers.constants.AddressZero,
      };
      const meta = { owner: minerOwner.address, credit: 0 };

      // Dry-run to get the ID without sending
      lowestMinerId = await minersV2.connect(minerOwner)
        .callStatic.newGeniusMiner(params, meta, ethers.constants.HashZero);

      // Actual on-chain creation
      const tx0 = await minersV2.connect(minerOwner)
        .newGeniusMiner(params, meta, ethers.constants.HashZero);
      await tx0.wait();

      console.log(
        `Lowest miner created: ID=${lowestMinerId.toString()}, ` +
          `1 GENI, 1 day`
      );
    }

    // 2) Create the other 99 miners with random values ---
    for (let i = 0; i < 99; i++) {
      const geniAmount = randomInt(1, 4444);
      const promiseDays = randomInt(1, 4444);

      const params = {
        token: geniusV2.address,
        amount: ethers.utils.parseUnits(geniAmount.toString(), 9),
        beneficiary: ethers.constants.AddressZero,
        flags: 0,
        promiseDays,
        unused1: 0,
        coAccess: ethers.constants.AddressZero,
      };
      const meta = { owner: minerOwner.address, credit: 0 };

      // get the ID
      const minerId = await minersV2.connect(minerOwner)
        .callStatic.newGeniusMiner(params, meta, ethers.constants.HashZero);

      // send the tx
      const tx = await minersV2.connect(minerOwner)
        .newGeniusMiner(params, meta, ethers.constants.HashZero);
      await tx.wait();

      //////////////////////////////////////////////////////////////////
      // *** uncomment the log below to see all the miner details *** //
      //////////////////////////////////////////////////////////////////
      // console.log(
      //   `Miner #${i + 2} created: ID=${minerId.toString()}, ` +
      //   `${geniAmount} GENI, ${promiseDays} days`
      // );
    }

    console.log("All 100 miners created!");
    console.log("Lowest miner ID was:", lowestMinerId.toString());

    await addDays(10);
  });

  afterEach(async () => {
    // Revert to the snapshot
    await ethers.provider.send("evm_revert", [snapshotId]);
    snapshotId = await ethers.provider.send("evm_snapshot", []);
  });

  describe("offerMiner tests", function () {
    it("Should revert if the miner Weight is less than 500", async () => {
      await expect(
        auctionsV2.connect(minerOwner).offerMiner(
          lowestMinerId, // minerKey - using index 1
          0, // fetchPermit (0 since we don't need trustee permission)
          1 //Nft Id that was minted to the miner
        )
      ).to.be.revertedWith("ENotEnoughWeight()");
    });

    it("Should create 100 miners and pass with burning Genft", async () => {
      const randomMinerKey = Math.floor(Math.random() * 99) + 1;

      await expect(
        auctionsV2.connect(minerOwner).offerMiner(
          randomMinerKey, // random minerKey from created miners
          0, //fetch permit
          1 // GenftId
        )
      ).to.emit(editionContractV2, "TransferSingle");
    });

    it("should fail when there's no GENFT to burn", async () => {
      const randomMinerKey = Math.floor(Math.random() * 99) + 1;

      await expect(
        auctionsV2.connect(minerOwner).offerMiner(
          randomMinerKey, // random miner key from created miners
          0, //fetch permit
          33 // GenftId false value
        )
      ).to.be.reverted;
    });
  });
});
