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
        }
    }); // end "Basic Tests"


    describe("Weight function", function () {
        for (let i = 0; i <= 100; i++) {
            it("Offchain calculations match", async function () {
                const expectedWeight = WBSFunctions.weight(i);
                const weight = await wMock.weight(i);

                await expect(weight, "weight mismatch").to.be.equal(expectedWeight)
            });
        }
    }); // end "Basic Tests"


}); // // end "Calendar Contract"



