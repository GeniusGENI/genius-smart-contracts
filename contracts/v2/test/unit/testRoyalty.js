// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { ShareSummary, PackedCalendarEndMining, MinerEnd, TodayStorage, PackedCalendarSummarize,
        PerformanceStorage, PackedTotalPps, PackedNewGeniusMiner, CalendarResults, AdvShareStorage, BasicShareStorage,
        MinerStorage, RewardSummary
      }
       = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse, advanceBlockchainTime, getCurrentBlockTimestamp, currentGeniusDayGivenTempo,
        GeniusCalculator } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME, PHI_DIV_10, PHI_PRECISION } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const util = require('util');
//const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
//      } = require("./calculatedResults/calendar")

require('dotenv').config();

const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;

DEVELOPMENT_MODE = true

describe("Migration Contract", function () {
    let Gift, Miners, Genius, FakePhi;
    let myContracts, gift, miners, genius, geniusV1, calendar, auctions;
    let owner, addr1, addr2, addrs, geniusOAWallet;
    let snapshotId, snapshotIdBeforeStage, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary, packedMintNft, daiForMiner;
    const nullAddress = '0x0000000000000000000000000000000000000000';
    const geniusCalculator = new GeniusCalculator();

    const collAuctionFlags = 49152;
    const geniusAuctionFlags = 32768; // TODO -- I am assuming this is a basic miner flag

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        // GENIUS_OA wallet
        geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        myContracts = await deployAll(false);
        FakePhi = await ethers.getContractFactory("FakePhi");

        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
//        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        rewards = myContracts.v2.rewardsContractV2;
        nftContract = myContracts.v2.genftContractV2;
        vault = myContracts.v2.vaultContractV2;
        dai = myContracts.v2.daiContract;
//        migration = myContracts.v2.migrationContractV2;
        royalty = myContracts.v2.royaltyReceiverContractV2;
        edition = myContracts.v2.editionContractV2;

        console.log("calendar contract: ", calendar.address)
        console.log("royalty contract: ", royalty.address)
        console.log("genius contract: ", genius.address)
        console.log("miners contract: ", miners.address)
        console.log("vault contract: ", vault.address)
        console.log("rewards contract: ", rewards.address)

//        geniusV1 = myContracts.v1.geniusContractV1;



        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        // mint free geniusV1
//        await geniusV1.connect(addr1).mintFree();

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        daiForMiner = daiBal.div(100);

        // make nfts
//        const nftId = 1;
//        const nftValue = 1;
//        for (let i=1; i< 10; i++){
//            await editionContractV2.freeMint(addr1.address, nftId, nftValue);
//        }
        await edition.freeMint(addr1.address, 1, 10);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        let bal = await genius.balanceOf(addr1.address);
        amountForMiner = bal.div(10000);
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            geniusAuctionFlags,   // flags (uint16)
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            nullAddress,     // coAccess address
            0                 // unused2 (uint96)
        );

        shareRate = await miners.shareRate();
//        rewardShares = calculateRewardShares(packedNewGeniusMiner.amount, packedNewGeniusMiner.promiseDays, shareRate);
        shareSummary = await miners.shareSummary();
    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {

        // Tests for mappings
        describe("Mapping Variables", function() {
            it("should return 0 for new addresses", async function () {
                // Assuming subscription defaults to 0 for all addresses
                const subscriptionValue = await royalty.subscription(addr1.address);
                expect(subscriptionValue).to.equal(0);
                expect(subscriptionValue).to.be.instanceOf(ethers.BigNumber);
            });
        }); // end "Mapping Variables"

        // Tests for uint256 variables
        describe("Bool Variables", function() {
            it("should have `contractLocked` as a bool", async function () {
                const contractLocked = await royalty.contractLocked();
                expect(contractLocked).to.be.a("boolean");
// this also works and is more generic
//                expect(typeof contractLocked).to.equal('boolean');
            });
        }); // end "Bool Variables"

        // Tests for uint256 variables
        describe("Uint256 Variables", function() {
            it("should have `nextMinerToEnd` as a number", async function () {
                const nextMinerToEnd = await royalty.nextMinerToEnd();
                expect(nextMinerToEnd).to.be.instanceOf(ethers.BigNumber);
            });

            it("should have `totalMiners` as a number", async function () {
                const totalMiners = await royalty.totalMiners();
                expect(totalMiners).to.be.instanceOf(ethers.BigNumber);
            });

            describe("Subscription Costs", function() {
                it("should have `subWeeklyBurnCost` as an integer greater than 0", async function () {
                    const settings = await royalty.subscriptionSettings();
                    const subWeeklyBurnCost = settings.subWeeklyBurnCost;

                    // Check if it's a BigNumber and greater than 0
                    expect(subWeeklyBurnCost).to.be.instanceOf(ethers.BigNumber);
                    expect(subWeeklyBurnCost).to.be.gt(ethers.BigNumber.from(0));
                });

                it("should have `subMonthlyBurnCost` as an integer greater than 0", async function () {
                    const settings = await royalty.subscriptionSettings();
                    const subMonthlyBurnCost = settings.subMonthlyBurnCost;

                    // Check if it's a BigNumber and greater than 0
                    expect(subMonthlyBurnCost).to.be.instanceOf(ethers.BigNumber);
                    expect(subMonthlyBurnCost).to.be.gt(ethers.BigNumber.from(0));
                });

                it("should have `subMonthlyBurnCost` greater than `subWeeklyBurnCost`", async function () {
                    const settings = await royalty.subscriptionSettings();
                    const subWeeklyBurnCost = settings.subWeeklyBurnCost;
                    const subMonthlyBurnCost = settings.subMonthlyBurnCost;

                    // Check monthly cost is greater than weekly cost
                    expect(subMonthlyBurnCost).to.be.gt(subWeeklyBurnCost);
                });
            }); // end "Subscription Costs"
        }); // end "Uint256 Variabless"

        // Tests for address variables
        describe("Address Variables", function() {
            function isValidAddress(address) {
                return ethers.utils.isAddress(address) && address === ethers.utils.getAddress(address);
            }

            it("should have `calendarAddress` as a valid address", async function () {
                const address = await royalty.calendarAddress();
                expect(isValidAddress(address)).to.be.true;
                expect(address).to.not.equal(ethers.constants.AddressZero);
            });

            it("should have `currentEditionCache` as a valid address", async function () {
                const address = await royalty.currentEditionCache();
                expect(isValidAddress(address)).to.be.true;
                // starts out as null
            });

            it("should have `genftControllerAddress` as a valid address", async function () {
                const address = await royalty.genftControllerAddress();
                expect(isValidAddress(address)).to.be.true;
                expect(address).to.not.equal(ethers.constants.AddressZero);
            });

            it("should have `geniAddress` as a valid address", async function () {
                const address = await royalty.geniAddress();
                expect(isValidAddress(address)).to.be.true;
                expect(address).to.not.equal(ethers.constants.AddressZero);
            });

            it("should have `minersAddress` as a valid address", async function () {
                const address = await royalty.minersAddress();
                expect(isValidAddress(address)).to.be.true;
                expect(address).to.not.equal(ethers.constants.AddressZero);
            });

            it("should have `penaltyAddress` as a valid address", async function () {
                const address = await royalty.penaltyAddress();
                expect(isValidAddress(address)).to.be.true;
                expect(address).to.not.equal(ethers.constants.AddressZero);
            });

            it("should have `stabilityAddress` as a valid address", async function () {
                const address = await royalty.stabilityAddress();
                expect(isValidAddress(address)).to.be.true;
                expect(address).to.not.equal(ethers.constants.AddressZero);
            });
        }); // end "Address Variabless"

        it("should do basic test", async function () {
            this.skip();
//            await expect(0).not.to.be.reverted;
            await expect(0, "not implemented").to.be.equal(1);
        });

    }); // end "Basic Tests"

    it("Development mode is off", async function () {
        this.skip();
        await expect(DEVELOPMENT_MODE).to.be.equal(false);
    });

    describe("setBurnCosts Function", function () {
        describe("Revert Conditions", function() {
            it("should revert if weekly amount is zero", async function () {
                await expect(royalty.connect(geniusOAWallet).setBurnCosts(0, 10))
                            .to.be.revertedWith("ErrorBurnAmountInvalid");
            });

            it("should revert if monthly amount is zero", async function () {
                await expect(royalty.connect(geniusOAWallet).setBurnCosts(10, 0))
                            .to.be.revertedWith("ErrorBurnAmountInvalid");
            });

            it("should revert if weekly amount is not less than monthly amount", async function () {
                await expect(royalty.connect(geniusOAWallet).setBurnCosts(10, 5))
                            .to.be.revertedWith("ErrorBurnAmountInvalid");
                await expect(royalty.connect(geniusOAWallet).setBurnCosts(10, 10))
                            .to.be.revertedWith("ErrorBurnAmountInvalid");
            });

            // TODO -- this is failing because DEVELOPMENT_MODE override because onlyGrantor isn't working -- DNE
            it("should revert if caller is not the grantor", async function () {
                // Assuming onlyGrantor modifier is used to restrict access
                await expect(royalty.connect(addr1).setBurnCosts(5, 15))
                            .to.be.revertedWith("ErrorNotGrantor");
            });
        });

        describe("Successful Update", function() {
            it("should correctly update weekly and monthly burn costs", async function () {
                await royalty.connect(geniusOAWallet).setBurnCosts(5, 15);
                const settings = await royalty.subscriptionSettings();
                expect(settings.subWeeklyBurnCost).to.equal(5);
                expect(settings.subMonthlyBurnCost).to.equal(15);
            });
        });

        describe("Event Emission", function() {
            it("should emit SettingsChanged event on successful update", async function () {
                await expect(royalty.connect(geniusOAWallet).setBurnCosts(7, 21))
                    .to.emit(royalty, "SettingsChanged")
                    .withArgs(7, 21);
            });
        });
    }); // end "setBurnCosts Function"

    describe("lockContract Function", function () {
        describe("Reversion", function() {
            it("should revert if called by a non-grantor", async function () {
                // Assuming `onlyGrantor` modifier is correctly implemented to restrict this function
                await expect(royalty.connect(addr1).lockContract()).to.be.revertedWith("ErrorNotGrantor");
            });

            it("should revert if the contract is already locked", async function () {
                // First call to lock the contract
                await royalty.connect(addr1).lockContract();

                // Second call should fail
                await expect(royalty.connect(addr1).lockContract()).to.be.revertedWith("ErrorContractLocked");
            });
        }); // end "Access Control"

        describe("Successful call", function() {
            it("should lock the contract when called by the grantor", async function () {
                await royalty.connect(geniusOAWallet).lockContract();

                const isLocked = await royalty.contractLocked();
                expect(isLocked).to.be.true;
            });

            // TODO -- verify we want event or not. Audits will likely want it.
            it("should emit event", async function () {
                this.skip();
                await expect(royalty.connect(geniusOAWallet).lockContract())
                    .to.emit(royalty, "ContractLocked")  // Assuming there is an event emitted
                    .withArgs(true);
            });
        }); // end "Functionality"
    }); // end "lockContract Function"


    describe("subscribe Function", function () {
        let editionAddress;
        before(async function () {
            editionAddress = edition.address;
        });

        describe("Input Validation", function() {
            // this is covered by the 1155 standard
            it("should revert if genftIds and amounts arrays do not match in length", async function () {
                await expect(royalty.connect(addr1).subscribe(editionAddress, [1, 2], [100]))
                    .to.be.revertedWith("ERC1155Base__ArrayLengthMismatch");
            });

            it("should revert if the amounts array contains zero", async function () {
                await expect(royalty.connect(addr1).subscribe(editionAddress, [1], [0]))
                    .to.be.revertedWith("ErrorBurnAmountInvalid");
            });

            it("should revert for invalid token amounts that do not align with subscription costs", async function () {
                // Assuming subWeeklyBurnCost and subMonthlyBurnCost are set in the contract
                const invalidAmount = 5; // Example invalid amount not matching any subscription tier
                await expect(royalty.connect(addr1).subscribe(editionAddress, [1], [invalidAmount]))
                    .to.be.revertedWith("ErrorBurnAmountInvalid");
            });

        }); // end "Input Validation"

        describe("Token Amount Validation", function() {
            // TODO -- this results in panic code 0x11 -- underflow -- how to proceed?
            it("should revert when sending more than have", async function () {
                this.skip();
                // Assuming subWeeklyBurnCost and subMonthlyBurnCost are set in the contract
                const invalidAmount = 50; // Example invalid amount not matching any subscription tier
                await expect(royalty.connect(addr1).subscribe(editionAddress, [1], [invalidAmount]))
                    .to.be.revertedWith("ErrorBurnAmountInvalid");
            });

            it("should accept amounts above the monthly cost", async function () {
                const overMonthlyCost = 8; // Assuming 7 is the monthly cost
                await expect(royalty.connect(addr1).subscribe(editionAddress, [1], [overMonthlyCost]))
                    .not.to.be.reverted;
            });

        }); // end "Token Amount Validation"

        describe("Subscription Time Handling and State Updates", function() {
            it("should update subscription time correctly for weekly and monthly subscriptions", async function () {
                // Resetting the state for clarity in test
                const weekCost = 2; // Set costs explicitly for clarity
                const monthCost = 7;
                await royalty.connect(addr1).setBurnCosts(weekCost, monthCost);

                await royalty.connect(addr1).subscribe(editionAddress, [1], [weekCost]);
                let subscriptionTime = await royalty.subscription(addr1.address);
                let expectedTime = (await ethers.provider.getBlock('latest')).timestamp + 7 * 86400;
                expect(subscriptionTime).to.equal(expectedTime);

                // Now test for one month
                await royalty.connect(addr1).subscribe(editionAddress, [1], [monthCost]);
                subscriptionTime = await royalty.subscription(addr1.address);
                expectedTime += 30 * 86400;
                expect(subscriptionTime).to.equal(expectedTime);
            });
        }); // end "Subscription Time Handling and State Updates"

        describe("State Changes and External Interactions", function() {
            it("should decrease nft amounts on caller accordingly", async function () {
                const burnAmount = 7;
                const initNftAmount = await edition.balanceOf(addr1.address, 1);
                await royalty.connect(addr1).subscribe(editionAddress, [1], [burnAmount]);
                const finNftAmount = await edition.balanceOf(addr1.address, 1);

                expect(finNftAmount).to.equal(initNftAmount.sub(burnAmount));
            });
        }); // end "State Changes and External Interactions"

    }); // end "subscribe Function"

    describe("unlockCvRefund Function", function () {
        let fakePhiNew;
        beforeEach(async function () {
            fakePhiNew = await FakePhi.deploy();

            const a = fakePhiNew.address;

            const calendarAddress = await royalty.calendarAddress();
            const geniAddress = a; // await royalty.geniAddress();
            const genftControllerAddress = await royalty.genftControllerAddress();
            const stabilityAddress = await royalty.stabilityAddress();
            const minersAddress = await royalty.minersAddress();
            const penaltyAddress = await royalty.penaltyAddress();
            const approvalAddress = await a;

            // Creating the EcosystemContracts struct
            const ecosystemContracts = {
                calendarAddress: calendarAddress,
                geniAddress: geniAddress,
                genftControllerAddress: genftControllerAddress,
                stabilityAddress: stabilityAddress,
                minersAddress: minersAddress,
                penaltyAddress: penaltyAddress,
                approvalAddress: approvalAddress
            };
            await royalty.updateEcosystemContracts(ecosystemContracts);
        });

        describe("Function Behavior Based on Contract Lock and GENI Phase", function() {
            it("should call expireOwnRefund when contract is locked and GENI is in Phase 3", async function () {
                // set phase on mock Genius
                await fakePhiNew.setPhase(3);  // Assuming setPhase simulates phase setting

                // lock contract
                await royalty.connect(geniusOAWallet).lockContract();

                try {
                    // Attempt to perform the action and expect it to emit an event
                    await expect(royalty.connect(addr1).unlockCvRefund())
                        .to.emit(royalty, "ExpireRefund");
                } catch (error) {
                    // gets more details about error path
                    const formattedError = util.inspect(error, { showHidden: false, depth: null, colors: true });
                    const revertReason = "EInvalidRefund()";
                    const requiredString = "Vault.expireOwnRefund";

                    // Check for both the revert reason and the required string in the error message
                    expect(error.message).to.include(revertReason, "Transaction did not revert with 'EInvalidRefund()'");

                    expect(formattedError).to.include(requiredString, "Transaction did not revert with 'Vault.unlockCvRefund()'");
                }
            });

            it("should claim refund when contract is not locked", async function () {
                // set phase on mock Genius
                await fakePhiNew.setPhase(3);  // Assuming setPhase simulates phase setting

                // lock contract
//                await royalty.connect(geniusOAWallet).lockContract();

                try {
                    // Attempt to perform the action and expect it to emit an event
                    await expect(royalty.connect(addr1).unlockCvRefund())
                        .to.emit(royalty, "ClaimRefund");
                } catch (error) {
                    // gets more details about error path
                    const formattedError = util.inspect(error, { showHidden: false, depth: null, colors: true });
                    const revertReason = "EInvalidRefund()";
                    const requiredString = "Vault.claimRefund";

                    // Check for both the revert reason and the required string in the error message
                    expect(error.message).to.include(revertReason, "Transaction did not revert with 'EInvalidRefund()'");

                    expect(formattedError).to.include(requiredString, `Transaction did not revert with '${requiredString}'`);
                }
            });

            it("should claim refund when GENI is not in Phase 3 but contract is locked", async function () {
                // set phase on mock Genius
                await fakePhiNew.setPhase(999);  // Assuming setPhase simulates phase setting

                // lock contract
                await royalty.connect(geniusOAWallet).lockContract();

                try {
                    // Attempt to perform the action and expect it to emit an event
                    await expect(royalty.connect(addr1).unlockCvRefund())
                        .to.emit(royalty, "ClaimRefund");
                } catch (error) {
                    // gets more details about error path
                    const formattedError = util.inspect(error, { showHidden: false, depth: null, colors: true });
                    const revertReason = "EInvalidRefund()";
                    const requiredString = "Vault.claimRefund";

                    // Check for both the revert reason and the required string in the error message
                    expect(error.message).to.include(revertReason, "Transaction did not revert with 'EInvalidRefund()'");

                    expect(formattedError).to.include(requiredString, `Transaction did not revert with '${requiredString}'`);
                }
            });
        }); // end "Function Behavior Based on Contract Lock and GENI Phase"

        // TODO -- test _processRefund state changes via vault or here
        describe("State Changes and External Interactions", function() {
            it("refund (in vault?) is set to zero", async function () {
                expect(0, "test not implemented").to.equal(1);
            });
        }); // end "State Changes and External Interactions"
    }); // end "unlockCvRefund Function"

    // TODO -- finalize endMiner and then review
    // TODO -- test burning
    // TODO -- test receiving of funds
    // may not be up to date. Let it fail in tests
    describe("endMiner Function", function () {
        const tokenId = 1;
        beforeEach(async function () {
        });

        describe("Reversions", function() {
            beforeEach(async function () {
                const daiBal = await dai.balanceOf(owner.address);
                await dai.connect(owner).transfer(royalty.address, daiBal.div(4));
            });

            it("should revert if no miners to end", async function() {
                let arguments = [[nullAddress], edition.address, [1], [1]];
                await expect(royalty.connect(addr1).endMiner(...arguments))
                    .to.be.revertedWith("ErrorNoMinersToEnd");
            });

        }); // end "Reversions"

        describe("after creating miner", function () {
            let minerStorage;
            beforeEach(async function () {
                transferAmount = ethers.BigNumber.from("10000000");
                await dai.connect(owner).transfer(royalty.address, transferAmount);
                contractInitBal = await dai.balanceOf(royalty.address);

                // subscribe
                await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                // deploy token
                await royalty.connect(addr1).deployToken(dai.address, edition.address, 1, true);

                // get miner info
                minerStorage = new MinerStorage(... (await miners.getMiners(royalty.address, 0, 1))[0]);

                // TODO -- remove mock once calendar has currentGeniusDay implemented
                // set mock contracts for failing functionality
                fakePhiNew = await FakePhi.deploy();

                const a = fakePhiNew.address;

                const calendarAddress = a;
                const geniAddress = await royalty.geniAddress();
                const genftControllerAddress = await royalty.genftControllerAddress();
                const stabilityAddress = await royalty.stabilityAddress();
                const minersAddress = await royalty.minersAddress();
                const rewardsAddress = await royalty.rewardsAddress();
                const approvalAddress = await a;

                // Creating the EcosystemContracts struct
                const ecosystemContracts = {
                    calendarAddress: calendarAddress,
                    geniAddress: geniAddress,
                    genftControllerAddress: genftControllerAddress,
                    stabilityAddress: stabilityAddress,
                    minersAddress: minersAddress,
                    rewardsAddress: rewardsAddress,
                    approvalAddress: approvalAddress
                };

                await royalty.updateEcosystemContracts(ecosystemContracts);

            });

            describe("when no targetTokens (test Phase 1)", function () {
                it("should revert with ENoDaysServed if no days after deploying miner", async function() {
                    let arguments = [[], edition.address, [1], [1]];
                    await expect(royalty.connect(addr1).endMiner(...arguments))
                        .to.be.revertedWith("ENoDaysServed");
                });

                it("should revert if the user subscription is invalid and miner ending before grace period", async function() {
                    let arguments = [[], edition.address, [1], [1]];
                    await advanceBlockchainTime(ethers.provider, 25*24*3600);

                    await expect(royalty.connect(addr2).endMiner(...arguments))
                        .to.be.revertedWith("ErrorNoSubscription");
                });

                it("should NOT revert if the user subscription is invalid and miner ending after grace period", async function() {
                    let arguments = [[], edition.address, [1], [1]];
                    await advanceBlockchainTime(ethers.provider, 100*24*3600);

                    // does not revert
                    await expect(royalty.connect(addr2).endMiner(...arguments));
                });

                // TODO -- not currently how code functions, but this would avoid race conditions and other issues
                it("should revert if the user subscription is valid and before miner ends", async function() {
                    let arguments = [[], edition.address, [1], [1]];

                    // advance a day to make colleral viable for auction (must wait a day)
                    await advanceBlockchainTime(ethers.provider, 25*24*3600);

                    // subscribe (again)
                    await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                    await expect(royalty.connect(addr2).endMiner(...arguments))
                        .to.be.revertedWith("ErrorNoSubscription");
                });

                it("should not revert if the user subscription is valid and miner ending before grace period", async function() {
                    let arguments = [[], edition.address, [1], [1]];

                    // advance a day to make colleral viable for auction (must wait a day)
                    await advanceBlockchainTime(ethers.provider, 90*24*3600);

                    // subscribe (again)
                    await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                    // does not revert
                    await royalty.connect(addr1).endMiner(...arguments);
                });

                it("should not revert if the user subscription is valid and miner ending after grace period", async function() {
                    let arguments = [[], edition.address, [1], [1]];

                    // advance a day to make colleral viable for auction (must wait a day)
                    await advanceBlockchainTime(ethers.provider, 160*24*3600);

                    // subscribe (again)
                    await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                    // does not revert
                    await royalty.connect(addr1).endMiner(...arguments);
                });

                it("nextMinerToEnd increases by one", async function() {
                    let arguments = [[], edition.address, [1], [1]];

                    // advance a day to make colleral viable for auction (must wait a day)
                    await advanceBlockchainTime(ethers.provider, 160*24*3600);

                    // subscribe (again)
                    await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                    const nextMinerToEndInit = await royalty.nextMinerToEnd();

                    // does not revert
                    await royalty.connect(addr1).endMiner(...arguments);

                    const nextMinerToEndFinal = await royalty.nextMinerToEnd();

                    await expect(nextMinerToEndFinal).to.be.equal(nextMinerToEndInit + 1);
                });

                // TODO -- this type of event check may not work
                // TODO -- we may need to have 2-3 scenarios and calculations:
                /// before end, withing grace, after grace, depending on how the calculations work
                it("should emit a MiningEnd event with the correct parameters", async function () {
                    let arguments = [[], edition.address, [1], [1]];
                    const daysToAdvance = 90;
                    // advance time
                    await advanceBlockchainTime(ethers.provider, daysToAdvance*24*3600);

                    // subscribe
                    await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                    // calculations
                    weightType = "low";
                    const contractInitBal = await dai.balanceOf(royalty.address);
                    const dPrice = await vault.price(dai.address);
                    const shareRate = await miners.shareRate();
                    const expectedReward = weightType == "low" ? 0 : contractInitBal.mul(PHI_DIV_10).div(PHI_PRECISION);
                    const expectedGenius = ethers.BigNumber.from(10).pow(9)
                                          .mul(contractInitBal.sub(expectedReward)).div(dPrice);
                    const expectedShares = geniusCalculator.calculateRewardShares(expectedGenius, 90, shareRate);

                    const tx = await royalty.connect(addr1).endMiner(...arguments);
                    const receipt = await tx.wait();

                    const eventName = "MiningEnd(address,uint24,uint64,uint80,uint8,uint88,uint16,uint8,address,uint24,uint24)";
                    const eventSignatureHash = ethers.utils.id(eventName);

                    const eventLogs = receipt.logs.filter(log => log.topics[0] === eventSignatureHash);
                    expect(eventLogs.length).to.be.greaterThan(0, "No MiningEnd event emitted");

                    // Decode the first relevant log
                    const eventLog = eventLogs[0];
                    const decoder = new ethers.utils.Interface([`event ${eventName}`]);

                    // Parsing log with the decoder
                    const parsedEvent = decoder.parseLog(eventLog);

                    const powner = addr1.address;
                    const minerKey = 0;
                    const genius = expectedGenius;
                    const grossRewards = expectedReward; // TODO -- confirm if this is the same
                    const shareFlags = 49152; // TODO -- confirm
                    const shares = expectedShares;
                    const promiseDays = 90;
                    const state = -1; // TODO
                    const beneficiary = nullAddress;
                    const startDay = minerStorage.startDay;
                    const endDay = minerStorage.startDay + daysToAdvance - 1;

                    // Assertions with clear error messages
                    expect(parsedEvent.args.powner, `Expected powner to be ${powner}, got ${parsedEvent.args.powner}`).to.equal(powner);
                    expect(parsedEvent.args.minerKey, `Expected minerKey to be ${minerKey}, got ${parsedEvent.args.minerKey}`).to.equal(minerKey);
                    expect(parsedEvent.args.genius, `Expected genius to be ${genius}, got ${parsedEvent.args.genius}`).to.equal(genius);
                    expect(parsedEvent.args.grossRewards, `Expected grossRewards to be ${grossRewards}, got ${parsedEvent.args.grossRewards}`).to.equal(grossRewards);
                    expect(parsedEvent.args.shareFlags, `Expected shareFlags to be ${shareFlags}, got ${parsedEvent.args.shareFlags}`).to.equal(shareFlags);
                    expect(parsedEvent.args.shares, `Expected shares to be ${shares}, got ${parsedEvent.args.shares}`).to.equal(shares);
                    expect(parsedEvent.args.promiseDays, `Expected promiseDays to be ${promiseDays}, got ${parsedEvent.args.promiseDays}`).to.equal(promiseDays);
                    expect(parsedEvent.args.state, `Expected state to be ${state}, got ${parsedEvent.args.state}`).to.equal(state);
                    expect(parsedEvent.args.beneficiary, `Expected beneficiary to be ${beneficiary}, got ${parsedEvent.args.beneficiary}`).to.equal(beneficiary);
                    expect(parsedEvent.args.startDay, `Expected startDay to be ${startDay}, got ${parsedEvent.args.startDay}`).to.equal(startDay);
                    expect(parsedEvent.args.endDay, `Expected endDay to be ${endDay}, got ${parsedEvent.args.endDay}`).to.equal(endDay);
                });
            }); // end "when no targetTokens -- phase 1"

            // TODO -- review after panic code is fixed in Calendar.sol
            describe("Phase 2", function () {
                let minerStorage;
                let addresses = new Array(7);  // Placeholder for 6 combinations

                beforeEach(async function () {
                    transferAmount = ethers.BigNumber.from("10000000");
                    await dai.connect(owner).transfer(royalty.address, transferAmount);
                    contractInitBal = await dai.balanceOf(royalty.address);

                    // subscribe
                    await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                    // deploy token
                    await royalty.connect(addr1).deployToken(dai.address, edition.address, 1, true);

                    // get miner info
                    minerStorage = new MinerStorage(... (await miners.getMiners(royalty.address, 0, 1))[0]);

                    let arguments = [[], edition.address, [1], [1]];

                    // advance a day to make colleral viable for auction (must wait a day)
                    await advanceBlockchainTime(ethers.provider, 160*24*3600);

                    // subscribe (again)
                    await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

//                    // does not revert
//                    await royalty.connect(addr1).endMiner(...arguments);

                    // Update the addresses array with actual addresses before each test
                    addresses[0] = [dai.address];
                    addresses[1] = [dai.address, ethers.constants.AddressZero];
                    addresses[2] = [dai.address, ethers.constants.AddressZero, genius.address];
                    addresses[3] = [ethers.constants.AddressZero];
                    addresses[4] = [ethers.constants.AddressZero, genius.address];
                    addresses[5] = [genius.address];
                    addresses[6] = [genius.address, genius.address, genius.address];
                });

                // test scenarios for sufficient tokens to burn
                for(let i=0; i < addresses.length; i++){
                    for (let j = 0; j < 2; j++) {
                        it(`should not revert when burning 0 or 1 excess NFTs`, async function () {
                            const currentAddresses = addresses[i];
                            const tokensToBurn = currentAddresses.length + 1 + j;
                            let arguments = [currentAddresses, edition.address, [1], [tokensToBurn]];

                            // Execute the function that should not revert
                            await expect(royalty.connect(addr1).endMiner(...arguments))
                                .to.not.be.reverted;

                            // console.log(`Test passed for burning ${tokensToBurn} tokens with addresses: [${currentAddresses.join(", ")}]`);
                        });
                    }
                } // end "test scenarios for sufficient tokens to burn"

                // test scenarios for insufficient tokens to burn
                for(let i=0; i < addresses.length; i++){
                    it(`should revert when burning 1 fewer NFTs`, async function () {
                        const currentAddresses = addresses[i];
                        const tokensToBurn = currentAddresses.length - 1;
                        let arguments = [currentAddresses, edition.address, [1], [tokensToBurn]];

                        // Expect the function to revert with specific error message
                        await expect(royalty.connect(addr1).endMiner(...arguments))
                            .to.be.revertedWith("ErrorBurnAmountInvalid",
                            `Did not revert with 'ErrorBurnAmountInvalid' for address combination ${currentAddresses}`);
                    });
                } // end "test scenarios for insufficient tokens to burn"

                describe("Edge Cases", function () {

                    // TODO -- verify behavior
                    it("should revert when burning 0 of some NFTs", async function () {
                        let arguments = [[dai.address], edition.address, [1, 1], [1, 0]];

                        // Expect the function to revert with specific error message
                        await expect(royalty.connect(addr1).endMiner(...arguments))
                            .to.be.revertedWith("ErrorBurnAmountInvalid",
                            "Did not revert with 'ErrorBurnAmountInvalid'");
                    });

                    it("should NOT revert with duplicates of same edition", async function () {
                        let arguments = [[dai.address], edition.address, [1, 1], [1, 1]];

                        await royalty.connect(addr1).endMiner(...arguments);
                    });

                    // TODO -- create a second NFT
                    it("should NOT revert with duplicates of same edition", async function () {
                        let arguments = [[dai.address], edition.address, [1, 2], [1, 1]];

                        await royalty.connect(addr1).endMiner(...arguments);
                    });

                    it("should revert if do not own the NFT", async function () {
                        let arguments = [[dai.address], edition.address, [1, 2], [1, 1]];

                        await expect(royalty.connect(addr1).endMiner(...arguments))
                            .to.be.revertedWith("ErrorNoMinersToEnd");
                    });
                }); // end "Edge Cases"
            }); // end "Phase 2"

            // TODO -- what happens when targetTokens has duplicates?
            // TODO -- Phase 3 -- checking burn and rewards
            describe("Phase 3", function () {

            }); // end "Phase 3"

        }); // end "after creating miner"
    }); // end "endMiner Function"

    describe("editionIsCurrent modifier", function () {
        let editionAddress;
        const tokenId = 1;
        beforeEach(async function () {
            editionAddress = edition.address;
        });
        it("cache gets updated", async function() {
            // get current cache
            const currentEditionCache = await royalty.currentEditionCache();

            // expect it to be null address
            await expect(currentEditionCache).to.be.equal(nullAddress);

            // subscribe, which should update cache
            await royalty.connect(addr1).subscribe(editionAddress, [1], [2]);

            // get new cache
            const currentEditionCacheUpdated = await royalty.currentEditionCache();

            // check that it has been updated
            await expect(currentEditionCacheUpdated).to.be.equal(editionAddress);
        });

        it("should pass after being updated", async function () {
            // subscribe, which should update cache
            await royalty.connect(addr1).subscribe(editionAddress, [1], [2]);

            // subscribe again, should not revert
            await royalty.connect(addr1).subscribe(editionAddress, [1], [2]);
        });

        it("should revert with ErrorInvalidEdition if argument is not current edition", async function () {
            await expect(royalty.connect(addr1).subscribe(addr1.address, [1], [2]))
                .to.be.revertedWith("ErrorInvalidEdition");
        });

        describe("locked contract", function () {
            beforeEach(async function () {
                royalty.connect(owner).lockContract();
            });
            // TODO -- I don't understand the intention of this aspect of the function
            /// it looks like we can remove it or it is not correct
            /// we can add more comprehensive tests if needed
            it("cache gets updated", async function() {
                // get current cache
                const currentEditionCache = await royalty.currentEditionCache();

                // expect it to be null address
                await expect(currentEditionCache).to.be.equal(nullAddress);

                // subscribe, which should update cache
                await royalty.connect(addr1).subscribe(editionAddress, [1], [2]);

                // get new cache
                const currentEditionCacheUpdated = await royalty.currentEditionCache();

                // check that it has been updated
                await expect(currentEditionCacheUpdated).to.be.equal(editionAddress);
            });
        }); // end "locked contract"
    }); // end "editionIsCurrent modifier"


    describe("calculateRewardAndEligibility Function", function () {
        let results;
        const tokenId = 1;
        beforeEach(async function () {
            // add a small amount of dai
            await dai.connect(owner).transfer(royalty.address, 12345678);
        });

        // TODO -- adjust these
        /// TODO -- minerWeight is not functional -- only returns 1
        const scenarios = [
            { weightType: "low", ethValue: ethers.utils.parseEther("0.1"),
              daiValue: ethers.BigNumber.from("1000000000000"),
              geniusValue: ethers.BigNumber.from("500000000") },
            { weightType: "high", ethValue: ethers.utils.parseEther("1"),
              daiValue: ethers.BigNumber.from("1000000000000000"),
              geniusValue: ethers.BigNumber.from("50000000000000") }
        ];

        // Loop through each scenario
        scenarios.forEach(({ weightType, ethValue, daiValue, geniusValue }) => {
            // only focus on dai for now
            if (weightType == "low"){
                describe("low weights (below threshold)", function () {
                    it("low values should not be eligible", async function() {
                        const {balance, reward, eligibleForReward} = await royalty.calculateRewardAndEligibility(dai.address);
                        await expect(eligibleForReward).to.be.equal(false);
                    });

                    it("rewards are 0", async function() {
                        const {balance, reward, eligibleForReward} = await royalty.calculateRewardAndEligibility(dai.address);
                        await expect(reward).to.be.equal(0);
                    });

                    it("'balance' equals actual balance", async function() {
                        const actualBalance = await dai.balanceOf(royalty.address);
                        const {balance, reward, eligibleForReward} = await royalty.calculateRewardAndEligibility(dai.address);
                        await expect(balance).to.be.equal(actualBalance);
                    });
                });
            } else if (weightType == "high"){
                describe("high weights (above threshold)", function () {
                    it("high values should be eligible", async function() {
                        const {balance, reward, eligibleForReward} = await royalty.calculateRewardAndEligibility(dai.address);
                        await expect(eligibleForReward).to.be.equal(true);
                    });

                    it("rewards are phi/10*balance", async function() {
                        const {balance, reward, eligibleForReward} = await royalty.calculateRewardAndEligibility(dai.address);
                        contractInitBal = await ethers.provider.getBalance(royalty.address);

                        // calculate expected values
                        const expectedReward =  contractInitBal.mul(PHI_DIV_10).div(PHI_PRECISION);
                        await expect(reward).to.be.equal(expectedReward);
                    });

                    it("'balance' equals actual balance", async function() {
                        const actualBalance = await dai.balanceOf(royalty.address);
                        const {balance, reward, eligibleForReward} = await royalty.calculateRewardAndEligibility(dai.address);
                        await expect(balance).to.be.equal(actualBalance);
                    });
                });
            }
        }); // end scenarios
    }); // end "calculateRewardAndEligibility"

    describe("deployToken Function", function () {
        const tokenId = 1;

        describe("Reversions", function() {
            beforeEach(async function () {
                const daiBal = await dai.balanceOf(owner.address);
                await dai.connect(owner).transfer(royalty.address, daiBal.div(4));
            });

            it("should revert if the user subscription is invalid", async function() {
                // Assuming _checkUserSubscription is mocked to revert
                await expect(royalty.deployToken(dai.address, edition.address, 1, true))
                    .to.be.revertedWith("ErrorNoSubscription");
            });

            it("should revert if the edition is not current", async function() {
                //subscribe
                await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                // Mock the edition to be incorrect
                await expect(royalty.deployToken(dai.address, ethers.constants.AddressZero, 1, true))
                    .to.be.revertedWith("ErrorInvalidEdition");
            });

            it("should revert if no nfts to burn", async function() {
                //subscribe
                await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                // get nft balance
                const balance = await edition.balanceOf(addr1.address, tokenId);
                // Burn all tokens
                const tx = await edition.connect(addr1).safeTransferFrom(addr1.address, addrs[7].address, tokenId, balance, ethers.utils.formatBytes32String(""));

                // Mock the edition to be incorrect
                await expect(royalty.deployToken(dai.address, ethers.constants.AddressZero, 1, true))
                    .to.be.revertedWith("ErrorInvalidEdition");
            });

            // DO ONE FOR empty balance and empty nft
            it("should revert if the token balance is zero", async function() {
                //subscribe
                await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                // deploy new erc20 token, which royalty will have a zero balance of
                let fakePhiTwo = await FakePhi.deploy();

                // Mock token balance to zero
                await expect(royalty.connect(addr1).deployToken(fakePhiTwo.address, edition.address, 1, true))
                    .to.be.revertedWith("ErrorZeroBalance");
            });

            it("should revert if ETH balance is zero", async function() {
                //subscribe
                await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                // Mock token balance to zero
                await expect(royalty.connect(addr1).deployToken(nullAddress, edition.address, 1, true))
                    .to.be.revertedWith("ErrorZeroBalance");
            });

            it("should check weight and revert if not forced and weight is insufficient", async function() {
                //subscribe
                await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                const daiContract = await hre.ethers.getContractFactory('Dai');
                const daiTwo = await daiContract.deploy();
                await daiTwo.transfer(royalty.address, 10);

                // Mock weight to be insufficient and force to be false
                await expect(royalty.connect(addr1).deployToken(daiTwo.address, edition.address, 1, false))
                    .to.be.revertedWith("ErrorNotEnoughWeight");
            });

// TODO -- this is reverting because of issues with the weight function -- IVaultPublic(stabilityAddress).geniusWeight(geniCreditAmount);
            it("should check weight and revert if not forced and weight is insufficient 2", async function() {

                let contractInitBal = await dai.balanceOf(royalty.address);
                console.log({contractInitBal});

                //subscribe
                await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                // clear of dai
                await royalty.connect(addr1).deployToken(dai.address, edition.address, 1, false)

                // add a small amount of dai
                await dai.transfer(royalty.address, 15);

                // Mock weight to be insufficient and force to be false
                await expect(royalty.connect(addr1).deployToken(dai.address, edition.address, 1, false))
                    .to.be.revertedWith("ErrorNotEnoughWeight");
            });

            it("should revert for token not registered in vault", async function() {
                //subscribe
                await royalty.connect(addr1).subscribe(edition.address, [1], [2]);

                const daiContract = await hre.ethers.getContractFactory('Dai');
                const daiTwo = await daiContract.deploy();
                await daiTwo.transfer(royalty.address, 100000000000000);

                // Check for revert of type "ErrorNotEnoughWeight" without force
                await expect(royalty.connect(addr1).deployToken(daiTwo.address, edition.address, 1, false))
                    .to.be.revertedWith("ErrorNotEnoughWeight"); // ErrorNotEnoughWeight

                // Check for revert of type "EInvalidCollateral" with force
                await expect(royalty.connect(addr1).deployToken(daiTwo.address, edition.address, 1, true))
                    .to.be.revertedWith("EInvalidCollateral"); // ErrorNotEnoughWeight

            });
        }); // end "Reversions"

        // Define scenarios
        // TODO -- adjust these
        /// TODO -- minerWeight is not functional -- only returns 1
        const scenarios = [
            { weightType: "low", ethValue: ethers.utils.parseEther("0.1"),
              daiValue: ethers.BigNumber.from("1000000000000"),
              geniusValue: ethers.BigNumber.from("500000000") },
            { weightType: "high", ethValue: ethers.utils.parseEther("1"),
              daiValue: ethers.BigNumber.from("1000000000000000"),
              geniusValue: ethers.BigNumber.from("50000000000000") }
        ];

        // Loop through each scenario
        scenarios.forEach(({ weightType, ethValue, daiValue, geniusValue }) => {

            describe(`Token Operations with ${weightType} weight`, function() {
                beforeEach(async function () {
                    // subscribe
                    await royalty.connect(addr1).subscribe(edition.address, [1], [2]);
                });

                describe("deploying ETH", function() {
                    let expectedGenius, expectedShares, transferAmount, contractInitBal, expectedReward;
                    beforeEach(async function () {
                        transferAmount = ethValue;
                        const tx = await owner.sendTransaction({
                            to: royalty.address,
                            value: transferAmount
                        });
                        contractInitBal = await ethers.provider.getBalance(royalty.address);

                        const dPrice = await vault.price(nullAddress);
                        const shareRate = await miners.shareRate();

                        // calculate expected values
                        expectedReward =  weightType == "low" ? 0 : contractInitBal.mul(PHI_DIV_10).div(PHI_PRECISION);
                        expectedGenius = ethers.BigNumber.from(10).pow(9)
                                        .mul(contractInitBal.sub(expectedReward)).div(dPrice);
                        expectedShares = geniusCalculator.calculateRewardShares(expectedGenius, 90, shareRate)
                    });

                    it("should create miner with correct amount of ETH collateral", async function() {
                        // get expected start day
                        const tempo = await calendar.getTempo();
                        const {timestamp} = await getCurrentBlockTimestamp(ethers);
                        const geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);
                        const expectedStartDay = geniusDay + 1;

                        // TODO -- confirm flags
                        const leftEightFlags = 192;
                        await expect(royalty.connect(addr1).deployToken(nullAddress, edition.address, 1, true))
                                    .to.emit(miners, "MinerNew")
                                    .withArgs(royalty.address, 0, expectedStartDay, 90,
                                     expectedGenius, leftEightFlags, expectedShares);
                    });

                    it("should give correct reward", async function() {
                        // get init balances

                        const initBalance = await ethers.provider.getBalance(addr1.address);

                        // contract should not start w/ zero balance
                        await expect(contractInitBal, "contractInitBal balance should not be zero").to.not.equal(0);

                        // deploy
                        const tx = await royalty.connect(addr1).deployToken(nullAddress, edition.address, 1, true);
                        const txReceipt = await tx.wait(); // Wait for the transaction to be mined
                                        // Get transaction details (to fetch the gas price)
                        const txDetails = await ethers.provider.getTransaction(tx.hash);

                        // Calculate the cost
                        const gasUsed = txReceipt.gasUsed; // BigNumber
                        const gasPrice = txDetails.gasPrice; // BigNumber
                        const gasCost = gasUsed.mul(gasPrice); // Total cost in wei (BigNumber)

                        // get fin balances
                        const finBalance = await ethers.provider.getBalance(addr1.address);
                        const rrBalanceFinal = await ethers.provider.getBalance(royalty.address);
                        const expectedFinalBal = initBalance.add(expectedReward).sub(gasCost);

                        // check that addr1 received expected rewards
                        await expect(finBalance, "should have received expected reward")
                                    .to.be.equal(expectedFinalBal);

                        // check that contract balance is 0
                        await expect(rrBalanceFinal, "rrBalanceFinal should be 0")
                                    .to.be.equal(0);
                    });

                    it("totalMiners increases by one", async function() {
                        const totalMinersInit = await royalty.totalMiners();
                        const tx = await royalty.connect(addr1).deployToken(nullAddress, edition.address, 1, true);
                        const totalMinersFin = await royalty.totalMiners();

                        // totalMiners increases by one
                        await expect(totalMinersFin, "totalMiners should increase by 1")
                                    .to.be.equal(totalMinersInit + 1);
                    });

                    it("should burn the correct GENFT token", async function() {
                        // Prepare to verify the burn via TransferBatch event
                        await expect(royalty.connect(addr1).deployToken(nullAddress, edition.address, 1, true))
                                    .to.emit(edition, "TransferSingle")
                                    .withArgs(royalty.address, addr1.address, ethers.constants.AddressZero, 1, 1);
                    });

                }); // end "deploying ETH"

                describe("deploying DAI", function() {
                    let expectedShares, expectedGenius, transferAmount, expectedReward, contractInitBal;
                    beforeEach(async function () {
                        transferAmount = daiValue;
                        await dai.connect(owner).transfer(royalty.address, transferAmount);
                        contractInitBal = await dai.balanceOf(royalty.address);

                        const dPrice = await vault.price(dai.address);
                        const shareRate = await miners.shareRate();

                        // calculate expected values
                        expectedReward = weightType == "low" ? 0 : contractInitBal.mul(PHI_DIV_10).div(PHI_PRECISION);
                        expectedGenius = ethers.BigNumber.from(10).pow(9)
                                        .mul(contractInitBal.sub(expectedReward)).div(dPrice);
                        expectedShares = geniusCalculator.calculateRewardShares(expectedGenius, 90, shareRate);

                    });

                    it("should create miner with correct amount of DAI collateral", async function() {
                        // get expected start day
                        const tempo = await calendar.getTempo();
                        const {timestamp} = await getCurrentBlockTimestamp(ethers);
                        const geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);
                        const expectedStartDay = geniusDay + 1;

                        // TODO -- confirm
                        const leftEightFlags = 192;
                        await expect(royalty.connect(addr1).deployToken(dai.address, edition.address, 1, true))
                                    .to.emit(miners, "MinerNew")
                                    .withArgs(royalty.address, 0, expectedStartDay, 90,
                                     expectedGenius, leftEightFlags, expectedShares);
                    });

                    it("should give correct reward", async function() {
                        // get init balances
                        const initBalance = await dai.balanceOf(addr1.address);
                        const rrBalance = await dai.balanceOf(royalty.address);

                        // contract should not start w/ zero balance
                        await expect(rrBalance, "rr balance should not be zero").to.not.equal(0);

                        // calculate reward
                        const expectedReward = weightType == "low" ? 0 : rrBalance.mul(PHI_DIV_10).div(PHI_PRECISION);

                        // deploy
                        await royalty.connect(addr1).deployToken(dai.address, edition.address, 1, true);

                        // get final balances
                        const finBalance = await dai.balanceOf(addr1.address);
                        const rrBalanceFinal = await dai.balanceOf(royalty.address);

                        // check that addr1 received expected rewards
                        await expect(finBalance, "should have received expected reward")
                                    .to.be.equal(initBalance.add(expectedReward));

                        // check that contract balance is 0
                        await expect(rrBalanceFinal, "rrBalanceFinal should be 0")
                                    .to.be.equal(0);
                    });

                    it("totalMiners increases by one", async function() {
                        const totalMinersInit = await royalty.totalMiners();
                        const tx = await royalty.connect(addr1).deployToken(dai.address, edition.address, 1, true);
                        const totalMinersFin = await royalty.totalMiners();

                        // totalMiners increases by one
                        await expect(totalMinersFin, "totalMiners should increase by 1")
                                    .to.be.equal(totalMinersInit + 1);
                    });

                    it("should burn the correct GENFT token", async function() {
                        // Prepare to verify the burn via TransferBatch event
                        await expect(royalty.connect(addr1).deployToken(dai.address, edition.address, 1, true))
                                    .to.emit(edition, "TransferSingle")
                                    .withArgs(royalty.address, addr1.address, ethers.constants.AddressZero, 1, 1);
                    });

                }); // end "deploying DAI"

                describe("deploying GENI", function() {
                    let rrBalance, expectedReward;
                    beforeEach(async function () {
                        await genius.connect(owner).transfer(royalty.address, geniusValue);
                        rrBalance = await genius.balanceOf(royalty.address);
                        expectedReward = weightType == "low" ? 0 : rrBalance.mul(PHI_DIV_10).div(PHI_PRECISION);
                    });

                    // TODO -- clarify if event should be tx.origin or msg.sender (currently msg.sender -- thus RR contract)
                    it("should proofOfBenevolence with correct amount of GENI, address", async function() {
                        // contract should not start w/ zero balance
                        await expect(rrBalance, "rr balance should not be zero").to.not.equal(0);

                        // calculated expected PoB
                        const amountForPoB = rrBalance.sub(expectedReward);

                        await expect(royalty.connect(addr1).deployToken(genius.address, edition.address, 1, true))
                                    .to.emit(genius, "ProofOfBenevolence")
                                    .withArgs(royalty.address, amountForPoB);
                    });

                    // TODO -- clarify expectations
                    it("should give correct reward", async function() {
                         // get balances
                        const initBalance = await genius.balanceOf(addr1.address);

                        // contract should not start w/ zero balance
                        await expect(rrBalance, "rr balance should not be zero").to.not.equal(0);

                        // deploy
                        await royalty.connect(addr1).deployToken(genius.address, edition.address, 1, true);

                        // get balances
                        const finBalance = await genius.balanceOf(addr1.address);
                        const rrBalanceFinal = await genius.balanceOf(royalty.address);

                        // check that addr1 received expected rewards
                        await expect(finBalance, "should have received expected reward")
                                    .to.be.equal(initBalance.add(expectedReward));

                        // check that contract balance is 0
                        await expect(rrBalanceFinal, "rrBalanceFinal should be 0")
                                    .to.be.equal(0);
                    });

                    it("totalMiners does not change", async function() {
                        const totalMinersInit = await royalty.totalMiners();
                        const tx = await royalty.connect(addr1).deployToken(genius.address, edition.address, 1, true);
                        const totalMinersFin = await royalty.totalMiners();

                        // totalMiners increases by one
                        await expect(totalMinersFin, "totalMiners should not change")
                                    .to.be.equal(totalMinersInit);
                    });

                    it("should burn the correct GENFT token", async function() {
                        // Prepare to verify the burn via TransferBatch event
                        await expect(royalty.connect(addr1).deployToken(genius.address, edition.address, 1, true))
                                    .to.emit(edition, "TransferSingle")
                                    .withArgs(royalty.address, addr1.address, ethers.constants.AddressZero, 1, 1);
                    });


                }); // end "deploying GENI"
            }); // end "Token Operations"
        }); // end scenario loop
    }); // end "deployToken Function"
}); // // end "Migration Contract"

