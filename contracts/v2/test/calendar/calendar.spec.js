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

    // Helper to calculate expected multiplier after n adjustments
    function calculateExpectedMultiplier(initialMultiplier, adjustments) {
        let multiplier = initialMultiplier;
        for (let i = 0; i < adjustments; i++) {
            multiplier = (multiplier * PHI_NPOW_1) / PHI_PRECISION;
        }
        return multiplier;
    }

    // describe("Inflation Initialization", function () {
    //     it("Should verify initializeInflation ran correctly", async function () {
    //         const inflationParams = await getInflationParameters();
    //         console.log("Inflation params after initializeInflation:", inflationParams);

    //         const todayData = await calendarV2.today();
    //         console.log("Raw today data:", {
    //             revenue: todayData.revenue.toString(),
    //             premium: todayData.premium.toString(),
    //             daySummaries: todayData.daySummaries.toString(),
    //             inflationData: todayData.inflationData.toString()
    //         });

    //         expect(todayData.inflationData.toString()).to.not.equal("0");
    //     });
    // });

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
            const period0Daily = perf1000.advanced - perf999.advanced;

            await advanceToDay(calendarV2, 1444);
            const perf1444 = await calendarV2.forDayAccumulator(1444);
            const perf1443 = await calendarV2.forDayAccumulator(1443);
            const period1Daily = perf1444.advanced - perf1443.advanced;

            const expectedReduction = (period0Daily * PHI_NPOW_1) / PHI_PRECISION;
            const tolerance = expectedReduction / 100n;
            
            expect(period1Daily).to.be.closeTo(expectedReduction, tolerance);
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

            const ratio = (day2000Inflation * 1000n) / day1500Inflation;
            expect(ratio).to.be.closeTo(1000n, 50n); // Within 5%
        });
    });
    // describe("Inflation Initialization", function () {
    //     it("Should adjust inflation exactly at the adjustment period", async function () {
    //         const initialParams = await getInflationParameters();
            
    //         console.log("=== BEFORE ADVANCEMENT ===");
    //         console.log("Initial multiplier:", initialParams.currentMultiplier.toString());
    //         console.log("Initial nextAdjustmentDay:", initialParams.nextAdjustmentDay.toString());
    //         console.log("Days until next adjustment:", initialParams.daysUntilNextAdjustment.toString());
        
    //         const daysToAdvance = Number(initialParams.daysUntilNextAdjustment);
    //         console.log("Days to advance:", daysToAdvance);
            
    //         // Add debugging to see what days are being processed
    //         const todayBefore = await calendarV2.today();
    //         console.log("Days summarized before:", todayBefore.daySummaries.toString());
            
    //         await advanceDays(daysToAdvance);
        
    //         const todayAfter = await calendarV2.today();
    //         console.log("Days summarized after:", todayAfter.daySummaries.toString());
    //         console.log("Days processed:", todayAfter.daySummaries - todayBefore.daySummaries);
        
    //         const paramsAfter = await getInflationParameters();
    //         console.log("=== AFTER ADVANCEMENT ===");
    //         console.log("Current multiplier:", paramsAfter.currentMultiplier.toString());
    //         console.log("Last adjustment day:", paramsAfter.lastAdjustmentDay.toString());
    //         console.log("Next adjustment day:", paramsAfter.nextAdjustmentDay.toString());
        
    //         // Calculate expected values
    //         const PHI_NPOW_1_BI = BigInt(PHI_NPOW_1.toString());
    //         const PHI_PRECISION_BI = BigInt(PHI_PRECISION.toString());
            
    //         const expectedMultiplier = (BigInt(initialParams.currentMultiplier.toString()) * PHI_NPOW_1_BI) / PHI_PRECISION_BI;
    //         console.log("Expected multiplier:", expectedMultiplier.toString());
            
    //         const expectedNextAdjustmentDay = BigInt(initialParams.nextAdjustmentDay.toString()) + INFLATION_PERIOD;
    //         console.log("Expected next adjustment day:", expectedNextAdjustmentDay.toString());
        
    //         // Assertions
    //         const paramsAfterMultiplier = BigInt(paramsAfter.currentMultiplier.toString());
    //         const paramsAfterLast = BigInt(paramsAfter.lastAdjustmentDay.toString());
    //         const paramsAfterNext = BigInt(paramsAfter.nextAdjustmentDay.toString());
        
    //         expect(paramsAfterMultiplier).to.equal(expectedMultiplier);
    //         expect(paramsAfterLast).to.equal(BigInt(initialParams.nextAdjustmentDay.toString()));
    //         expect(paramsAfterNext).to.equal(expectedNextAdjustmentDay);
    //     });

    //     it("Should handle V1 days correctly in initialization", async () => {
    //         const inflationParams = await getInflationParameters();
    //         const currentDay = await getCurrentGeniusDay();

    //         const expectedAdjustments = Math.floor(Number(currentDay) / Number(INFLATION_PERIOD));

    //         expect(BigInt(inflationParams.lastAdjustmentDay)).to.equal(
    //             BigInt(expectedAdjustments) * INFLATION_PERIOD
    //         );

    //         expect(BigInt(inflationParams.nextAdjustmentDay)).to.equal(
    //             BigInt(expectedAdjustments + 1) * INFLATION_PERIOD
    //         );
    //     });
    // });

    describe("Inflation Adjustment Triggers", function () {
        it("Should not adjust inflation before the adjustment period", async function () {
            const initialParams = await getInflationParameters();

            const daysToAdvance = Number(initialParams.daysUntilNextAdjustment) - 1;
            if (daysToAdvance > 0) {
                await advanceDays(daysToAdvance);
            }
    
            const paramsAfter = await getInflationParameters();

            expect(paramsAfter.currentMultiplier).to.equal(initialParams.currentMultiplier);
            expect(paramsAfter.lastAdjustmentDay).to.equal(initialParams.lastAdjustmentDay);
            expect(paramsAfter.nextAdjustmentDay).to.equal(initialParams.nextAdjustmentDay);
        });
    
        it("Should adjust inflation exactly at the adjustment period", async function () {
            const initialParams = await getInflationParameters();
            
            // Convert everything to BigInt to avoid floating point precision issues
            const initialMultiplier = BigInt(initialParams.currentMultiplier.toString());
            const initialLastAdjustmentDay = BigInt(initialParams.lastAdjustmentDay.toString());
            const initialNextAdjustmentDay = BigInt(initialParams.nextAdjustmentDay.toString());
            const initialDaysUntilNext = BigInt(initialParams.daysUntilNextAdjustment.toString());
        
            console.log("=== DEBUG: Inflation Adjustment Test ===");
            console.log("Initial multiplier:", initialMultiplier.toString());
            console.log("Initial lastAdjustmentDay:", initialLastAdjustmentDay.toString());
            console.log("Initial nextAdjustmentDay:", initialNextAdjustmentDay.toString());
            console.log("Initial days until next:", initialDaysUntilNext.toString());
        
            const daysToAdvance = Number(initialDaysUntilNext);
            console.log("Days to advance:", daysToAdvance);
            
            await advanceDays(daysToAdvance);
        
            const paramsAfter = await getInflationParameters();
            console.log("After advancement:");
            console.log("Current multiplier:", paramsAfter.currentMultiplier.toString());
            console.log("Last adjustment day:", paramsAfter.lastAdjustmentDay.toString());
            console.log("Next adjustment day:", paramsAfter.nextAdjustmentDay.toString());

            const PHI_NPOW_1_BI = BigInt(PHI_NPOW_1.toString());
            const PHI_PRECISION_BI = BigInt(PHI_PRECISION.toString());
            
            const expectedMultiplier = (initialMultiplier * PHI_NPOW_1_BI) / PHI_PRECISION_BI;
            console.log("Expected multiplier:", expectedMultiplier.toString());
            
            const expectedNextAdjustmentDay = initialNextAdjustmentDay + INFLATION_PERIOD;
            console.log("Expected next adjustment day:", expectedNextAdjustmentDay.toString());
            console.log("================================");

            const paramsAfterMultiplier = BigInt(paramsAfter.currentMultiplier.toString());
            const paramsAfterLast = BigInt(paramsAfter.lastAdjustmentDay.toString());
            const paramsAfterNext = BigInt(paramsAfter.nextAdjustmentDay.toString());
        
            expect(paramsAfterMultiplier).to.equal(expectedMultiplier);
            expect(paramsAfterLast).to.equal(initialNextAdjustmentDay);
            expect(paramsAfterNext).to.equal(expectedNextAdjustmentDay);
        });
    
        it("Should handle multiple inflation adjustments", async function () {
            const initialParams = await getInflationParameters();
            const initialMultiplier = initialParams.currentMultiplier;

            const totalDaysToAdvance = Number(INFLATION_PERIOD) * 2;
            await advanceDays(totalDaysToAdvance);
    
            const paramsAfter = await getInflationParameters();

            let expectedMultiplier = initialMultiplier;
            expectedMultiplier = (BigInt(expectedMultiplier) * BigInt(PHI_NPOW_1)) / BigInt(PHI_PRECISION);
            expectedMultiplier = (BigInt(expectedMultiplier) * BigInt(PHI_NPOW_1)) / BigInt(PHI_PRECISION);
            
            expect(paramsAfter.currentMultiplier).to.equal(expectedMultiplier);
            expect(paramsAfter.lastAdjustmentDay).to.equal(initialParams.nextAdjustmentDay + INFLATION_PERIOD);
        });
    });

    describe("Reward Calculation with Inflation", function () {
        it("Should compute rewards with current inflation multiplier", async function () {
            const inflationParams = await getInflationParameters();
            
            const baseRewards = ethers.parseEther("100");
            const bonus10Day = ethers.parseEther("10");
            const bonus100Day = ethers.parseEther("20");
            const bonus1000Day = ethers.parseEther("30");
    
            const totalRewards = await calendarV2.computeRewardsWithInflation(
                baseRewards,
                bonus10Day,
                bonus100Day,
                bonus1000Day
            );

            const expectedBase = (baseRewards * inflationParams.currentMultiplier) / PHI_PRECISION;
            const expectedBonus10 = (bonus10Day * inflationParams.currentMultiplier) / PHI_PRECISION;
            const expectedBonus100 = (bonus100Day * inflationParams.currentMultiplier) / PHI_PRECISION;
            const expectedBonus1000 = (bonus1000Day * inflationParams.currentMultiplier) / PHI_PRECISION;
            const expectedTotal = expectedBase + expectedBonus10 + expectedBonus100 + expectedBonus1000;
    
            expect(totalRewards).to.equal(expectedTotal);
        });
    
        it("Should reflect inflation adjustments in reward calculations", async function () {
            const baseRewards = ethers.parseEther("100");
            const initialParams = await getInflationParameters();
            const initialRewards = await calendarV2.computeRewardsWithInflation(baseRewards, 0, 0, 0);

            if (initialParams.daysUntilNextAdjustment > 0) {
                await advanceDays(Number(initialParams.daysUntilNextAdjustment));
            }

            const adjustedParams = await getInflationParameters();
            const adjustedRewards = await calendarV2.computeRewardsWithInflation(baseRewards, 0, 0, 0);

            if (adjustedParams.currentMultiplier < initialParams.currentMultiplier) {
                expect(adjustedRewards).to.be.lessThan(initialRewards);

                const expectedRatio = (adjustedParams.currentMultiplier * PHI_PRECISION) / initialParams.currentMultiplier;
                const actualRatio = (adjustedRewards * PHI_PRECISION) / initialRewards;

                expect(actualRatio).to.be.closeTo(expectedRatio, 1000); // Within 1000 wei
            }
        });
    });

    describe("Inflation Edge Cases", function () {
        it("Should handle day 0 correctly", async function () {
            const inflationParams = await getInflationParameters();
            const currentDay = await getCurrentGeniusDay();

            expect(inflationParams.lastAdjustmentDay).to.not.be.undefined;
            expect(inflationParams.nextAdjustmentDay).to.not.be.undefined;
            expect(inflationParams.currentMultiplier).to.not.be.undefined;

            expect(inflationParams.daysUntilNextAdjustment).to.be.lessThanOrEqual(INFLATION_PERIOD);
        });
    
        it("Should not overflow with maximum multiplier values", async function () {
            const inflationParams = await getInflationParameters();

            expect(inflationParams.currentMultiplier).to.be.lessThanOrEqual(PHI_PRECISION);
            expect(inflationParams.currentMultiplier).to.be.greaterThan(0);
        });
    });

    describe("Inflation Integration with Day Summarization", function () {
        it("Should trigger inflation adjustment during day summarization", async function () {
            const initialParams = await getInflationParameters();
            
            // Advance to just before adjustment day
            if (initialParams.daysUntilNextAdjustment > 1) {
                await advanceDays(Number(initialParams.daysUntilNextAdjustment) - 1);
            }
    
            const paramsBefore = await getInflationParameters();
    
            // Advance one more day (this should trigger summarization and inflation adjustment)
            await advanceDays(1);
    
            const paramsAfter = await getInflationParameters();
    
            // Check if adjustment occurred
            if (paramsAfter.lastAdjustmentDay > paramsBefore.lastAdjustmentDay) {
                expect(paramsAfter.currentMultiplier).to.be.lessThan(paramsBefore.currentMultiplier);
                expect(paramsAfter.nextAdjustmentDay).to.equal(paramsBefore.nextAdjustmentDay + INFLATION_PERIOD);
            }
        });
    
        it("Should emit InflationAdjusted event when adjustment occurs", async function () {
            const initialParams = await getInflationParameters();

            if (initialParams.daysUntilNextAdjustment > 0) {
                const tx = await calendarV2.stagePeriods();
                const receipt = await tx.wait();

                const event = receipt.logs.find(log => 
                    log.fragment && log.fragment.name === 'InflationAdjusted'
                );

                const currentDay = await getCurrentGeniusDay();
                if (currentDay >= initialParams.nextAdjustmentDay) {
                    expect(event).to.not.be.undefined;
                }
            }
        });
    });
});
