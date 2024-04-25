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
const { parse, advanceBlockchainTime, getCurrentBlockTimestamp, currentGeniusDayGivenTempo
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

const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;

DEVELOPMENT_MODE = true

//async function generateSignature(account, data) {
//    const signature = await ethers.provider.getSigner(account).signMessage(ethers.utils.arrayify(data));
//    const { v, r, s } = ethers.utils.splitSignature(signature);
//    return { v, r, s };
//}

async function generatePermitSignature(owner, spender, value, nonce, deadline, signer) {
    const domain = {
        name: 'YourTokenName',
        version: '1',
        chainId: (await ethers.provider.getNetwork()).chainId,
        verifyingContract: v1genius.address  // Your ERC20 token contract address
    };

    const types = {
        Permit: [
            { name: 'owner', type: 'address' },
            { name: 'spender', type: 'address' },
            { name: 'value', type: 'uint256' },
            { name: 'nonce', type: 'uint256' },
            { name: 'deadline', type: 'uint256' }
        ]
    };

    const message = {
        owner,
        spender,
        value,
        nonce,
        deadline
    };

    const signature = await signer._signTypedData(domain, types, message);
    return ethers.utils.splitSignature(signature);
}



describe("Migration Contract", function () {
    let Gift, Miners, Genius;
    let myContracts, gift, miners, genius, geniusV1, calendar, auctions;
    let owner, addr1, addr2, addrs, geniusOAWallet;
    let snapshotId, snapshotIdBeforeStage, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary, packedMintNft, daiForMiner;
    const nullAddress = '0x0000000000000000000000000000000000000000';

    const collAuctionFlags = 49152;
    const geniusAuctionFlags = 32768; // TODO -- I am assuming this is a basic miner flag

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        // GENIUS_OA wallet
        geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        myContracts = await deployAll(false);

        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        rewards = myContracts.v2.rewardsContractV2;
        nftContract = myContracts.v2.genftContractV2;
        vault = myContracts.v2.vaultContractV2;
        dai = myContracts.v2.daiContract;
        migration = myContracts.v2.migrationContractV2;

        geniusV1 = myContracts.v1.geniusContractV1;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        // mint free geniusV1
        await geniusV1.connect(addr1).mintFree();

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
//        rewardShares = calculateRewardShares(packedNewGeniusMiner.amount, packedNewGeniusMiner.promiseDays, shareRate);
        shareSummary = await miners.shareSummary();


    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {

        it("should do basic test", async function () {
//            await expect(0).not.to.be.reverted;
            await expect(0, "not implemented").to.be.equal(1);
        });

        it("should verify that all contract public contract variables are accurate", async function () {
            console.log("-----------------A");
            const v1geniusAddress = await migration.v1genius();
            const v1minersAddress = await migration.v1miners();
            const v1cvAddress = await migration.v1cv();
            const v2geniusAddress = await migration.v2genius();
            const v2minersAddress = await migration.v2miners();
            const v2calendarAddress = await migration.v2calendar();
            console.log("-----------------B");

            // Verify each address matches the placeholder address
            expect(v1geniusAddress).to.equal(myContracts.v1.geniusContractV1.address, "v1genius address does not match");
            expect(v1minersAddress).to.equal(myContracts.v1.minersContractV1.address, "v1miners address does not match");
            expect(v1cvAddress).to.equal(myContracts.v1.stabilityPoolV1.address, "v1cv address does not match");
            expect(v2geniusAddress).to.equal(myContracts.v2.geniusContractV2.address, "v2genius address does not match");
            expect(v2minersAddress).to.equal(myContracts.v2.minersContractV2.address, "v2miners address does not match");
            expect(v2calendarAddress).to.equal(myContracts.v2.calendarContractV2.address, "v2calendar address does not match");
        });

    }); // end "Basic Tests"


    describe("orderAbort Function", function () {
        beforeEach(async function () {
        });

        it("reverts if called by non-v2genius.grantor()", async function () {
            // Attempt to call `orderAbort` and expect it to revert with ERequiresGrantor
            await expect(migration.orderAbort())
                .to.be.revertedWith("ERequiresGrantor");
        });

        it("reverts with EDeadlineReached if beyond EXODUS_DEADLINE_DAY", async function () {
            // advice time
            const EXODUS_DEADLINE_DAY = 554;
            let timeToAdvance = EXODUS_DEADLINE_DAY * 86400;
            await advanceBlockchainTime(ethers.provider, timeToAdvance);

            // Attempt to call `orderAbort` and expect it to revert with EDeadlineReached
            await expect(migration.orderAbort())
                .to.be.revertedWith("EDeadlineReached");
        });


        it("calling twice reverts EDeadlineReached", async function () {
            await migration.connect(geniusOAWallet).orderAbort();
            await expect(migration.connect(geniusOAWallet).orderAbort())
                .to.be.revertedWith("EDeadlineReached");
        });

        it("sets abort as true", async function () {
            // start as false
            const globalInit = await migration.connect(geniusOAWallet).global();
            await expect(globalInit.abort, "globalInit should be false").to.be.false;

            await migration.connect(geniusOAWallet).orderAbort();

            // now true
            const globalFinal = await migration.connect(geniusOAWallet).global();
            await expect(globalFinal.abort, "globalFinal should be true").to.be.true;
        });

        it("sets abortDay as currentGeniusDay", async function () {
            // start as 0
            const globalInit = await migration.connect(geniusOAWallet).global();
            await expect(globalInit.abortDay, "globalInit should be 0").to.be.equal(0);

            await migration.connect(geniusOAWallet).orderAbort();

            // get current genius day
            const tempo = await calendar.getTempo();
            const timestamp = (await getCurrentBlockTimestamp(ethers)).timestamp;
            const geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);

            // finish as geniusDay
            const globalFinal = await migration.connect(geniusOAWallet).global();
            await expect(globalFinal.abortDay, "globalInit should be cgd").to.be.equal(geniusDay);
        });
    }); // end "orderAbort Function"

    // NOTE -- I confused "upgradedBatch" with a state-changing function. Consider name change.
    describe("upgradedBatch Function", function () {
        beforeEach(async function () {
        });

        it("upgradeBatch with null length -- ?", async function () {
// TODO -- verify wanted behavior
            this.skip();
            // Attempt to call `orderAbort` and expect it to revert with ERequiresGrantor
            await expect(migration.upgradedBatch(addr1.address, 1, 0))
                .to.be.revertedWith("???");
        });

        it("upgrading non-existent miners --- ", async function () {
// TODO -- verify wanted behavior
            this.skip();
            await expect(migration.upgradedBatch(addr1.address, 500, 2))
                .to.be.revertedWith("???");
        });

//        it("Anyone can migrate anyone else's miners", async function () {
//            await migration.connect(addr1).upgradedBatch(addr2.address, 0, 3);
//
//            // no expect needed
//        });

        // Todo -- also test after some have been upgraded
        it("returns array of expected keys  ", async function () {
            const offset = 3;
            const length = 5;
            const keys = await migration.connect(addr1).upgradedBatch(addr1.address, offset, length);

            console.log({keys})

            await expect(keys.length, "incorrect length").to.be.equal(length);

            // create empty array
            const expectedArray = [];
            for (let i = offset; i < offset + length; i++) {
                expectedArray.push(ethers.BigNumber.from(0));
            }

            await expect(keys).to.deep.equal(expectedArray, "incorrect array values");
        });

    }); // end "upgradedBatch Function"

    describe("upgradeTokens Function", function () {
        beforeEach(async function () {
        });

        it("should revert with incorrect signature", async function () {
            const userBalance = 1000;
            const wrongV = 27; // Typically 27 or 28, use an incorrect one or simulate bad (r, s)
            const v = 27; // or 28
            const r = "0x25f893241fbe2bcc02a8354497c5b3e871a9aecd5b7a576c3ad1d41af12028fb";
            const s = "0x1fb5bac32ffd409c0611f4b77f627a0d4c145a90d85a184788b70e5eec728a50";


            await expect(migration.connect(addr1).upgradeTokens(userBalance, wrongV, r, s))
                .to.be.revertedWith("EIP712: invalid signature"); // Change error message as needed
        });

        it("should emit TokensUpgraded event on successful upgrade", async function () {
            const userBalance = await geniusV1.balanceOf(addr1.address);
            console.log({userBalance});
            const permitData = {
                tokenAddress: geniusV1.address,
                owner: addr1.address,
                spender: migration.address,
                value: userBalance,
                nonce: 0,  // this should be the current nonce of `owner` in the token contract
                deadline: (await ethers.provider.getBlock('latest')).timestamp + 3600  // 2 minutes from now
            };

            console.log("-------------A")
            const { v, r, s } = await generatePermitSignature(permitData, addr1);

            console.log({permitData})

            await expect(migration.connect(addr1).upgradeTokens(userBalance, v, r, s))
                .to.emit(migration, "TokensUpgraded")
                .withArgs(addr1.address, userBalance);
        });
    });

//    function upgradeTokens(uint256 userBalance, uint8 v, bytes32 r, bytes32 s)


    it("Development mode is off", async function () {
        await expect(DEVELOPMENT_MODE).to.be.equal(false);
    });

}); // // end "Migration Contract"



