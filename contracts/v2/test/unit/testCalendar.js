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
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares,
      CalendarDaySummarizer, getCurrentBlockTimestamp, currentGeniusDayGivenTempo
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

describe("Calendar Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, auctions;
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

        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        rewards = myContracts.v2.rewardsContractV2;
        nftContract = myContracts.v2.genftContractV2;
        vault = myContracts.v2.vaultContractV2;
        dai = myContracts.v2.daiContract;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        snapshotIdBeforeStage = await hre.ethers.provider.send('evm_snapshot', []);

        // advance time to match number of staged periods, currentGeniusDay
        await advanceBlockchainTime(ethers.provider, 9556*24*3600);
        for(let i=0;i<10;i++){
            await calendar.stagePeriods();
        }
        // adv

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
//        packedMintNft = new PackedMintNft(123456, 1, 789012, 34567, 0);


    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
// TODO -- review. xSummaryStore were commented out because they were not used in the contract
//        it("should access public mapping 'geniusDaySummaryStore'", async function () {
//            await expect(calendar.geniusDaySummaryStore(0)).not.to.be.reverted;
//        });
//
//        it("should access public mapping 'genius10DaySummaryStore'", async function () {
//            await expect(calendar.genius10DaySummaryStore(0)).not.to.be.reverted;
//        });
//
//        it("should access public mapping 'genius100DaySummaryStore'", async function () {
//            await expect(calendar.genius100DaySummaryStore(0)).not.to.be.reverted;
//        });
//
//        it("should access public mapping 'genius1000DaySummaryStore'", async function () {
//            await expect(calendar.genius1000DaySummaryStore(0)).not.to.be.reverted;
//        });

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
    }); // end "Basic Tests"

    it("Development mode is off", async function () {
        await expect(DEVELOPMENT_MODE).to.be.equal(false);
    });

    describe("newGeniusDayTimestamp function", function () {
        let ts, today;
        const expectedGenius = ethers.BigNumber.from("10000");
        const credit = 1942;
        beforeEach(async function () {
            await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, credit);

            geniusDayTS = await calendar.newGeniusDayTimestamp();
            today = new TodayStorage(... await calendar.today());
        });

        it("newGeniusDayTimestamp returns correct value", async function () {
            await expect(geniusDayTS, "today's value should be correct").to.be.equal(GENIUS_LAUNCH_TIME + today.daySummaries*24*3600);
        });

        it("timestamp doesn't change without manual update", async function () {
            await advanceBlockchainTime(ethers.provider, 24*3600);
            const geniusDayTSTom = await calendar.newGeniusDayTimestamp();

            await expect(geniusDayTS).to.be.equal(geniusDayTSTom);
        });

        it("timestamp changes with manual update", async function () {
            const daysToAdvance = 44;
            await advanceBlockchainTime(ethers.provider, daysToAdvance*24*3600);

            await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, credit);

            const geniusDayTSTwo = await calendar.newGeniusDayTimestamp();

            // compare timestamps
            await expect(geniusDayTS.add(daysToAdvance*24*3600)).to.be.equal(geniusDayTSTwo);
        });
    }); // end "newGeniusDayTimestamp"


    describe("Dev mode", function () {
        if (!DEVELOPMENT_MODE) { return }

        describe("calendar.newMiner Function", function () {
            const mintNft = false;
            let populationBefore, simulatedReturn;

            beforeEach(async function () {
                populationBefore = await calendar.totalPopulation();
                simulatedReturn = await calendar.connect(addr1).callStatic.newMiner(addr1.address, rewardShares, shareSummary, mintNft);
            });

            it("population incremented by 1", async function () {
                await calendar.newMiner(addr1.address, rewardShares, shareSummary, mintNft);
                populationAfter = await calendar.totalPopulation();
                await expect(populationAfter).to.be.equal(populationBefore.add(1));
            });

            // Extensive testing for this in WeightedByShares Unit tests
            it("_sharesPopulation updated correctly", async function () {
                this.skip();
                await calendar.newMiner(addr1.address, rewardShares, shareSummary, mintNft);
                await expect(0, "not implemented").to.be.equal(1);
            });


            // _summarizeGeniusDay (which returns CalendarResults) is tested more thoroughly in miningCalculations
            it("CalendarResults returned correctly", async function () {
                // initial setup
                const calendarDaySummarizer = new CalendarDaySummarizer();
                const reserveSupply = await genius.entireSupply();
                const shares = new ShareSummary(...await miners.shareSummary());
                const t = new TodayStorage(...await calendar.today());

                // calculate n
                const lastDay = t.daySummaries;
                const tempo = await calendar.getTempo();
                const timestamp = (await getCurrentBlockTimestamp(ethers)).timestamp;
                const geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);
                const maxWork = 0;
                const n =  geniusDay - lastDay;

                calculatedResults = calendarDaySummarizer.calculateInflationAndPerformanceOverNDays(reserveSupply, shares, t, n);

                await expect(simulatedReturn.minted.toString(), `minted value mismatch in off-chain calcs`)
                      .to.equal(calculatedResults.minted.toString());
                await expect(simulatedReturn.shareRateInc.toString(), `shareRateInc value mismatch in off-chain calcs`)
                      .to.equal(calculatedResults.shareRateInc.toString());
                await expect(simulatedReturn.numPeriods.toString(), `numPeriods value mismatch in off-chain calcs`)
                      .to.equal(calculatedResults.numPeriods.toString());
                await expect(simulatedReturn.premiumLevel.toString(), `premiumLevel value mismatch in off-chain calcs`)
                      .to.equal(calculatedResults.premiumLevel.toString());
            });
        }); // end "newMiner Function"


// TODO -- review this as it is not working as expected
/// one issue is that there is a mismatch between shares being stored in advanced and retrieved as basic
/// this seems to stem from _v2miners.endMinerData
/// another issue that may exist is how and when the data is calculated in endMining. It may be summing before calculations are done
        describe("endMining Function", function () {
            const promiseDays = 300;
            const nameAndTime = [
                {
                    name: "early",
                    time: promiseDays - 10
                },
                {
                    name: "early",
                    time: promiseDays - 5
                },
                {
                    name: "on-time",
                    time: promiseDays
                },
                {
                    name: "on-time",
                    time: promiseDays + 5
                },
                {
                    name: "beyond grace",
                    time: promiseDays + 10
                },
                {
                    name: "beyond grace",
                    time: promiseDays + 100
                },
            ]

            for (const {name, time} of nameAndTime) {
                describe(`${name}`, function () {
                    let minerKey, packed;
                    let rewardShares, t, myMiner, geniusDay, expNumPerformanceDayEvents, lastDayServed, simEndMiningRet;
                    const calendarDaySummarizer = new CalendarDaySummarizer();

                    beforeEach(async function () {
                        let packed  = {... packedNewGeniusMiner};
                        packed.promiseDays = promiseDays;
                        // get miner key
                        let simulatedReturn = await miners.connect(addr1).callStatic.newGeniusMiner(packed, addr1.address,0);
                        minerKey = simulatedReturn.minerKey;
                        rewardShares = simulatedReturn.rewardShares;

                        // create miner
                        await miners.connect(addr1).newGeniusMiner(packed, addr1.address,0);

                        myMiner = new MinerStorage(... (await miners.getMiners(addr1.address, 0, 1))[0]);

                        // advice time
                        let timeToAdvance = time * 86400;
                        await advanceBlockchainTime(ethers.provider, timeToAdvance);

                        // get geniusDay
                        const tempo = await calendar.getTempo();
                        const timestamp = (await getCurrentBlockTimestamp(ethers)).timestamp;
                        geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);

                        // simulate result of rewards.endMining
                        simEndMiningRet = new RewardSummary(... await rewards.connect(addr1).callStatic.endMining(minerKey, 0,0));
                        console.log("endMining results: ")
                        console.log({simEndMiningRet});

                        // get lastDayServed from blockchain
                        const minerEnd = await miners.endMinerData(addr1.address, minerKey);
                        lastDayServed = minerEnd.lastDayServed;

                        // prep calculatedResults
                        const reserveSupply = await genius.entireSupply();
                        const shares = new ShareSummary(...await miners.shareSummary());
                        t = new TodayStorage(...await calendar.today());
                        const lastDay = t.daySummaries;

                        console.log({t});

                        const lastDaySummary = await calendar.forDay(lastDay);
//                        const n = geniusDay - lastDay;
                        const n = lastDayServed - lastDay;

                        calculatedResults = calendarDaySummarizer.calculateInflationAndPerformanceOverNDays(reserveSupply, shares, t, n);

                        // TODO -- review why this works with +1 for the latter. I believe it is because we don't calc on geniusDay
                        expNumPerformanceDayEvents = (time < promiseDays || myMiner.startDay + myMiner.promiseDays + 6 < geniusDay)
                            ? (geniusDay - lastDay)
                            : (lastDayServed - lastDay + 1);
                    });


                    it("Correct number of days processed, events emitted", async function () {
                        const txEndMining = await rewards.connect(addr1).endMining(minerKey, 0,0);
                        const receipt = await txEndMining.wait();

                        // Filter for PerformanceDay events using the contract interface
                        const performanceDayEvents = receipt.events.filter(event =>
                            event.topics[0] === calendar.interface.getEventTopic("PerformanceDay")
                        );

                        expect(performanceDayEvents.length).to.equal(expNumPerformanceDayEvents);
                    });

                    // if miner ends before promise days, there is a premium
                    if (time < promiseDays){
                        it("PremiumIncrease emitted with correct weight", async function () {
                            const expectedWeight = await calendar.shareWeight(rewardShares);
                            console.log({expectedWeight});

                            const txEndMining = await rewards.connect(addr1).endMining(minerKey, 0,0);


                            // Expect the event to have been emitted with the correct weight
                            expect(txEndMining)
                              .to.emit(calendar, "PremiumIncrease")
                              .withArgs(expectedWeight);
                        });

                        // Review that premium doesn't change elsewhere
                        it("premium increases when miners end early", async function () {
                            const expectedWeight = await calendar.shareWeight(rewardShares);
                            await expect(t.premium.add(expectedWeight)).to.be.equal(simEndMiningRet.premiumLevel);
                        });
                    }

                    // TODO --
                    it("RewardSummary returned correctly", async function () {
//                        lastDayServed
                        console.log({simEndMiningRet});
//                        console.log({calculatedResults}); // 10336
                        console.log({lastDayServed});
                        const expRewards = -1;
                        const expPremium = -1;
                        const expectedGeniusPremium = -1;
                        const expectedRewardsPremium = -1;
                        const expectedPremiumLevel = -1;

                        let myShares = new PerformanceStorage();
                        Object.values(calculatedResults.perf).forEach(perf => {
                            myShares.advanced = myShares.advanced.add(perf.advanced);
                            myShares.basic = myShares.basic.add(perf.basic);
                        });

                        console.log({myShares});

                        await expect(simEndMiningRet.rewards.toString(), `rewards value mismatch in off-chain calcs`)
                              .to.equal(expRewards.toString());
                        await expect(simEndMiningRet.premium.toString(), `premium value mismatch in off-chain calcs`)
                              .to.equal(expPremium.toString());
                        await expect(simEndMiningRet.geniusPremium.toString(), `geniusPremium value mismatch in off-chain calcs`)
                              .to.equal(expectedGeniusPremium.toString());
                        await expect(simEndMiningRet.rewardsPremium.toString(), `rewardsPremium value mismatch in off-chain calcs`)
                              .to.equal(expectedRewardsPremium.toString());
                        await expect(simEndMiningRet.premiumLevel.toString(), `premiumLevel value mismatch in off-chain calcs`)
                              .to.equal(expectedPremiumLevel.toString());
                    });

                    it("Same result w/ and w/o miningCalculations before", async function () {
                        // get simulated result of endMining
                        const simulatedReturnNoMiningCalcs = new RewardSummary(... await rewards.connect(addr1).callStatic.endMining(minerKey, 0,0));

                        // mine all available days
                        let input = new PackedCalendarSummarize(1, nullAddress, 1000, 0, 1,0);
                        await calendar.connect(addr1).miningCalculations(input);

                        // get simulated result of endMining
                        const simulatedReturnMiningCalcs = new RewardSummary(... await rewards.connect(addr1).callStatic.endMining(minerKey, 0,0));

                        console.log({simulatedReturnNoMiningCalcs})
                        console.log({simulatedReturnMiningCalcs})


                        await expect(simulatedReturnNoMiningCalcs.rewards.toString(), `rewards value mismatch in off-chain calcs`)
                              .to.equal(simulatedReturnMiningCalcs.rewards.toString());
                        await expect(simulatedReturnNoMiningCalcs.premium.toString(), `premium value mismatch in off-chain calcs`)
                              .to.equal(simulatedReturnMiningCalcs.premium.toString());
                        await expect(simulatedReturnNoMiningCalcs.geniusPremium.toString(), `geniusPremium value mismatch in off-chain calcs`)
                              .to.equal(simulatedReturnMiningCalcs.geniusPremium.toString());
                        await expect(simulatedReturnNoMiningCalcs.rewardsPremium.toString(), `rewardsPremium value mismatch in off-chain calcs`)
                              .to.equal(simulatedReturnMiningCalcs.rewardsPremium.toString());
                        await expect(simulatedReturnNoMiningCalcs.premiumLevel.toString(), `premiumLevel value mismatch in off-chain calcs`)
                              .to.equal(simulatedReturnMiningCalcs.premiumLevel.toString());
                    });
                }); // end describe "nameAndTime"
            } // end for loop of name and time
        }); // end "endMining Function"


// TODO -- calculations test-cases are based on historical results -- needs review
// TODO -- minting does not accumulate on-chain
// TODO -- create test on how the supply will change after these, if any
// TODO -- transition to using non-dev functions, if possible
        describe('miningCalculations Function', function () {
            const calendarDaySummarizer = new CalendarDaySummarizer();

            let myInput = {
                mintNft: 1,
                summarizer: '0x0000000000000000000000000000000000000000',
                miningSupply: 1000,
                maxWork: 1,
                period: 1,
                reserveSupply: 500
            };

            describe('miningCalculations Calculations', function () {
                let g_share_init, g_basicShare_init;
                const daysToAdvance = 7;

                beforeEach(async function () {
                    // create basic miner
                    await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address,0);

                    // approve dai
                    await dai.connect(addr1).approve(vault.address, daiForMiner);

                    // create miner through vault
                    let advPacked = {... packedNewGeniusMiner};
                    advPacked.flags = collAuctionFlags;
                    advPacked.amount = daiForMiner;
                    advPacked.token = dai.address;
                    tx = await vault.connect(addr1).issueGeniusCredit(advPacked);

                    // advance time
                    await advanceBlockchainTime(ethers.provider, daysToAdvance*86400);

                    g_share_init = new AdvShareStorage(... await miners.g_share());
                    g_basicShare_init = new BasicShareStorage(... await miners.g_basicShare());
                });

                miningCalculationsResults.forEach(({ input, expectedOutput }, index) => {
                    describe(`miningCalculationsResults Test case ${index + 1}`, function () {
                        let reserveSupply, shares, t, lastDay, tempo, timestamp, geniusDay, lastDaySummary, n, calculatedResults, simulatedReturn, myDay, newestForDay, perf, lastDayPerfCalculated;

                        beforeEach(async function () {
                            // initial setup
                            reserveSupply = await genius.entireSupply();
                            shares = new ShareSummary(...await miners.shareSummary());
                            t = new TodayStorage(...await calendar.today());
                            lastDay = t.daySummaries;

                            tempo = await calendar.getTempo();
                            timestamp = (await getCurrentBlockTimestamp(ethers)).timestamp;
                            geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);
                            lastDaySummary = await calendar.forDay(lastDay);
                            n = geniusDay > lastDay + input.maxWork ? input.maxWork : geniusDay - lastDay;

                            calculatedResults = calendarDaySummarizer.calculateInflationAndPerformanceOverNDays(reserveSupply, shares, t, n);
                            simulatedReturn = await calendar.connect(addr1).callStatic.miningCalculations(input);

                            myDay = lastDay + n - 1;
                            newestForDay = new PerformanceStorage(...await calendar.forDay(myDay));
                            perf = calculatedResults.perf;
                            lastDayPerfCalculated = perf[myDay];
                        });

                        it('should generate correct output for test cases', async function () {
                            await expect(simulatedReturn.minted.toString(), `Test case ${index + 1}: minted value mismatch in test case`)
                                  .to.equal(expectedOutput.minted.toString());
                            await expect(simulatedReturn.shareRateInc.toString(), `Test case ${index + 1}: shareRateInc value mismatch in test case`)
                                  .to.equal(expectedOutput.shareRateInc.toString());
                            await expect(simulatedReturn.numPeriods.toString(), `Test case ${index + 1}: numPeriods value mismatch in test case`)
                                  .to.equal(expectedOutput.numPeriods.toString());
                            await expect(simulatedReturn.premiumLevel.toString(), `Test case ${index + 1}: premiumLevel value mismatch in test case`)
                                  .to.equal(expectedOutput.premiumLevel.toString());
                        });

                        it('should generate correct output for off-chain cases', async function () {
                            await expect(simulatedReturn.minted.toString(), `Test case ${index + 1}: minted value mismatch in off-chain calcs`)
                                  .to.equal(calculatedResults.minted.toString());
                            await expect(simulatedReturn.shareRateInc.toString(), `Test case ${index + 1}: shareRateInc value mismatch in off-chain calcs`)
                                  .to.equal(calculatedResults.shareRateInc.toString());
                            await expect(simulatedReturn.numPeriods.toString(), `Test case ${index + 1}: numPeriods value mismatch in off-chain calcs`)
                                  .to.equal(calculatedResults.numPeriods.toString());
                            await expect(simulatedReturn.premiumLevel.toString(), `Test case ${index + 1}: premiumLevel value mismatch in off-chain calcs`)
                                  .to.equal(calculatedResults.premiumLevel.toString());
                        });

                        it('should generate correct performance data versus off-chain calcs', async function () {
                            // call miningCalculations for real
                            await calendar.connect(addr1).miningCalculations(input);

                            // get data for last day work done on
                            const myDay = lastDay + n - 1;
                            const newestForDay = new PerformanceStorage(...await calendar.forDay(myDay));
                            const {perf} = calculatedResults;
                            const lastDayPerfCalculated = perf[myDay];

                            await expect(newestForDay.advanced, "calculatedResults advanced mismatch")
                                        .to.be.equal(lastDayPerfCalculated.advanced);
                            await expect(newestForDay.basic, "calculatedResults basic mismatch")
                                        .to.be.equal(lastDayPerfCalculated.basic);
                        });

                        it('today.daySummaries increases by work done', async function () {
                            const tBefore = new TodayStorage(...await calendar.today());

                            // call miningCalculations for real
                            await calendar.connect(addr1).miningCalculations(input);

                            // get final TodayStorage
                            const tAfter = new TodayStorage(...await calendar.today());

                            await expect(tBefore.daySummaries + n)
                                        .to.be.equal(tAfter.daySummaries);
                        });

                        it('pendingShares moved to active on miners contract', async function () {
                            // call miningCalculations for real
                            await calendar.connect(addr1).miningCalculations(input);

                            // get values after miningCalculations
                            const g_share_fin = new AdvShareStorage(... await miners.g_share());
                            const g_basicShare_fin = new BasicShareStorage(... await miners.g_basicShare());

                            await expect(g_share_fin.amount, "advanced pending should now be in amount")
                                        .to.be.equal(g_share_init.amount.add(g_share_init.pending));
                            await expect(g_share_fin.pending, "advanced pending should now be 0")
                                        .to.be.equal(0);
                            await expect(g_basicShare_fin.amount, "basic pending should now be in amount")
                                        .to.be.equal(g_basicShare_init.amount.add(g_basicShare_init.pending));
                            await expect(g_basicShare_fin.pending, "basic pending should now be 0")
                                        .to.be.equal(0);
                        });

                        it('g_share.rate on miners contract increases by shareRateInc', async function () {
                            // call miningCalculations for real
                            await calendar.connect(addr1).miningCalculations(input);

                            // get values after miningCalculations
                            const g_share_fin = new AdvShareStorage(... await miners.g_share());

                            const expectedRate = g_share_init.rate.add(simulatedReturn.shareRateInc)
                            const expectedRateCalc = g_share_init.rate.add(calculatedResults.shareRateInc)
                            await expect(g_share_fin.rate, "expected rate mismatch from on-chain calcs")
                                        .to.be.equal(expectedRate);
                            await expect(g_share_fin.rate, "expected rate mismatch from off-chain calcs")
                                        .to.be.equal(expectedRateCalc);
                        });

                    });
                }); // end "miningCalculationsResults Test case"
            }); // end "miningCalculations Calculations "

            it("maxwork 1,1 has same effect as 2", async function () {
                let input = new PackedCalendarSummarize(1, nullAddress, 1000, 2, 1,0);

                const simulatedReturnTwoDay = await calendar.connect(addr1).callStatic.miningCalculations(input);

                input.maxWork = 1;
                const simulatedReturnOneDayA = await calendar.connect(addr1).callStatic.miningCalculations(input);
                await calendar.connect(addr1).miningCalculations(input);
                const simulatedReturnOneDayB = await calendar.connect(addr1).callStatic.miningCalculations(input);

                await expect(simulatedReturnOneDayA.minted.add(simulatedReturnOneDayB.minted), "minted mismatch")
                            .to.be.equal(simulatedReturnTwoDay.minted);
                await expect(simulatedReturnOneDayA.shareRateInc.add(simulatedReturnOneDayB.shareRateInc), "shareRateInc mismatch")
                            .to.be.equal(simulatedReturnTwoDay.shareRateInc);
                await expect(simulatedReturnOneDayA.numPeriods.add(simulatedReturnOneDayB.numPeriods), "numPeriods mismatch")
                            .to.be.equal(simulatedReturnTwoDay.numPeriods);
                await expect(simulatedReturnOneDayA.premiumLevel, "premiumLevel mismatch")
                            .to.be.equal(simulatedReturnTwoDay.premiumLevel);
                await expect(simulatedReturnOneDayA.premiumLevel, "premiumLevel mismatch")
                            .to.be.equal(simulatedReturnOneDayB.premiumLevel);
            });

            it("reverts with DevInvalidPeriod if period does not equal 1", async function () {
                const periods = [2,10,15,25,100,110, 1000];
                periods.forEach(async (period) => {
                    const tempInput = {...myInput};
                    tempInput.periods = period;
                    await expect(calendar.miningCalculations(tempInput)).to.be.revertedWith(`DevInvalidPeriod(${period})`);
                });
            });

            it("reverts with ENo1daySummaryWork if all day calcs already done", async function () {
                const tempInput = {...myInput};
                tempInput.maxWork = 0;
                await calendar.miningCalculations(tempInput);

                tempInput.maxWork = 1;
                await expect(calendar.miningCalculations(tempInput)).to.be.revertedWith("ENo1daySummaryWork");
            });

            it("maxWork too high gets limited by availability", async function () {
                const daysToAdvance = 1;
                await advanceBlockchainTime(ethers.provider, daysToAdvance*86400);
                const tempInput = {...myInput};
                tempInput.maxWork = 100;
                let simulatedReturn = await calendar.connect(addr1).callStatic
                                       .miningCalculations(tempInput);
                let numPeriods = simulatedReturn.numPeriods;

                // calculate expected work days
                const t = new TodayStorage(...await calendar.today());
                const lastDay = t.daySummaries;
                const tempo = await calendar.getTempo();
                const timestamp = (await getCurrentBlockTimestamp(ethers)).timestamp;
                const geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);
                const n = geniusDay - lastDay;

                await expect(numPeriods, "numPeriods should not be equal to maxWork").to.not.be.equal(tempInput.maxWork);
                await expect(numPeriods, "numPeriods should equal daysToAdvance").to.be.equal(n);
            });

            describe('maxWork=0', function () {
                let numPeriods, tempInput, geniusDay, n;
                beforeEach(async function () {
                    // setup
                    tempInput = {...myInput};
                    tempInput.maxWork = 0;

                    const t = new TodayStorage(...await calendar.today());
                    const lastDay = t.daySummaries;

                    const tempo = await calendar.getTempo();
                    const timestamp = (await getCurrentBlockTimestamp(ethers)).timestamp;
                    geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);
                    n = geniusDay - lastDay;

                    const simulatedReturn = await calendar.connect(addr1).callStatic
                           .miningCalculations(tempInput);
                    numPeriods = simulatedReturn.numPeriods;
                });

                it("maxWork set to maxPossible and numPeriods updates correspondingly", async function () {
                    // TODO -- review if this should include the last day or if we are off by 1
                    //// notes made in code around unchecked assignment of packed.maxWork
                    await expect(numPeriods, "num periods should equal n").to.be.equal(n);
                });

                it("cgd equal t.daySummaries", async function () {
                    // actual call to miningCalculations
                    await calendar.connect(addr1).miningCalculations(tempInput);

                    const tFinal = new TodayStorage(...await calendar.today());
                    await expect(tFinal.daySummaries, "day summaries should equal genius day").to.be.equal(geniusDay);
                });

            });


// TODO -- switch to rewards contract when contract is ready
// TODO -- review, test actual expectations of  how premium should increase
// TODO -- _increasePremium does not increase by much in this scenario. weight returns 1
            it("premium decreases on 90th days", async function () {
                let t = new TodayStorage(...await calendar.today());

                // end mining to add premium
//                const minerKey = 0;
//                await rewards.endMining(minerKey, 0, 0);
                // prep data for dev call to endMining
                const minerEnd = new MinerEnd();
                minerEnd.promiseDays = 4444;
                minerEnd.servedDays = 1444;
                minerEnd.shares = 9999;
                const packedCalendarEndMining = new PackedCalendarEndMining(nullAddress, t.daySummaries, 0, 0, 0)

                // end the miner to increase the premium
                await calendar.endMining(packedCalendarEndMining, minerEnd);

                t = new TodayStorage(...await calendar.today());

                await expect(t.premium, "premium should not be zero").to.not.be.equal(0);

                // calculate days to calculate before 90th day
                const daysToCalc = t.daySummaries % 90 ? 90 - t.daySummaries % 90 : 0;

                // advance blockchain
                const daysToAdvance = 100;
                await advanceBlockchainTime(ethers.provider, daysToAdvance*86400);

                // do work until 90th day
                const tempInput = {...myInput};

                // do calculations before 90th day
                if (daysToCalc){
                    tempInput.maxWork = daysToCalc;
                    await calendar.connect(addr1).miningCalculations(tempInput);
                }

                // get t value before 90th day mining
                t = new TodayStorage(...await calendar.today());

                // mine 90th day
                tempInput.maxWork = 1;
                await calendar.connect(addr1).miningCalculations(tempInput);

                // get values after 90th day mining
                const tFinal = new TodayStorage(...await calendar.today());

                // expect premium to have decreased
                await expect(tFinal.premium < t.premium, "premium should decrease").to.be.true;
            });

            it("revenue reduced to 0", async function () {
                // increase rev with dev function
                const initRevenue = 10030;

                // test that t.revenue shows value
                let t = new TodayStorage(...await calendar.today());
                await expect(t.revenue).to.be.equal(initRevenue); // assuming previous was 0

                // advance blockchain
                const daysToAdvance = 7;
                await advanceBlockchainTime(ethers.provider, daysToAdvance*86400);

                // do calculations
                await calendar.connect(addr1).miningCalculations(myInput);

                // test t.revenue shows 0 value
                t = new TodayStorage(...await calendar.today());
                await expect(t.revenue).to.be.equal(0);
            });

            // TODO -- test for long gap causes gas error??
            // TODO -- run this and make not of when overflow -- may not cause error
            // TODO -- the issue we are concerned about is the supply overflowing  -- packed.reserveSupply
            // TODO -- this overflow check may happen outside of the contract, like in Genius.sol
            it("1000 years before overflow", async function () {
                this.skip();
                const daysToAdvance = 365*1000;
                await advanceBlockchainTime(ethers.provider, daysToAdvance*86400);
                const tempInput = {...myInput};
                tempInput.maxWork = 10; // 1000?

                const t = new TodayStorage(...await calendar.today());
                const lastDay = t.daySummaries;
                //2^87-1, but capped at 2**86
                const MAX_SUPPLY = ethers.BigNumber.from("2").pow(86);

                for(let i = lastDay; i< daysToAdvance; i+=tempInput.maxWork ){
                    console.log('i (days): ', i);
                    console.log('years: ', i/365);

                    await calendar.connect(addr1).miningCalculations(tempInput);
                    let entireSupply = await genius.entireSupply(); // same as reserveSupply
                    // TODO -- this is staying the same -- CONFIRM, as seems incorrect
                    console.log({entireSupply});
                    await expect(MAX_SUPPLY.gte(entireSupply)).to.be.equal(true);
                }
            });

            // TODO -- confirm
            it("entireSupply increases (by...?)", async function () {
                const tempInput = {...myInput};
                tempInput.maxWork = 10; // 1000?
                let entireSupplyInit = await genius.entireSupply(); // same as reserveSupply

                await calendar.connect(addr1).miningCalculations(tempInput);

                let entireSupplyFinal = await genius.entireSupply(); // same as reserveSupply

                await expect(entireSupplyFinal.gt(entireSupplyInit), "entireSupply should increase").to.be.equal(true);
                await expect(entireSupplyFinal, "not implemented -- entireSupply should increase by x")
                            .to.be.equal(entireSupplyInit.add(-2451093));

            });

            describe('Emits events correctly', function () {
                const dummyMintNft = 1;
                const dummySummarizerAddress = "0x71C7656EC7ab88b098defB751B7401B5f6d8976F";
                const dummyMiningSupply = 1000;
                const dummyMaxWork = 1;
                const dummyPeriod = 1;
                const dummyReserveSupply = 0;

                // Initialize the classes with dummy values.
                const packed = new PackedCalendarSummarize(dummyMintNft, dummySummarizerAddress, dummyMiningSupply, dummyMaxWork, dummyPeriod, dummyReserveSupply);

                let reserveSupply, shares, t, lastDay, tempo, timestamp, geniusDay, lastDaySummary, n, calculatedResults, simulatedReturn, myDay, newestForDay, perf, lastDayPerfCalculated;


                beforeEach(async function () {
                    // create a miner
                    await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, 0);

                    // advance time
                    const daysToAdvance = 7;
                    await advanceBlockchainTime(ethers.provider, daysToAdvance*86400);

                    // initial setup
                    reserveSupply = await genius.entireSupply();
                    shares = new ShareSummary(...await miners.shareSummary());
                    t = new TodayStorage(...await calendar.today());
                    lastDay = t.daySummaries;

                    tempo = await calendar.getTempo();
                    timestamp = (await getCurrentBlockTimestamp(ethers)).timestamp;
                    geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);
                    lastDaySummary = await calendar.forDay(lastDay);
                    n = geniusDay > lastDay + packed.maxWork ? packed.maxWork : geniusDay - lastDay;

                    calculatedResults = calendarDaySummarizer.calculateInflationAndPerformanceOverNDays(reserveSupply, shares, t, n);
                });

                it('should emit New1daySummary event with correct values', async function () {
                    // Call the function that should emit the event
                    const tx = await calendar.connect(addr1).miningCalculations(packed);

                    // Get the event from the transaction
                    const receipt = await tx.wait();
                    const event = receipt.events.find(e => e.event === 'New1daySummary');

                    // Check if the event exists
                    expect(event, 'New1daySummary event not emitted').to.not.be.undefined;

                    const expectedAdvPps = calculatedResults.perf[lastDay].advanced;
                    const expectedBasicPps = calculatedResults.perf[lastDay].basic;

                    // Check each argument of the event
                    expect(event.args.beneficiary, 'New1daySummary event "beneficiary" mismatch').to.equal(dummySummarizerAddress);
                    expect(event.args.index, 'New1daySummary event "index" mismatch').to.equal(lastDay);
                    expect(event.args.advPps, 'New1daySummary event "advPps" mismatch').to.equal(expectedAdvPps);
                    expect(event.args.basicPps, 'New1daySummary event "basicPps" mismatch').to.equal(expectedBasicPps);
                });


                it('should emit PerformanceDay event with correct values', async function () {
                    // Call the function that should emit the event
                    const tx = await calendar.connect(addr1).miningCalculations(packed);

                    const advShares = calculatedResults.perf[lastDay].advanced;
                    const basicShares = calculatedResults.perf[lastDay].basic;
                    const shares = new ShareSummary(... await miners.shareSummary());
                    const basicMining = shares.basicMining;
                    const miningSupply = await genius.miningSupply();
                    const advMining = miningSupply.sub(basicMining);

                    // Get the event from the transaction
                    const receipt = await tx.wait();
                    const event = receipt.events.find(e => e.event === 'PerformanceDay');

                    // Check if the event exists
                    expect(event, 'PerformanceDay event not emitted').to.not.be.undefined;

                    // Check each argument of the event
                    expect(event.args.index, 'PerformanceDay event index mismatch').to.equal(lastDay);
                    expect(event.args.minted, 'PerformanceDay event minted mismatch').to.equal(calculatedResults.minted);
                    expect(event.args.revenue, 'PerformanceDay event revenue mismatch').to.equal(t.revenue);
                    expect(event.args.advShares, 'PerformanceDay event advShares mismatch').to.equal(advShares);
                    expect(event.args.basicShares, 'PerformanceDay event basicShares mismatch').to.equal(basicShares);
                    expect(event.args.advMining, 'PerformanceDay event advMining mismatch').to.equal(advMining);
                    expect(event.args.basicMining, 'PerformanceDay event basicMining mismatch').to.equal(basicMining);
                });

                // TODO -- add nft mint event to contract
                it('should emit NFT creation event with correct values', async function () {
                    // Call the function that should emit the event
                    const tx = await calendar.connect(addr1).miningCalculations(packed);

                    // Get the event from the transaction
                    const receipt = await tx.wait();
                    const event = receipt.events.find(e => e.event === 'Mint');

                    // Check if the event exists
                    expect(event, 'Mint event not emitted').to.not.be.undefined;

                    // Check each argument of the event
                    expect(event.args.to, 'Mint event "to" address mismatch').to.equal(addr1.address);
                    expect(event.args.tokenId, 'Mint event "tokenId" mismatch').to.equal(0);
                    expect(event.args.quantity, 'Mint event "quantity" mismatch').to.equal(1);
                    expect(event.args.rarity, 'Mint event "rarity" mismatch').to.equal(22);
                    expect(event.args.variety, 'Mint event "variety" mismatch').to.equal(33);
                });
            }); // end "Emits events correctly"
        });  // end "miningCalculations Calculations"



        // TODO -- skip as this may be outdated
        // all this tests is how many units of the given type were created
        describe('makeGeniusSummary Calculations', function () {
            // TODO -- add back in
            console.log("skipping 'makeGeniusSummary Calculations' test");
            return;

            let minerKey;
            let cumulativeInputs = [];

            beforeEach(async function () {
                // get miner key
                let simulatedReturn = await miners.connect(addr1).callStatic
                                       .newGeniusMiner(packedNewGeniusMiner, nullAddress, packedNewGeniusMiner.amount);
                minerKey = simulatedReturn.minerKey;

                // create miner
                await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, packedNewGeniusMiner.amount);

                // advance time
                await advanceBlockchainTime(ethers.provider, (packedNewGeniusMiner.promiseDays + 1)*86400);

                // simulate endMinerData results
                simulatedReturn = await miners.connect(addr1).callStatic
                                           .endMinerData(addr1.address, minerKey);

                // end miner
                await miners.connect(addr1).endMinerData(addr1.address, minerKey);
            });

// TODO -- looks like we stopped using hardcoded tests and made them programmatic
//            makeGeniusSummaryResults.forEach(({ input, expectedOutput }, index) => {
//                it(`Test case ${index + 1}: should return correct newPeriods`, async function () {
//                    // Add the current input to the cumulative inputs
//                    cumulativeInputs.push(input);
//
//                    // Process all accumulated inputs
//                    for (let i = 0; i < cumulativeInputs.length; i++) {
//                        await calendar.makeGeniusSummary(cumulativeInputs[i]);
//                    }
//
//                    // Get the result of the last input
//                    const simulatedReturn = await calendar.connect(addr1).callStatic.makeGeniusSummary(input);
//                    const newPeriods = simulatedReturn;
//
//                    // Reset the contract state if needed (if your contract supports it)
//                    // await calendar.resetState();
//
//                    console.log({newPeriods});
//
//                    expect(newPeriods.toString(), `Test case ${index + 1}: newPeriods value mismatch`)
//                          .to.equal(expectedOutput.newPeriods.toString());
//                });
//            });

            // TODO -- skip as this may be outdated
            describe("10-day summaries", function () {
                const unitArray = [1,9,113]
                unitArray.forEach((units) => {
                    it(`should create ${units} summaries successfully`, async function () {
                        const input = new PackedCalendarSummarize(0, "0x0000000000000000000000000000000000000000", "2000000000000000000000", units, 10, "1000000000000000000000");
                        const result = await calendar.connect(addr1).callStatic.makeGeniusSummary(input);
                        await expect(result).to.equal(units);
                    });
                });

                it(`should fail when trying to create too many summaries`, async function () {
                    const input = new PackedCalendarSummarize(0, "0x0000000000000000000000000000000000000000", "2000000000000000000000", packedNewGeniusMiner.promiseDays, 10, "1000000000000000000000");
                    await expect(calendar.makeGeniusSummary(input)).to.be.revertedWith(Error);
                });
            }); // end "10-day summaries"

            describe("100-day summaries", function () {
                it("test a", async function () {
                   await expect(0, "test not implemented").to.be.equal(1);
                });
            }); // end "100-day summaries"

            describe("1000-day summaries", function () {
                it("test a", async function () {
                   await expect(0, "test not implemented").to.be.equal(1);
                });
            }); // end "1000-day summaries"

        }); // end "makeGeniusSummary Calculations"

// TODO -- current test are created based on output. IE, they don't test if they work correctly only that they are the same
        describe('calculatePps Calculations', function () {
            calculatePpsResults.forEach(({ input, expectedOutput }, index) => {
                it(`Test case ${index + 1}: should return correct pps`, async function () {
                    const result = await calendar.calculatePps(
                        input._policy,
                        input._dayIndex,
                        input._minted,
                        input._revenue,
                        input._advShares,
                        input._basicShares
                    );

                    expect(result.toString(), `Test case ${index + 1}: pps value mismatch`)
                          .to.equal(expectedOutput.pps.toString());
                });
            });
        });  // end "calculatePps Calculations"


// TODO -- stagePeriods may affect other tests
        describe("TotalPPS Calculation DEV", function () {
            describe("Comprehensive Testing", function () {
                it("Async Comprehensive Testing single test", async function () {
                    this.skip();
                    const bufferSize = 100; // Set your desired buffer size
                    let batchPromises = [];
                    let completedTests = 0;
                    const UPPER_RANGE = 4445;
                    const totalTests = (UPPER_RANGE - 1) * (3 * UPPER_RANGE ) / 2;

                    let startTime = Date.now(); // Record the start time

                    for (let i = 1; i < UPPER_RANGE; i++) {
                        for (let j = i; j < UPPER_RANGE * 2; j++) {
                            // Set input, output
                            let input = { startDay: i, lastDayServed: j, policy: 0 };
                            let expectedOutput = j - i + 1;

                            // Add the test promise to the batch
                            batchPromises.push((async () => {
                                const pps = await calendar.totalPps(input);
                                expect(pps, `test input ${input} mismatch with pps`).to.equal(expectedOutput);
                                completedTests++;
                                if (completedTests % bufferSize === 0 || completedTests === totalTests) {
                                    let currentTime = Date.now();
                                    let elapsedTime = (currentTime - startTime) / 1000; // Elapsed time in seconds
                                    let avgTimePerTest = elapsedTime / completedTests;
                                    let estimatedRemainingTime = avgTimePerTest * (totalTests - completedTests);

                                    // Convert seconds to days, hours, minutes, and seconds
                                    let days = Math.floor(estimatedRemainingTime / 86400);
                                    let hours = Math.floor((estimatedRemainingTime % 86400) / 3600);
                                    let minutes = Math.floor((estimatedRemainingTime % 3600) / 60);
                                    let seconds = Math.floor(estimatedRemainingTime % 60);

                                    console.log(`${completedTests} out of ${totalTests} completed. ${(completedTests * 100 / totalTests).toFixed(4)}% complete. Estimated time remaining: ${days} days, ${hours} hours, ${minutes} minutes, ${seconds} seconds.`);
                                }
                            })());

                            // If the buffer is full, wait for all promises in the batch to resolve
                            if (batchPromises.length >= bufferSize) {
                                await Promise.all(batchPromises);
                                batchPromises = []; // Reset the batch
                            }
                        }
                    }

                    // Wait for any remaining promises in the last batch
                    if (batchPromises.length > 0) {
                        await Promise.all(batchPromises);
                    }
                }).timeout(0); // Disable timeout for this test;
            }); // end "Comprehensive Testing"

            // test cases
            totalPpsResults.forEach(({ input, expectedOutput }, index) => {
                it(`Test Case ${index + 1}: should calculate the correct PPS`, async function () {
                    const pps = await calendar.totalPps(input);
                    expect(pps, `test index ${index}`).to.equal(expectedOutput);
                });
            });

            // straightforward test of first 100 days
//            for (let i = 1; i <= 100; i++) {
//                for (let j = i + 1; j <= 100; j++) {
//                    it(`First 10000 cases --  ${((i - 1) * 99 + (j - i))}: should calculate the correct PPS`, async function () {
//                        // Creating the input object correctly
//                        const input = { startDay: i, lastDayServed: j, policy: 0 };
//
//                        // Correcting the way expectedOutput is declared
//                        const expectedOutput = j - i + 1;
//
//                        // Calling the function and checking the result
//                        const pps = await calendar.totalPps(input);
//                        expect(pps).to.equal(expectedOutput, `test index ${((i - 1) * 99 + (j - i))}`);
//                    });
//                }
//            }



        });  // end "Total PPS Calculation DEV"

        describe("snapshot array getters DEV", function () {
            // these numbers and results are based off of the dev function in calendar.sol
            const offset = 1;
            const length = 3;

            it("geniusSummarySnapshot gets values correctly", async function () {
                const summariesStructs = await calendar.geniusSummarySnapshot(offset, length);
                const summaries = summariesStructs.map(struct => new PerformanceStorage(struct.advanced, struct.basic));

                // check if all values are 1
                const allCorrect = summaries.every(summary => summary.advanced == 1 && summary.basic == 1);

                await expect(summaries.length, "incorrect length").to.be.equal(3);
                await expect(allCorrect, "all values should be correct").to.be.equal(true);
            });

            it("genius10DaySummarySnapshot gets values correctly", async function () {
                const summariesStructs = await calendar.genius10DaySummarySnapshot(offset, length);
                const summaries = summariesStructs.map(struct => new PerformanceStorage(struct.advanced, struct.basic));

                // check if all values are 10
                const allCorrect = summaries.every(summary => summary.advanced == 10 && summary.basic == 10);

                await expect(summaries.length, "incorrect length").to.be.equal(3);
                await expect(allCorrect, "all values should be correct").to.be.equal(true);
            });

            it("genius100DaySummarySnapshot gets values correctly", async function () {
                const summariesStructs = await calendar.genius100DaySummarySnapshot(offset, length);
                const summaries = summariesStructs.map(struct => new PerformanceStorage(struct.advanced, struct.basic));

                // check if all values are 100
                const allCorrect = summaries.every(summary => summary.advanced == 100 && summary.basic == 100);

                await expect(summaries.length, "incorrect length").to.be.equal(3);
                await expect(allCorrect, "all values should be correct").to.be.equal(true);
            });

            it("genius1000DaySummarySnapshot gets values correctly", async function () {
                const summariesStructs = await calendar.genius1000DaySummarySnapshot(offset, length);
                const summaries = summariesStructs.map(struct => new PerformanceStorage(struct.advanced, struct.basic));

                // check if all values are 1000
                const allCorrect = summaries.every(summary => summary.advanced == 1000 && summary.basic == 1000);

    //            const allCorrect = summaries.every((summary, index) => {
    //              if (index === 0) {
    //                return summary.advanced == 1000 && summary.basic == 1000;
    //              } else {
    //                return summary.advanced == 0 && summary.basic == 0;
    //              }
    //            });

                await expect(summaries.length, "incorrect length").to.be.equal(3);
                await expect(allCorrect, "all values should be correct").to.be.equal(true);
            });
        }); // end "snapshot array getters"
    }); // end "Dev mode"


    describe("Non Dev mode", function () {
        if (DEVELOPMENT_MODE) { return }

        describe("newMiner Function", function () {
            const shareSummary = new ShareSummary(1,2,3,4,5);
            it("non-mining-contract caller reverts with EUnauthorized", async function () {
                console.log("THIS WILL FAIL IN DEV MODE");
                if (DEVELOPMENT_MODE) { this.skip() }

                await expect(calendar.newMiner(nullAddress, 0, shareSummary, 6)).to.be.revertedWith("EUnauthorized");
            });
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
                await expect(calendar.miningCalculations(packedCalendarSummarize)).to.be.revertedWith("EUnauthorized");
            });
        }); // end "miningCalculations"

        describe("makeGeniusSummary Function", function () {
            const packedCalendarSummarize = new PackedCalendarSummarize(0, nullAddress, 0, 0, 0, 0);
            it("makeGeniusSummary reverted when not called by GENIUS_CONTRACT_TOKEN", async function () {
                await expect(calendar.makeGeniusSummary(packedCalendarSummarize)).to.be.revertedWith("EUnauthorized");
            });
        }); // end "miningCalculations"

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

    }); // end "Non Dev mode"
}); // // end "Calendar Contract"



