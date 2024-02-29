// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { ShareSummary, PackedCalendarEndMining, MinerEnd, TodayStorage, PackedCalendarSummarize,
      PerformanceStorage, PackedTotalPps, PackedNewGeniusMiner } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const {  } = require('../../utils/index.js');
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

}); // // end "Calendar Contract"



