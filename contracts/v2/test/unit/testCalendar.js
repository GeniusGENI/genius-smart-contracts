// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { ShareSummary, PackedCalendarEndMining, MinerEnd, TodayStorage, PackedCalendarSummarize,
      PerformanceStorage, PackedTotalPps, PackedNewGeniusMiner } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const {  } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

// TODO -- adjust
DEVELOPMENT_MODE = true


describe("Calendar Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, auctions;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;

    const nullAddress = '0x0000000000000000000000000000000000000000';

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        let bal = await genius.balanceOf(addr1.address);
        amountForMiner = bal.div(10000);
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            32768,                // flags (uint16)
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            nullAddress,     // coAccess address
            0                 // unused2 (uint96)
        );

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
        it("should access public mapping 'geniusDaySummaryStore'", async function () {
            await expect(calendar.geniusDaySummaryStore(0)).not.to.be.reverted;
        });

        it("should access public mapping 'genius10DaySummaryStore'", async function () {
            await expect(calendar.genius10DaySummaryStore(0)).not.to.be.reverted;
        });

        it("should access public mapping 'genius100DaySummaryStore'", async function () {
            await expect(calendar.genius100DaySummaryStore(0)).not.to.be.reverted;
        });

        it("should access public mapping 'genius1000DaySummaryStore'", async function () {
            await expect(calendar.genius1000DaySummaryStore(0)).not.to.be.reverted;
        });

        it("should access public variable 'today'", async function () {
            await expect(calendar.today()).not.to.be.reverted;
        });

        it("should access public array 'forDay'", async function () {
            await expect(calendar.forDay(0)).not.to.be.reverted;
        });

        it("should access public array 'for10day'", async function () {
            await expect(calendar.for10day(0)).not.to.be.reverted;
        });

        it("should access public array 'for100day'", async function () {
            await expect(calendar.for100day(0)).not.to.be.reverted;
        });

        it("should access public array 'for1000day'", async function () {
            await expect(calendar.for1000day(0)).not.to.be.reverted;
        });

        it("newGeniusDayTimestamp returns correct value", async function () {
            const ts = await calendar.newGeniusDayTimestamp();
            const today = new TodayStorage(... await calendar.today());
            await expect(ts).to.be.equal(GENIUS_LAUNCH_TIME + today.daySummaries);
        });
    }); // end "Basic Tests"

    it("Development mode is off", async function () {
        await expect(DEVELOPMENT_MODE).to.be.equal(false);
    });

    describe("Dev mode", function () {
        if (!DEVELOPMENT_MODE) { return }

//class ShareSummary {
//    constructor(advanced, advancedPending, basic, basicPending, basicMining) {
//        this.advanced = advanced;
//        this.advancedPending = advancedPending;
//        this.basic = basic;
//        this.basicPending = basicPending;
//        this.basicMining = basicMining;
//    }
//}

//PARAMETERS
//        address owner,
//        uint256 rewardShares,
//        LibGenius.ShareSummary memory ss,
//        bool mintNft

        describe("newMiner Function", function () {
            const rewardShares = 1000;
            const shareSummary = new ShareSummary(1,2,3,4,5);
            const mintNft = false;
            it("Dev mode produces..", async function () {
    //            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, 0);
                let simulatedReturn = await calendar.newMiner(addr1.address, rewardShares, shareSummary, mintNft);
                console.log("simulated return...")
                console.log(simulatedReturn);
                console.log("end simulated return")
                await expect(calendar.newMiner(nullAddress, 0, shareSummary, 6)).to.be.revertedWith("EUnauthorized");
            });

            it("today updated correctly", async function () {
                const initToday = new TodayStorage(...await calendar.today());
//                console.log(initToday);
                await expect(0, "not implemented").to.be.equal(1);
            });

            it("population updated correctly", async function () {
                await expect(0, "not implemented").to.be.equal(1);
            });


        }); // end "newMiner Function"
    }); // end "Dev mode"


    describe("Non Dev mode", function () {
        if (DEVELOPMENT_MODE) { return }

        describe("newMiner Function", function () {
            const shareSummary = new ShareSummary(1,2,3,4,5);
            it("non-mining-contract caller reverts with EUnauthorized", async function () {
                console.log("THIS WILL FAIL IN DEV MODE");
    //            if (DEVELOPMENT_MODE) { return }
                if (DEVELOPMENT_MODE) { this.skip() }

                await expect(calendar.newMiner(nullAddress, 0, shareSummary, 6)).to.be.revertedWith("EUnauthorized");
            });
            /***
             *
             * This is a privileged function. We must enter via:
             *   EOA -> gift -> miners -> calendar.newMiner
             *   EOA -> genius -> miners -> calendar.newMiner
             *   EOA -> ?? -> miners -> calendar.newMiner
             *
             * However, dev mode bypass:
             * EOA -> calendar.newMiner
             *
             ***/
        }); // end "newMiner Function"



        describe("endMining Function", function () {
            const packedCalendarEndMining = new PackedCalendarEndMining(nullAddress, 0, 0, 0, 0);
            const minerEnd = new MinerEnd();

            it("non-mining-contract caller reverts with EUnauthorized", async function () {
                await expect(calendar.endMining(packedCalendarEndMining, minerEnd)).to.be.revertedWith("EUnauthorized");
            });
        }); // end "endMining Function"

        describe("miningCalculations Function", function () {
            const packedCalendarSummarize = new PackedCalendarSummarize(0, nullAddress, 0, 0, 0, 0);
            it("miningCalculations reverted when not called by GENIUS_CONTRACT_TOKEN", async function () {
    //            await expect(0, "test not implemented").to.be.(1);
                await expect(calendar.miningCalculations(packedCalendarSummarize)).to.be.revertedWith("EUnauthorized");
            });
        }); // end "miningCalculations"


        describe("makeGeniusSummary Function", function () {
            const packedCalendarSummarize = new PackedCalendarSummarize(0, nullAddress, 0, 0, 0, 0);
            it("makeGeniusSummary reverted when not called by GENIUS_CONTRACT_TOKEN", async function () {
    //            await expect(0, "test not implemented").to.be.(1);
                await expect(calendar.makeGeniusSummary(packedCalendarSummarize)).to.be.revertedWith("EUnauthorized");
            });
        }); // end "miningCalculations"
    }); // end "Non Dev mode"

    // TODO -- determine if we want to test more than blank values
    describe("snapshot array getters", function () {
        const offset = 0;
        const length = 3;
        it("geniusSummarySnapshot gets values correctly", async function () {
            const summariesStructs = await calendar.geniusSummarySnapshot(offset, length);
            const summaries = summariesStructs.map(struct => new PerformanceStorage(struct.advanced, struct.basic));

            // check if all values are 0
            const allZero = summaries.every(summary => summary.advanced == 0 && summary.basic == 0);

            await expect(summaries.length, "incorrect length").to.be.equal(3);
            await expect(allZero, "all values should be zero").to.be.equal(true);
        });

        it("genius10DaySummarySnapshot gets values correctly", async function () {
            const summariesStructs = await calendar.genius10DaySummarySnapshot(offset, length);
            const summaries = summariesStructs.map(struct => new PerformanceStorage(struct.advanced, struct.basic));

            // check if all values are 0
            const allZero = summaries.every(summary => summary.advanced == 0 && summary.basic == 0);

            await expect(summaries.length, "incorrect length").to.be.equal(3);
            await expect(allZero, "all values should be zero").to.be.equal(true);
        });

        it("genius100DaySummarySnapshot gets values correctly", async function () {
            const summariesStructs = await calendar.genius100DaySummarySnapshot(offset, length);
            const summaries = summariesStructs.map(struct => new PerformanceStorage(struct.advanced, struct.basic));

            // check if all values are 0
            const allZero = summaries.every(summary => summary.advanced == 0 && summary.basic == 0);

            await expect(summaries.length, "incorrect length").to.be.equal(3);
            await expect(allZero, "all values should be zero").to.be.equal(true);
        });

        it("genius1000DaySummarySnapshot gets values correctly", async function () {
            const summariesStructs = await calendar.genius1000DaySummarySnapshot(offset, length);
            const summaries = summariesStructs.map(struct => new PerformanceStorage(struct.advanced, struct.basic));

            // check if all values are 0
            const allZero = summaries.every(summary => summary.advanced == 0 && summary.basic == 0);

            await expect(summaries.length, "incorrect length").to.be.equal(3);
            await expect(allZero, "all values should be zero").to.be.equal(true);
        });
    }); // end "snapshot array getters"


//    function totalPps(LibGenius.PackedTotalPps calldata packed)
    describe("totalPps Function", function () {
//        const packedCalendarSummarize = new PackedCalendarSummarize(0, nullAddress, 0, 0, 0, 0);
        const packedTotalPps = new PackedTotalPps(0, 0, 0);
        it("totalPps ...", async function () {
            await expect(0, "test not implemented").to.be.equal(1);
//            await expect(calendar.totalPps(packedTotalPps)).to.be.revertedWith("EUnauthorized");
        });
    }); // end "totalPps Function"

}); // // end "Calendar Contract"



