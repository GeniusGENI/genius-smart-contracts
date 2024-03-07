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

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

// TODO -- adjust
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

    describe("Basic Tests", function () {
        it("test 1", async function () {
            await expect(0, "unimplemented").to.be.equal(1)
//            await expect(calendar.geniusDaySummaryStore(0)).not.to.be.reverted;
        });
    }); // end "Basic Tests"




    describe("incMinerPopulation function", function () {
        it("population increases", async function () {
            await expect(0, "unimplemented").to.be.equal(1)
        });
        it("oom value increases", async function () {
            await expect(0, "unimplemented").to.be.equal(1)
        });
    }); // end "incMinerPopulation function"

    describe("Weight function", function () {
        for (let i = 0; i <= 100; i++) {
            it("Offchain calculations match", async function () {
                const expectedWeight = WBSFunctions.weight(i);
                const weight = await wMock.weight(i);

                await expect(weight, "weight mismatch").to.be.equal(expectedWeight)
            });
        }
    }); // end "Weight function"

    describe("WeightASM function", function () {
        for (let i = 0; i <= 100; i++) {
            it("Offchain calculations match", async function () {
                const expectedWeight = WBSFunctions.weight(i);
                const weight = await wMock.weightASM(i);

                await expect(weight, "weight mismatch").to.be.equal(expectedWeight)
            });
        }
    }); // end "Weight function"


    describe("Weight Gas cost comparison", function () {
        for (let i = 0; i <= 100; i += 5) { // Testing for values from 0 to 100 in steps of 5
            it(`Compare gas cost for weight and weightASM with input ${i}`, async function () {
                const weightTx = await wMock.weightX(i);
                const weightASMTx = await wMock.weightASMX(i);

                const weightReceipt = await weightTx.wait();
                const weightASMReceipt = await weightASMTx.wait();

                const weightGasUsed = weightReceipt.gasUsed.toNumber();
                const weightASMGasUsed = weightASMReceipt.gasUsed.toNumber();

                console.log(`Gas used for weight(${i}): ${weightGasUsed}`);
                console.log(`Gas used for weightASM(${i}): ${weightASMGasUsed}`);

                const savings = weightGasUsed - weightASMGasUsed;
                console.log(`Gas savings with ASM: ${savings}`);

                // Test that ASM is faster
                expect(weightASMGasUsed).to.be.lessThan(weightGasUsed, `ASM should be more gas efficient for input ${i}`);
            });
        }
    });


    describe("Oom function", function () {
        for (let i = 0; i <= 24; i++) {
            for (let j = -1; j <= 1; j++) {
                // skip the only negative
                if (i==0 && j==-1) {
                  continue
                }
                const x = ethers.BigNumber.from("10").pow(i).add(j);
                it(`Offchain calculations match for 10^${i} + ${j}: ${x}`, async function () {
                    const expectedOom = j < 0 ? i-1 : i; // For BigNumber, we directly use 'i' as the expected OOM
                    const oom = await wMock.findOom(x);

                    expect(oom).to.equal(expectedOom);
                });
            }
        }
    }); // end "Oom function"


}); // // end "Calendar Contract"



