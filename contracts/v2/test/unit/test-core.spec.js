// Test via: npx hardhat test contracts/v2/test/unit/test-genius.spec.js
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedSettleGeniusCredit, PackedNewGeniusMiner, TotalCreditStorage, RefundStorage,
        MinerCreditStorage, CreditAccountingStorage, CreditRateStorage, RefundAccounting,
        TodayStorage, ERC1618Supply, CalendarResults, EditionStorage,
        ClaimStorage, DayShare } = require('../../utils/structures.js');
const { expect } = require("chai");
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares, modifyAllContractsFile,
        checkDataFitsClass, genMTree, getEventsByName} = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME, GENIUS_PRECISION, MIN_PUMPABLE_RATE, PHI_PRECISION, PHI,
        GENIUS_AND_VAULT_PRECISION, VAULT_PRECISION, MAX_REDEEM_RATE, PHI_NPOW_1,
        MAX_ISSUE_RATE, PHI_NPOW_6, PREMIUM_PRECISION, NULL_ADDRESS, BASIC_MINER_FLAGS,
        PHI_NPOW_3, SUMMARY_REWARD_1_DAY, SUMMARY_REWARD_10_DAYS, SUMMARY_REWARD_100_DAYS,
        SUMMARY_REWARD_1000_DAYS, EXODUS_DEADLINE_DAY, V1_GENIUS_CONTRACT_NFT_001_EDITION,
        NFT_001_EDITION_LAUNCH} = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
//const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
//      } = require("./calculatedResults/calendar")
const { setBalance } = require("@nomicfoundation/hardhat-network-helpers");

const claimList = require("../../data/genius-account-claims.json");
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

describe("Core Contract", function () {
    let Gift, Miners, Genius;
//    let gift, miners, genius, calendar, auctions;
    let genius, dai, vault, calendar, miners, myContracts,
        edition;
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
//            { contractName: 'GENIUS_CONTRACT_NFT_CONTROLLER', address: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f" },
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
        miners = myContracts.v2.minersContractV2;
//        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
//        rewards = myContracts.v2.rewardsContractV2;
        vault = myContracts.v2.vaultContractV2;
        edition = myContracts.v2.editionContractV2;

        // deploy mock genius
//        controller = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockController.sol:MockController', {signer: owner});
//        controller = await controller.deploy(); // Grantor address as parameters for grantor, treasury
//        await controller.deployed();
//        console.log("controller address.")
//        console.log(controller.address);

        // issue credit here because mockGenius is defined after regular contracts
//        await vault.connect(geniusOAWallet).beginCreditIssuance(dai.address, 1000000000000000);

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();
        await genius.connect(addr2).mintFree();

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


/*******************************************************************************
 *                                SITUATIONAL TESTS                            *
 *******************************************************************************/


/*******************************************************************************
 *                                UNIT TESTS                                   *
 *******************************************************************************/

    describe("Basic Tests", function () {

        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });

        describe("Correct Data types", function () {
//            it("editions(0)", async function () {
//                const myAddress = await controller.editions(0);
//
//                expect(ethers.utils.isAddress(myAddress),
//                    "not a valid Ethereum address").to.be.true;
//            });
//
//            it("claimStorage", async function () {
//                // add a claimStorage, otherwise we get reverts and errors
//                const nullCs = new ClaimStorage();
//                await controller.pushClaimStorageMock(addr1.address, nullCs);
//
//                const myCs = await controller.getClaimStorageMock(addr1.address, 0);
//                const fits = checkDataFitsClass(myCs, ClaimStorage)
//                expect(fits).to.be.true;
//            });

        }); // end "Correct Data Types"

    }); // end "Basic Tests"

}); // // end "Core Contract"

/*******************************************************************************
 *                                GRANTOR FUNCTIONS                            *
 *******************************************************************************/

/*******************************************************************************
 *                                CONTRACT GATED FUNCTIONS                     *
 *******************************************************************************/


/*******************************************************************************
 *                                UNGATED FUNCTIONS                            *
 *******************************************************************************/

/*******************************************************************************
 *                                INTERNAL FUNCTIONS                           *
 *******************************************************************************/

