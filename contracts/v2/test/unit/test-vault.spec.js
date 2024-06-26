// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedSettleGeniusCredit, PackedNewGeniusMiner } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
//const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
//      } = require("./calculatedResults/calendar")

//const { parse } = require("../../utils");


require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;
//const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;
//const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);

DEVELOPMENT_MODE = true

describe("Vault Contract", function () {
    let Gift, Miners, Genius;
//    let gift, miners, genius, calendar, auctions;
    let genius, dai, vault;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary;
    const nullAddress = '0x0000000000000000000000000000000000000000';

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        dai = myContracts.v2.daiContract;
//        miners = myContracts.v2.minersContractV2;
//        auctions = myContracts.v2.auctionsContractV2;
//        calendar = myContracts.v2.calendarContractV2;
//        rewards = myContracts.v2.rewardsContractV2;
        vault = myContracts.v2.vaultContractV2;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();
        await genius.connect(addr2).mintFree();

//        // advance a day to make colleral viable for auction (must wait a day)
//        await advanceBlockchainTime(ethers.provider, 24*3600);
//
//        await vault.connect(geniusOAWallet)
//             .beginCreditIssuance(dai.address, 1000000000000000);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        await dai.transfer(addr2.address, daiBal.div(4));

        const bal = await dai.balanceOf(addr1.address);
        amountForMiner = bal.div(10000);
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            dai.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            49152,                // flags (uint16) auctions: 32768; cAuctions: 49152
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            nullAddress,     // coAccess address
            0                 // unused2 (uint96)
        );

        await dai.approve(vault.address, amountForMiner);
        await vault.connect(owner).issueGeniusCredit(packedNewGeniusMiner);

//        shareRate = await miners.shareRate();
//        rewardShares = calculateRewardShares(packedNewGeniusMiner.amount, packedNewGeniusMiner.promiseDays, shareRate);
//        shareSummary = await miners.shareSummary();


        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);


    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
        it("example a", async function () {
//            await expect(0, "not implemented").not.to.be.reverted;
//            await expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "Basic Tests"

    describe("settleGeniusCredit function", function () {
        let pSettleCredit;
        beforeEach(async function () {
            pSettleCredit = new PackedSettleGeniusCredit(
                addr1.address, // beneficiary address
                1000, // genius amount
                dai.address, // token address
                30, // premium days
                0 // mintNft (boolean, represented as 0 or 1)
            );
        });

        // TODO -- is this what is intended?
        it("settleGeniusCredit reduces sender genius by pSettleCredit.genius", async function () {
            const settler = addr2;
            let balBefore = await genius.balanceOf(settler.address);
            await vault.connect(settler).settleGeniusCredit(pSettleCredit);
            let balAfter = await genius.balanceOf(settler.address);

            await expect(balAfter, "genius bal mismatch").to.be.equal(balBefore.sub(pSettleCredit.genius));
        });

        it("settleGeniusCredit increases collateral bal of beneficiary", async function () {
            const settler = addr2;
            const benAddress = packedNewGeniusMiner.beneficiary;
            let balBefore = await dai.balanceOf(benAddress);
            await vault.connect(settler).settleGeniusCredit(pSettleCredit);
            let balAfter = await dai.balanceOf(benAddress);

            await expect(balAfter.gt(balBefore), "dai should be greater").to.be.equal(true);
            // TODO
//            await expect(0, "not implemented -- exact amount check").to.be.equal(1);
        });
    }); // end "settleGeniusCredit function"

  describe("settleGeniusCreditWithTip function", function () {
        let pSettleCredit;
        let tip = 12345;
        let tipReceiver;
        beforeEach(async function () {
            pSettleCredit = new PackedSettleGeniusCredit(
                addr1.address, // beneficiary address
                1000, // genius amount
                dai.address, // token address
                30, // premium days
                0, // mintNft (boolean, represented as 0 or 1)
                tip
            );
            tipReceiver = addrs[0];
        });

        // TODO -- is this what is intended?
        it("settleGeniusCreditWithTip reduces sender genius by (pSettleCredit.genius + tip)", async function () {
            const settler = addr2;
            let balBefore = await genius.balanceOf(settler.address);

            // approve dai for vaultr
            await dai.connect(settler).approve(tipReceiver.address, tip);
            // approve genius to be sent to tipReceiver
            await genius.connect(settler).approve(vault.address, tip);

            await vault.connect(settler).settleGeniusCreditWithTip(pSettleCredit, tipReceiver.address);
            let balAfter = await genius.balanceOf(settler.address);

            await expect(balAfter, "genius bal mismatch").to.be.equal(balBefore.sub(pSettleCredit.genius).sub(tip));
        });

        it("settleGeniusCreditWithTip increases collateral bal of beneficiary", async function () {
            const settler = addr2;
            const benAddress = packedNewGeniusMiner.beneficiary;
            let balBefore = await dai.balanceOf(benAddress);

            // approve genius for vault
            await genius.connect(settler).approve(vault.address, tip);
            await vault.connect(settler).settleGeniusCreditWithTip(pSettleCredit, tipReceiver.address);
            let balAfter = await dai.balanceOf(benAddress);

            await expect(balAfter.gt(balBefore), "dai should be greater").to.be.equal(true);
            // TODO
//            await expect(0, "not implemented -- exact amount check").to.be.equal(1);
        });

        it("settleGeniusCreditWithTip correctly gives tip", async function () {
            const settler = addr2;
            const benAddress = packedNewGeniusMiner.beneficiary;
            let balBefore = await genius.balanceOf(tipReceiver.address);

            console.log(tipReceiver.address);
            console.log(vault.address);
            // approve genius to be sent to vault
            await genius.connect(settler).approve(vault.address, tip);
            await vault.connect(settler).settleGeniusCreditWithTip(pSettleCredit, tipReceiver.address);
            let balAfter = await genius.balanceOf(tipReceiver.address);

            await expect(balAfter.sub(tip), "tip mismatch").to.be.equal(balBefore);
        });


    }); // end "settleGeniusCreditWithTip function"
}); // // end "Vault Contract"



