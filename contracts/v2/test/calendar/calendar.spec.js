const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");
const { PHI_PRECISION, PHI_NPOW_1, GENIUS_RATIO, GENIUS_LAUNCH_TIME } = require("../../utils/constants");

describe("Calendar", () => {
    let contracts = {};
    let snapshotId;
    let dai;
    let minersV2, calendarV2, trustManager, minerOwner, flags;
    const INFLATION_PERIOD = 1444n;

    before(async () => {
      const deployments = await deployAllContracts({ verbose: true });
      contracts = deployments.contracts;
      dai = deployments.Dai;
      snapshotId = await ethers.provider.send("evm_snapshot", []);
  
      [minerOwner] = await ethers.getSigners();
    
      minersV2 = contracts.MinersV2.contract;
      calendarV2 = contracts.CalendarV2.contract;
      trustManager = contracts.TrustManager.contract;
    });

    // beforeEach(async () => {
    //     await calendarV2.connect(minerOwner).initializeInflation();
    // });
  
    afterEach(async () => {
      await ethers.provider.send("evm_revert", [snapshotId]);
      snapshotId = await ethers.provider.send("evm_snapshot", []);
    });

    // Helper function to get inflation state
    async function getInflationState() {
        const state = await calendarV2.getInflationState();
        return {
            lastInflationDay: state.lastInflationDay,
            currentMultiplier: state.currentMultiplier,
            nextInflationDay: state.nextInflationDay,
            currentDay: state.currentDay
        };
    }

    // Helper to get current genius day
    async function getCurrentGeniusDay() {
        const tempo = await calendarV2.getTempo();
        const currentBlock = await ethers.provider.getBlock("latest");
        const currentTimestamp = currentBlock.timestamp;

        if (tempo > 0) {
            return (currentTimestamp - GENIUS_LAUNCH_TIME) / tempo;
        }
        else {
            return (BigInt(currentTimestamp) - BigInt(GENIUS_LAUNCH_TIME)) / BigInt(24n * 60n * 60n);
        }
    }

    async function advanceToDay(calendar, targetDay) {
        const today = await calendar.today();
        const currentDay = Number(today.daySummaries);
        
        if (currentDay >= targetDay) {
            return;
        }

        const daysNeeded = targetDay - currentDay;
        const batchSize = 300;
        const batches = Math.ceil(daysNeeded / batchSize);

        for (let i = 0; i < batches; i++) {
            await calendar.stagePeriods();
        }
    }

    // Helper function to get inflation parameters
    async function getInflationParameters() {
        const params = await calendarV2.getInflationParameters();
        return {
            currentMultiplier: params.currentMultiplier,
            lastAdjustmentDay: params.lastAdjustmentDay,
            nextAdjustmentDay: params.nextAdjustmentDay,
            daysUntilNextAdjustment: params.daysUntilNextAdjustment
        };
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
            await advanceToDay(calendarV2, 1000);
            const perf1000 = await calendarV2.forDayAccumulator(1000);
            const perf999 = await calendarV2.forDayAccumulator(999);
            const period0Daily = BigInt(perf1000.advanced.sub(perf999.advanced).toString());
        
            await advanceToDay(calendarV2, 1444);
            const perf1444 = await calendarV2.forDayAccumulator(1444);
            const perf1443 = await calendarV2.forDayAccumulator(1443);
            const period1Daily = BigInt(perf1444.advanced.sub(perf1443.advanced).toString());
        
            const expectedReduction = (BigInt(period0Daily) * BigInt(PHI_NPOW_1)) / BigInt(PHI_PRECISION);
            
            console.log("Period 0 daily:", period0Daily.toString());
            console.log("Period 1 daily:", period1Daily.toString());
            console.log("Expected reduction:", expectedReduction.toString());
            console.log("PHI_NPOW_1:", PHI_NPOW_1.toString());
            console.log("Ratio:", ((BigInt(period1Daily) * BigInt(PHI_PRECISION)) / BigInt(period0Daily)).toString());

            const tolerance = expectedReduction / 50n;
            const diff = period1Daily > expectedReduction 
                ? period1Daily - expectedReduction 
                : expectedReduction - period1Daily;
            
            console.log("Tolerance:", tolerance.toString());
            console.log("Actual diff:", diff.toString());
            
            expect(diff <= tolerance).to.be.true(
                `Difference ${diff} exceeds tolerance ${tolerance}`
            );
            expect(period1Daily).to.be.lt(period0Daily);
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
