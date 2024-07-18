// Test via: npx hardhat test contracts/v2/test/gas/test-temp-gas.spec.js
// or npx hardhat test contracts/v2/test/gas/test-temp-gas.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

// NOTE -- because names matter, the best way to do an A/B test is to run these tests, look at the gas used
// and then rerun a modified version of the test using the same name. Other functions, including names, should not change.
// So that means you can't have func_version_1 and func_version_2 and comment out one of them -- it will affect gas

const { PackedNewGeniusMiner, PpsCalculationParams, PackedCalendarSummarize } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateRewardShares } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")

require('dotenv').config();

describe("Temp Contract", function () {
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

        // deploy mock genius
        tContract = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/Temp.sol:Temp', {signer: owner});
        tContract = await tContract.deploy();
        await tContract.deployed();

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Gas Cost", function () {
        beforeEach(async function () {
        });

        // Helper function to generate 20 evenly spaced values from 0 to 2**256 - 1
        function generateValues() {
            const maxVal = ethers.BigNumber.from(2).pow(256).sub(1);
            let values = [];
            const divisions = 20;
            for (let i = 0; i < divisions; i++) {
                values.push(maxVal.mul(i).div(divisions - 1));
            }
            return values;
        }

        const testValues = generateValues();

        testValues.forEach(x => {
            it(`gasTest function for x = ${x.toString()}`, async function () {
                let functionTx = await tContract.gasTest(x);
                // Add any other assertions or gas usage checks you want here
//                await functionTx.wait();
//                console.log(`Gas used for x = ${x.toString()}: ${functionTx.gasUsed}`);
            });
        });

    }); // end "Gas Cost"

    describe("Full Gas Refund", function () {

        before(async function () {
            // Send 10 ETH to the contract
            const tx = await owner.sendTransaction({
                to: tContract.address,
                value: ethers.utils.parseEther("10"),
            });
            await tx.wait();
        });

        it("Full Gas Refund", async function () {
            // Step 1: Capture ETH balance of addr1 before the transaction
            const beforeBalance = await ethers.provider.getBalance(addr1.address);

            // Step 2: Call the gasTest function (which includes the fullGasRefund logic)
            const tx = await tContract.connect(addr1).fullGasRefund();
            await tx.wait(); // Wait for the transaction to be mined

            // Step 3: Capture ETH balance of addr1 after the transaction
            const afterBalance = await ethers.provider.getBalance(addr1.address);

            // Step 4: Compare the balances to ensure they are within 100 wei of each other
            expect(afterBalance, "Delta balance not within the expected range")
                .to.be.closeTo(beforeBalance, 100);
        });

    }); // end "Full Gas Refund"

}); // // end "Temp Contract"



