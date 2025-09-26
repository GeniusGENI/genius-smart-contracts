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

      await calendarV2.connect(minerOwner).initializeInflation();
    });
  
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

    // Helper to advance days using stagePeriods
    async function advanceDays(days) {
        const calls = Math.ceil(days / 300);
        for (let i = 0; i < calls; i++) {
            await calendarV2.stagePeriods();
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

    describe("Inflation Initialization", function () {
        it("Should initialize inflation parameters correctly", async () => {
            const inflationParams = await getInflationParameters();
            const currentDay = await getCurrentGeniusDay();
        
            // Add detailed debugging
            console.log("=== DEBUG INFORMATION ===");
            console.log("Current day:", currentDay.toString());
            console.log("INFLATION_PERIOD:", INFLATION_PERIOD.toString());
            
            // Calculate expected adjustments
            const expectedAdjustments = Number(currentDay / INFLATION_PERIOD);
            console.log("Expected adjustments:", expectedAdjustments);
            
            console.log("GENIUS_RATIO:", GENIUS_RATIO.toString());
            console.log("Actual multiplier from contract:", inflationParams.currentMultiplier.toString());
            
            // Calculate expected multiplier step by step
            let stepByStepMultiplier = BigInt(GENIUS_RATIO);
            console.log("Step 0 multiplier:", stepByStepMultiplier.toString());
            
            for (let i = 0; i < expectedAdjustments; i++) {
                stepByStepMultiplier = (stepByStepMultiplier * BigInt(PHI_NPOW_1)) / BigInt(PHI_PRECISION);
                console.log(`Step ${i+1} multiplier:`, stepByStepMultiplier.toString());
            }
            
            const expectedInitialMultiplier = stepByStepMultiplier;
            console.log("Final expected multiplier:", expectedInitialMultiplier.toString());
            
            console.log("Last adjustment day:", inflationParams.lastAdjustmentDay.toString());
            console.log("Next adjustment day:", inflationParams.nextAdjustmentDay.toString());
            console.log("Days until next adjustment:", inflationParams.daysUntilNextAdjustment.toString());
            console.log("=========================");
        
            // Now run the assertions
            expect(inflationParams.currentMultiplier).to.equal(expectedInitialMultiplier);
            expect(inflationParams.lastAdjustmentDay % INFLATION_PERIOD).to.equal(0n);
            expect(inflationParams.nextAdjustmentDay).to.equal(
                inflationParams.lastAdjustmentDay + INFLATION_PERIOD
            );
        
            if (currentDay < inflationParams.nextAdjustmentDay) {
                expect(inflationParams.daysUntilNextAdjustment).to.equal(
                    inflationParams.nextAdjustmentDay - currentDay
                );
            } else {
                expect(inflationParams.daysUntilNextAdjustment).to.equal(0n);
            }
        });

        it("Should handle V1 days correctly in initialization", async () => {
            const inflationParams = await getInflationParameters();
            const currentDay = await getCurrentGeniusDay();

            const expectedAdjustments = Math.floor(Number(currentDay) / Number(INFLATION_PERIOD));

            expect(inflationParams.lastAdjustmentDay).to.equal(
                BigInt(expectedAdjustments) * INFLATION_PERIOD
            );

            expect(inflationParams.nextAdjustmentDay).to.equal(
                BigInt(expectedAdjustments + 1) * INFLATION_PERIOD
            );
        });
    });
});