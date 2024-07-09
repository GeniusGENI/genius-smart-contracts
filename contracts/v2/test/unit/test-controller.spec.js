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

describe("Controller Contract", function () {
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
            { contractName: 'GENIUS_CONTRACT_NFT_CONTROLLER', address: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f" },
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
        controller = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockController.sol:MockController', {signer: owner});
        controller = await controller.deploy(); // Grantor address as parameters for grantor, treasury
        await controller.deployed();
        console.log("controller address.")
        console.log(controller.address);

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

// TODO -- Situational Test
    describe("burnGenft Function", function () {
        it("burnGenft", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "burnGenft Function"

// TODO -- Situational Test
    describe("burnGenftBatch Function", function () {
        it("burnGenftBatch", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "burnGenftBatch Function"

// TODO -- Situational Test
    describe("mintNft Function", function () {
        it("mintNft", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "mintNft Function"


/*******************************************************************************
 *                                UNIT TESTS                                   *
 *******************************************************************************/

    describe("Basic Tests", function () {
        it("_v2calendar is correct", async function () {
            const myAddress = await controller.v2calendarMock();
            expect(myAddress).to.be.equal(calendar.address);
        });

        it("_v2vault is correct", async function () {
            const myAddress = await controller.v2vaultMock();
            expect(myAddress).to.be.equal(vault.address);
        });

        it("editions(0) has V1_GENIUS_CONTRACT_NFT_001_EDITION", async function () {
            const myAddress = await controller.editions(0);
            expect(myAddress)
                .to.be.equal(V1_GENIUS_CONTRACT_NFT_001_EDITION);
        });

        it("editionStorage set correctly", async function () {
            const myEditionStorage = new EditionStorage(... await
                controller.editionStorage(V1_GENIUS_CONTRACT_NFT_001_EDITION));
            const expected = new EditionStorage(NFT_001_EDITION_LAUNCH, 0);

            expect(myEditionStorage).to.deep.equal(expected);
        });

        describe("Correct Data types", function () {
            it("editions(0)", async function () {
                const myAddress = await controller.editions(0);

                expect(ethers.utils.isAddress(myAddress),
                    "not a valid Ethereum address").to.be.true;
            });

            it("claimStorage", async function () {
                // add a claimStorage, otherwise we get reverts and errors
                const nullCs = new ClaimStorage();
                await controller.pushClaimStorageMock(addr1.address, nullCs);

                const myCs = await controller.getClaimStorageMock(addr1.address, 0);
                const fits = checkDataFitsClass(myCs, ClaimStorage)
                expect(fits).to.be.true;
            });

            it("lastClaimBlock", async function () {
                const myLcb = await controller.lastClaimBlock(addr1.address);
                expect(hre.ethers.BigNumber.isBigNumber(myLcb)).to.be.true;
            });

            it("editionStorage", async function () {
                const myEs = await controller.editionStorage(addr1.address);
                const fits = checkDataFitsClass(myEs, EditionStorage)
                expect(fits).to.be.true;
            });

            it("_latestEdition", async function () {
                const myAddress = await controller.latestEditionMock();

                expect(ethers.utils.isAddress(myAddress),
                    "not a valid Ethereum address").to.be.true;
            });

            it("_dayShare", async function () {
                const myDs = await controller.dayShareMock();
                const fits = checkDataFitsClass(myDs, DayShare)
                expect(fits).to.be.true;
            });

        }); // end "Correct Data Types"

    }); // end "Basic Tests"

    describe("newEdition Function", function () {
        let newEdition, reserved;

        before(async function () {
// TODO -- update to edition.address once edition is deploying
            newEdition = dai.address;
            reserved = 25;
        });

        it("call w/o grantor reverts with EUnauthorized", async function () {
            await expect(controller.connect(addr1).newEdition(newEdition, reserved))
                .to.be.revertedWith("EUnauthorized");
        });

        it("non-edition nft as newEdition reverts w/ E???", async function () {
            await expect(controller.connect(addr1).newEdition(newEdition, reserved))
                .to.be.revertedWith("E???");
        });

        it("if newEdition == null, reverts with ENullAddress", async function () {
            await expect(controller.connect(owner).newEdition(NULL_ADDRESS, reserved))
                .to.be.revertedWith("ENullAddress");
        });

        it("if edition already exists, reverts with EEditionAlreadyExists", async function () {
            await controller.connect(owner).newEdition(newEdition, reserved);
            await expect(controller.connect(owner).newEdition(newEdition, reserved))
                .to.be.revertedWith("EEditionAlreadyExists");
        });

        describe("after success", function () {
            let eIndex, txReceipt;

            beforeEach(async function () {
                eIndex = await controller.editionLengthMock();
                txReceipt = await controller.connect(owner).newEdition(newEdition, reserved);
            });

            it("latest editions is newEdition", async function () {
                const edition = await controller.editions(eIndex);
                expect(edition).to.equal(newEdition);
            });

            it("editionStorage[newEdition] created w/ correct values", async function () {
                const editionStorage = await controller.editionStorage(newEdition);
                const block = await ethers.provider.getBlock("latest");
                const currentTime = block.timestamp;
                const startTime = editionStorage.startTime;

                expect(Math.abs(startTime - currentTime)).to.be.lessThan(30,
                    "startTime is not within 30 seconds of the current block timestamp");
                expect(editionStorage.reserved).to.equal(reserved,
                    "reserved value mismatch");
            });

            it("_latestEdition = newEdition", async function () {
                const latestEdition = await controller.latestEditionMock();
                console.log({latestEdition})
                expect(latestEdition).to.equal(newEdition);
            });

            it("NewEdition event emitted w/ correct values", async function () {
                await expect(txReceipt)
                    .to.emit(controller, "NewEdition")
                    .withArgs(newEdition);
            });

        }); // end "after success"

    }); // end "newEdition Function"

    describe("expelEdition Function", function () {
        let edition;
        let newEdition;
        let reserved;

        beforeEach(async function () {
            newEdition = dai.address;
            reserved = 25;

            // Add a new edition first to ensure there is an edition to expel
            await controller.connect(owner).newEdition(newEdition, reserved);
            edition = newEdition; // We will use this edition for expelEdition tests
        });

        it("call w/o grantor reverts with EUnauthorized", async function () {
            await expect(controller.connect(addr1).expelEdition(edition))
                .to.be.revertedWith("EUnauthorized");
        });

        it("reverts w/ ENullAddress if edition == NULL", async function () {
            await expect(controller.connect(owner).expelEdition(NULL_ADDRESS))
                .to.be.revertedWith("ENullAddress");
        });

// TODO --  removing first item in editions results in infinite loop
        it("expelling editions(0) works", async function () {
            // Get the current length of editions
            const editionsLength = await controller.editionLengthMock();
            expect(editionsLength, "editionsLength should not be empty")
                .to.not.equal(0);

            const editionToExpel = await controller.editions(0);
            await controller.connect(owner).expelEdition(editionToExpel);

            // Ensure there are no editions left
            const finalEditionsLength = await controller.editionLengthMock();
            expect(finalEditionsLength - editionsLength, "length-=1")
                .to.equal(1);
        });

        it("does not revert if there are no editions", async function () {
            // Get the current length of editions
            const editionsLength = await controller.editionLengthMock();

            console.log({editionsLength})

            // Loop through and expel all editions
            for (let i = 0; i < editionsLength; i++) {
                console.log("reverting i: ", i)
                const editionToExpel = await controller.editions(0);
                console.log({editionToExpel});
                await controller.connect(owner).expelEdition(editionToExpel);
            }

            // Ensure there are no editions left
            const finalEditionsLength = await controller.editionLengthMock();
            expect(finalEditionsLength, "Editions array should be empty").to.equal(0);

            // Attempt to expel an edition when there are no editions left should not revert
            await expect(controller.connect(owner).expelEdition(newEdition))
                .to.not.be.reverted;
        });

        it("reverts w/ EEditionNotFound if edition not in editions", async function () {
            const nonExistentEdition = ethers.Wallet.createRandom().address;
            await expect(controller.connect(owner).expelEdition(nonExistentEdition))
                .to.be.revertedWith("EEditionNotFound");
        });

        it("removing end edition, _lastEdition becomes null", async function () {
            const editionsLength = await controller.editionLengthMock();
            const editionToExpel = await controller.editions(editionsLength - 1);
            await controller.connect(owner).expelEdition(editionToExpel);

            const latestEdition = await controller.latestEditionMock();
            expect(latestEdition).to.equal(NULL_ADDRESS);
        });

        describe("after success", function () {

            beforeEach(async function () {
                // Ensure the edition is added before each successful test
                await controller.connect(owner).newEdition(newEdition, reserved);
            });

// TODO -- review this and whole describe
            it("deletes editionStorage[_edition]", async function () {
                await controller.connect(owner).expelEdition(edition);
                const editionStorage = await controller.editionStorage(edition);
                expect(editionStorage.startTime).to.equal(0);
                expect(editionStorage.reserved).to.equal(0);
            });

            it("emits EditionExpelled with correct vals", async function () {
                await expect(controller.connect(owner).expelEdition(edition))
                    .to.emit(controller, 'EditionExpelled')
                    .withArgs(edition);
            });

            it("reduces editions.length by 1", async function () {
                const initialLength = await controller.editionLengthMock();
                await controller.connect(owner).expelEdition(edition);
                const finalLength = await controller.editionLengthMock();
                expect(finalLength).to.equal(initialLength - 1);
            });

            it("keeps all other editions in editions", async function () {
                // Assuming we need to add more editions for this test
                const edition1 = ethers.Wallet.createRandom().address;
                const edition2 = ethers.Wallet.createRandom().address;
                await controller.connect(owner).newEdition(edition1, reserved);
                await controller.connect(owner).newEdition(edition2, reserved);

                await controller.connect(owner).expelEdition(edition1);
                const remainingEditions = await controller.editions();

                expect(remainingEditions).to.include(newEdition);
                expect(remainingEditions).to.include(edition2);
                expect(remainingEditions).to.not.include(edition1);
            });

        }); // end "after success"

    }); // end "expelEdition Function"


    describe("setReserved Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "setReserved Function"

    describe("gasRebateLatestEdition Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "gasRebateLatestEdition Function"

    describe("gasRebatePriorEdition Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "gasRebatePriorEdition Function"

    describe("claimNft Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "claimNft Function"

    describe("claimNftBatch Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "claimNftBatch Function"

    describe("onERC1155Received Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "onERC1155Received Function"

    describe("onERC1155BatchReceived Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "onERC1155BatchReceived Function"

    describe("supportsInterface Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "supportsInterface Function"

    describe("_deleteClaims Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "_deleteClaims Function"

    describe("_validateClaim Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "_validateClaim Function"

    describe("_processClaimToMint Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "_processClaimToMint Function"

    describe("_rand Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "_rand Function"

    describe("_probability Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "_probability Function"


}); // // end "Controller Contract"

/*******************************************************************************
 *                                GRANTOR FUNCTIONS                            *
 *******************************************************************************/

// 1. newEdition
// 2. expelEdition
// 3. setReserved

/*******************************************************************************
 *                                CONTRACT GATED FUNCTIONS                     *
 *******************************************************************************/

// 1. burnGenft
// 2. burnGenftBatch
// 3. mintNft

/*******************************************************************************
 *                                UNGATED FUNCTIONS                            *
 *******************************************************************************/

// 1. gasRebateLatestEdition
// 2. gasRebatePriorEdition
// 3. claimNft
// 4. claimNftBatch
// 5. onERC1155Received
// 6. onERC1155BatchReceived
// 7. supportsInterface

/*******************************************************************************
 *                                INTERNAL FUNCTIONS                           *
 *******************************************************************************/

// 1. _deleteClaims
// 2. _validateClaim
// 3. _processClaimToMint
// 4. _rand
// 5. _probability
