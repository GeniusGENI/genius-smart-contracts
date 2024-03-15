// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedNewGeniusMiner, AdvShareStorage, BasicShareStorage } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { advanceBlockchainTime } = require('../../utils/index.js');
const { } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
require('dotenv').config();

//var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
//var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
//var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;
//
//const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

//const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;
//const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);


// TODO -- consider doing a loop using different collaterals -> dai, simpleToken, etc
// This is difficult to do given the current architecture.

describe("Auctions Contract", function () {
    let Gift, Miners, Genius;
    let myContracts, gift, miners, genius, calendar, cAuctions, vault, dai, nftContract, rewardsContract;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner, editionContractV2;

    const nullAddress = '0x0000000000000000000000000000000000000000';

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
//        cAuctions = myContracts.v2.collateralAuctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
//        vault = myContracts.v2.vaultContractV2
        dai = myContracts.v2.daiContract;
//        nftContract = myContracts.v2.genftContractV2;
//        editionContractV2 = myContracts.v2.editionContractV2;

//        token = await hre.ethers.getContractFactory('contracts/v2/contracts/mocks/simpleToken.sol:SimpleToken', {signer: owner});
//        token = await token.deploy();
//        await token.deployed();

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        // advance a day to make colleral viable for auction (must wait a day)
        await advanceBlockchainTime(ethers.provider, 24*3600);

//        await vault.connect(geniusOAWallet)
//             .beginCreditIssuance(dai.address, 1000000000000000);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        await dai.transfer(addr2.address, daiBal.div(4));

        amountForMiner = ethers.BigNumber.from("1000000000000"); // daiBal.div(100000000000000); // daiBal.div(1000);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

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
//        packedMintNft = new PackedMintNft(123456, 1, 789012, 34567, 0);

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
        it("constructor-assigned values as expected", async function () {
            const advShare = new AdvShareStorage(...(await miners.g_share()));
            const shareRate = await myContracts.v1.calendarContractV1.shareRate();

            expect(advShare.rate, "share rate mismatch").to.be.equal(shareRate);
            // no access to below contract addresses
//            expect(0, "_v2calendar not implemented").to.be.equal(1);
//            expect(0, "_v2vault not implemented").to.be.equal(1);
        });

        it("move events to libgenesis--do events still show in abi?", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "Basic Tests"

    describe("Gated functions", function () {
        // there may be an easier way to test this
        it("activatePendingShares ...", async function () {
            const expectedGenius = ethers.BigNumber.from("10000");
            let packedNewGeniusMiner = new PackedNewGeniusMiner(
                genius.address, // token address
                expectedGenius,            // amount (uint96)
                addr1.address,  // beneficiary address
                32768,                // flags (uint16)
                90,              // promiseDays (uint16)
                0,                // unused1 (uint64)
                nullAddress,     // coAccess address
                0                 // unused2 (uint96)
            );
            let credit = packedNewGeniusMiner.amount;

            // newGeniusMiners calls calendar.newMiner which calls calendar._summarizeGeniusDay which calls miners.activatePendingShares
            await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, credit);

            expect(0, "not implemented").to.be.equal(1);
        });

        it("...", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "Gated functions"


    describe("auctionOfferMiner function", function () {
        // there may be an easier way to test this
        it("auctionOfferMiner ...", async function () {
            const expectedGenius = ethers.BigNumber.from("10000");
            let packedNewGeniusMiner = new PackedNewGeniusMiner(
                genius.address, // token address
                expectedGenius,            // amount (uint96)
                addr1.address,  // beneficiary address
                32768,                // flags (uint16)
                90,              // promiseDays (uint16)
                0,                // unused1 (uint64)
                nullAddress,     // coAccess address
                0                 // unused2 (uint96)
            );
            let credit = packedNewGeniusMiner.amount;

            // newGeniusMiners calls calendar.newMiner which calls calendar._summarizeGeniusDay which calls miners.activatePendingShares
            await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, credit);

            expect(0, "not implemented").to.be.equal(1);
        });

        it("Bob can't auction Alice's miner", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });


        it("miner key over MAX_MINER_KEY reverts with EInvalidMinerKey", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("only miners with correct flags can proceed", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("miner now has auction flag", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("first bid for genius correct", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("first bid for dai correct", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("small-genius auction doesn't cause 0 firstBid", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("direct call reverts with EUnauthorized", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("...", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "auctionOfferMiner function"



    describe("auctionCancel function", function () {
        // there may be an easier way to test this
        it("auctionCancel ...", async function () {
            const expectedGenius = ethers.BigNumber.from("10000");
            let packedNewGeniusMiner = new PackedNewGeniusMiner(
                genius.address, // token address
                expectedGenius,            // amount (uint96)
                addr1.address,  // beneficiary address
                32768,                // flags (uint16)
                90,              // promiseDays (uint16)
                0,                // unused1 (uint64)
                nullAddress,     // coAccess address
                0                 // unused2 (uint96)
            );
            let credit = packedNewGeniusMiner.amount;

            // newGeniusMiners calls calendar.newMiner which calls calendar._summarizeGeniusDay which calls miners.activatePendingShares
            await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, credit);

            expect(0, "not implemented").to.be.equal(1);
        });

        it("Bob can't unauction Alice's miner", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        // adding these in case we want same checks as auctionOfferMiner
        it("miner key over MAX_MINER_KEY reverts with EInvalidMinerKey", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("non-at-auction miners are not now auctioned", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("direct call reverts with EUnauthorized", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("miner now has auction flag", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("first bid for genius correct", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("first bid for dai correct", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("small-genius auction doesn't cause 0 firstBid", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("...", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "auctionCancel function"

    describe("auctionMiningTransfer function", function () {
        // there may be an easier way to test this
        it("auctionMiningTransfer ...", async function () {
            const expectedGenius = ethers.BigNumber.from("10000");
            let packedNewGeniusMiner = new PackedNewGeniusMiner(
                genius.address, // token address
                expectedGenius,            // amount (uint96)
                addr1.address,  // beneficiary address
                32768,                // flags (uint16)
                90,              // promiseDays (uint16)
                0,                // unused1 (uint64)
                nullAddress,     // coAccess address
                0                 // unused2 (uint96)
            );
            let credit = packedNewGeniusMiner.amount;

            // newGeniusMiners calls calendar.newMiner which calls calendar._summarizeGeniusDay which calls miners.activatePendingShares
            await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, credit);

            expect(0, "not implemented").to.be.equal(1);
        });

        it("Bob can't unauction Alice's miner", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        // adding these in case we want same checks as auctionOfferMiner
        it("miner key over MAX_MINER_KEY reverts with EInvalidMinerKey", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("non-at-auction miners are not now auctioned", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("direct call reverts with EUnauthorized", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("miner now has auction flag", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("first bid for genius correct", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("first bid for dai correct", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("small-genius auction doesn't cause 0 firstBid", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        it("...", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "auctionMiningTransfer function"


}); // // end "Auctions Contract"



