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

    describe("PHI Adjustment Testing at 1444 days", () => {
        it("should test PHI adjustment at 1444 days", async () => {
            // Call 5 times to reach aproximately 1500 days (300 * 5 = 1500)
            for (let i = 0; i < 5; i++) {
                await calendarV2.connect(minerOwner).stagePeriods();
            }

            const today = await calendarV2.today();
            console.log("Current day:", today.daySummaries.toString());

            expect(today.daySummaries).to.be.gte(1444);

            // smol value less precision loss. :)
            // With 1000 GENI for reserve supply this was the outcome
            //   -71229129494720328
            //   +71229129494720330
            const reserveSupply = ethers.utils.parseEther("100");

            const inflationBefore1444 = await calendarV2.calculateAdjustedInflationTest(
                reserveSupply, 
                1443
            );
            
            const inflationAt1444 = await calendarV2.calculateAdjustedInflationTest(
                reserveSupply, 
                1444 
            );

            const inflationBefore = Number(inflationBefore1444.toString());
            const inflationAt = Number(inflationAt1444.toString());

            const expectedReduction = inflationBefore * Number(PHI_NPOW_1.toString()) / Number(PHI_PRECISION.toString());
            
            console.log("Inflation before 1444:", inflationBefore);
            console.log("Inflation at 1444:", inflationAt);
            console.log("Expected reduction:", expectedReduction);

            expect(inflationAt1444.toString()).to.equal(expectedReduction.toString());
        });
    });

    describe("Multiple PHI adjustments test", function () {
        it("should apply multiple PHI adjustments after multiple 1444-day periods", async () => {
            for (let i = 0; i < 10; i++) {
                await calendarV2.connect(minerOwner).stagePeriods();
            }
        
            const today = await calendarV2.today();
            console.log("Current day:", today.daySummaries.toString());
            expect(today.daySummaries).to.be.gte(2888);
        
            const reserveSupply = ethers.utils.parseEther("100");

            const testCases = [
                { day: 1443, periods: 0, description: "before first adjustment" },
                { day: 1444, periods: 1, description: "first adjustment" },
                { day: 2887, periods: 1, description: "before second adjustment" },
                { day: 2888, periods: 2, description: "second adjustment" },
                { day: 4332, periods: 3, description: "third adjustment" }
            ];
        
            for (const testCase of testCases) {
                const inflation = await calendarV2.calculateAdjustedInflationTest(
                    reserveSupply, 
                    testCase.day
                );
        
                let expectedInflation = reserveSupply.mul(GENIUS_RATIO).div(PHI_PRECISION);
                for (let i = 0; i < testCase.periods; i++) {
                    expectedInflation = expectedInflation.mul(PHI_NPOW_1).div(PHI_PRECISION);
                }
        
                console.log(`Day ${testCase.day} (${testCase.description}):`);
                console.log("Actual:", inflation.toString());
                console.log("Expected:", expectedInflation.toString());

                const diff = inflation.sub(expectedInflation).abs();
                expect(diff.lte(1)).to.be.true;
            }
        });
    });

    describe("Edge case", function () {
        it("should cap inflation at MAX_DAILY_INFLATION", async () => {
            const hugeReserveSupply = ethers.utils.parseEther("1000000");
        
            const inflation = await calendarV2.calculateAdjustedInflationTest(
                hugeReserveSupply, 
                1444
            );
        
            console.log("Capped inflation:", inflation.toString());
            console.log("MAX_DAILY_INFLATION:", MAX_DAILY_INFLATION.toString());
        
            expect(inflation).to.equal(MAX_DAILY_INFLATION);

            const inflationFarFuture = await calendarV2.calculateAdjustedInflationTest(
                hugeReserveSupply, 
                10000
            );
            expect(inflationFarFuture).to.equal(MAX_DAILY_INFLATION);
        });
    });
});
