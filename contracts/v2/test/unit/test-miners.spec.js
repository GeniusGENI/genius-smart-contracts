// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedNewGeniusMiner, AdvShareStorage, BasicShareStorage, MinerAccountStorage, MinerFlags,
        MinerStorage} = require('../../utils/structures.js');
const { expect } = require("chai");
const { advanceBlockchainTime } = require('../../utils/index.js');
const { COLLATERAL_MINER_FLAGS, BASIC_MINER_FLAGS } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
require('dotenv').config();

//const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;
//const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);


describe("Miners Contract", function () {
    let Gift, Miners, Genius;
    let myContracts, gift, miners, genius, calendar, cAuctions, vault, dai, nftContract, rewardsContract;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner, editionContractV2;

    const nullAddress = hre.ethers.constants.AddressZero;

    before(async function () {
        // get addresses from hre.ethers
        [owner, addr1, addr2, ...addrs] = await hre.ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
//        cAuctions = myContracts.v2.collateralAuctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
//        vault = myContracts.v2.vaultContractV2
        dai = myContracts.v2.daiContract;
//        nftContract = myContracts.v2.genftContractV2;
//        editionContractV2 = myContracts.v2.editionContractV2;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        // advance a day to make colleral viable for auction (must wait a day)
        await advanceBlockchainTime(hre.ethers.provider, 24*3600);

//        await vault.connect(geniusOAWallet)
//             .beginCreditIssuance(dai.address, 1000000000000000);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        await dai.transfer(addr2.address, daiBal.div(4));

        amountForMiner = hre.ethers.BigNumber.from("1000000000000"); // daiBal.div(100000000000000); // daiBal.div(1000);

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
        });

        it("minerAccount mapping exists and is of correct type", async function () {
            const address = "0x0000000000000000000000000000000000000000";
            const minerAccount = new MinerAccountStorage(...await miners.minerAccount(address));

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
            // Add more specific checks if needed
        });

        it("minerBeneficiary mapping exists and is of correct type", async function () {
            const minerBeneficiary = await miners.minerBeneficiary("0x0000000000000000000000000000000000000000", 0);
            expect(minerBeneficiary).to.be.a('string'); // Assuming address is returned as a string
            // Add more specific checks if needed
        });

    }); // end "Basic Tests"

    describe("Gated functions", function () {
        // there may be an easier way to test this
        it("activatePendingShares ...", async function () {
            const expectedGenius = hre.ethers.BigNumber.from("10000");
            let credit = packedNewGeniusMiner.amount;

// TODO -- get these shares to be pending

            const g_share = new AdvShareStorage(...await miners.g_share());
            const g_basicShare = new BasicShareStorage(...await miners.g_basicShare());

            let is_pending = g_share.pending == 0 || g_basicShare.pending == 0;
            expect(is_pending, "must have some pending shares").to.be.equal(true);

            // newGeniusMiners calls calendar.newMiner which calls calendar._summarizeGeniusDay which calls miners.activatePendingShares
            await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, credit);

            const g_share_after = new AdvShareStorage(...await miners.g_share());
            const g_basicShare_after = new BasicShareStorage(...await miners.g_basicShare());

            is_pending = g_share_after.pending == 0 || g_basicShare_after.pending == 0;
            expect(is_pending, "must NOT have pending shares").to.be.equal(false);

            // test pending has been added to amount
            expect(g_share_after.amount, "g_share amount mismatch")
                  .to.be.equal(g_share.amount.add(g_share.pending));
            expect(g_basicShare_after.amount, "g_basicShare amount mismatch")
                  .to.be.equal(g_basicShare.amount.add(g_basicShare.pending));
        });

        it("...", async function () {
            expect(0, "not implemented").to.be.equal(1);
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
                        console.error(testCase.minerFlags);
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
        it("auction > MAX_MINER_KEY reverts with EInvalidMinerKey", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });

        it("...", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });


// TODO -- do for both genius and collateral
// Do a loop over flag type and adjust newMiner???
        describe("when successful", function () {
            let minerStorage, firstBid;

            beforeEach(async function () {
                const newMiner = { ...packedNewGeniusMiner, flags: BASIC_MINER_FLAGS, beneficiary: addr2.address };

                // create new Genius Miner
                let tx = await miners.connect(addr1).newGeniusMiner(newMiner, addr1.address, newMiner.amount);
                const txReceipt = await tx.wait();
                const minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

// TODO -- this is gated. We can look at the value created in the auctions
//                firstBid = await miners.connect(addr1).callStatic.auctionOfferMiner(addr1.address, minerKey, newMiner.token);

                // get details of minerStorage
                minerStorage = new MinerStorage(...
                    (await miners.connect(addr1).getMiners(addr1.address, minerKey, 1))[0]);

            });

            it("auction flags shows in auction", async function () {
                console.log({minerStorage});
                const myState = minerStorage.state;
                const expectedState = -1;
                expect(myState).to.be.equal(expectedState);
            });

            it("firstBid is correct", async function () {
                // if genius, firstBid =
                // if dai, firstBid =
                // to above( firstBid must be at least 1)
                const expectedFirstBid = -1;
                console.log({firstBid});
                expect(firstBid).to.be.equal(expectedFirstBid);
            });


        }); // end "when successful"
    }); // end "auctionOfferMiner function"

    describe("auctionCancel function", function () {
        // there may be an easier way to test this
        it("auctionCancel ...", async function () {
            const expectedGenius = hre.ethers.BigNumber.from("10000");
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
            const expectedGenius = hre.ethers.BigNumber.from("10000");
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



