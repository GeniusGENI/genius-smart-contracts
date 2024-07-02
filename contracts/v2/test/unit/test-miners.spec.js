// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedNewGeniusMiner, AdvShareStorage, BasicShareStorage, MinerAccountStorage, MinerFlags,
        MinerStorage, MinerAuctionStorage, MinerCollateralAuctionStorage, MinerCredit,
        MinerReservedStorage } = require('../../utils/structures.js');
const { expect } = require("chai");
const { advanceBlockchainTime, analyzeAndPrintEvents, getEventsByName, modifyAllContractsFile,
        MinerShareData, checkDataFitsClass } = require('../../utils/index.js');
const { COLLATERAL_MINER_FLAGS, BASIC_MINER_FLAGS, PHI_CALCULATED, PHI_NPOW_5, PHI_PRECISION, GENIUS_PRECISION,
        MinerFlagsEnums, LGENI_GENI_DIFF_PRECISION, MINER_MAX_LEGACY } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const path = require('path');

require('dotenv').config();

//const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;
//const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);

//const MINER_SHARE_LOG_BENEFICIARY = 2**3;
//const MINER_SHARE_LOG_COACCESS = 2**4;
////////////////
//
//const MINER_STATE_ERA = 2**0;
//const MINER_STATE_EXODUS = 2**1;
//// Flag marking to allow access to reserved data
//const MINER_STATE_RESERVED = 2**2;
//const MINER_STATE_LEMCLAIM = 2**3;
//// Flag marking "do not transfer"
//const MINER_STATE_NOTX = 2**4;
//// Flag marking to allow Registered User access
//const MINER_STATE_RUACCESS = 2**5;
//const MINER_STATE_AUCTION = 2**6;
//const MINER_STATE_GUARANTEED = 2**7;

//const MINER_SHARE_PACK16_MINT_NFT = 2**8;
//const MINER_SHARE_PACK16_BENEFICIARY = 2**11;
//const MINER_SHARE_PACK16_COACCESS = 2**12;
//const MINER_SHARE_PACK16_RELEASED = 2**13;
//const MINER_SHARE_PACK16_CREDIT = 2**14;
//const MINER_SHARE_PACK16_POLICY = 2**15;


// TODO -- the flags have been modified and will need review. The solidity code is not up to date w/ doc changes
// wait until solidity updates have been performed (for example, MINER_STATE_NOTX no longer exists in the docs)
const MINER_SHARE_LOG_BENEFICIARY = 2**MinerFlagsEnums.Share.BENEFICIARY;
const MINER_SHARE_LOG_COACCESS = 2**MinerFlagsEnums.Share.CO_ACCESS;

//const MINER_STATE_ERA = 2**MinerFlagsEnums.State.ERA;
//const MINER_STATE_EXODUS = 2**MinerFlagsEnums.State.EXODUS;
// Flag marking to allow access to reserved data
const MINER_STATE_RESERVED = 2**MinerFlagsEnums.State.RESERVED;
const MINER_STATE_LEMCLAIM = 2**MinerFlagsEnums.State.LEM_CLAIM;
// Flag marking "do not transfer"
const MINER_STATE_NOTX = 2**MinerFlagsEnums.State.NO_TX;
// Flag marking to allow Registered User access
const MINER_STATE_RUACCESS = 2**MinerFlagsEnums.State.RU_ACCESS;
const MINER_STATE_AUCTION = 2**MinerFlagsEnums.State.AUCTION;
const MINER_STATE_GUARANTEED = 2**MinerFlagsEnums.State.GUARANTEED;


// TODO -- potentially make this flag creation more robust, general
function generateFlagSets() {
    const maximalBasicMinerFlags = new MinerFlags(BASIC_MINER_FLAGS);
    maximalBasicMinerFlags.reserved = true;
    maximalBasicMinerFlags.beneficiary = true;
    maximalBasicMinerFlags.coAccess = true;
    maximalBasicMinerFlags.ruAccess = true;

    const maximalCollateralMinerFlags = new MinerFlags(COLLATERAL_MINER_FLAGS);
    maximalCollateralMinerFlags.reserved = true;
    maximalCollateralMinerFlags.credit = true;
    maximalCollateralMinerFlags.beneficiary = true;
    maximalCollateralMinerFlags.coAccess = true;
    maximalCollateralMinerFlags.ruAccess = true;

    return [
        {
            name: "minimalFlagsSet",
            type: "basic",
            flags: BASIC_MINER_FLAGS
        },
        {
            name: "maximalFlagsSet",
            type: "basic",
            flags: maximalBasicMinerFlags.encodeFlags()
        },
        {
            name: "minimalFlagsSet",
            type: "collateral",
            flags: COLLATERAL_MINER_FLAGS
        },
        {
            name: "maximalFlagsSet",
            type: "collateral",
            flags: maximalCollateralMinerFlags.encodeFlags()
        }
    ];
}

const flagSets = generateFlagSets();


describe("Miners Contract", function () {
    let Gift, Miners, Genius;
    let myContracts, gift, miners, genius, calendar, cAuctions, vault, dai, nftContract, rewardsContract;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner, editionContractV2;
    const nftId = 1;
    const nullAddress = hre.ethers.constants.AddressZero;

    before(async function () {
        // get addresses from hre.ethers
        [owner, addr1, addr2, ...addrs] = await hre.ethers.getSigners();


        ////////////////////////////////////////
        // Prep Mock
        ////////////////////////////////////////

// This was created so that there would be a simple way to calculate the
// mock contract address and add it to AllContracts.sol
// However, there was no simple way that didn't mess w/ deploy scripts,
// so the current approach is to run this script twice, as it
// will edit AllContracts.sol -- do not save it
//        // Mock deployments
//        console.log("Deploying contracts with the account:", owner.address);
//
//        // Get the nonce of the owner
//        const nonce = await owner.getTransactionCount();
//        console.log("Nonce:", nonce);
//
//        // Calculate the future contract address
//        const futureAddress = ethers.utils.getContractAddress({
//            from: owner.address,
//            nonce: nonce
//        });
//
//        console.log("Future contract address:", futureAddress);


        ////////////////////////////////////////
        // Adjust AllContracts.sol
        ////////////////////////////////////////

        // In order to do mocks, we must adjust AllContracts.sol
        // But in order to know the address, we must already have deployed the contract (when done in this way) -- order matters
        // The easiest way to do this, given the current setup, is to run this once and then hardcode the address in

        // GENIUS_CONTRACT_COLLATERAL_AUCTIONS added because of bug
        const modifications = [
            { contractName: 'GENIUS_CONTRACT_MINERS', address: "0x4A679253410272dd5232B3Ff7cF5dbB88f295319" },
            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1" },
        ];
        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)


        ////////////////////////////////////////
        // Deploying ecosystem contracts
        ////////////////////////////////////////

        myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
//        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        cAuctions = myContracts.v2.collateralAuctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        vault = myContracts.v2.vaultContractV2
        dai = myContracts.v2.daiContract;
        nftContract = myContracts.v2.genftContractV2;
        editionContractV2 = myContracts.v2.editionContractV2;

        ////////////////////////////////////////
        // Prep Mock
        ////////////////////////////////////////

        // deploy mock miners
        miners = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockMiners.sol:MockMiners', {signer: owner});
        miners = await miners.deploy();
        await miners.deployed();
//        console.log(miners.address)

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();
        await genius.connect(addr2).mintFree();

        // advance a day to make colleral viable for auction (must wait a day)
        await advanceBlockchainTime(hre.ethers.provider, 24*3600);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        await dai.transfer(addr2.address, daiBal.div(4));

        amountForMiner = hre.ethers.BigNumber.from("1000000000000"); // daiBal.div(100000000000000); // daiBal.div(1000);

        // prep addr1 to for collateral miner
         // approve vault to transfer dai
        await dai.approve(vault.address, amountForMiner);
        await dai.connect(addr1).approve(vault.address, amountForMiner);

        // needed to manually updated collateral address in AllContracts.sol
        // mint NFT with dev function
        await editionContractV2.connect(addr1).freeMint(addr1.address, nftId, 3);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            BASIC_MINER_FLAGS,                // flags (uint16)
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            nullAddress,     // coAccess address
            0                 // unused2 (uint96)
        );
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
        });

//        it("Localized consts in contract match off-chain", async function () {
//            const LGENI_GENI_DIFF_PRECISION_CONTRACT = await miners.LGENI_GENI_DIFF_PRECISION();
//            const MINER_MAX_LEGACY_CONTRACT = await miners.MINER_MAX_LEGACY();
//
//            expect(LGENI_GENI_DIFF_PRECISION_CONTRACT,
//                "LGENI_GENI_DIFF_PRECISION mismatch").to.be.equal(LGENI_GENI_DIFF_PRECISION);
//            expect(MINER_MAX_LEGACY_PRECISION_CONTRACT,
//                "MINER_MAX_LEGACY_PRECISION mismatch").to.be.equal(MINER_MAX_LEGACY_PRECISION);
//        });

        it("minerAccount mapping exists and is of correct type", async function () {
            const minerAccount = new MinerAccountStorage(...await miners.minerAccount(addr1.address));

            // Define expected types for each attribute
            const expectedTypes = {
                registeredUser: 'string',
                nextMinerKey: 'number',
                oldestMinerKey: 'number',
                minerCount: 'number',
                unused: 'number'
            };

            // Check each attribute's type
            for (const [key, type] of Object.entries(expectedTypes)) {
                expect(minerAccount[key], `${key} should be of type ${type}`).to.be.a(type);
            }
        });

        it("minerCoAccess mapping exists and is of correct type", async function () {
            const minerCoAccess = await miners.minerCoAccess("0x0000000000000000000000000000000000000000", 0);
            expect(minerCoAccess).to.be.a('string'); // Assuming address is returned as a string
        });

        it("minerBeneficiary mapping exists and is of correct type", async function () {
            const minerBeneficiary = await miners.minerBeneficiary("0x0000000000000000000000000000000000000000", 0);
            expect(minerBeneficiary).to.be.a('string'); // Assuming address is returned as a string
        });

        it("minerStorage mapping exists and is of correct type", async function () {
            // Fetch minerStorage data from the contract
            const minerStorageData = await miners.minerStorage(addr1.address, 0);
            const minerStorage = new MinerStorage(...minerStorageData);

            // Define expected types for each attribute
            const expectedTypes = {
                state: 'number',
                genius: hre.ethers.BigNumber,
                promiseDays: 'number',
                share: hre.ethers.BigNumber,
                startDay: 'number',
                eraStart: 'number',
                premiumStart: 'number'
            };

            // Check each attribute's type
            for (const [key, expectedType] of Object.entries(expectedTypes)) {
                if (expectedType === hre.ethers.BigNumber) {
                    expect(hre.ethers.BigNumber.isBigNumber(minerStorage[key]), `${key} should be a BigNumber`).to.be.true;
                } else {
                    expect(typeof minerStorage[key], `${key} should be of type ${expectedType}`).to.equal(expectedType);
                }
            }
        });


        it("minerStorage mapping exists and is of correct type v2", async function () {
            // Fetch minerStorage data from the contract
            const minerStorageData = await miners.minerStorage(addr1.address, 0);

            // Check if the fetched data fits the MinerStorage class definition
            checkDataFitsClass(minerStorageData, MinerStorage);

            // If the data is correct, create an instance of MinerStorage
            const minerStorage = new MinerStorage(...minerStorageData);
        });

        it("g_share mapping exists and is of correct type", async function () {
            const g_share = await miners.g_share();
            checkDataFitsClass(g_share, AdvShareStorage);
        });

        it("g_basicShare mapping exists and is of correct type", async function () {
            const g_basicShare = await miners.g_basicShare();
            checkDataFitsClass(g_basicShare, BasicShareStorage);
        });

        it("shareRate exists and is of type number", async function () {
            const shareRate = await miners.shareRate();
            expect(hre.ethers.BigNumber.isBigNumber(shareRate)).to.be.true;
        });
    }); // end "Basic Tests"

    describe("Gated functions", function () {
        // there may be an easier way to test this
        it("calendarSummarize", async function () {
            const expectedGenius = hre.ethers.BigNumber.from("10000");
            let credit = packedNewGeniusMiner.amount;

            await miners.setPendingSharesMock(2500, 10000);

            const g_share = new AdvShareStorage(...await miners.g_share());
            const g_basicShare = new BasicShareStorage(...await miners.g_basicShare());

            let is_pending = g_share.pending != 0 || g_basicShare.pending != 0;
            expect(is_pending, "must have some pending shares").to.be.equal(true);

            // newGeniusMiners calls calendar.newMiner which calls calendar._summarizeGeniusDay which calls miners.activatePendingShares
// TODO -- the original approach was to call newGeniusMiner, but the result was moving pending to active and creating more pending -- review
//            await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, credit);

            await miners.connect(addr1).calendarSummarizeMock(0);

            const g_share_after = new AdvShareStorage(...await miners.g_share());
            const g_basicShare_after = new BasicShareStorage(...await miners.g_basicShare());

            is_pending = g_share_after.pending != 0 || g_basicShare_after.pending != 0;
            expect(is_pending, "must NOT have pending shares").to.be.equal(false);

            // test pending has been added to amount
            expect(g_share_after.amount, "g_share amount mismatch")
                  .to.be.equal(g_share.amount.add(g_share.pending));
            expect(g_basicShare_after.amount, "g_basicShare amount mismatch")
                  .to.be.equal(g_basicShare.amount.add(g_basicShare.pending));
        });
    }); // end "Gated functions"


    describe("auctionOfferMiner function", function () {
        // Case 1 -- create loop over subset of all possible flags to check if they are reverted correctly
        const flagNames = [
            "noTx",
            "guaranteed",
            "mintNft",
            "beneficiary"
        ];
        const testCases = [];
        const totalCases = 2**flagNames.length;

        for (let i = 0; i < totalCases; i++) {
            const minerFlags = new MinerFlags();
            let expectedToPass = true;

            flagNames.forEach((flag, index) => {
                if (i & (1 << index)) {
                    minerFlags[flag] = true;
                    if (flag === "exodus" || flag === "noTx" || flag === "auction" || flag === "guaranteed") {
                        expectedToPass = false;
                    }
                }
            });

            const flags = minerFlags.encodeFlags();
            testCases.push({ minerFlags, flags, expectedToPass });
        }

        testCases.forEach((testCase, index) => {
            it(`should ${testCase.expectedToPass ? "allow" : "not allow"} miner with flags ${index.toString(2).padStart(6, '0')} to be auctioned`, async function () {
                const newMiner = { ...packedNewGeniusMiner, flags: testCase.flags, beneficiary: addr2.address };

                try {
                    // create new Genius Miner
                    let tx = await miners.connect(addr1).newGeniusMiner(newMiner, addr1.address, newMiner.amount);
                    const txReceipt = await tx.wait();
                    const minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

                    // get details of minerStorage
                    let minerStorage = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);

                    // auction miner
                    if (testCase.expectedToPass) {
                        await auctions.connect(addr1).offerMiner(minerKey);
                    } else {
                        await expect(auctions.connect(addr1).offerMiner(minerKey))
                            .to.be.revertedWith("EInvalidMinerForAuction");
                    }
                } catch (error) {
                    if (testCase.expectedToPass) {
                        console.error(`Flags ${index.toString(2).padStart(6, '0')} should have been allowed`);
                    } else {
                        if (!error.message.includes("EInvalidMinerForAuction")) {
                            console.error(`Flags ${index.toString(2).padStart(6, '0')} should not have been allowed`);
                        }
                    }
                    console.error(`Error: ${error.message}`);
                    throw error;
                }
            });
        }); // end testCases loop

        // this is hard to test without extra functions, so skipping
        it("key > MAX_MINER_KEY reverts with EInvalidMinerKey", async function () {
            this.skip();
            await expect(miners.connect(addr1).auctionOfferMiner(addr1.address, MAX_MINER_KEY.add(1), genius.address))
                .to.be.revertedWith("EMinerNotActive"); // EUnauthorized
        });

        describe("after auctioning basic miner", function () {
            let minerStorageBefore, minerStorageAfter;

            beforeEach(async function () {
                const newMiner = { ...packedNewGeniusMiner, flags: BASIC_MINER_FLAGS, beneficiary: addr2.address };

                // create new Genius Miner
                let tx = await miners.connect(addr1).newGeniusMiner(newMiner, addr1.address, newMiner.amount);
                const txReceipt = await tx.wait();

                const minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

                // get details of minerStorage
                minerStorageBefore = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);

                await auctions.connect(addr1).offerMiner(minerKey);

                minerStorageAfter = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);

            });

            it("auction flags shows in auction", async function () {
                const myState = minerStorageAfter.state;
                const expectedState = minerStorageBefore.state | MINER_STATE_AUCTION;
                expect(minerStorageAfter.state).to.be.equal(expectedState);
            });

            // we can't check firstBid directly, but it gets assigned to the highestBid
            // which we can check
            it("firstBid is correct", async function () {
                const expectedFirstBid = Math.floor(amountForMiner * PHI_CALCULATED**-5)
                auctionStorage = new MinerAuctionStorage(...
                    (await auctions.connect(addr1).auctionStorage(1)));
                const firstBid = auctionStorage.highestBid;
                expect(firstBid).to.be.equal(expectedFirstBid);
            });
        }); // end "after auctioning basic miner"

        describe("after auctioning collateral miner", function () {
            let nftId = 1;
            let minerStorageBefore, minerStorageAfter, dPrice;

            beforeEach(async function () {
                // Adjust miner parameters
                const newMiner = { ...packedNewGeniusMiner, flags: COLLATERAL_MINER_FLAGS, beneficiary: addr2.address, token: dai.address };

                // create miner through vault
                let tx = await vault.connect(addr1).issueGeniusCredit(newMiner);
                const txReceipt = await tx.wait();

//                analyzeAndPrintEvents(myContracts.v2, txReceipt.events)
                const minerEvent = (await getEventsByName(miners, txReceipt, "MinerNew"))[0];
                const minerKey = minerEvent.args.minerKey;

                // get details of minerStorage
                minerStorageBefore = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);

                // get price before offeringMiner
                dPrice = await vault.price(dai.address);

                await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);

                minerStorageAfter = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
            });

            it("auction flags shows in auction", async function () {
                const myState = minerStorageAfter.state;
                const expectedState = minerStorageBefore.state | MINER_STATE_AUCTION;
                expect(minerStorageAfter.state).to.be.equal(expectedState);
            });

            // we can't check firstBid directly, but it gets assigned to the highestBid
            // which we can check
            it("firstBid is correct", async function () {
                const expectedGenius = hre.ethers.BigNumber.from(10).pow(9).mul(amountForMiner).div(dPrice);
// TODO -- division by GENIUS_PRECISION does not match code -- review
                const expectedFirstBid = expectedGenius.mul(dPrice).mul(PHI_NPOW_5).div(PHI_PRECISION).div(GENIUS_PRECISION);

                auctionStorage = new MinerCollateralAuctionStorage(...
                    (await cAuctions.connect(addr1).collateralAuction(1)));
                const firstBid = auctionStorage.highestBid;

                expect(firstBid).to.be.equal(expectedFirstBid);
            });
        }); // end "after auctioning collateral miner"
    }); // end "auctionOfferMiner function"

    describe("auctionCancel function", function () {
        describe("basic miner", function () {
            let minerStorageBefore, minerKey;
            beforeEach(async function () {
                const newMiner = { ...packedNewGeniusMiner, flags: BASIC_MINER_FLAGS, beneficiary: addr2.address };

                let tx = await miners.connect(addr1).newGeniusMiner(newMiner, addr1.address, newMiner.amount);
                const txReceipt = await tx.wait();
                minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;
                minerStorageBefore = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
            });

            it("direct calls revert with EUnauthorized", async function () {
                await expect(miners.connect(addr1).auctionCancel(addr1.address, minerKey))
                    .to.be.revertedWith("EUnauthorized");
            });

            it("removes auction flag", async function () {
                // before auction
                let state = minerStorageBefore.state;
                expect(state & MINER_STATE_AUCTION, "should not have auction flag before auctioning")
                      .to.be.equal(0);

                // during auction
                const auctionIndex = await auctions.auctionStorageLength();
                let tx = await auctions.connect(addr1).offerMiner(minerKey);
                const minerStorageAfterAuction = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                state = minerStorageAfterAuction.state;
                expect(state & MINER_STATE_AUCTION, "should have auction flag while in auction")
                      .to.be.equal(MINER_STATE_AUCTION);

                // after canceling auction
                await auctions.connect(addr1).cancel(auctionIndex, addr1.address, minerKey);
                const minerStorageAfterCancel = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                state = minerStorageAfterCancel.state;
                // returns to original but without auction flags
                expect(state &= ~MINER_STATE_AUCTION, "should not have auction flag after cancel")
                      .to.be.equal(minerStorageBefore.state);
            });
        }); // end "basic miner"

        describe("collateral miner", function () {
            let minerStorageBefore, minerKey;
            beforeEach(async function () {
                // Adjust miner parameters
                const newMiner = { ...packedNewGeniusMiner, flags: COLLATERAL_MINER_FLAGS, beneficiary: addr2.address, token: dai.address };

                // create miner through vault
                let tx = await vault.connect(addr1).issueGeniusCredit(newMiner);
                const txReceipt = await tx.wait();
//                minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;
                // we use this function because MinerNew isn't defined in vault
                const minerEvent = (await getEventsByName(miners, txReceipt, "MinerNew"))[0];
                minerKey = minerEvent.args.minerKey;

                // get details of minerStorage
                minerStorageBefore = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
            });

            it("direct calls revert with EUnauthorized", async function () {
                await expect(miners.connect(addr1).auctionCancel(addr1.address, minerKey))
                    .to.be.revertedWith("EUnauthorized");
            });

            it("removes auction flag", async function () {
                // before auction
                let state = minerStorageBefore.state;
                expect(state & MINER_STATE_AUCTION, "should not have auction flag before auctioning")
                      .to.be.equal(0);

                // during auction
                const auctionIndex = await cAuctions.auctionStorageLength();
// TODO --     Error: VM Exception while processing transaction: reverted with custom error 'EUnauthorized()'
// not gated correctly to burn token
                let tx = await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);
                const minerStorageAfterAuction = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                state = minerStorageAfterAuction.state;
                expect(state & MINER_STATE_AUCTION, "should have auction flag while in auction")
                      .to.be.equal(MINER_STATE_AUCTION);

                // after canceling auction
                await cAuctions.connect(addr1).cancel(auctionIndex, addr1.address, minerKey);
                const minerStorageAfterCancel = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                state = minerStorageAfterCancel.state;
                expect(state & MINER_STATE_AUCTION, "should not have auction flag after cancel")
                      .to.be.equal(0);
            });
        }); // end "collateral miner"
    }); // end "auctionCancel function"

// TODO -- collateralAuction address in AllContracts.sol not updating, thus causing tests to fail
// TODO -- shares flags are all false/wrong. This was a bug fixed somewhere.
    describe("auctionMiningTransfer function", function () {
        flagSets.forEach(flagSet => {
            describe(`${flagSet.type} miner with ${flagSet.name}`, function () {
                let minerStorageBefore, minerKey, auctionIndex, minerAccountSenderBefore,
                    minerAccountReceiverBefore, minerCreditSenderBefore, minerCreditReceiverBefore,
                    expectedState, minerReservedStorageSenderBefore, sharesFlags, treasuryAddress,
                    expectedSharesDataNumber;
                let ruAccess = false;
                let myMinerShareData;

                beforeEach(async function () {
                    treasuryAddress = addrs[0].address;

                    // create basic miner
                    if(flagSet.type == "basic"){
                        const newMiner = { ...packedNewGeniusMiner, flags: flagSet.flags,
                              beneficiary: addr2.address, token: genius.address };
                        let tx = await miners.connect(addr1).newGeniusMiner(newMiner, addr1.address, newMiner.amount);
                        const txReceipt = await tx.wait();
                        minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

                        // offer miner for auction
                        auctionIndex = await auctions.auctionStorageLength();
                        tx = await auctions.connect(addr1).offerMiner(minerKey);

                        // first bid
                        const auctionStorage = new MinerAuctionStorage(
                                                    ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                        highestBid = auctionStorage.highestBid;
                        await auctions.connect(addr2).firstBid(auctionIndex, highestBid);

                    }
                    else if(flagSet.type == "collateral"){
                        const newMiner = { ...packedNewGeniusMiner, flags: flagSet.flags,
                              beneficiary: addr2.address, token: dai.address };
                        // create miner through vault
                        let tx = await vault.connect(addr1).issueGeniusCredit(newMiner);
                        const txReceipt = await tx.wait();
                        const minerEvent = (await getEventsByName(miners, txReceipt, "MinerNew"))[0];
                        minerKey = minerEvent.args.minerKey;

                        // offerMiner
                        auctionIndex = await cAuctions.auctionStorageLength();
                        tx = await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);

                        // first bid
                        const auctionStorage = new MinerCollateralAuctionStorage(... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
                        await dai.connect(addr2).approve(cAuctions.address, auctionStorage.highestBid);
// TODO -- this may be failing because of incorrect highestBid amount set by contract ( Error: "ERC20: transfer amount exceeds balance")
                        await cAuctions.connect(addr2).firstBid(auctionIndex, auctionStorage.highestBid);
                    }

                    // expected state after
                    minerStorageBefore = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                    expectedState = minerStorageBefore.state
                        & ~(MINER_STATE_AUCTION |
                            MINER_STATE_RUACCESS);

                    // wait a week
                    await advanceBlockchainTime(hre.ethers.provider, 7*24*3600);

                    minerAccountSenderBefore = new MinerAccountStorage(
                        ...await miners.minerAccount(addr1.address));
                    minerAccountReceiverBefore = new MinerAccountStorage(
                        ...await miners.minerAccount(addr2.address));

                    minerCreditSenderBefore = new MinerCredit(
                        ...await vault.minerCredit(addr1.address, 0));
                    minerCreditReceiverBefore = new MinerCredit(
                        ...await vault.minerCredit(addr2.address, 0));

                    minerReservedStorageSenderBefore = new MinerReservedStorage(
                        ...await miners.getReservedStorageMock(addr1.address, minerKey));

                    // calculate expectedSharesDataNumber
                    myMinerShareData = new MinerShareData(minerStorageBefore.share);
                    sharesFlags = myMinerShareData.getShareFlags();
                    const expectedMinerShareData = new MinerShareData(minerStorageBefore.share);

                    expectedMinerShareData.coAccess = false;
                    expectedMinerShareData.beneficiary = false;
                    expectedSharesDataNumber = expectedMinerShareData.getShareFlags();

                    if(flagSet.type == "basic"){
                        tx = await auctions.connect(addr2).transfer(
                            auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);
                    }
                    else if(flagSet.type == "collateral"){
// TODO -- review parameters, lack of treasuryAddress
                        tx = await cAuctions.connect(addr2).transfer(
                            auctionIndex, ruAccess, addr1.address, addr2.address, 0);
                    }


// TODO -- it would be good if we did something to set minerCreditReceiverBefore etc to have a value
// as they are currently all null, which does not make for good testing
                }); // end "beforeEach"

                // Common results
                it("direct calls revert with EUnauthorized", async function () {
                    await expect(miners.connect(addr1).auctionMiningTransfer(addr1.address, minerKey, addr2.address))
                        .to.be.revertedWith("EUnauthorized");
                    await expect(miners.connect(addr2).auctionMiningTransfer(addr1.address, minerKey, addr2.address))
                        .to.be.revertedWith("EUnauthorized");
                });

                it("nextMinerKey of receiver increases", async function () {
                    let minerAccountReceiverAfter = new MinerAccountStorage(
                        ...await miners.minerAccount(addr2.address));

                    await expect(minerAccountReceiverAfter.nextMinerKey).to.be.equal(
                        minerAccountReceiverBefore.nextMinerKey + 1);
                });

                it("minerCount of receiver increases", async function () {
                    minerAccountReceiverAfter = new MinerAccountStorage(
                        ...await miners.minerAccount(addr2.address));

                    await expect(minerAccountReceiverAfter.minerCount).to.be.equal(
                        minerAccountReceiverBefore.minerCount + 1);
                });

                it("minerCount of sender decreases", async function () {
                    minerAccountSenderAfter = new MinerAccountStorage(
                        ...await miners.minerAccount(addr1.address));

                    await expect(minerAccountSenderAfter.minerCount).to.be.equal(
                        minerAccountSenderBefore.minerCount - 1);
                });

// TODO -- this looks like a bug in bitwise operations, giving ruAccess (32) to new miner
// ^= is not what should be done ---> &= ~FLAG
                // These flags are forced off
                it("MINER_STATE_RUACCESS flag is removed on receiver storage", async function () {
                    const minerStorageAfter = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr2.address, 0, 1))[0]);
                    state = minerStorageAfter.state;
                    expect(state & MINER_STATE_RUACCESS)
                          .to.be.equal(0);
                });

                it("MINER_STATE_AUCTION flag is removed", async function () {
                    const minerStorageAfter = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr2.address, 0, 1))[0]);
                    state = minerStorageAfter.state;
                    expect(state & MINER_STATE_AUCTION)
                          .to.be.equal(0);
                });

// TODO -- this looks like a bug in bitwise operations, giving ruAccess (32) to new miner
// ^= is not what should be done ---> &= ~FLAG
                it("minerStorage copied to receiver", async function () {
                    const minerStorageReceiver = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr2.address, 0, 1))[0]);

                    const expectedMinerStorageReceiver = {
                      ...minerStorageReceiver,
                      state: expectedState
                    };

                    expect(minerStorageReceiver)
                          .to.deep.equal(expectedMinerStorageReceiver);
                });

                it("minerStorage of sender to be deleted", async function () {
                    const minerStorageAfter = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                    const minerStorageEmpty = new MinerStorage();

                    expect(minerStorageAfter)
                          .to.deep.equal(minerStorageEmpty);
                });
                // End common results

// TODO -- review that the minimal has been tested sufficiently
                // split tests based on flags
                if(flagSet.name == "minimalFlagsSet"){
// TODO -- decide how to evaluate these (when flags not set):
// MINER_STATE_RESERVED -> should we assert that the reservedStorage doesn't exist?
// MINER_SHARE_CREDIT -> what happens with miner credit?
// MINER_SHARE_BENEFICIARY -> assert minerBeneficiary does not exist?
// MINER_SHARE_COACCESS -> assert minerCoAccess does not exist?

                    it("initial coAccess shares flags set correctly", async function () {
                        await expect(myMinerShareData.coAccess).to.equal(true);
                    });

                    it("initial beneficiary shares flags set correctly", async function () {
                        await expect(myMinerShareData.beneficiary).to.equal(true);
                    });

                    it("_reservedStorage is null", async function () {
                        // This data is not accessible publicly, so skipping as I do not know how to test
                        const minerReservedStorage = new MinerReservedStorage(
                            ...await miners.getReservedStorageMock(addr1.address, minerKey));
                        const nullReservedStorage = new MinerReservedStorage();

                        await expect(minerReservedStorage).to.deep.equal(nullReservedStorage);
                    });

                    it("MINER_SHARE_CREDIT off, minerCredit remains with sender", async function () {
                            minerCreditReceiverAfter = new MinerCredit(
                                ...await vault.minerCredit(addr2.address, 0));
                            minerCreditSenderAfter = new MinerCredit(
                                ...await vault.minerCredit(addr1.address, 0));

                            await expect(minerCreditReceiverAfter, "minerCreditReceiver should remain the same")
                                 .to.deep.equal(minerCreditReceiverBefore);
                            await expect(minerCreditSenderAfter, "minerCreditSender should remain the same")
                                 .to.deep.equal(minerCreditSenderBefore);
                    });

                    it("minerBeneficiary is null", async function () {
                        const beneficiary = await miners.minerBeneficiary(addr1.address, minerKey);
                        expect(beneficiary)
                              .to.be.equal(nullAddress);
                    });

                    it("minerCoAccess is null", async function () {
                        const coAccess = await miners.minerCoAccess(addr1.address, minerKey);
                        expect(coAccess)
                              .to.be.equal(nullAddress);
                    });
                } else if(flagSet.name == "maximalFlagsSet"){
                    it("_reservedStorage deleted, copied when MINER_STATE_RESERVED flag is set", async function () {
                        // This data is not accessible publicly, so skipping as I do not know how to test

                        const minerReservedStorageReceiverAfter = new MinerReservedStorage(
                            ...await miners.getReservedStorageMock(addr2.address, 0));

                        await expect(minerReservedStorageReceiverAfter).to.deep.equal(minerReservedStorageSenderBefore);
                    });

                    // MINER_SHARE_CREDIT
                    describe("_v2vault.minerTransferCredit performs correctly", function () {
                        it("minerCredit sender copied onto receiver", async function () {
                            minerCreditReceiverAfter = new MinerCredit(
                                ...await vault.minerCredit(addr2.address, 0));

                            await expect(minerCreditReceiverAfter.collateral, "collateral mismatch")
                                 .to.be.equal(minerCreditSenderBefore.collateral);
                            await expect(minerCreditReceiverAfter.creditIssueRate, "creditIssueRate mismatch")
                                 .to.be.equal(minerCreditSenderBefore.creditIssueRate);
                        });

                        it("_minerCredit of sender deleted", async function () {
                            minerCreditSenderAfter = new MinerCredit(
                                ...await vault.minerCredit(addr1.address, 0));

                            await expect(minerCreditSenderAfter.collateral, "collateral mismatch")
                                 .to.be.equal(nullAddress);
                            await expect(minerCreditSenderAfter.creditIssueRate, "creditIssueRate mismatch")
                                 .to.be.equal(0);
                        });
                    }); // end "minerTransferCredit performs correctly"

                    // MINER_SHARE_BENEFICIARY
                    describe("MINER_SHARE_BENEFICIARY flag on", function () {
                        it("MINER_SHARE_BENEFICIARY flag is removed on receiver", async function () {
                            const minerStorageAfter = new MinerStorage(...
                                (await miners.connect(addr1).getMiners(addr2.address, 0, 1))[0]);
                            state = minerStorageAfter.state;
                            expect(state & MINER_SHARE_LOG_BENEFICIARY)
                                  .to.be.equal(0);
                        });

// TODO -- assert that minerBeneficiary exists first before the transfer
// TODO --   MINER_SHARE_BENEFICIARY is not being set before this point -- review why
                        it("minerBeneficiary deleted", async function () {
                            const beneficiary = await miners.minerBeneficiary(addr1.address, minerKey);
                            expect(beneficiary)
                                  .to.be.equal(nullAddress);
                        });
                    }); // end "MINER_SHARE_BENEFICIARY flag on"

                    // MINER_SHARE_COACCESS
                    describe("MINER_SHARE_COACCESS flag on", function () {
                        it("MINER_SHARE_COACCESS flag is removed", async function () {
                            const minerStorageAfter = new MinerStorage(...
                                (await miners.connect(addr1).getMiners(addr2.address, 0, 1))[0]);
                            state = minerStorageAfter.state;
                            expect(state & MINER_SHARE_LOG_COACCESS)
                                  .to.be.equal(0);
                        });

    // TODO -- assert that minerCoAccess exists first before the transfer
                        it("minerCoAccess deleted", async function () {
                            const coAccess = await miners.minerCoAccess(addr1.address, minerKey);
                            expect(coAccess)
                                  .to.be.equal(nullAddress);
                        });
                    }); // end "MINER_SHARE_COACCESS flag on"

                } // end maximal flags
            }); // end "basic miner"
        }); // end loop over flagSets
    }); // end "auctionMiningTransfer function"


// TODO -- add test after function is implemented
    describe("exodusAddMiner function", function () {
        beforeEach(async function () {
        });
        it("regular test", async function () {
            this.skip();
            await expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "exodusAddMiner function"

// TODO -- skipping for now
    describe("exodusBatchAddMiners function", function () {
        beforeEach(async function () {
        });
        it("regular test", async function () {
            this.skip();
            await expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "exodusBatchAddMiners function"

// TODO -- this function is not implemented in Gift.sol, where it is gated. Determine if it should be removed
    describe("delegateBurnGenft function", function () {
        beforeEach(async function () {
        });
        it("regular test", async function () {
            this.skip();
            await expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "exodusBatchAddMiners function"

// TODO -- _setShareRate only used once and can be pulled into _increaseShareRate (Miners.sol)
    describe("increaseShareRate function", function () {
        let initialShareRate;
        const cases = [
            hre.ethers.BigNumber.from(0),
            hre.ethers.BigNumber.from(500),
            hre.ethers.BigNumber.from(2).pow(32),
            hre.ethers.BigNumber.from(2).pow(64).sub(1),
        ];
        const MAX_SHARE_RATE = hre.ethers.BigNumber.from(2).pow(64).sub(1);

        beforeEach(async function () {
            initialShareRate = await miners.shareRate();
        });

        cases.forEach((increase) => {
            it(`share rate should increase by ${increase} up to ${MAX_SHARE_RATE}`, async function () {
                await miners.calendarSummarizeMock(increase);
                const finalShareRate = await miners.shareRate();

                const expectedShareRate = initialShareRate.add(increase).gt(MAX_SHARE_RATE)
                    ? MAX_SHARE_RATE
                    : initialShareRate.add(increase);

                expect(finalShareRate).to.equal(expectedShareRate);
            });
        });

            it("adding the max value multiple times still results in the max value", async function () {
                await miners.calendarSummarizeMock(MAX_SHARE_RATE);
                await miners.calendarSummarizeMock(MAX_SHARE_RATE);
                await miners.calendarSummarizeMock(MAX_SHARE_RATE);
                const finalShareRate = await miners.shareRate();

                const expectedShareRate = MAX_SHARE_RATE;

                expect(finalShareRate).to.equal(expectedShareRate);
            });
    }); // end "increaseShareRate function"


    describe("registerUserAccount function", function () {
        let minerAccountBefore;
        beforeEach(async function () {
            minerAccountBefore = new MinerAccountStorage(...await miners.minerAccount(addr1.address));
        });

        it("minerAccount starts as null", async function () {
            expect(minerAccountBefore.registeredUser).to.equal(nullAddress);
        });

        it("can update minerAccount when cached is null", async function () {
            await miners.connect(addr1).registerUserAccount(addr2.address);
            const minerAccountAfter = new MinerAccountStorage(...await miners.minerAccount(addr1.address));

            expect(minerAccountAfter.registeredUser).to.equal(addr2.address);
        });

        it("can not update minerAccount twice", async function () {
            await miners.connect(addr1).registerUserAccount(addr2.address);
            await miners.connect(addr1).registerUserAccount(addr1.address);
            const minerAccountAfter = new MinerAccountStorage(...await miners.minerAccount(addr1.address));

            expect(minerAccountAfter.registeredUser).to.equal(addr2.address);
        });

        it("can not update non-null minerAccount to null", async function () {
            await miners.connect(addr1).registerUserAccount(addr2.address);
            await miners.connect(addr1).registerUserAccount(nullAddress);
            const minerAccountAfter = new MinerAccountStorage(...await miners.minerAccount(addr1.address));

            expect(minerAccountAfter.registeredUser).to.equal(addr2.address);
        });

    }); // end "registerUserAccount function"

// TODO -- do this later on "situational tests"
    describe("newGeniusMiner function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"

// TODO -- this function hasn't been created
    describe("delegateNewGeniusMiner function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"

// TODO -- do this later on "situational tests"
    describe("extendMinerPromise function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"

// TODO -- do this later on "situational tests"
    describe("cancelMiner function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"

// TODO -- do this later on "situational tests"
    describe("upgradeToAdvanced function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"

    describe("setNonTransferable function", function () {
        flagSets.forEach(flagSet => {
            describe(`${flagSet.type} miner with ${flagSet.name}`, function () {
                let minerStorageBefore, minerKey, treasuryAddress;
                const myMinerFlags = new MinerFlags(flagSet.flags);

                beforeEach(async function () {
                    treasuryAddress = addrs[0].address;

                    // create basic miner
                    if(flagSet.type == "basic"){
                        const newMiner = { ...packedNewGeniusMiner, flags: flagSet.flags,
                              beneficiary: addr2.address, token: genius.address };
                        let tx = await miners.connect(addr1).newGeniusMiner(newMiner, addr1.address, newMiner.amount);
                        const txReceipt = await tx.wait();
                        minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;
                    }
                    else if(flagSet.type == "collateral"){
                        const newMiner = { ...packedNewGeniusMiner, flags: flagSet.flags,
                              beneficiary: addr2.address, token: dai.address };
                        // create miner through vault
                        let tx = await vault.connect(addr1).issueGeniusCredit(newMiner);
                        const txReceipt = await tx.wait();
                        const minerEvent = (await getEventsByName(miners, txReceipt, "MinerNew"))[0];
                        minerKey = minerEvent.args.minerKey;
                    }

                    // expected state after
                    minerStorageBefore = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                }); // end "beforeEach"

                it("should revert with EOwnerExclusiveRequired when coAccess or ruAccess is set", async function () {
                    if (myMinerFlags.coAccess || myMinerFlags.ruAccess) {
                        await expect(miners.connect(addr1).setNonTransferable(minerKey, nftId))
                            .to.be.revertedWith("EOwnerExclusiveRequired");
                    }
                });

                it("should emit MinerNonTransferable event with correct parameters", async function () {
                    if (myMinerFlags.coAccess || myMinerFlags.ruAccess) {
                        return;
                    }
                    await expect(miners.connect(addr1).setNonTransferable(minerKey, nftId))
                        .to.emit(miners, 'MinerNonTransferable')
                        .withArgs(addr1.address, minerKey);
                });

                it("miners in auction revert with EAuctionNotAllowed", async function () {
                    await miners.setMinerStateFlagsMock(addr1.address, minerKey, [MinerFlagsEnums.State.AUCTION], [true]);

                    await expect(miners.connect(addr1).setNonTransferable(minerKey, nftId))
                        .to.be.revertedWith("EAuctionNotAllowed");
                });

                it("should set NOTX flag", async function () {
                    // we ignore when we have these flags as they revert
                    if (myMinerFlags.coAccess || myMinerFlags.ruAccess) {
                        return;
                    }

                    await miners.connect(addr1).setNonTransferable(minerKey, nftId);

                    const minerStorageAfter = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                    expect(minerStorageAfter.state & MINER_STATE_NOTX).to.equal(MINER_STATE_NOTX);
                });
            }); // end miner type test
        }); // end forEach loop over over flagSets

        it("non-existent miner reverts with EMinerNotActive", async function () {
            await expect(miners.connect(addr1).setNonTransferable(999, nftId))
                .to.be.revertedWith("EMinerNotActive"); // EUnauthorized
        });

    }); // end "setNonTransferable function"

    describe("setGuaranteed function", function () {
        flagSets.forEach(flagSet => {
            describe(`${flagSet.type} miner with ${flagSet.name}`, function () {
                let minerStorageBefore, minerKey, treasuryAddress;
                const myMinerFlags = new MinerFlags(flagSet.flags);

                beforeEach(async function () {
                    treasuryAddress = addrs[0].address;

                    // create basic miner
                    if(flagSet.type == "basic"){
                        const newMiner = { ...packedNewGeniusMiner, flags: flagSet.flags,
                              beneficiary: addr2.address, token: genius.address };
                        let tx = await miners.connect(addr1).newGeniusMiner(newMiner, addr1.address, newMiner.amount);
                        const txReceipt = await tx.wait();
                        minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;
                    }
                    else if(flagSet.type == "collateral"){
                        const newMiner = { ...packedNewGeniusMiner, flags: flagSet.flags,
                              beneficiary: addr2.address, token: dai.address };
                        // create miner through vault
                        let tx = await vault.connect(addr1).issueGeniusCredit(newMiner);
                        const txReceipt = await tx.wait();
                        const minerEvent = (await getEventsByName(miners, txReceipt, "MinerNew"))[0];
                        minerKey = minerEvent.args.minerKey;
                    }

                    // expected state after
                    minerStorageBefore = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                }); // end "beforeEach"

                it("should revert with EOwnerExclusiveRequired when coAccess or ruAccess is set", async function () {
                    if (myMinerFlags.coAccess || myMinerFlags.ruAccess) {
                        await expect(miners.connect(addr1).setGuaranteed(minerKey, nftId))
                            .to.be.revertedWith("EOwnerExclusiveRequired");
                    }
                });

                it("should emit MiningNowGuaranteed event with correct parameters", async function () {
                    if (myMinerFlags.coAccess || myMinerFlags.ruAccess) {
                        return;
                    }
                    await expect(miners.connect(addr1).setGuaranteed(minerKey, nftId))
                        .to.emit(miners, 'MiningNowGuaranteed')
                        .withArgs(addr1.address, minerKey);
                });

                it("miners in auction revert with EAuctionNotAllowed", async function () {
                    await miners.setMinerStateFlagsMock(addr1.address, minerKey, [MinerFlagsEnums.State.AUCTION], [true]);

                    await expect(miners.connect(addr1).setGuaranteed(minerKey, nftId))
                        .to.be.revertedWith("EAuctionNotAllowed");
                });

                it("should set MINER_STATE_GUARANTEED flag", async function () {
                    // we ignore when we have these flags as they revert
                    if (myMinerFlags.coAccess || myMinerFlags.ruAccess) {
                        return;
                    }

                    await miners.connect(addr1).setGuaranteed(minerKey, nftId);

                    const minerStorageAfter = new MinerStorage(...
                        (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
                    expect(minerStorageAfter.state & MINER_STATE_GUARANTEED).to.equal(MINER_STATE_GUARANTEED);
                });
            }); // end miner type test
        }); // end forEach loop over over flagSets

        it("non-existent miner reverts with EMinerNotActive", async function () {
            await expect(miners.connect(addr1).setGuaranteed(999, nftId))
                .to.be.revertedWith("EMinerNotActive"); // EUnauthorized
        });

    }); // end "setGuaranteed function"

// TODO -- do this later on "situational tests"
    describe("endMinerData function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"

// TODO -- do this later on "situational tests"
    describe("releaseSharesData function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"

// TODO -- do this later on "situational tests"
    describe("forceShutdownData function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"


// TODO -- do this later on "situational tests"
    describe("eraData function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"

// TODO -- do this later on "situational tests"
    describe("endMiningData function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"

// TODO -- do this later on "situational tests"
    describe("minerEndResults function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "newGeniusMiner function"



    describe("getMiners function", function () {
        const NUM_TESTS = 5;
        const minerStorageResults = [];
        before(async function () {
            for(let i = 0; i < NUM_TESTS; i++){
                const newMiner = { ...packedNewGeniusMiner, amount: packedNewGeniusMiner.amount.add(i),
                      beneficiary: addr2.address};
                let tx = await miners.connect(addr1).newGeniusMiner(newMiner, addr1.address, newMiner.amount);
                const txReceipt = await tx.wait();
                minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

                let minerStorage = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);

                minerStorageResults.push(minerStorage);
            }
        }); // end "before"

        for(let i = 1; i<NUM_TESTS; i++){
            it(`test set of ${i}`, async function () {
                const SAMPLES = i;
                const myMiners = await miners.connect(addr1).getMiners(addr1.address, 0, SAMPLES);
                for(let j = 0; i<SAMPLES; j++){
                    console.log({j})
                    let myMiner = new MinerStorage(... myMiners[j]);
                    expect(myMiner, `$index {j} mismatch`).to.deep.equal(minerStorageResults[j]);
                }
            });
        }

// TODO -- this causes a panic code 50 -- confirm desired behavior
        it("length of 0 reverts with ???", async function () {
            await expect(miners.connect(addr1).getMiners(addr1.address, 0, 0))
                .to.be.revertedWith("???");
        });

// TODO -- this does not revert -- confirm desired behavior
        it("invalid index reverts with ???", async function () {
            await expect(miners.connect(addr1).getMiners(addr1.address, 999, 2))
                .to.be.revertedWith("???");
        });
    }); // end "getMiners function"

// TODO -- do this later on "situational tests"
    describe("proofOfExodus function", function () {
        beforeEach(async function () {
        });

        it("test1", async function () {
            this.skip()
            expect(0, "not implemented").to.equal(1);
        });
    }); // end "proofOfExodus function"


//  This function was removed from Miners.sol
//// TODO -- increaseRevenue() in Calendar.sol needs gate adjustment (add miners)
//// TODO -- "ERC1618TransferNotAllowed" reversion while trying to proofOfBenevolence
//// unclear intention, but seems buggy. skipping until reviewed.
//// TODO -- rereview scope of tests after above errors are fixed
//    describe("proofOfBenevolence function", function () {
//        let geniusToSend, txReceipt;
//        beforeEach(async function () {
//            const myBal = await genius.balanceOf(addr1.address);
//            geniusToSend = myBal.div(100);
//
//            let tx = await miners.connect(addr1).proofOfBenevolence(geniusToSend,
//                nullAddress, 0, true);
//            txReceipt = await tx.wait();
//        });
//
//        it("if mintNft flag is on, nft is minted", async function () {
//            analyzeAndPrintEvents(myContracts.v2, txReceipt.events)
//
//            expect(0, "not implemented").to.equal(1);
//        });
//
//        it("if mintNft flag is off, nft is not minted", async function () {
//            expect(0, "not implemented").to.equal(1);
//        });
//
//        it("calendar revenue increases by ???", async function () {
//            expect(0, "not implemented").to.equal(1);
//        });
//
//        it("x genius is burned", async function () {
//            expect(0, "not implemented").to.equal(1);
//        });
//
//        it("y genius is transferred to treasury", async function () {
//            expect(0, "not implemented").to.equal(1);
//        });
//
//        it("ProofOfBenevolence emitted with correct values", async function () {
//            // Check if the event was emitted
//            const event = txReceipt.events.find(event => event.event === 'ProofOfBenevolence');
//            expect(event, "ProofOfBenevolence event was not emitted").to.not.be.undefined;
//
//            // Check if the owner is correct
//            const eventOwner = event.args[0];
//            expect(eventOwner, "ProofOfBenevolence event owner is incorrect").to.equal(addr1.address);
//
//            // Check if the tokenAmount is correct
//            const eventTokenAmount = event.args[1];
//            expect(eventTokenAmount.toString(), "ProofOfBenevolence event tokenAmount is incorrect").to.equal(geniusToSend.toString());
//        });
//
//// TODO -- callBack not implemented
//        it("callBack works correctly", async function () {
//            this.skip();
//            expect(0, "not implemented").to.equal(1);
//        });
//    }); // end "proofOfBenevolence function"


    describe("accountUserReplace function", function () {
        beforeEach(async function () {
        });

        it("reverts w/ ENullAddress if accountUser is null", async function () {
            await expect(miners.connect(addr1).accountUserReplace(addr1.address, nullAddress))
                .to.be.revertedWith("ENullAddress");
        });

        it("reverts w/ EUnauthorized if accountOwner == accountUser", async function () {
            await expect(miners.connect(addr1).accountUserReplace(addr1.address, addr1.address))
                .to.be.revertedWith("EUnauthorized");
        });

        it("reverts w/ EUnauthorized if registeredUser is not msg.sender", async function () {
            await miners.connect(addr1).registerUserAccount(addr1.address);

            // confirm registered user is addr1
            let minerAccount = new MinerAccountStorage(...await miners.minerAccount(addr1.address));
            console.log({minerAccount})
            await expect(minerAccount.registeredUser, "addr1 should be registered user")
                 .to.be.equal(addr1.address);

            await expect(miners.connect(addr1).accountUserReplace(addr2.address, addrs[0].address))
                .to.be.revertedWith("EUnauthorized");
        });

        it("registeredUser gets updated", async function () {
            // register addr1
            await miners.connect(addr1).registerUserAccount(addr1.address);

            // confirm registered user is addr1
            let minerAccount = new MinerAccountStorage(...await miners.minerAccount(addr1.address));
            await expect(minerAccount.registeredUser, "addr1 should be registered user")
                 .to.be.equal(addr1.address);

            // register addr2 for addr1 account
            await miners.connect(addr1).accountUserReplace(addr1.address, addr2.address);
            minerAccount = new MinerAccountStorage(...await miners.minerAccount(addr1.address));

            // confirm registered user is addr2
            await expect(minerAccount.registeredUser, "addr2 should be registered user")
                 .to.be.equal(addr2.address);
        });

        it("AccountUserReplaced emitted with correct values", async function () {
            // register addr1
            await miners.connect(addr1).registerUserAccount(addr1.address);

            // Check if the event was emitted
            const tx = await miners.connect(addr1).accountUserReplace(addr1.address, addr2.address);
            const txReceipt = await tx.wait();
            const event = txReceipt.events.find(event => event.event === 'AccountUserReplaced');

            expect(event, "AccountUserReplaced event was not emitted").to.not.be.undefined;

            const {account, newRegisteredUser} = event.args;

            expect(account, "account mismatch").to.equal(addr1.address);
            expect(newRegisteredUser, " newRegisteredUser mismatch").to.equal(addr2.address);
        });


    }); // end "accountUserReplace function"

    describe("shareSummary function", function () {
        const newGShare = {
            amount: hre.ethers.BigNumber.from("2"),
            pending: hre.ethers.BigNumber.from("3"),
            rate: hre.ethers.BigNumber.from("5")
        };

        const newGBasicShare = {
            amount: hre.ethers.BigNumber.from("8"),
            pending: hre.ethers.BigNumber.from("13"),
            mining: hre.ethers.BigNumber.from("21")
        };

        beforeEach(async function () {
            await miners.updateShares(newGShare, newGBasicShare);
        });

        it("should return correct share summary", async function () {
            const shares = await miners.shareSummary();

            // Check advanced shares
            expect(shares.advanced, "Advanced share amount is incorrect").to.equal(newGShare.amount);
            expect(shares.advancedPending, "Advanced pending share amount is incorrect").to.equal(newGShare.pending);

            // Check basic shares
            expect(shares.basic, "Basic share amount is incorrect").to.equal(newGBasicShare.amount);
            expect(shares.basicPending, "Basic pending share amount is incorrect").to.equal(newGBasicShare.pending);
            expect(shares.basicMining, "Basic mining share amount is incorrect").to.equal(newGBasicShare.mining);
        });

    }); // end "shareSummary function"

// TODO registerUserAccount vs accountUserRegistration appear to have the same functionality
// accountUserRegistration has more events and errors.
    describe("accountUserRegistration function", function () {
        beforeEach(async function () {
        });

        it("null accountUser reverted ENullAddress ", async function () {
            await expect(miners.connect(addr1).accountUserRegistration(nullAddress))
                .to.be.revertedWith("ENullAddress");
        });

        it("calling accountUserRegistration after registration reverts with EUnauthorized", async function () {
            const tx = await miners.connect(addr1).accountUserRegistration(addr2.address);

            await expect(miners.connect(addr1).accountUserRegistration(addr2.address))
                .to.be.revertedWith("EUnauthorized");
        });

        it("AccountUserRegistration emitted with correct values", async function () {
            // Check if the event was emitted
            const tx = await miners.connect(addr1).accountUserRegistration(addr2.address);
            const txReceipt = await tx.wait();
            const event = txReceipt.events.find(event => event.event === 'AccountUserRegistration');

            expect(event, "AccountUserRegistration event was not emitted").to.not.be.undefined;

            const {account, registeredUser} = event.args;

            expect(account, "account mismatch").to.equal(addr1.address);
            expect(registeredUser, " registeredUser mismatch").to.equal(addr2.address);
        });

        it("minerAccount updated successfully", async function () {
            const tx = await miners.connect(addr1).accountUserRegistration(addr2.address);
            const minerAccountAfter = new MinerAccountStorage(...await miners.minerAccount(addr1.address));

            expect(minerAccountAfter.registeredUser).to.equal(addr2.address);
        });
    }); // end "accountUserRegistration function"

// TODO -- review and determine which to test directly and on which phase, unit vs situational
// INTERNAL FUNCTIONS ACCESSED DIRECTLY THROUGH MOCK
// 21 functions

//_coAccess
//_setupAccountAccess
//_burnGenft
//_deleteMiner
//_cacheBasicShare
//_saveBasicShare
//_cacheAdvShare
//_saveAdvShare
//_newGeniusMiner
//_exodusMinerBonus
//_cacheMinerAccount
//_saveMinerAccount
//_cacheMiner
//_saveMiner
//_saveMinerCache
//_packState
//_packShare
//_unpackShareFlags
//_unpackShareAmount
//_proofOfBenevolence
//_setShareRate


// TEMPLATE
    describe("TEMPLATE function", function () {
        describe("INNER_TEMPLATE", function () {
            let minerStorageBefore, minerKey;
            beforeEach(async function () {
                const newMiner = { ...packedNewGeniusMiner, flags: BASIC_MINER_FLAGS, beneficiary: addr2.address };

                let tx = await miners.connect(addr1).newGeniusMiner(newMiner, addr1.address, newMiner.amount);
                const txReceipt = await tx.wait();
                minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;
                minerStorageBefore = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);
            });

            it("revert test", async function () {
                this.skip();
                await expect(miners.connect(addr1).auctionCancel(addr1.address, minerKey), "not implemented")
                    .to.be.revertedWith("EUnauthorized");
            });

            it("regular test", async function () {
                this.skip();
                await expect(0, "not implemented").to.be.equal(1);
            });
        }); // end "inner"
    }); // end "outer"
}); // end "Miners Contract"



