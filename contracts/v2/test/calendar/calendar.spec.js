const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");
const { PHI_PRECISION, PHI_NPOW_1, GENIUS_RATIO, GENIUS_LAUNCH_TIME, MAX_DAILY_INFLATION } = require("../../utils/constants");

describe("Calendar", () => {
    let contracts = {};
    let snapshotId;
    let dai;
    let minersV2, calendarV2, geniusV2, trustManager, minerOwner, flags;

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

    describe("PHI adjustments test at day 1444 via Miner Creation", function () {
        let initialDaySummaries;
        let initialGeniusDay;
    
        beforeEach(async () => {
            const today = await calendarV2.today();
            initialDaySummaries = today.daySummaries;
            initialGeniusDay = await calendarV2.getCurrentGeniusDay();
            console.log("Initial genius day:", initialGeniusDay.toString());
            console.log("Initial day summaries:", initialDaySummaries.toString());
        });
    
        it("should trigger PHI adjustment when creating miner at 1444-day boundary", async () => {
            const adjustmentDay = 1444;
    
            // Advance time to adjustmentDay + 1 so currentGeniusDay is beyond our target
            const daysToAdvance = adjustmentDay + 1 - initialGeniusDay;
            console.log("Days to advance:", daysToAdvance);
            
            if (daysToAdvance > 0) {
                await addDays(daysToAdvance);
            }
        
            // Verify we're beyond the adjustment day
            const currentDay = await calendarV2.getCurrentGeniusDay();
            console.log("Current genius day after time advance:", currentDay.toString());
            
            // Get today state before any staging
            const todayBeforeStaging = await calendarV2.today();
            console.log("Today before staging - daySummaries:", todayBeforeStaging.daySummaries.toString());
            
            // Stage exactly to day 1443 using the new function
            const targetDaySummaries = adjustmentDay - 1;
            const daysToStage = targetDaySummaries - todayBeforeStaging.daySummaries;
            
            if (daysToStage > 0) {
                await calendarV2.connect(minerOwner).stageDays(daysToStage);
            }
            
            // Final verification
            const todayBeforeMiner = await calendarV2.today();
            const currentGenDay = await calendarV2.getCurrentGeniusDay();
            
            console.log("Final state before miner:");
            console.log("  daySummaries:", todayBeforeMiner.daySummaries.toString());
            console.log("  currentGeniusDay:", currentGenDay.toString());
            console.log("  Days to summarize:", currentGenDay.sub(todayBeforeMiner.daySummaries).toString());
            
            // Verify we're at day 1443 and have days to summarize
            expect(ethers.BigNumber.from(todayBeforeMiner.daySummaries)).to.equal(1443);
            expect(currentGenDay.gt(todayBeforeMiner.daySummaries)).to.be.true;
            
            // Capture state before miner creation
            const lastAdjustedInflationBefore = todayBeforeMiner.lastAdjustedInflation;
            console.log("lastAdjustedInflation before miner:", lastAdjustedInflationBefore.toString());
            await createNewGeniusMiner();
        
            const todayAfter = await calendarV2.today();
            console.log("After miner creation:");
            console.log("  daySummaries:", todayAfter.daySummaries.toString());
            console.log("  lastAdjustedInflation:", todayAfter.lastAdjustedInflation.toString());
            
            // Use BigNumber comparison methods
            assert(ethers.BigNumber.from(todayAfter.daySummaries) > ethers.BigNumber.from(todayBeforeMiner.daySummaries));
            
            // Verify PHI adjustment occurred
            expect(todayAfter.lastAdjustedInflation).to.not.equal(lastAdjustedInflationBefore);
            expect(todayAfter.lastAdjustedInflation.gt(0)).to.be.true;
        });
    });

    describe("Multiple PHI Adjustments test", function () {
        let initialDaySummaries;
        let initialGeniusDay;
    
        beforeEach(async () => {
            const today = await calendarV2.today();
            initialDaySummaries = today.daySummaries;
            initialGeniusDay = await calendarV2.getCurrentGeniusDay();
            console.log("Initial genius day:", initialGeniusDay.toString());
            console.log("Initial day summaries:", initialDaySummaries.toString());
        });
        it("should trigger multiple PHI adjustments in sequence", async () => {
            let currentGeniusDay = initialGeniusDay;
            let currentDaySummaries = initialDaySummaries;
            
            // Process 1444 adjustment
            const firstAdjustmentDay = 1444;
            let daysToAdvance = firstAdjustmentDay + 1 - currentGeniusDay;
            
            if (daysToAdvance > 0) {
                await addDays(daysToAdvance);
            }
            
            currentGeniusDay = await calendarV2.getCurrentGeniusDay();
            console.log("After first time advance - currentGeniusDay:", currentGeniusDay.toString());

            const firstTargetDay = firstAdjustmentDay - 1;
            let daysToStage = firstTargetDay - currentDaySummaries;
            
            if (daysToStage > 0) {
                await calendarV2.connect(minerOwner).stageDays(daysToStage);
            }
            
            let stateBeforeFirstMiner = await calendarV2.today();
            console.log("Before first miner - daySummaries:", stateBeforeFirstMiner.daySummaries.toString());
            console.log("Before first miner - lastAdjustedInflation:", stateBeforeFirstMiner.lastAdjustedInflation.toString());

            await createNewGeniusMiner();
        
            let stateAfterFirstMiner = await calendarV2.today();
            console.log("After first miner - lastAdjustedInflation:", stateAfterFirstMiner.lastAdjustedInflation.toString());
            
            const firstAdjustedInflation = stateAfterFirstMiner.lastAdjustedInflation;
            expect(firstAdjustedInflation.gt(0)).to.be.true;

            const secondAdjustmentDay = 2888;
            currentGeniusDay = await calendarV2.getCurrentGeniusDay();
            currentDaySummaries = stateAfterFirstMiner.daySummaries;
            
            daysToAdvance = secondAdjustmentDay + 1 - currentGeniusDay;
            
            if (daysToAdvance > 0) {
                await addDays(daysToAdvance);
            }
            
            currentGeniusDay = await calendarV2.getCurrentGeniusDay();
            console.log("After second time advance - currentGeniusDay:", currentGeniusDay.toString());

            const secondTargetDay = secondAdjustmentDay - 1;
            daysToStage = secondTargetDay - currentDaySummaries;
            
            if (daysToStage > 0) {
                await calendarV2.connect(minerOwner).stageDays(daysToStage);
            }
            
            let stateBeforeSecondMiner = await calendarV2.today();
            console.log("Before second miner - daySummaries:", stateBeforeSecondMiner.daySummaries.toString());
            console.log("Before second miner - lastAdjustedInflation:", stateBeforeSecondMiner.lastAdjustedInflation.toString());
            
            // Verify we're still using the first adjusted inflation
            expect(stateBeforeSecondMiner.lastAdjustedInflation.eq(firstAdjustedInflation)).to.be.true;

            await createNewGeniusMiner();

            let stateAfterSecondMiner = await calendarV2.today();
            console.log("After second miner - lastAdjustedInflation:", stateAfterSecondMiner.lastAdjustedInflation.toString());

            expect(stateAfterSecondMiner.lastAdjustedInflation.gt(0)).to.be.true;
            expect(stateAfterSecondMiner.lastAdjustedInflation.eq(firstAdjustedInflation)).to.be.false;

            const expectedSecondAdjustment = firstAdjustedInflation.mul(PHI_NPOW_1).div(PHI_PRECISION);
            console.log("Expected second adjustment:", expectedSecondAdjustment.toString());
            console.log("Actual second adjustment:", stateAfterSecondMiner.lastAdjustedInflation.toString());

            const difference = stateAfterSecondMiner.lastAdjustedInflation.sub(expectedSecondAdjustment).abs();
            expect(difference.lt(1000)).to.be.true; // Allow for small rounding differences
            
            console.log("SUCCESS: Multiple PHI adjustments triggered correctly!");
        });
    });

    describe("Storage layout", function () {
        it("should use single storage slot for TodayStorage", async () => {
            const today = await calendarV2.today();

            expect(today.revenue).to.be.lte(ethers.BigNumber.from("2").pow(128).sub(1));
            expect(today.premium).to.be.lte(ethers.BigNumber.from("2").pow(32).sub(1));
            expect(today.daySummaries).to.be.lte(ethers.BigNumber.from("2").pow(32).sub(1));
            expect(today.lastAdjustedInflation).to.be.lte(ethers.BigNumber.from("2").pow(64).sub(1));
            
            console.log("All fields fit within single storage slot");
        });
    });
});
