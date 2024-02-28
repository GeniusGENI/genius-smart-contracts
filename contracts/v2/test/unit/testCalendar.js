// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage, PackedNewGeniusMiner, ERC1618Supply, OwnerCappedDistGenius,
        MinerAccountStorage, TodayStorage, MinerStorage } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, advanceBlockchainTime, ownerCappedDistGenius,
        getCurrentBlockTimestamp, currentGeniusDayGivenTempo } = require('../../utils/index.js');
const { PHI_CALCULATED, GENFT_READY_BLOCKS } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")


require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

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

        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        let bal = await genius.balanceOf(addr1.address);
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

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
//        await hre.ethers.provider.send('hardhat_reset');
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
        it("....", async function () {

            expect(1, "test not implemented").to.equal(0);
        });
    }); // end "Basic Tests"

}); // // end "Calendar Contract"



