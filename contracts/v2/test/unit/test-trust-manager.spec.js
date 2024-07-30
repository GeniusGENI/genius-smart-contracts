// Test via: npx hardhat test contracts/v2/test/unit/test-trust-manager.spec.js
// or npx hardhat test contracts/v2/test/unit/test-trust-manager.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { ShareSummary, PackedCalendarEndMining, MinerEnd, TodayStorage, PackedCalendarSummarize,
        PerformanceStorage, PackedTotalPps, PackedNewGeniusMiner, CalendarResults, AdvShareStorage, BasicShareStorage,
        MinerStorage, RewardSummary
      }
       = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares,
      CalendarDaySummarizer, getCurrentBlockTimestamp, currentGeniusDayGivenTempo,
      analyzeAndPrintEvents, getEventsByName} = require('../../utils/index.js');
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

// TODO -- miningCalculations has been removed from the contract, and it was used a lot. Review how to replace it.

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

DEVELOPMENT_MODE = true

describe("Trust Manager Contract", function () {
    let myContracts;
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, auctions;
    let owner, addr1, addr2, addrs;
    let snapshotId, snapshotIdBeforeStage, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary, packedMintNft, daiForMiner;
    const nullAddress = '0x0000000000000000000000000000000000000000';

    const collAuctionFlags = 49152;
// TODO -- I am assuming this is a basic miner flag
    const geniusAuctionFlags = 32768;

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
        tManager = myContracts.v2.trustManagerContractV2;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        snapshotIdBeforeStage = await hre.ethers.provider.send('evm_snapshot', []);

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
        rewardShares = calculateRewardShares(packedNewGeniusMiner.amount, packedNewGeniusMiner.promiseDays, shareRate);
        shareSummary = await miners.shareSummary();

    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {

    }); // end "Basic Tests"

}); // // end "Trust Manager Contract"



