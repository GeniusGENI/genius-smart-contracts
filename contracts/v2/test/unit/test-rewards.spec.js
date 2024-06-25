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
      CalendarDaySummarizer, getCurrentBlockTimestamp, currentGeniusDayGivenTempo,
      checkDataFitsClass, MinerShareData} = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME, MinerFlagsEnums } = require('../../utils/constants.js');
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

        const calculateFsdExtension = (fromOwner, policyFlag, eraStart) => {
            let extension = 0;
            if (eraStart !== 0) {
                extension += 15;
            } else if (policyFlag !== 0) {
                extension += 274;
            } else {
                extension += 439;
            }
            if (!fromOwner) {
                extension += 1;
            }
            return extension;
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
    }); // "canForceShutdown function"


    describe("checkMinerForEnd Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "checkMinerForEnd Function"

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



/// Internal Functions to potentially test
//_penaltiesLem

// internal functions that are have public access
//_canReleaseShares
//_canForceShutdown
//_checkMinerForEnd

}); // // end "Rewards Contract"
