// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedNewGeniusMiner, PpsCalculationParams, PackedCalendarSummarize } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateRewardShares } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")

require('dotenv').config();

DEVELOPMENT_MODE = true

describe("Calendar Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, auctions;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;

    const nullAddress = '0x0000000000000000000000000000000000000000';

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////
//
//        wMock = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/WeightedBySharesMock.sol:WeightedBySharesMock', {signer: owner});
//        wMock = await wMock.deploy();
//        await wMock.deployed();
        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
//        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;

        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });
//
//    describe("Weight Gas cost comparison", function () {
////        let netWeightGasUsed = 0;
////        let netWeightASMGasUsed = 0;
//        for (let i = 0; i <= 100; i += 5) { // Testing for values from 0 to 100 in steps of 5
//            it(`Compare gas cost for weight and weightASM with input ${i}`, async function () {
//                const weightTx = await wMock.weightX(i);
//                const weightASMTx = await wMock.weightASMX(i);
//
//                const weightReceipt = await weightTx.wait();
//                const weightASMReceipt = await weightASMTx.wait();
//
//                const weightGasUsed = weightReceipt.gasUsed.toNumber();
//                const weightASMGasUsed = weightASMReceipt.gasUsed.toNumber();
//
////                netWeightGasUsed += netWeightGasUsed;
////                netWeightASMGasUsed += netWeightASMGasUsed;
//
//                console.log(`Gas used for weight(${i}): ${weightGasUsed}`);
//                console.log(`Gas used for weightASM(${i}): ${weightASMGasUsed}`);
//
//                const savings = weightGasUsed - weightASMGasUsed;
//                console.log(`Gas savings with ASM: ${savings}`);
//
//                // Test that ASM is faster
//                expect(weightASMGasUsed).to.be.lessThan(weightGasUsed, `ASM should be more gas efficient for input ${i}`);
//            });
//        } // end for loop
//    }); // end "Weight Gas cost comparison"


    describe("newMiner Gas Cost", function () {
        const mintNft = false;
        let amountForMiner, packedNewGeniusMiner, shareRate, rewardShares, shareSummary;

        beforeEach(async function () {
            const bal = await genius.balanceOf(addr1.address);
            amountForMiner = bal.div(10000);
            packedNewGeniusMiner = new PackedNewGeniusMiner(
                genius.address, // token address
                amountForMiner,            // amount (uint96)
                addr1.address,  // beneficiary address
                32768,                // flags (uint16)
                4444,              // promiseDays (uint16)
                0,                // unused1 (uint64)
                nullAddress,     // coAccess address
                0                 // unused2 (uint96)
            );

            shareRate = await miners.shareRate();
            rewardShares = calculateRewardShares(packedNewGeniusMiner.amount, packedNewGeniusMiner.promiseDays, shareRate);
            shareSummary = await miners.shareSummary();
        });

        it("Compare gas cost for calendar.newMiner", async function () {
            let functionTx = await calendar.newMiner(addr1.address, rewardShares, shareSummary, mintNft);
            functionTx = await calendar.newMiner(addr1.address, rewardShares, shareSummary, mintNft);
            functionTx = await calendar.newMiner(addr1.address, rewardShares, shareSummary, mintNft);
            let functionVTestTx = await calendar.newMinerFailed(addr1.address, rewardShares, shareSummary, mintNft);
            functionVTestTx = await calendar.newMinerFailed(addr1.address, rewardShares, shareSummary, mintNft);

            const functionReceipt = await functionTx.wait();
            const functionVTestReceipt = await functionVTestTx.wait();

            const functionGasUsed = functionReceipt.gasUsed.toNumber();
            const functionVTestGasUsed = functionVTestReceipt.gasUsed.toNumber();

            console.log(`Gas used for function: ${functionGasUsed}`);
            console.log(`Gas used for functionVTest: ${functionVTestGasUsed}`);

            const savings = functionGasUsed - functionVTestGasUsed;
            console.log(`Gas savings with VTest: ${savings}`);
            console.log(`Improvement: ${savings*100/functionGasUsed}%`);

            // Test that VTest is faster
            expect(functionVTestGasUsed).to.be.lessThan(functionGasUsed, "VTest should be more gas efficient");
        });

        // TODO -- compare one at a time
        it("Compare gas cost for miner.newGeniusMiner", async function () {
            let functionTx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
            functionTx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
            functionTx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
            const functionVTestTx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);

            const functionReceipt = await functionTx.wait();
            const functionVTestReceipt = await functionVTestTx.wait();

            const functionGasUsed = functionReceipt.gasUsed.toNumber();
            const functionVTestGasUsed = functionVTestReceipt.gasUsed.toNumber();

            console.log(`Gas used for function: ${functionGasUsed}`);
            console.log(`Gas used for functionVTest: ${functionVTestGasUsed}`);

            const savings = functionGasUsed - functionVTestGasUsed;
            console.log(`Gas savings with VTest: ${savings}`);
            console.log(`Improvement: ${savings*100/functionGasUsed}%`);

            // Test that VTest is faster
            expect(functionVTestGasUsed).to.be.lessThan(functionGasUsed, "VTest should be more gas efficient");
        });



        // TODO -- compare one at a time
        it("simple miner.newGeniusMiner", async function () {
            let functionTx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
            functionTx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
        });
    }); // end "Weight Gas cost comparison"

    describe("calculatePps Gas Cost", function () {
//const paramsWithNulls = new PpsCalculationParams();
        it("simple", async function () {
            let functionTx;
//            functionTx = await calendar.connect(addr1).calculatePps(...Object.values(paramsWithValues));
            const paramsWithValues = new PpsCalculationParams(true, 1, 1000, 500, 200, 300);
//            functionTx = await calendar.connect(addr1).calculatePpsMODIFIED(paramsWithValues);
//            functionTx = await calendar.connect(addr1).calculatePpsMODIFIED(paramsWithValues);
            functionTx = await calendar.connect(addr1).calculatePps(...Object.values(paramsWithValues));
            functionTx = await calendar.connect(addr1).calculatePps(...Object.values(paramsWithValues));
        });
    }); // end "Weight Gas cost comparison"


    // TODO -- need to get beyond revert: DevInvalidPeriod(10)
    describe("miningCalculations Gas Cost", function () {
//const paramsWithNulls = new PpsCalculationParams();
        it("simple", async function () {
            let functionTx;
//            functionTx = await calendar.connect(addr1).calculatePps(...Object.values(paramsWithValues));
            const paramsWithValues = new PackedCalendarSummarize(1, nullAddress, 3, 4, 1, 10);
            functionTx = await calendar.connect(addr1).miningCalculations(paramsWithValues);
            functionTx = await calendar.connect(addr1).miningCalculations(paramsWithValues);
        });
    }); // end "Weight Gas cost comparison"

}); // // end "WeightedBySharesMock Contract"



