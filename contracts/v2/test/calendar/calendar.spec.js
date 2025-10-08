const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");
const { PHI_PRECISION, PHI_NPOW_1, GENIUS_RATIO, GENIUS_LAUNCH_TIME } = require("../../utils/constants");

describe("Calendar", () => {
    let contracts = {};
    let snapshotId;
    let dai;
    let minersV2, calendarV2, geniusV2, trustManager, minerOwner, flags;
    const INFLATION_PERIOD = 1444n;

    before(async () => {
      const deployments = await deployAllContracts({ verbose: true });
      contracts = deployments.contracts;
      dai = deployments.Dai;
      snapshotId = await ethers.provider.send("evm_snapshot", []);
  
      [minerOwner] = await ethers.getSigners();
    
      minersV2 = contracts.MinersV2.contract;
      calendarV2 = contracts.CalendarV2.contract;
      geniusV2 = contracts.GeniusV2.contract;
      trustManager = contracts.TrustManager.contract;
    });

    afterEach(async () => {
      await ethers.provider.send("evm_revert", [snapshotId]);
      snapshotId = await ethers.provider.send("evm_snapshot", []);
    });

    // Helper function to create a new genius miner
    async function createNewGeniusMiner() {
        await geniusV2.connect(minerOwner).mintFree();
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

        const tx0 = await minersV2.connect(minerOwner)
            .newGeniusMiner(params, meta, ethers.constants.HashZero);
        await tx0.wait();

        console.log("Miner Created!!");
    }


    async function advanceTimeByDays(days) {
        const secondsToAdvance = days * 24 * 60 * 60;
        await ethers.provider.send("evm_increaseTime", [secondsToAdvance]);
        await ethers.provider.send("evm_mine", []);
        
        const launchTime = Number(GENIUS_LAUNCH_TIME);
        const block = await ethers.provider.getBlock('latest');
        const currentDay = Math.floor((block.timestamp - launchTime) / (24 * 60 * 60));
        
        console.log(`Advanced ${days} days. Current genius day: ${currentDay}`);
        return currentDay;
    }

    function expectCloseTo(actual, expected, tolerancePercent = 1n) {
        const tolerance = (expected * tolerancePercent) / 100n;
        const diff = actual > expected ? actual - expected : expected - actual;
        expect(diff).to.be.lte(tolerance,
            `Expected ${actual} to be close to ${expected} (tolerance: ${tolerance})`
        );
    }

    function toBigInt(value) {
        return BigInt(value.toString());
    }

    describe("Period 0 (Days 0-1443)", () => {
        it("should have no adjustment in first period", async () => {
            await calendarV2.connect(minerOwner).stagePeriods();
            
            const today = await calendarV2.today();
            const lastDay = Number(today.daySummaries) - 1;

            expect(lastDay).to.be.lessThan(Number(INFLATION_PERIOD));
            
            const perf = await calendarV2.forDayAccumulator(100);
            expect(perf.advanced).to.be.gt(0);
            expect(perf.basic).to.be.gt(0);
        });

        it("should calculate inflation without adjustment on day 1443", async () => {
            await advanceToDay(calendarV2, 1443);
            
            const perf1443 = await calendarV2.forDayAccumulator(1443);
            const perf1442 = await calendarV2.forDayAccumulator(1442);

            const dailyInflation = perf1443.advanced - perf1442.advanced;

            expect(dailyInflation).to.be.gt(0);
        });
    });

    describe("Period 1 (Days 1444-2887)", () => {
        it("should apply PHI^-1 adjustment starting at day 1444", async () => {
            console.log("\n=== TEST START ===");
            
            // Step 1: Advance time to day 1000 and create miner
            console.log("\n=== ADVANCING TO ~DAY 1000 ===");
            await advanceTimeByDays(1000);
            
            console.log("Creating first miner to trigger summarization...");
            await createNewGeniusMiner();
            
            const today1 = await calendarV2.today();
            const summarizedDay1 = Number(today1.daySummaries);
            console.log(`Summarized up to day: ${summarizedDay1}`);
            
            // Wait for summarization to complete and check a day that's definitely been summarized
            // Use a day that's less than or equal to the summarized day
            const testDay0 = Math.min(10, summarizedDay1 - 1); // Use a small day that's definitely summarized
            console.log(`\n=== CHECKING DAY ${testDay0} (Period 0) ===`);
            
            const perf0 = await calendarV2.forDayAccumulator(testDay0);
            const perf0minus1 = await calendarV2.forDayAccumulator(testDay0 - 1);
            
            console.log(`Day ${testDay0} accumulated:`, perf0.advanced.toString());
            console.log(`Day ${testDay0-1} accumulated:`, perf0minus1.advanced.toString());
            
            const period0Daily = toBigInt(perf0.advanced.sub(perf0minus1.advanced));
            console.log("Period 0 daily inflation:", period0Daily.toString());
            
            if (period0Daily === 0n) {
                // If it's still 0, there might be an issue with the summarization logic
                console.log("WARNING: Period 0 daily is 0. Checking if summarization worked...");
                
                // Check if any days have non-zero accumulation
                for (let i = 1; i <= Math.min(5, summarizedDay1); i++) {
                    const perf = await calendarV2.forDayAccumulator(i);
                    const perfPrev = await calendarV2.forDayAccumulator(i - 1);
                    const daily = toBigInt(perf.advanced.sub(perfPrev.advanced));
                    console.log(`Day ${i} daily: ${daily.toString()}`);
                }
                
                throw new Error(`No daily inflation found in summarized days (0-${summarizedDay1})`);
            }
            
            // Step 2: Advance to day 1444+ and create another miner
            console.log("\n=== ADVANCING TO ~DAY 1500 (into period 1) ===");
            const additionalDays = 500; // Go to ~day 1500
            await advanceTimeByDays(additionalDays);
            
            console.log("Creating second miner to trigger summarization...");
            await createNewGeniusMiner();
            
            const today2 = await calendarV2.today();
            const summarizedDay2 = Number(today2.daySummaries);
            console.log(`Summarized up to day: ${summarizedDay2}`);
            
            // Get a day in period 1 that's been summarized  
            // Use a day that's definitely been summarized (close to the current summarized day)
            const testDay1 = Math.min(1445, summarizedDay2 - 1);
            console.log(`\n=== CHECKING DAY ${testDay1} (Period 1) ===`);
            
            const perf1 = await calendarV2.forDayAccumulator(testDay1);
            const perf1minus1 = await calendarV2.forDayAccumulator(testDay1 - 1);
            
            console.log(`Day ${testDay1} accumulated:`, perf1.advanced.toString());
            console.log(`Day ${testDay1-1} accumulated:`, perf1minus1.advanced.toString());
            
            const period1Daily = toBigInt(perf1.advanced.sub(perf1minus1.advanced));
            console.log("Period 1 daily inflation:", period1Daily.toString());
            
            if (period1Daily === 0n) {
                throw new Error(`Period 1 daily is 0 at day ${testDay1} - summarization didn't work!`);
            }
            
            // Calculate and verify the ratio
            console.log("\n=== COMPARING PERIODS ===");
            const actualRatio = (period1Daily * PHI_PRECISION) / period0Daily;
            
            console.log("Period 0 daily:", period0Daily.toString());
            console.log("Period 1 daily:", period1Daily.toString());
            console.log("Expected ratio (PHI^-1):", PHI_NPOW_1.toString());
            console.log("Actual ratio:", actualRatio.toString());
            
            // Period 1 should be less than period 0
            expect(period1Daily < period0Daily).to.be.true(
                `Period 1 (${period1Daily}) should be < period 0 (${period0Daily})`
            );
            
            // Ratio should be close to PHI^-1 (within 2%)
            const ratioTolerance = PHI_NPOW_1 / 50n;
            const ratioDiff = actualRatio > PHI_NPOW_1 ? actualRatio - PHI_NPOW_1 : PHI_NPOW_1 - actualRatio;
            
            console.log("Ratio tolerance (2%):", ratioTolerance.toString());
            console.log("Ratio difference:", ratioDiff.toString());
            console.log("Percentage off:", Number(ratioDiff * 100n / PHI_NPOW_1), "%");
            
            expect(ratioDiff <= ratioTolerance).to.be.true(
                `Ratio difference ${ratioDiff} exceeds tolerance ${ratioTolerance}`
            );
        });
    
        it("should maintain consistent reduction throughout period 1", async () => {
            await advanceToDay(calendarV2, 1500);
            const perf1500 = await calendarV2.forDayAccumulator(1500);
            const perf1499 = await calendarV2.forDayAccumulator(1499);
            const day1500Inflation = perf1500.advanced - perf1499.advanced;

            await advanceToDay(calendarV2, 2000);
            const perf2000 = await calendarV2.forDayAccumulator(2000);
            const perf1999 = await calendarV2.forDayAccumulator(1999);
            const day2000Inflation = perf2000.advanced - perf1999.advanced;

            const ratio = (BigInt(day2000Inflation) * 1000n) / BigInt(day1500Inflation);
            expect(ratio).to.equal(1000n);
        });
    });

    describe("Period 2 (Days 2888-4331)", () => {
        it("should apply (PHI^-1)^2 adjustment starting at day 2888", async () => {
            await advanceToDay(calendarV2, 1000);
            const perf1000 = await calendarV2.forDayAccumulator(1000);
            const perf999 = await calendarV2.forDayAccumulator(999);
            const period0Daily = perf1000.advanced - perf999.advanced;

            await advanceToDay(calendarV2, 2888);
            const perf2888 = await calendarV2.forDayAccumulator(2888);
            const perf2887 = await calendarV2.forDayAccumulator(2887);
            const period2Daily = perf2888.advanced - perf2887.advanced;

            const phi_npow_2 = (PHI_NPOW_1 * PHI_NPOW_1) / PHI_PRECISION;
            const expectedReduction = (period0Daily * phi_npow_2) / PHI_PRECISION;
            const tolerance = expectedReduction / 100n;

            expect(period2Daily).to.be.closeTo(expectedReduction, tolerance);
            expect(period2Daily).to.be.lt(period0Daily / 2n);
        });
    });

    describe("Mathematical Correctness", () => {
        it("should compound adjustments correctly across multiple periods", async () => {
            const testDays = [100, 1444, 2888, 4332];
            const inflations = [];

            for (const day of testDays) {
                await advanceToDay(calendarV2, day);
                const perfCurrent = await calendarV2.forDayAccumulator(day);
                const perfPrev = await calendarV2.forDayAccumulator(day - 1);
                inflations.push(toBigInt(perfCurrent.advanced) - toBigInt(perfPrev.advanced));
            }

            const ratio1to0 = (inflations[1] * PHI_PRECISION) / inflations[0];
            const ratio2to1 = (inflations[2] * PHI_PRECISION) / inflations[1];
            const ratio3to2 = (inflations[3] * PHI_PRECISION) / inflations[2];

            expectCloseTo(ratio1to0, PHI_NPOW_1, 2n);
            expectCloseTo(ratio2to1, PHI_NPOW_1, 2n);
            expectCloseTo(ratio3to2, PHI_NPOW_1, 2n);
        });
    });
});
