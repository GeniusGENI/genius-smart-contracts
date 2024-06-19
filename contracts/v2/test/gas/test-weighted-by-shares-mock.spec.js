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

// There were more advanced tests, but because of how gas is changed by simple things like the name/existence of other functions
// it seemed better to use simple tests, replacing the functing with the A/B version and using the same name
// the results are seen by copy/pasting the gas costs that are printed ot the screen and comparing the results
    describe("simple", function () {
            it("incMinerPopulation", async function () {
                  for (let i = 0; i <= 100; i += 5) { // Testing for values from 0 to 100 in steps of 5

                  await wMock.incMinerPopulation(i);
//                const incTx = await wMock.incMinerPopulation(i);
//                const incReceipt = await incTx.wait();
//                const incGasUsed = incReceipt.gasUsed.toNumber();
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



