// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { ShareSummary, PackedCalendarEndMining, MinerEnd, TodayStorage, PackedCalendarSummarize,
        PerformanceStorage, PackedTotalPps, PackedNewGeniusMiner, CalendarResults, AdvShareStorage, BasicShareStorage,
        MinerStorage, RewardSummary
      }
       = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse, advanceBlockchainTime, getCurrentBlockTimestamp, currentGeniusDayGivenTempo
      } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
      } = require("./calculatedResults/calendar")

//const { parse } = require("../../utils");

// TODO -- lingering questions/concerns
/// 1. because of the interconnectedness of the contracts, it is hard to know what is happening where
/// and what is supposed to be happening. It will be good to thoroughly review expectations.
//
/// 2. In endMining, I'm not sure if the days are fully calculated before they are summed.
/// TODO -- make a test for this ^^^, comparing both scenarios
//  3. It would be good to fully review the expectations of the functions and make sure they are aligned with the tests

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

DEVELOPMENT_MODE = true

describe("Migration Contract", function () {
    let Gift, Miners, Genius;
    let myContracts, gift, miners, genius, calendar, auctions;
    let owner, addr1, addr2, addrs;
    let snapshotId, snapshotIdBeforeStage, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary, packedMintNft, daiForMiner;
    const nullAddress = '0x0000000000000000000000000000000000000000';

    const collAuctionFlags = 49152;
    const geniusAuctionFlags = 32768; // TODO -- I am assuming this is a basic miner flag

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        myContracts = await deployAll(false);

        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        rewards = myContracts.v2.rewardsContractV2;
        nftContract = myContracts.v2.genftContractV2;
        vault = myContracts.v2.vaultContractV2;
        dai = myContracts.v2.daiContract;
        migration = myContracts.v2.migrationContractV2;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        daiForMiner = daiBal.div(100);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        let bal = await genius.balanceOf(addr1.address);
        amountForMiner = bal.div(10000);
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            geniusAuctionFlags,   // flags (uint16)
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            nullAddress,     // coAccess address
            0                 // unused2 (uint96)
        );

        shareRate = await miners.shareRate();
//        rewardShares = calculateRewardShares(packedNewGeniusMiner.amount, packedNewGeniusMiner.promiseDays, shareRate);
        shareSummary = await miners.shareSummary();


    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {

        it("should do basic test", async function () {
//            await expect(0).not.to.be.reverted;
            await expect(0, "not implemented").to.be.equal(1);
        });

        it("should verify that all contract public contract variables are accurate", async function () {
            console.log("-----------------A");
            const v1geniusAddress = await migration.v1genius();
            const v1minersAddress = await migration.v1miners();
            const v1cvAddress = await migration.v1cv();
            const v2geniusAddress = await migration.v2genius();
            const v2minersAddress = await migration.v2miners();
            const v2calendarAddress = await migration.v2calendar();
            console.log("-----------------B");

            // Verify each address matches the placeholder address
            expect(v1geniusAddress).to.equal(myContracts.v1.geniusContractV1, "v1genius address does not match");
            expect(v1minersAddress).to.equal(myContracts.v1.minersContractV1, "v1miners address does not match");
            expect(v1cvAddress).to.equal(myContracts.v1.vaultContractV1, "v1cv address does not match");
            expect(v2geniusAddress).to.equal(myContracts.v2.geniusContractV2, "v2genius address does not match");
            expect(v2minersAddress).to.equal(myContracts.v2.minersContractV2, "v2miners address does not match");
            expect(v2calendarAddress).to.equal(myContracts.v2.calendarContractV2, "v2calendar address does not match");
        });

    }); // end "Basic Tests"


    describe("orderAbort Function", function () {
        it("reverts if called by non-v2genius.grantor()", async function () {
//            await expect(0).not.to.be.reverted;
            await expect(0, "not implemented").to.be.equal(1);
        });

        it("calling twice reverts [with]", async function () {
//            await expect(0).not.to.be.reverted;
            await expect(0, "not implemented").to.be.equal(1);
        });


        it("sets abort as true", async function () {
//            await expect(0).not.to.be.reverted;
            await expect(0, "not implemented").to.be.equal(1);
        });

        it("sets abordDay as currentGeniusDay", async function () {
//            await expect(0).not.to.be.reverted;
            await expect(0, "not implemented").to.be.equal(1);
        });

        it("calling twice reverts", async function () {
//            await expect(0).not.to.be.reverted;
            await expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "orderAbort Function"

    it("Development mode is off", async function () {
        await expect(DEVELOPMENT_MODE).to.be.equal(false);
    });

}); // // end "Migration Contract"



