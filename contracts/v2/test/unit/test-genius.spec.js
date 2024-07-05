// Test via: npx hardhat test contracts/v2/test/unit/test-genius.spec.js
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedSettleGeniusCredit, PackedNewGeniusMiner, TotalCreditStorage, RefundStorage,
        MinerCreditStorage, CreditAccountingStorage, CreditRateStorage, RefundAccounting
       } = require('../../utils/structures.js');
const { expect } = require("chai");
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares, modifyAllContractsFile,
        checkDataFitsClass} = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME, GENIUS_PRECISION, MIN_PUMPABLE_RATE, PHI_PRECISION, PHI,
        GENIUS_AND_VAULT_PRECISION, VAULT_PRECISION, MAX_REDEEM_RATE, PHI_NPOW_1,
        MAX_ISSUE_RATE, PHI_NPOW_6, PREMIUM_PRECISION, NULL_ADDRESS, BASIC_MINER_FLAGS
       } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
//const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
//      } = require("./calculatedResults/calendar")
const { setBalance } = require("@nomicfoundation/hardhat-network-helpers");

const path = require('path');
//const { parse } = require("../../utils");


require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new hre.ethers.Wallet(geniusContractGiftTokenAddress).publicKey;
const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;
const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);
const GENIUS_OA = geniusOAWallet.address;

describe("Genius Contract", function () {
    let Gift, Miners, Genius;
//    let gift, miners, genius, calendar, auctions;
    let genius, dai, vault, calendar, myContracts;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary;

    before(async function () {
        // get addresses from hre.ethers
        [owner, addr1, addr2, ...addrs] = await hre.ethers.getSigners();

        ////////////////////////////////////////
        // Adjust AllContracts.sol
        ////////////////////////////////////////

        // In order to do mocks, we must adjust AllContracts.sol
        // But in order to know the address, we must already have deployed the contract (when done in this way) -- order matters
        // The easiest way to do this, given the current setup, is to run this once and then hardcode the address in

        // GENIUS_CONTRACT_COLLATERAL_AUCTIONS added because of bug
        const modifications = [
//            { contractName: 'GENIUS_CONTRACT_TOKEN', address: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f" },
//            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1" },
        ];
        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)


        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////
        myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        dai = myContracts.v2.daiContract;
//        miners = myContracts.v2.minersContractV2;
//        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
//        rewards = myContracts.v2.rewardsContractV2;
        vault = myContracts.v2.vaultContractV2;


// TODO -- was unable to deploy mock genius. The issue was in:
// "await vaultContractV2.connect(geniusOAWallet).beginCreditIssuance(daiContract.address, 1000000000000000)"


        // deploy mock genius
//        genius = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockGenius.sol:MockGenius', {signer: owner});
//        genius = await genius.deploy(GENIUS_OA, GENIUS_OA); // Grantor address as parameters for grantor, treasury
//        await genius.deployed();
//        console.log(genius.address);

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();
        await genius.connect(addr2).mintFree();


//        await genius.connect(owner).beginCreditIssuance(dai.address, 1000000000000000);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        await dai.transfer(addr2.address, daiBal.div(4));

        const bal = await dai.balanceOf(addr1.address);
        amountForMiner = bal.div(10000);
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            BASIC_MINER_FLAGS,                // flags (uint16) auctions: 32768; cAuctions: 49152
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            NULL_ADDRESS,     // coAccess address
            0                 // unused2 (uint96)
        );

//        await dai.approve(vault.address, amountForMiner);
//        await vault.connect(owner).issueGeniusCredit(packedNewGeniusMiner);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
        it("_v1genius assigned correctly", async function () {
            const expected = myContracts.v1.geniusContractV1.address;

            expect(0, "not implemented").to.be.equal(1);
        });

// TODO -- we take this as parameter but ignore it
        it("grantor assigned IGeniusV1(V1_GENIUS_CONTRACT_TOKEN).oaGrantor()", async function () {
            const v1grantor = await myContracts.v1.geniusContractV1.oaGrantor();
            const grantor = await genius.grantor();
            expect(grantor).to.be.equal(v1grantor);
        });

// TODO -- we take this as parameter but ignore it
        it("treasury assigned IGeniusV1(V1_GENIUS_CONTRACT_TOKEN).oaBeneficiary()", async function () {
            const v1treasury = await myContracts.v1.geniusContractV1.oaBeneficiary();
            const treasury = await genius.treasury();
            expect(treasury).to.be.equal(v1treasury);
        });

// TODO -- we take this as parameter but ignore it
        it("_v2vault assigned correctly", async function () {
            const expected = vault.address;
            expect(0, "not implemented").to.be.equal(1);
        });

        it("_v2calendar assigned correctly", async function () {
            const expected = calendar.address;
            expect(0, "not implemented").to.be.equal(1);
        });

        it("claimed is of type bool", async function () {
            const claimed = await genius.claimed(addr1.address);
            expect(claimed).to.be.type(bool);
        });

    }); // end "Basic Tests"

// "Situational" Tests -- do later

// TODO -- Situational Test
    describe("forceShutdownNoPremium Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "forceShutdownNoPremium Function"

// TODO -- Situational Test
    describe("distributeFsReward Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "distributeFsReward Function"

// TODO -- Situational Test
    describe("permittedTransfer Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "permittedTransfer Function"


// TODO -- Situational Test
    describe("exodus Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "exodus Function"


// TODO -- Situational Test
    describe("changeTreasury Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "changeTreasury Function"


// Unit Tests

    describe("Function1 Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "Function1 Function"


}); // // end "Genius Contract"


// * Gated Functions
//forceShutdownNoPremium
//distributeFsReward
//permittedTransfer
//exodus
//changeTreasury
//changeGrantor
//mint
//burn
//exile
//miningToExiled
//vaultRelease
//batch
//admit
//mintShareToken
//transferToTreasury
//updateSupplyBySummary
//admitBySummary
//releaseSharesAccounting
//eePayout
//eraPayout
//nePayout
//lePayout
//neCreditPayout
//leCreditPayout

// * Ungated Functions
//mintFree
//claimGenius
//proofOfBenevolence
//price
//marketcap
//fdmc
//tvl
//virtualSupply
//phase3
//canClaim
//addRevenue
