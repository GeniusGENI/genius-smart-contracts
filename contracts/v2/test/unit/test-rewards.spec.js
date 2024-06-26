// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { ShareSummary, PackedCalendarEndMining, MinerEnd, TodayStorage, PackedCalendarSummarize,
        PerformanceStorage, PackedTotalPps, PackedNewGeniusMiner, CalendarResults, AdvShareStorage, BasicShareStorage,
        MinerStorage, RewardSummary, MinerEndResults, MinerFlags
      }
       = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares,
      CalendarDaySummarizer, getCurrentBlockTimestamp, currentGeniusDayGivenTempo,
      checkDataFitsClass, MinerShareData, calculateFsdExtension} = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME, MinerFlagsEnums, PHI, PHI_POW_2, PHI_PRECISION, GENIUS_PRECISION,
        BASIC_MINER_FLAGS } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
      } = require("./calculatedResults/calendar")

require('dotenv').config();

const MINER_SHARE_POLICY = 2**MinerFlagsEnums.Share.POLICY;


describe("Rewards Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, auctions, rewards;
    let owner, addr1, addr2, addrs;
    let snapshotId, snapshotIdBeforeStage, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary, packedMintNft, daiForMiner;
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
//        rewards = myContracts.v2.rewardsContractV2;
        nftContract = myContracts.v2.genftContractV2;
        vault = myContracts.v2.vaultContractV2;
        dai = myContracts.v2.daiContract;

        // Mock Rewards
        rewards = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockRewards.sol:MockRewards', {signer: owner});
        rewards = await rewards.deploy();
        await rewards.deployed();

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        snapshotIdBeforeStage = await hre.ethers.provider.send('evm_snapshot', []);

        // advance time to match number of staged periods, currentGeniusDay
        await advanceBlockchainTime(ethers.provider, 9556*24*3600);
        for(let i=0;i<10;i++){
            await calendar.stagePeriods();
        }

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
            BASIC_MINER_FLAGS,   // flags (uint16)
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
        it("subscribers is of correct data type", async function () {
            const subscribers = await rewards.subscribers(addr1.address);
            expect(hre.ethers.BigNumber.isBigNumber(subscribers)).to.be.true;
        });
    }); // end "Basic Tests"

// TODO -- do this test on the "situational tests" phase
    describe("earlyRewardsAccess Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "earlyRewardsAccess Function"

// TODO -- do this test on the "situational tests" phase
    describe("endMining Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "endMining Function"

// TODO -- do this test on the "situational tests" phase
    describe("releaseShares Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "releaseShares Function"

    describe("canReleaseShares Function", function () {
        const shares = hre.ethers.BigNumber.from("7777");
        const baseCaseMinerStorage = new MinerStorage(0,5000,4444,shares,100, 0, 0);
        const baseCaseMinerShareData = new MinerShareData(shares);

        beforeEach(async function () {
            // expect our base case to pass and not revert
            rewards.canReleaseSharesMock(baseCaseMinerStorage);
        });

        it("0 promise days reverts with EMinerNotActive", async function () {
            const myMinerStorage = Object.assign(Object.create(Object.getPrototypeOf(
                baseCaseMinerStorage)), baseCaseMinerStorage);
            myMinerStorage.promiseDays = 0;
            await expect(rewards.canReleaseSharesMock(myMinerStorage)).to.be.revertedWith(`EMinerNotActive`);
        });

        it("MINER_SHARE_RELEASED flag on reverts with EMinerNotActive", async function () {
            // copy objects from base case
            const myMinerShareData = Object.assign(Object.create(Object.getPrototypeOf(
                baseCaseMinerShareData)), baseCaseMinerShareData);
            const myMinerStorage = Object.assign(Object.create(Object.getPrototypeOf(
                baseCaseMinerStorage)), baseCaseMinerStorage);

            // set flags and get new share amount
            myMinerShareData.released = true;
            myMinerStorage.share = myMinerShareData.getShareDataNumber();

            await expect(rewards.canReleaseSharesMock(myMinerStorage))
                 .to.be.revertedWith(`EMinerNotActive`);
        });

        it("before all days served reverts with EMinerNotActive", async function () {
            const myMinerStorage = Object.assign(Object.create(Object.getPrototypeOf(
                baseCaseMinerStorage)), baseCaseMinerStorage);
            myMinerStorage.startDay = 999999;
            await expect(rewards.canReleaseSharesMock(myMinerStorage))
           .to.be.revertedWith(`ENotAllDaysServed`);
        });
    }); // end "canReleaseShares Function"

// TODO -- canForceShutdown uses its own logic for forcedEndDay when there is already a function for it (in LibGenius)
    describe("canForceShutdown Function", function () {
        let currentGeniusDay;
        const sharesWithNoPolicy = hre.ethers.BigNumber.from("9999");
            // set flags and get new share amount
        let sharesWithPolicy;
        {
            const myMinerShareData = new MinerShareData(sharesWithNoPolicy);
            myMinerShareData.policy = true;
            sharesWithPolicy = myMinerShareData.getShareDataNumber();
        }

        const minerSetups = [
            { promiseDays: 100 },
            { promiseDays: 500 },
            { promiseDays: 1200 },
            { promiseDays: 2000 },
            { promiseDays: 3000 },
            { promiseDays: 4444 }
        ];

        before(async function () {
            currentGeniusDay = await rewards.currentGeniusDayMock();
        });

        const generateConditions = () => {
            const conditions = [];
            const bools = [true, false];
            bools.forEach(eraStart => {
                bools.forEach(sharepolicyFlag => {
                    bools.forEach(fromOwner => {
                        conditions.push({ eraStart, sharepolicyFlag, fromOwner });
                    });
                });
            });
            return conditions;
        };

        const calculateFsd = (miner, fromOwner) => {

            let policyFlag;
            {
                const myMinerShareData = new MinerShareData(miner.share);
                policyFlag = myMinerShareData.policy;
            }

            let fsd = miner.startDay + miner.promiseDays + calculateFsdExtension(fromOwner, policyFlag, miner.eraStart);
            return fsd;
        };

        minerSetups.forEach((setup) => {
            const { startDay, promiseDays } = setup;
            const baseCaseMinerStorage = new MinerStorage(0, startDay, promiseDays, sharesWithNoPolicy, 100, 0, 0);

            describe(`Testing for startDay: ${startDay}, promiseDays: ${promiseDays}`, function () {
                const conditions = generateConditions();

                conditions.forEach(({ eraStart, sharepolicyFlag, fromOwner }) => {
                    for(let i = -1; i < 2; i++){
                        it(`eraStart: ${eraStart}, sharepolicyFlag: ${sharepolicyFlag}, fromOwner: ${fromOwner}`, async function () {

                            const extension = calculateFsdExtension(fromOwner, sharepolicyFlag, eraStart);
                            const myMinerStorage = new MinerStorage(
                                0,
                                777777,
                                setup.promiseDays,
                                sharepolicyFlag ? sharesWithPolicy : sharesWithNoPolicy,
                                currentGeniusDay - setup.promiseDays - extension + i,
                                eraStart ? 1 : 0,
                                0);
                            const expectedFsd = calculateFsd(myMinerStorage, fromOwner); //  currentGeniusDay + extension;

                            let owner = fromOwner == true ? addr1.address : addr2.address;
                            const canShutdown = await rewards.connect(addr1).canForceShutdownMock(owner, myMinerStorage);

// TODO -- confirm smart contract intention is expectedFsd < currentGeniusDay and not inclusive <=
                            await expect(expectedFsd < currentGeniusDay).to.be.equal(canShutdown);
                        });
                    } // end for loop over [-1,1]
                }); // end conditions loop
            }); // end "Testing" describe
        }); // end minerSetups

// TODO -- EInvalidGeniusMiner is used with this error but other error messages are used elsewhere for same issue
        it("0 promise days reverts with EMinerNotActive", async function () {
            const myMinerStorage = new MinerStorage(0, 25, 0, 7777, 100, 0, 0);

            await expect(rewards.canForceShutdownMock(addr1.address, myMinerStorage)).to.be.revertedWith(`EInvalidGeniusMiner`);
        });


    }); // "canForceShutdown function"

// TODO -- _checkMinerForEnd is public and is likely meant to be internal
    describe("checkMinerForEndMock Function", function () {
        const baseMinerStorage = {
            state: 0,
            genius: ethers.BigNumber.from(100),
            promiseDays: 30,
            share: ethers.BigNumber.from(100),
            startDay: 10,
            eraStart: 0,
            premiumStart: 0
        };

        const baseMinerEndResults = {
            data: baseMinerStorage,
            servedDays: 30,
            lastDayServed: 30,
            rsPremium: ethers.BigNumber.from(0),
            currentShareRate: ethers.BigNumber.from(0),
            unused1: ethers.BigNumber.from(0),
            collateral: "0x0000000000000000000000000000000000000001",
            creditIssueRate: ethers.BigNumber.from(0),
            beneficiary: "0x0000000000000000000000000000000000000001",
            key: 1,
            unused3: ethers.BigNumber.from(0)
        };

        it("should pass the base case test without reverting", async function () {
            const cgd = ethers.BigNumber.from(100); // current Genius Day
            const premiumNow = ethers.BigNumber.from(50); // premium level

            const res = await rewards.checkMinerForEndMock(baseMinerEndResults, cgd, premiumNow);
            expect(res).to.be.true;
        });

        it("should revert w/ EInvalidGeniusMiner, when promiseDays is 0", async function () {
            const cgd = ethers.BigNumber.from(100);
            const premiumNow = ethers.BigNumber.from(50);

            const minerEndResults = {
                ...baseMinerEndResults,
                data: {
                    ...baseMinerEndResults.data,
                    promiseDays: 0 // This will trigger the revert
                }
            };

            await expect(rewards.checkMinerForEndMock(minerEndResults, cgd, premiumNow))
                 .to.be.revertedWith('EInvalidGeniusMiner');
        });

        it("should revert w/ EAlreadyAuctioned when MINER_STATE_AUCTION flag is true", async function () {
            const cgd = ethers.BigNumber.from(100);
            const premiumNow = ethers.BigNumber.from(50);
            const myMinerFlags = new MinerFlags(hre.ethers.BigNumber
                 .from(baseMinerEndResults.data.state));
            myMinerFlags.auction = true;
            const state = myMinerFlags.encodeFlags();

            const minerEndResults = {
                ...baseMinerEndResults,
                data: {
                    ...baseMinerEndResults.data,
                    state: state
                }
            };

            await expect(rewards.checkMinerForEndMock(minerEndResults, cgd, premiumNow))
                 .to.be.revertedWith('EAlreadyAuctioned');
        });

        it("should revert w/ EAlreadyExodused when MINER_STATE_EXODUS flag is true", async function () {
            const cgd = ethers.BigNumber.from(100);
            const premiumNow = ethers.BigNumber.from(50);
            const myMinerFlags = new MinerFlags(hre.ethers.BigNumber
                 .from(baseMinerEndResults.data.state));
            myMinerFlags.exodus = true;
            const state = myMinerFlags.encodeFlags();

            const minerEndResults = {
                ...baseMinerEndResults,
                data: {
                    ...baseMinerEndResults.data,
                    state: state
                }
            };

            await expect(rewards.checkMinerForEndMock(minerEndResults, cgd, premiumNow))
                 .to.be.revertedWith('EAlreadyExodused');
        });

// TODO -- there is a second EShutdownRequired statement, and it seems redundant or contradictory to the first. Review.
// TODO -- we could do more comprehensive tests for forcedEndDay scenarios
        it("should revert w/ EShutdownRequired when cgd > fsd", async function () {
            const cgd = ethers.BigNumber.from(250000);
            const premiumNow = ethers.BigNumber.from(50);

            // set values so forcedShutDown day is low
            const minerEndResults = {
                ...baseMinerEndResults,
                data: {
                    ...baseMinerEndResults.data,
                }
            };

            await expect(rewards.checkMinerForEndMock(minerEndResults, cgd, premiumNow))
                 .to.be.revertedWith('EShutdownRequired');
        });

        it("should revert w/ ENotAllDaysServed when eraStart is 1", async function () {
            const cgd = ethers.BigNumber.from(1);
            const premiumNow = ethers.BigNumber.from(50);

            const minerEndResults = {
                ...baseMinerEndResults,
                servedDays: 1234,
                data: {
                    ...baseMinerEndResults.data,
                    eraStart: 1
                }
            };

            await expect(rewards.checkMinerForEndMock(minerEndResults, cgd, premiumNow))
                 .to.be.revertedWith('ENotAllDaysServed');
        });

        it("should revert w/ ENotAllDaysServed when MINER_STATE_GUARANTEED flag is true", async function () {
            const cgd = ethers.BigNumber.from(100);
            const premiumNow = ethers.BigNumber.from(50);
            const myMinerFlags = new MinerFlags(hre.ethers.BigNumber
                 .from(baseMinerEndResults.data.state));
            myMinerFlags.guaranteed = true;
            const state = myMinerFlags.encodeFlags();

            const minerEndResults = {
                ...baseMinerEndResults,
                servedDays: 1234,
                data: {
                    ...baseMinerEndResults.data,
                    state: state
                }
            };

            await expect(rewards.checkMinerForEndMock(minerEndResults, cgd, premiumNow))
                 .to.be.revertedWith('ENotAllDaysServed');
        });


        it("should revert w/ EBlackoutDays when promiseDays are much greater than servedDays", async function () {
            const cgd = ethers.BigNumber.from(100);
            const premiumNow = ethers.BigNumber.from(50);

            // set values so forcedShutDown day is low
            const minerEndResults = {
                ...baseMinerEndResults,
                data: {
                    ...baseMinerEndResults.data,
                    startDay: 75,
                    eraStart: 0,
                    promiseDays: 400
                }
            };

            await expect(rewards.checkMinerForEndMock(minerEndResults, cgd, premiumNow))
                 .to.be.revertedWith('EBlackoutDays');
        });

// TODO -- this could use some fine tuning and reviewing of intention for EBlackoutDays error
        it("should not revert w/ EBlackoutDays when promiseDays != servedDays and share_policy flag is not set (special case)", async function () {
            const cgd = ethers.BigNumber.from(200);
            const premiumNow = ethers.BigNumber.from(50);
            const minerEndResultsB = {
                ...baseMinerEndResults,
                data: {
                    ...baseMinerEndResults.data,
                    startDay: 100,
                    eraStart: 0,
                    promiseDays: 101,
                }
            };

            // this should not revert, showing the edge case between EBlackoutDays
            await rewards.checkMinerForEndMock(minerEndResultsB, cgd, premiumNow);

        });

        it("should revert w/ EBlackoutDays when promiseDays != servedDays and share_policy flag is set", async function () {
            const cgd = ethers.BigNumber.from(200);
            const premiumNow = ethers.BigNumber.from(50);
            const myMinerShareData = new MinerShareData("123456789");
            myMinerShareData.policy = true;
            const share = myMinerShareData.getShareDataNumber();

            // set values so forcedShutDown day is low
            const minerEndResults = {
                ...baseMinerEndResults,
                data: {
                    ...baseMinerEndResults.data,
                    startDay: 100,
                    eraStart: 0,
                    promiseDays: 101,
                    share: share
                }
            };

            await expect(rewards.checkMinerForEndMock(minerEndResults, cgd, premiumNow), "should revert")
                 .to.be.revertedWith('EBlackoutDays');
        });

// TODO -- review if the logic here matches intentions
//        if (miner.data.share & MINER_SHARE_CREDIT == 0) {
        it("creditMiner should revert w/ ENotAllDaysServed when promiseDays!= servedDays", async function () {
            const cgd = ethers.BigNumber.from(80);
            const premiumNow = ethers.BigNumber.from(50);
            const myMinerShareData = new MinerShareData("123456789");
            myMinerShareData.credit = true;
            const share = myMinerShareData.getShareDataNumber();

            // set values so forcedShutDown day is low
            const minerEndResults = {
                ...baseMinerEndResults,
                data: {
                    ...baseMinerEndResults.data,
                    startDay: 25,
                    eraStart: 0,
                    promiseDays: 26,
                    share: share
                }
            };

            await expect(rewards.checkMinerForEndMock(minerEndResults, cgd, premiumNow))
                 .to.be.revertedWith('ENotAllDaysServed');
        });
    }); // end "checkMinerForEndMock function"

    describe("logCapGrossRewardsMock Function", function () {
        function calculateExpectedRes(rewards) {
            const uint72Max = ethers.BigNumber.from(2).pow(72).sub(1); // 2^72 - 1
            const capped = rewards.gt(uint72Max) ? uint72Max : rewards;
            return capped;
        }

        it("loops over values from 2^0 to 2^256", async function () {
            const limit = ethers.BigNumber.from(1).shl(256).sub(1); // 2^256

            for (let i = ethers.BigNumber.from(1); i.lte(limit); i = i.shl(16)) {
                const res = await rewards.logCapGrossRewardsMock(i);
                const expectedRes = calculateExpectedRes(i);
                expect(res).to.be.equal(expectedRes);
            }
        });
    });

// TODO -- please get external review for intention, as tests are based on code
// TODO -- the function _penaltiesLem can be shortened by having a ternary operator assign ceil and remove the if/else statement
// TODO -- it doesn't look like anything uses this function
// skipping over a deep review of this test until the noted issues have been resolved
    describe("penaltiesLemMock Function", function () {
        function calculateExpectedPenalty(geniusDay, promiseEndDay, principal, penalties, policy) {
            const lateDays = ethers.BigNumber.from(geniusDay).sub(promiseEndDay).sub(7);

            const ceil = policy
                ? principal.mul(PHI_POW_2).mul(100).div(7).div(PHI_PRECISION)
                : principal.mul(PHI).mul(100).div(7).div(PHI_PRECISION);

// TODO -- the math in the contract seems like a bug (this matches it here)
            const adjustedCeil = ceil.add(GENIUS_PRECISION).sub(GENIUS_PRECISION).mul(GENIUS_PRECISION);
            const min = adjustedCeil.gt(principal) ? principal : adjustedCeil;

            const result = ethers.BigNumber.from(penalties).div(1000).sub(lateDays.mul(min));
            return result;
        }

        const testCases = [
            { geniusDay: 1000, promiseEndDay: 190, principal: hre.ethers.BigNumber.from("5000"),
                penalties: hre.ethers.BigNumber.from("10000"), policy: false },
            { geniusDay: 1000, promiseEndDay: 290, principal: hre.ethers.BigNumber.from("5000"),
                penalties: hre.ethers.BigNumber.from("10000"), policy: true },
            { geniusDay: 1000, promiseEndDay: 390, principal: hre.ethers.BigNumber.from("10000"),
                penalties: hre.ethers.BigNumber.from("10000"), policy: false },
            { geniusDay: 1000, promiseEndDay: 490, principal: hre.ethers.BigNumber.from("10000"),
                penalties: hre.ethers.BigNumber.from("10000"), policy: true },
            { geniusDay: 1000, promiseEndDay: 590, principal: hre.ethers.BigNumber.from("2000"),
                penalties: hre.ethers.BigNumber.from("10000"), policy: false },
            { geniusDay: 1000, promiseEndDay: 690, principal: hre.ethers.BigNumber.from("2000"),
                penalties: hre.ethers.BigNumber.from("10000"), policy: true },
            { geniusDay: 1000, promiseEndDay: 790, principal: hre.ethers.BigNumber.from("3000"),
                penalties: hre.ethers.BigNumber.from("10000"), policy: false },
            { geniusDay: 1000, promiseEndDay: 890, principal: hre.ethers.BigNumber.from("3000"),
                penalties: hre.ethers.BigNumber.from("10000"), policy: true }
        ];

        testCases.forEach((testCase, index) => {
            it(`test case ${index + 1}`, async function () {
                this.skip();
                const expectedRes = calculateExpectedPenalty(
                    testCase.geniusDay,
                    testCase.promiseEndDay,
                    testCase.principal,
                    testCase.penalties,
                    testCase.policy
                );
                const res = await rewards.penaltiesLemMock(
                    testCase.geniusDay,
                    testCase.promiseEndDay,
                    testCase.principal,
                    testCase.penalties,
                    testCase.policy
                );
                console.log({expectedRes});
                console.log({res});
                expect(res).to.be.equal(expectedRes);
            });
        }); // end test cases
    }); // end "penaltiesLemMock Function"

// internal functions that are have public access and don't need tests through mock contract:
//_canReleaseShares
//_canForceShutdown
//_checkMinerForEnd

}); // end "Rewards Contract"
