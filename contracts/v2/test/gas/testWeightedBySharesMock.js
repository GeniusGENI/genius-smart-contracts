// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { WBSFunctions } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")

require('dotenv').config();

DEVELOPMENT_MODE = true

describe("WeightedBySharesMock Contract", function () {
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

        wMock = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/WeightedBySharesMock.sol:WeightedBySharesMock', {signer: owner});
        wMock = await wMock.deploy();
        await wMock.deployed();

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Weight Gas cost comparison", function () {
//        let netWeightGasUsed = 0;
//        let netWeightASMGasUsed = 0;
        for (let i = 0; i <= 100; i += 5) { // Testing for values from 0 to 100 in steps of 5
            it(`Compare gas cost for weight and weightASM with input ${i}`, async function () {
                const weightTx = await wMock.weightX(i);
                const weightASMTx = await wMock.weightASMX(i);

                const weightReceipt = await weightTx.wait();
                const weightASMReceipt = await weightASMTx.wait();

                const weightGasUsed = weightReceipt.gasUsed.toNumber();
                const weightASMGasUsed = weightASMReceipt.gasUsed.toNumber();

//                netWeightGasUsed += netWeightGasUsed;
//                netWeightASMGasUsed += netWeightASMGasUsed;

                console.log(`Gas used for weight(${i}): ${weightGasUsed}`);
                console.log(`Gas used for weightASM(${i}): ${weightASMGasUsed}`);

                const savings = weightGasUsed - weightASMGasUsed;
                console.log(`Gas savings with ASM: ${savings}`);

                // Test that ASM is faster
                expect(weightASMGasUsed).to.be.lessThan(weightGasUsed, `ASM should be more gas efficient for input ${i}`);
            });
        } // end for loop
    }); // end "Weight Gas cost comparison"

    describe("incMinerPopulation Gas cost comparison", function () {
//        let netWeightGasUsed = 0;
//        let netWeightASMGasUsed = 0;
        for (let i = 0; i <= 100; i += 5) { // Testing for values from 0 to 100 in steps of 5
            it(`Compare gas cost for weight and weightASM with input ${i}`, async function () {
                const incTx = await wMock.incMinerPopulation(i);

                // reset
                const decTx = await wMock.decMinerPopulation(i);

                const incASMTx = await wMock.incMinerPopulationV2(i);

                const incReceipt = await incTx.wait();
                const incASMReceipt = await incASMTx.wait();

                const incGasUsed = incReceipt.gasUsed.toNumber();
                const incASMGasUsed = incASMReceipt.gasUsed.toNumber();

                console.log(`Gas used for inc(${i}): ${incGasUsed}`);
                console.log(`Gas used for incASM(${i}): ${incASMGasUsed}`);

                const savings = incGasUsed - incASMGasUsed;
                console.log(`Gas savings with ASM: ${savings}`);

                // Test that ASM is faster
                expect(incASMGasUsed).to.be.lessThan(incGasUsed, `ASM should be more gas efficient for input ${i}`);
            });
        } // end for loop
    }); // end "Weight Gas cost comparison"

    describe("simple", function () {
            it("incMinerPopulation", async function () {
                  for (let i = 0; i <= 100; i += 5) { // Testing for values from 0 to 100 in steps of 5

                  await wMock.incMinerPopulation(i);
//                const incTx = await wMock.incMinerPopulation(i);
//                const incReceipt = await incTx.wait();
//                const incGasUsed = incReceipt.gasUsed.toNumber();
                  }
            });
            it("incMinerPopulationV2", async function () {
              for (let i = 0; i <= 100; i += 5) { // Testing for values from 0 to 100 in steps of 5
                await wMock.incMinerPopulationV2(i);
              }
            });

            it("decMinerPopulation", async function () {
              for (let i = 0; i <= 100; i += 5) { // Testing for values from 0 to 100 in steps of 5
                await wMock.decMinerPopulation(i);
              }
            });

            it("weight", async function () {
              for (let i = 0; i <= 100; i += 5) { // Testing for values from 0 to 100 in steps of 5
                await wMock.weightX(i);
              }
            });


    }); // // end "simple"
}); // // end "WeightedBySharesMock Contract



