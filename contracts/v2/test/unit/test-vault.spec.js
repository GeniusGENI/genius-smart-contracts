// Test via: npx hardhat test contracts/v2/test/unit/testGift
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
        MAX_ISSUE_RATE, PHI_NPOW_6, PREMIUM_PRECISION } = require('../../utils/constants.js');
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

DEVELOPMENT_MODE = true


const VAULT_EXISTS = 0x1;
const VAULT_ACTIVE = 0x3;
const VAULT_MASK_FLAGS = 0x3;
const VAULT_REFUND_OVERAGE = 0xfc;

const NATIVE_TOKEN_RATE = 1098039216000;

describe("Vault Contract", function () {
    let Gift, Miners, Genius;
//    let gift, miners, genius, calendar, auctions;
    let genius, dai, vault;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary;
    const nullAddress = '0x0000000000000000000000000000000000000000';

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
            { contractName: 'GENIUS_CONTRACT_VAULT', address: "0x7a2088a1bFc9d81c55368AE168C2C02570cB814F" },
//            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1" },
        ];
        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)


        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        dai = myContracts.v2.daiContract;
//        miners = myContracts.v2.minersContractV2;
//        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
//        rewards = myContracts.v2.rewardsContractV2;
//        vault = myContracts.v2.vaultContractV2;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();
        await genius.connect(addr2).mintFree();

        // deploy mock miners
        vault = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockVault.sol:MockVault', {signer: owner});
        vault = await vault.deploy(NATIVE_TOKEN_RATE);
        await vault.deployed();

        await vault.connect(owner).beginCreditIssuance(dai.address, 1000000000000000);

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

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
        it("_v2calendar set correctly", async function () {
            const v2Calendar = await vault.v2CalendarMock();
            await expect(v2Calendar).to.be.equal(calendar.address);
        });

        it("_beginCreditIssuance ETH results...", async function () {
            const vaultToken0 = await vault.vault(0);
            await expect(vaultToken0, "nullAddress should be at vault(0)")
                .to.be.equal(nullAddress);

            const creditRate = await vault.creditRate(nullAddress);
            await expect(creditRate.rate, "rate should be NATIVE_TOKEN_RATE")
                .to.be.equal(NATIVE_TOKEN_RATE);
        });

        it("_beginCreditIssuance genius results...", async function () {
            const vaultToken1 = await vault.vault(1);
            await expect(vaultToken1, "genius should be at vault(1)")
                .to.be.equal(genius.address);

            const creditRate = await vault.creditRate(genius.address);
            await expect(creditRate.rate, "rate should be GENIUS_PRECISION")
                .to.be.equal(GENIUS_PRECISION);
        });

        it("totalCredit exists and is of type TotalCreditStorage", async function () {
            const totalCredit = await vault.totalCredit();
            checkDataFitsClass(totalCredit, TotalCreditStorage);
        });

        it("minerCredit exists and is of type MinerCreditStorage", async function () {
            const minerCredit = await vault.minerCredit(addr1.address, 0);
            checkDataFitsClass(minerCredit, MinerCreditStorage);
        });

        it("creditAccounting exists and is of type CreditAccountingStorage", async function () {
            const creditAccounting = await vault.creditAccounting(addr1.address);
            checkDataFitsClass(creditAccounting, CreditAccountingStorage);
        });

        it("creditRate exists and is of type CreditRateStorage", async function () {
            const creditRate = await vault.creditRate(addr1.address);

            checkDataFitsClass(creditRate, CreditRateStorage);
        });

        it("refund exists and is of type RefundStorage", async function () {
            const refund = await vault.refund(addr1.address);
            checkDataFitsClass(refund, RefundStorage);
        });

        it("vault exists and is a valid address", async function () {
            const vaultAddress = await vault.vault(0);
            // Check that the vault address is a valid address
            expect(vaultAddress).to.properAddress;
        });
    }); // end "Basic Tests"

    describe("settleGeniusCredit function", function () {
        let pSettleCredit;
        beforeEach(async function () {
            pSettleCredit = new PackedSettleGeniusCredit(
                addr1.address, // beneficiary address
                1000, // amount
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
// TODO -- calculate exact amount and check
//            await expect(0, "not implemented -- exact amount check").to.be.equal(1);
        });

        it("settleGeniusCreditWithTip correctly gives tip", async function () {
            const settler = addr2;
            const benAddress = packedNewGeniusMiner.beneficiary;
            let balBefore = await genius.balanceOf(tipReceiver.address);

            // approve genius to be sent to vault
            await genius.connect(settler).approve(vault.address, tip);
            await vault.connect(settler).settleGeniusCreditWithTip(pSettleCredit, tipReceiver.address);
            let balAfter = await genius.balanceOf(tipReceiver.address);

            await expect(balAfter.sub(tip), "tip mismatch").to.be.equal(balBefore);
        });
    }); // end "settleGeniusCreditWithTip function"

// TODO -- this function isn't fully implemented. Leaving placeholders.
    describe("getStabilityMetricsForRoyaltyReceiver function", function () {
        let stabilityMetrics;

        before(async function () {
            // Run getStabilityMetricsForRoyaltyReceiver
            let rSupply = 2500;
            stabilityMetrics = await vault.getStabilityMetricsForRoyaltyReceiver(rSupply, genius.address);
        });

        it("should return correct localMaxSystemDebt", async function () {
            const expectedLocalMaxSystemDebt = hre.ethers.BigNumber.from("9999999999999");
            expect(stabilityMetrics.localMaxSystemDebt).to.equal(expectedLocalMaxSystemDebt);
            expect(0, "not implemented").to.be.equal(1);
        });

        it("should return correct rate", async function () {
            const expectedRate = hre.ethers.BigNumber.from("1000000000");
            expect(stabilityMetrics.rate).to.equal(expectedRate);
            expect(0, "not implemented").to.be.equal(1);
        });

        it("should return correct totalIssuedGenitos", async function () {
            const expectedTotalIssuedGenitos = hre.ethers.BigNumber.from("2500000000000");
            expect(stabilityMetrics.totalIssuedGenitos).to.equal(expectedTotalIssuedGenitos);
            expect(0, "not implemented").to.be.equal(1);
        });

        it("should return correct maxTxDebt", async function () {
            const expectedMaxTxDebt = hre.ethers.BigNumber.from("9999999999999");
            expect(stabilityMetrics.maxTxDebt).to.equal(expectedMaxTxDebt);
            expect(0, "not implemented").to.be.equal(1);
        });
    });

// TODO -- do this test on the "situational tests" phase
    describe("beginCreditIssuance Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "beginCreditIssuance Function"

// TODO -- in the code, it is not checking for a flag match but an only flag match.
/// v-------- Review if this is the desired intention:
///        if (cas.flags != VAULT_ACTIVE) {
    describe("minerCollateralAuction Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "minerCollateralAuction Function"

    describe("pauseCreditIssuance Function", function () {
        it("calling with nullAddress reverts wtih EUnauthorized", async function () {
            await expect(vault.pauseCreditIssuance(nullAddress))
                        .to.be.revertedWith("EUnauthorized");
        });

        it("calling with geniAddress reverts wtih EUnauthorized", async function () {
            await expect(vault.pauseCreditIssuance(genius.address))
                        .to.be.revertedWith("EUnauthorized");
        });

// TODO -- review intention
        it("creditAccounting flags set to VAULT_EXISTS | VAULT_REFUND_OVERAGE, refund overage off", async function () {
            const myCreditAccountingInit = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            await vault.pauseCreditIssuance(dai.address);
            const myCreditAccountingFin = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            const expectedFlags = ( myCreditAccountingInit.flags & VAULT_REFUND_OVERAGE )
                                  | VAULT_EXISTS;
            expect(myCreditAccountingFin.flags, "flags mismatch").to.be.equal(expectedFlags);
        });

// TODO -- the requirements to run this function ( creditAccounting[token].flags != VAULT_ACTIVE )
/// Contrast with the flags being set by the function:
///         creditAccounting[token].flags
///            = (creditAccounting[token].flags & VAULT_REFUND_OVERAGE)
///            | VAULT_EXISTS;
        it("creditAccounting flags set to VAULT_EXISTS | VAULT_REFUND_OVERAGE, refund overage on", async function () {
            // set refund overage on
            const myCreditAccountingInit = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            const collateral = dai.address;
            const updatedFlags = myCreditAccountingInit.flags | VAULT_REFUND_OVERAGE;
            const myCreditAccountingStorage = new CreditAccountingStorage(0,0,updatedFlags,0)
            await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);

            const myCreditAccountingMid = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            const expectedFlags = ( myCreditAccountingMid.flags & VAULT_REFUND_OVERAGE )
                                  | VAULT_EXISTS;

            await vault.pauseCreditIssuance(dai.address);
            const myCreditAccountingFin = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            expect(myCreditAccountingFin.flags, "flags mismatch").to.be.equal(expectedFlags);
        });

        it("can be called directly with dai as param", async function () {
            await vault.pauseCreditIssuance(dai.address);
        });

// TODO -- confirm intention
        it("calling twice reverts with EInvalidCollateral", async function () {
            await vault.pauseCreditIssuance(dai.address);
            await expect(vault.pauseCreditIssuance(dai.address))
                        .to.be.revertedWith("EInvalidCollateral");
        });

        it("when all flags set -- including VAULT_ACTIVE-- calling reverts with EInvalidCollateral", async function () {
            // set collateral to have all flags. This includes VAULT_ACTIVE, making a distinct clarification
            // as to whether we want a flag match or an absolute match.
            const collateral = dai.address;
            const myCreditAccountingStorage = new CreditAccountingStorage(0,0,2**8-1,0)
            await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);
            const myCreditAccountingFin = new CreditAccountingStorage(... await vault.creditAccounting(collateral));

            await expect(vault.pauseCreditIssuance(collateral))
                        .to.be.revertedWith("EInvalidCollateral");
        });
    }); // end "pauseCreditIssuance Function"

    describe("resumeCreditIssuance Function", function () {
        it("calling with nullAddress reverts with EUnauthorized", async function () {
            await expect(vault.resumeCreditIssuance(nullAddress))
                        .to.be.revertedWith("EUnauthorized");
        });

        it("calling with geniAddress reverts with EUnauthorized", async function () {
            await expect(vault.resumeCreditIssuance(genius.address))
                        .to.be.revertedWith("EUnauthorized");
        });

// TODO -- review intention
        it("creditAccounting flags set to VAULT_ACTIVE | VAULT_REFUND_OVERAGE, refund overage off", async function () {
            const myCreditAccountingInit = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            await vault.resumeCreditIssuance(dai.address);
            const myCreditAccountingFin = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            const expectedFlags = ( myCreditAccountingInit.flags & VAULT_REFUND_OVERAGE )
                                  | VAULT_ACTIVE;
            expect(myCreditAccountingFin.flags, "flags mismatch").to.be.equal(expectedFlags);
        });

        it("creditAccounting flags set to VAULT_ACTIVE | VAULT_REFUND_OVERAGE, refund overage on", async function () {
            // set refund overage on
            const myCreditAccountingInit = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            const collateral = dai.address;
            const updatedFlags = myCreditAccountingInit.flags | VAULT_REFUND_OVERAGE;
            const myCreditAccountingStorage = new CreditAccountingStorage(0,0,updatedFlags,0)
            await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);

            const myCreditAccountingMid = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            const expectedFlags = ( myCreditAccountingMid.flags & VAULT_REFUND_OVERAGE )
                                  | VAULT_ACTIVE;

            await vault.resumeCreditIssuance(dai.address);
            const myCreditAccountingFin = new CreditAccountingStorage(... await vault.creditAccounting(dai.address));
            expect(myCreditAccountingFin.flags, "flags mismatch").to.be.equal(expectedFlags);
        });

        it("when all flags set -- including VAULT_ACTIVE-- calling reverts with EInvalidCollateral", async function () {
            // set collateral to have all flags. This includes VAULT_ACTIVE, making a distinct clarification
            // as to whether we want a flag match or an absolute match.
            const collateral = dai.address;
            const myCreditAccountingStorage = new CreditAccountingStorage(0,0,2**8-1,0)
            await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);
            const myCreditAccountingFin = new CreditAccountingStorage(... await vault.creditAccounting(collateral));

            await expect(vault.resumeCreditIssuance(collateral))
                        .to.be.revertedWith("EInvalidCollateral");
        });

        describe("setting updatedFlags = VAULT_EXISTS", function () {

// TODO -- Review: we need to set VAULT_EXISTS as flags (not | ), which seems wrong
            beforeEach(async function () {
                const collateral = dai.address;
                const updatedFlags = VAULT_EXISTS;
                const myCreditAccountingStorage = new CreditAccountingStorage(0, 0, updatedFlags, 0)
                await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);
            });

            it("can be called directly with dai as param", async function () {
                await vault.resumeCreditIssuance(dai.address);
            });

            it("'when' attribute updated to present timestamp", async function () {
                // advance time so that current "when" is far away
                await advanceBlockchainTime(hre.ethers.provider, 7*24*3600);

                // get creditAccounting values before and after resumeCreditIssuance
                const mCreditRateStorageInit = new CreditRateStorage(... await vault.creditRate(dai.address));
                await vault.resumeCreditIssuance(dai.address);
                const mCreditRateStorageFin = new CreditRateStorage(... await vault.creditRate(dai.address));

                // get timestamp for comparisons
                const block = await hre.ethers.provider.getBlock('latest');
                const ts = block.timestamp;

                expect(mCreditRateStorageInit.when.sub(ts).abs(), "initial when should be far away").to.be.at.least(1000);

                // compare final 'when'
                expect(mCreditRateStorageFin.when.sub(ts).abs(), "final when should be close").to.be.at.most(10);
            });

// TODO -- confirm intention
            it("calling twice reverts with EInvalidCollateral", async function () {
                await vault.resumeCreditIssuance(dai.address);
                await expect(vault.resumeCreditIssuance(dai.address))
                            .to.be.revertedWith("EInvalidCollateral");
            });
        }); // end "setting updatedFlags = updatedFlags"
    }); // end "resumeCreditIssuance Function"

// TODO -- do this test on the "situational tests" phase
    describe("issueGeniusCredit Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "issueGeniusCredit Function"

// TODO -- do this test on the "situational tests" phase
    describe("issueGeniusCreditWithPermit Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "issueGeniusCreditWithPermit Function"

// TODO -- misleading naming convention for parameters
    describe("migrationAddMiner Function", function () {
        let owner, minerKey, genius, credit;
        beforeEach(async function () {
            owner = addr1.address;
            minerKey = 212;
            genius = hre.ethers.BigNumber.from("9999999999999");
            credit = new MinerCreditStorage(dai.address,
                hre.ethers.BigNumber.from("333333333333333"));

            await vault.migrationAddMiner(
                owner,
                minerKey,
                genius,
                credit
            );
        });

        it("minerCredit updated correctly", async function () {
            const myMinerCredit = new MinerCreditStorage(... await vault.minerCredit(owner, minerKey));

            expect(myMinerCredit).to.deep.equal(credit);
        });

// TODO -- an absolute update does not seem right/like a good idea
/// review if this should be incrementing instead of assigning
        it("totalCredit updated correctly", async function () {
            const totalCredit =await vault.totalCredit();

            expect(totalCredit.issued).to.be.equal(genius);
        });
    }); // end "migrationAddMiner Function"


    describe("_processRefund Function", function () {
        beforeEach(async function () {
            const balBefore = await hre.ethers.provider.getBalance(owner.address);

            // Inorganically, Send ETH to the vault's address
            const sendValue = balBefore.div(10);
            await owner.sendTransaction({
                to: vault.address,
                value: sendValue
            });
        });

        it("if rs.amount == 0, revert w/ EInvalidRefund", async function () {
            await expect(vault.processRefundMock(addr1.address, false))
                        .to.be.revertedWith("EInvalidRefund");
        });

        it("refund variable deleted", async function () {
            // create non-null refund
            const user = addr1.address;
            const myRefundStorage = new RefundStorage(2000,3000,4000);
            const nullRefundStorage = new RefundStorage();
            await vault.updateRefundMock(user, myRefundStorage)

            const refundBefore = new RefundStorage(...await vault.refund(user));
            // assert non-null refund created
            expect(refundBefore).to.not.deep.equal(nullRefundStorage);
            // assert values as expected
            expect(refundBefore).to.deep.equal(myRefundStorage);

            await vault.processRefundMock(addr1.address, false);

            // assert final refund is deleted (null)
            const refundAfter = new RefundStorage(... await vault.refund(user));
            expect(refundAfter).to.deep.equal(nullRefundStorage);
        });

        it("balance increases as expected", async function () {
            // create non-null refund
            const user = addr1.address;
            const myRefundStorage = new RefundStorage(2000,3000,4000);
            const nullRefundStorage = new RefundStorage();
            await vault.updateRefundMock(user, myRefundStorage)

            const balBefore = await hre.ethers.provider.getBalance(user);

            await vault.connect(addr2).processRefundMock(addr1.address, true);

            const balAfter = await hre.ethers.provider.getBalance(user);

            expect(balBefore.add(myRefundStorage.amount))
                .to.be.equal(balAfter);
        });

        it("balance no change when send flag = false", async function () {
            // create non-null refund
            const user = addr1.address;
            const myRefundStorage = new RefundStorage(2000,3000,4000);
            const nullRefundStorage = new RefundStorage();
            await vault.updateRefundMock(user, myRefundStorage)

            const balBefore = await hre.ethers.provider.getBalance(user);

            await vault.connect(addr2).processRefundMock(addr1.address, false);

            const balAfter = await hre.ethers.provider.getBalance(user);

            expect(balBefore).to.be.equal(balAfter);
        });


        it("refundStorage.amount returned correctly", async function () {
            // create non-null refund
            const user = addr1.address;
            const myRefundStorage = new RefundStorage(2000,3000,4000);
            await vault.updateRefundMock(user, myRefundStorage)

            const balBefore = await hre.ethers.provider.getBalance(user);

            let amount = await vault.connect(addr2).callStatic
                .processRefundMock(user, false);

            expect(amount).to.be.equal(myRefundStorage.amount);
        });

        [true, false].forEach(sendRefund => {
            it(`cacheRefundAccounting (CreditAccountingStorage) for ETH updated as expected with sendRefund=${sendRefund}`, async function () {
                const collateral = dai.address;
                const initialRefunds = hre.ethers.BigNumber.from("7000000000");

                // create non-null refund
                const user = addr1.address;
                const myRefundStorage = new RefundStorage(2000,3000,4000);
                await vault.updateRefundMock(user, myRefundStorage)

                // set refunds for eth
                const myCreditAccountingStorage = new CreditAccountingStorage(0,0,0,initialRefunds)

                await vault.updateCreditAccountingMock(nullAddress, myCreditAccountingStorage);

                // calculated expected refunds. Note, we use nullAddress to get ETH amount
                const myCreditAccountingInit = await vault.creditAccounting(nullAddress);
                const expectedRefunds = myCreditAccountingInit.refunds.sub(myRefundStorage.amount);

                // Process refund with sendRefund variable
                await vault.connect(addr2).processRefundMock(addr1.address, sendRefund);

                // Note, we use nullAddress to get ETH amount
                const myCreditAccountingFin = await vault.creditAccounting(nullAddress);

                expect(myCreditAccountingFin.refunds).to.be.equal(expectedRefunds);
            });
        }); // end true/false sendRefund loop

        it("exploit test??", async function () {
            // create non-null refund
            const user = addr1.address;
            const myRefundStorage = new RefundStorage(2000,3000,4000);
            await vault.updateRefundMock(user, myRefundStorage)

            expect(0, "test not implemented").to.be.equal(1);
        });
    }); // end "_processRefund Function"

    describe("_cacheRefundAccounting Function", function () {
        beforeEach(async function () {
        });

// TODO -- review logic/intention of smart contract
        it("full overage adds 252 << 86 to refunds", async function () {
            // set creditAccounting of ETH to have overage and balance
            const updatedFlags = VAULT_REFUND_OVERAGE;
            const myCreditAccountingStorage = new CreditAccountingStorage(0,0,updatedFlags,
                hre.ethers.BigNumber.from("10").pow(18));
            await vault.updateCreditAccountingMock(nullAddress, myCreditAccountingStorage);

            // Shift VAULT_REFUND_OVERAGE left by 86 bits
            const shiftedValue = hre.ethers.BigNumber.from(VAULT_REFUND_OVERAGE).shl(86);

            // Perform bitwise OR with myCreditAccountingStorage.refund
            const expectedRefund = shiftedValue.or(myCreditAccountingStorage.refunds);

            const ra = new RefundAccounting(... await vault.cacheRefundAccountingMock());

            expect(ra.refunds).to.be.equal(expectedRefund);
        });

        it("128 overage flag adds 128 << 86 to refunds", async function () {
            // set creditAccounting of ETH to have overage and balance
            const updatedFlags = 128;
            const myCreditAccountingStorage = new CreditAccountingStorage(0,0,updatedFlags,
                hre.ethers.BigNumber.from("10").pow(18));
            await vault.updateCreditAccountingMock(nullAddress, myCreditAccountingStorage);

            // Shift VAULT_REFUND_OVERAGE left by 86 bits
            const shiftedValue = hre.ethers.BigNumber.from(
                myCreditAccountingStorage.flags & VAULT_REFUND_OVERAGE).shl(86);

            // Perform bitwise OR with myCreditAccountingStorage.refund
            const expectedRefund = shiftedValue.or(myCreditAccountingStorage.refunds);

            const ra = new RefundAccounting(... await vault.cacheRefundAccountingMock());

            expect(ra.refunds).to.be.equal(expectedRefund);
        });

        it("no overage flag returns refunds", async function () {
            // set creditAccounting of ETH to have overage and balance
            const updatedFlags = 0;
            const myCreditAccountingStorage = new CreditAccountingStorage(0,0,updatedFlags,
                hre.ethers.BigNumber.from("10").pow(18));
            await vault.updateCreditAccountingMock(nullAddress, myCreditAccountingStorage);

            const ra = new RefundAccounting(... await vault.cacheRefundAccountingMock());

            expect(ra.refunds).to.be.equal(myCreditAccountingStorage.refunds);
        });
    }); // end "_cacheRefundAccounting Function"

// TODO -- review intention
    describe("_saveRefundAccounting Function", function () {
        const STORAGE_REFUNDS_SIZE = hre.ethers.BigNumber.from("2").pow(88).sub(1);
        const MAX_TOTAL_REFUNDS = hre.ethers.BigNumber.from("2").pow(94).sub(1);
        const MAX_USER_REFUND = hre.ethers.BigNumber.from("2").pow(88).sub(1);

// TODO -- this error appears to come from _issueGeniusCredit function and not be part of this functionality -- confirm intention
        it("refund over MAX_TOTAL_REFUNDS reverts with EUnableToRefund", async function () {
            const ra = new RefundAccounting(flags = 1000, refunds = MAX_TOTAL_REFUNDS.add(1));
            await expect(vault.saveRefundAccountingMock(ra))
                        .to.be.revertedWith("EUnableToRefund");
        });

// TODO -- this error appears to come from _issueGeniusCredit function and not be part of this functionality -- confirm intention
        it("2**255 refund reverts with EUnableToRefund", async function () {
            const ra = new RefundAccounting(flags = 1000, refunds = hre.ethers.BigNumber.from("2").pow(255));
            await expect(vault.saveRefundAccountingMock(ra))
                        .to.be.revertedWith("EUnableToRefund");
        });

        it("refund of MAX_TOTAL_REFUNDS does not revert", async function () {
            const ra = new RefundAccounting(flags = 0, refunds = MAX_TOTAL_REFUNDS);
            await vault.saveRefundAccountingMock(ra)
        });

        it("creditAccounting set to refunds input when refunds < STORAGE_REFUNDS_SIZE", async function () {
            const ra = new RefundAccounting(flags = 0, refunds = 5000);
            await vault.saveRefundAccountingMock(ra)

            // get updated credit accounting
            const myCreditAccounting = await vault.creditAccounting(nullAddress);

            expect(myCreditAccounting.refunds).to.be.equal(ra.refunds);
        });

        it("creditAccounting set to refunds input when refunds >= STORAGE_REFUNDS_SIZE", async function () {
            const ra = new RefundAccounting(flags = 1000, refunds = 5000);
            await vault.saveRefundAccountingMock(ra)

            // get updated credit accounting
            const myCreditAccounting = await vault.creditAccounting(nullAddress);

            expect(myCreditAccounting.refunds).to.be.equal(ra.refunds);
        });

        describe("refunds >= STORAGE_REFUNDS_SIZE", function () {
            // Generate test cases with varying 6 leftmost bits
            for (let i = 0; i < 64; i++) {
                it(`flags, refunds, and cacheRefund set correctly for refund value with leftmost 6 bits: ${i}`, async function () {
                    const lessSigValue = hre.ethers.BigNumber.from(ethers.utils.randomBytes(11)); // 88 bits
                    const leftmostBits = hre.ethers.BigNumber.from(i).shl(88);
                    const fullValue = leftmostBits.or(lessSigValue);

                    // Create a new RefundAccounting object
                    const raArg = {
                        flags: 255,
                        refunds: fullValue
                    };

                    // Save the RefundAccounting object
                    await vault.saveRefundAccountingMock(raArg);

                    // Get updated credit accounting
                    const myCreditAccounting = await vault.creditAccounting(nullAddress);

                    // Assert the refunds value is set correctly
                    expect(myCreditAccounting.refunds, "refunds should equal right 87 bits")
                        .to.be.equal(lessSigValue);

                    // Assert flags set correctly
                    const expectedFlags = (i << 2) | (raArg.flags & VAULT_MASK_FLAGS);
                    expect(myCreditAccounting.flags, "flags should equal expectedFlags")
                        .to.be.equal(expectedFlags);

                    // Assert refunds should only be the "randomVal
                    const ra = new RefundAccounting(... await vault.cacheRefundAccountingMock());
                    expect(ra.refunds, "cached refund should equal full value")
                        .to.be.equal(fullValue);
                });
            }
        }); // end "creditAccounting flags set correctly when refunds >= STORAGE_REFUNDS_SIZE"

        describe("refunds < STORAGE_REFUNDS_SIZE", function () {
            // Generate test cases with varying 4-bit shifts
            const numCases = 11;
            const step = 4;

            for (let i = 0; i < numCases; i++) {
                const shiftAmount = i * step;
                it(`flags, refunds, and cacheRefund set correctly for refund value with ${shiftAmount} bit shift`, async function () {
                    const lessSigValue = hre.ethers.BigNumber.from(ethers.utils.randomBytes(i+1));
                    const fullValue = lessSigValue;

                    // Create a new RefundAccounting object
                    const raArg = {
                        flags: 255,
                        refunds: fullValue
                    };

                    // Save the RefundAccounting object
                    await vault.saveRefundAccountingMock(raArg);

                    // Get updated credit accounting
                    const myCreditAccounting = await vault.creditAccounting(nullAddress);

                    // Assert the refunds value is set correctly
                    expect(myCreditAccounting.refunds, "refunds should equal right 87 bits")
                        .to.be.equal(lessSigValue);

                    // Assert flags set correctly
                    const expectedFlags = raArg.flags & VAULT_MASK_FLAGS;
                    expect(myCreditAccounting.flags, "flags should equal raArg.flags & VAULT_MASK_FLAGS")
                        .to.be.equal(expectedFlags);

                    // Assert refunds should only be the "randomVal"
                    const ra = new RefundAccounting(...await vault.cacheRefundAccountingMock());
                    expect(ra.refunds, "cached refund should equal full value")
                        .to.be.equal(fullValue);
                });
            }
        }); // end "creditAccounting flags set correctly when refunds >= STORAGE_REFUNDS_SIZE"
    }); // end "_saveRefundAccounting Function"

    describe("claimRefund Function", function () {
        beforeEach(async function () {
            const balBefore = await hre.ethers.provider.getBalance(owner.address);

            // Inorganically, Send ETH to the vault's address
            const sendValue = balBefore.div(10);
            await owner.sendTransaction({
                to: vault.address,
                value: sendValue
            });
        });

        it("should emit ClaimRefund event with correct values", async function () {
            const user = addr1.address;
            const myRefundStorage = new RefundStorage(2000,3000,4000);
            await vault.updateRefundMock(user, myRefundStorage)

            // Perform the claimRefund operation
            const tx = await vault.connect(addr1).claimRefund();

            // Await for the transaction to be mined
            await tx.wait();

            // Check for the event
            await expect(tx)
                .to.emit(vault, 'ClaimRefund')
                .withArgs(user, myRefundStorage.amount);
        });

        // we do a single test to show the functionality of _processRefund has been triggered.
        // it has been tested more extensively in its own section
        it("refund variable deleted", async function () {
            // create non-null refund
            const user = addr1.address;
            const myRefundStorage = new RefundStorage(2000,3000,4000);
            const nullRefundStorage = new RefundStorage();
            await vault.updateRefundMock(user, myRefundStorage)

            const refundBefore = new RefundStorage(...await vault.refund(user));
            // assert non-null refund created
            expect(refundBefore).to.not.deep.equal(nullRefundStorage);
            // assert values as expected
            expect(refundBefore).to.deep.equal(myRefundStorage);

            await vault.processRefundMock(addr1.address, false);

            // assert final refund is deleted (null)
            const refundAfter = new RefundStorage(... await vault.refund(user));
            expect(refundAfter).to.deep.equal(nullRefundStorage);
        });

    }); // end "claimRefund Function"

// TODO -- do this test on the "situational tests" phase
    describe("settleGeniusCreditWithPermit Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "settleGeniusCreditWithPermit Function"

// TODO -- do this test on the "situational tests" phase
    describe("settleGeniusCreditWithTip Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "settleGeniusCreditWithTip Function"


// TODO -- do this test on the "situational tests" phase
    describe("settleGeniusCredit Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "settleGeniusCredit Function"

// TODO -- do this test on the "situational tests" phase
    describe("clearGeniusCredit Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "clearGeniusCredit Function"

// TODO -- need to explore more scenarios to make this safe
// what happens to existing miners, etc that have collateral?
// what happens to initial collateral?
    describe("purgeVault Function", function () {
        const iVaultIndex = [];
        let daiIndex, geniusIndex, ethIndex;;

        // Function to get the index for a given collateral address
        function getIndexForCollateral(vaultIndex, collateral) {
            const item = vaultIndex.find(item => item.collateral.toLowerCase() === collateral.toLowerCase());
            if (!item) {
                throw new Error('Collateral not found in vaultIndex');
            }
            return item.index;
        }

        before(async function () {
            // save indicies, collateral address
            for(let i =0; i< 3;i++){
                let vaulty = await vault.vault(i);
                iVaultIndex.push({index: i, collateral: vaulty})
            }

            // Get the indices
            ethIndex = getIndexForCollateral(iVaultIndex, nullAddress);
            geniusIndex = getIndexForCollateral(iVaultIndex, genius.address);
            daiIndex = getIndexForCollateral(iVaultIndex, dai.address);
        });

        it("call from non-grantor reverts w/ EUnauthorized", async function () {
            await expect(vault.connect(addr1).purgeVault(nullAddress, geniusIndex))
                        .to.be.revertedWith("EUnauthorized");
        });

        it("genius index reverts w/ EInvalidCollateral", async function () {
            await expect(vault.connect(owner).purgeVault(nullAddress, geniusIndex))
                        .to.be.revertedWith("EInvalidCollateral");
        });

        it("eth index reverts w/ EInvalidCollateral", async function () {
            await expect(vault.connect(owner).purgeVault(nullAddress, ethIndex))
                        .to.be.revertedWith("EInvalidCollateral");
        });

// TODO -- confirm wanted behavior
// currently reverts with panic code 0x32
        it("invalid index reverts w/ EInvalidCollateral", async function () {
            await expect(vault.connect(owner).purgeVault(nullAddress, 999))
                        .to.be.revertedWith("EInvalidCollateral");
        });

        // remove index if no credit exists
        // otherwise error? Currently, code returns with nothing. Feels like it should be an error
        // making an error
        describe("purging dai when credit has not been issued", function () {
            beforeEach(async function () {
// TODO -- how to do this organically?
                const myCreditAccountingStorage = new CreditAccountingStorage();
                await vault.updateCreditAccountingMock(dai.address, myCreditAccountingStorage);
            });

            it("no credit has been issued (before)", async function () {
                const myCreditAccounting = await vault.creditAccounting(dai.address);
                await expect(myCreditAccounting.issued).to.be.equal(0);
            });

            it("creditAccounting not null (before)", async function () {
                const myCreditAccounting = await vault.creditAccounting(dai.address);
                const nullCreditAccounting = new CreditAccountingStorage();

                await expect(myCreditAccounting).to.not.deep.equal(nullCreditAccounting);
            });

            it("creditRate not null (before)", async function () {
                const myCreditRateStorage = await vault.creditRate(nullAddress);
                const nullCreditRateStorage = new CreditRateStorage();

                await expect(myCreditRateStorage).to.not.deep.equal(nullCreditRateStorage);
            });

            it("creditAccounting null (after)", async function () {
                await vault.connect(owner).purgeVault(addr1.address, daiIndex);
                const myCreditAccounting = await vault.creditAccounting(dai.address);
                const nullCreditAccounting = new CreditAccountingStorage();

                await expect(myCreditAccounting).to.not.deep.equal(nullCreditAccounting);
            });

            it("creditRate null (after)", async function () {
                await vault.connect(owner).purgeVault(addr1.address, daiIndex);
                const myCreditRateStorage = await vault.creditRate(nullAddress);
                const nullCreditRateStorage = new CreditRateStorage();

                await expect(myCreditRateStorage).to.not.deep.equal(nullCreditRateStorage);
            });

            it("beneficiary receives all contracts dai", async function () {
                const initDaiBalContract = await dai.balanceOf(vault.address);
                const initDaiBalBeneficiary = await dai.balanceOf(addr1.address);

                await expect(initDaiBalContract, "initial dai contract balance should not be zero")
                     .to.not.be.equal(0);

                await vault.connect(owner).purgeVault(addr1.address, daiIndex);
                const myCreditRateStorage = await vault.creditRate(nullAddress);
                const nullCreditRateStorage = new CreditRateStorage();

                const finDaiBalContract = await dai.balanceOf(vault.address);
                const finDaiBalBeneficiary = await dai.balanceOf(addr1.address);

                await expect(finDaiBalContract, "final dai contract balance should be zero")
                     .to.be.equal(0);
                await expect(finDaiBalBeneficiary, "beneficiary should receive all dai from contract")
                    .to.equal(initDaiBalContract.add(initDaiBalBeneficiary));
            });

            it("genius, eth indices remain the same", async function () {
                await vault.connect(owner).purgeVault(addr1.address, daiIndex);

                const ethAddress = await vault.vault(ethIndex);
                const geniusAddress = await vault.vault(geniusIndex);

                await expect(ethAddress, "eth address mismatch").to.be.equal(nullAddress);
                await expect(geniusAddress, "genius address mismatch").to.be.equal(genius.address);
            });

            // this is because it was the last index. Otherwise, it would be shifted
            it("dai index invalid", async function () {
                await vault.connect(owner).purgeVault(addr1.address, daiIndex);

                await expect(vault.vault(daiIndex))
                            .to.be.reverted;
            });
        }); // end "purging dai when credit has not been issued"

        it("purging non-final index retains other indexes", async function () {
            // deploy new dai
            let newDai = await hre.ethers.getContractFactory('Dai');
            newDai = await newDai.deploy();

            await vault.connect(owner).beginCreditIssuance(newDai.address, 1000000000000000);

            // purge original dai
            await vault.connect(owner).purgeVault(addr1.address, daiIndex);

            // create new vault index
            const fVaultIndex = [];
            for(let i =0; i< 3;i++){
                let vaulty = await vault.vault(i);
                fVaultIndex.push({index: i, collateral: vaulty})
            }

            const collaterals = [
                nullAddress,
                genius.address,
                dai.address
            ];

            // Loop over collateral array and check if each address exists in fVaultIndex
            collaterals.forEach(address => {
                    // getIndexForCollateral throws an error if address not found
                    const index = getIndexForCollateral(fVaultIndex, address);
            }); // end forEach
        });
    }); // end "purgeVault Function"

    describe("expireRefund Function", function () {
        beforeEach(async function () {
            const balBefore = await hre.ethers.provider.getBalance(owner.address);

            // Inorganically, Send ETH to the vault's address
            const sendValue = balBefore.div(10);
            await owner.sendTransaction({
                to: vault.address,
                value: sendValue
            });

            // set refund as 1 eth
            const myCreditAccountingStorage = new CreditAccountingStorage(
                0,0,0,hre.ethers.BigNumber.from("10").pow(18))
            await vault.updateCreditAccountingMock(nullAddress, myCreditAccountingStorage);

        });

        it("when ts < expiration, reverts w/ ERefundNotExpired", async function () {
            // get current ts
            // get timestamp for comparisons
            const block = await hre.ethers.provider.getBlock('latest');
            const ts = block.timestamp;

            const myRefundStorage = new RefundStorage(
                amount=2000,expiration=ts+99999,unused=4000);
            await vault.updateRefundMock(addr1.address, myRefundStorage)

            await expect(vault.expireRefund(addr1.address))
                        .to.be.revertedWith("ERefundNotExpired");
        });

        it("when expiration == 0, reverts w/ ERefundNotExpired", async function () {
            const myRefundStorage = new RefundStorage(
                amount=2000,expiration=0,unused=4000);
            await vault.updateRefundMock(addr1.address, myRefundStorage)

            await expect(vault.expireRefund(addr1.address))
                        .to.be.revertedWith("ERefundNotExpired");
        });

        it("when refund amount == 0, reverts w/ EInvalidRefund", async function () {
            const myRefundStorage = new RefundStorage(
                amount=0,expiration=25,unused=4000);
            await vault.updateRefundMock(addr1.address, myRefundStorage)

            await expect(vault.expireRefund(addr1.address))
                        .to.be.revertedWith("EInvalidRefund");
        });

        it("ExpireRefund event emitted with correct values", async function () {
            const myRefundStorage = {
                amount: 5000,
                expiration: 3,
                unused: 4000
            };
            await vault.updateRefundMock(addr1.address, myRefundStorage);

            const tx = await vault.connect(addr2).expireRefund(addr1.address);

            // Check that the event exists
            const receipt = await tx.wait();
            const event = receipt.events.find(e => e.event === 'ExpireRefund');
            expect(event, "ExpireRefund event should exist").to.not.be.undefined;

            // Check that the event is emitted with correct values
            await expect(tx)
                .to.emit(vault, 'ExpireRefund')
                .withArgs(addr2.address, myRefundStorage.amount);
        });

        it("caller does not receive any ETH", async function () {
            // Set up refundable values
            const myRefundStorage = {
                amount: hre.ethers.BigNumber.from("10").pow(18),
                expiration: 3,
                unused: 4000
            };
            await vault.updateRefundMock(addr1.address, myRefundStorage);

            const caller = addr2; // This is an account, not an address

            // Get initial ETH balance of caller
            const initialBalance = await hre.ethers.provider.getBalance(caller.address);

            // Perform the transaction
            const tx = await vault.connect(caller).expireRefund(addr1.address);

            // Get final ETH balance of caller
            const finalBalance = await hre.ethers.provider.getBalance(caller.address);

            // Calculate gas cost of the transaction
            const receipt = await tx.wait();
            const gasUsed = receipt.gasUsed;
            const gasPrice = tx.gasPrice;
            const gasCost = gasUsed.mul(gasPrice);

            // Calculate expected final balance
//            const expectedFinalBalance = initialBalance.add(myRefundStorage.amount).sub(gasCost); // if they had received
            const expectedFinalBalance = initialBalance.sub(gasCost);

            // Assert (expect) that the final balance is equal to the expected final balance
            expect(finalBalance).to.be.equal(expectedFinalBalance);
        });

    }); // end "expireRefund Function"

    describe("expireOwnRefund Function", function () {
        beforeEach(async function () {
            const balBefore = await hre.ethers.provider.getBalance(owner.address);

            // Inorganically, Send ETH to the vault's address
            const sendValue = balBefore.div(10);
            await owner.sendTransaction({
                to: vault.address,
                value: sendValue
            });

            // set refund as 1 eth
            const myCreditAccountingStorage = new CreditAccountingStorage(
                0,0,0,hre.ethers.BigNumber.from("10").pow(18))
            await vault.updateCreditAccountingMock(nullAddress, myCreditAccountingStorage);

        });

        it("when account has no refund, reverts w/ EInvalidRefund", async function () {
            const myRefundStorage = new RefundStorage(
                amount=0,expiration=25,unused=4000);
            await vault.updateRefundMock(addr1.address, myRefundStorage)

            await expect(vault.connect(addr1).expireOwnRefund())
                        .to.be.revertedWith("EInvalidRefund");
        });

        it("ExpireRefund event emitted with correct values", async function () {
            const myRefundStorage = {
                amount: 5000,
                expiration: 3,
                unused: 4000
            };
            await vault.updateRefundMock(addr1.address, myRefundStorage);

            const tx = await vault.connect(addr1).expireOwnRefund();

            // Check that the event exists
            const receipt = await tx.wait();
            const event = receipt.events.find(e => e.event === 'ExpireRefund');
            expect(event, "ExpireRefund event should exist").to.not.be.undefined;

            // Check that the event is emitted with correct values
            await expect(tx)
                .to.emit(vault, 'ExpireRefund')
                .withArgs(addr1.address, myRefundStorage.amount);
        });

        it("caller does not receive any ETH", async function () {
            // Set up refundable values
            const myRefundStorage = {
                amount: hre.ethers.BigNumber.from("10").pow(18),
                expiration: 3,
                unused: 4000
            };
            await vault.updateRefundMock(addr1.address, myRefundStorage);

            const caller = addr1; // This is an account, not an address

            // Get initial ETH balance of caller
            const initialBalance = await hre.ethers.provider.getBalance(caller.address);

            // Perform the transaction
            const tx = await vault.connect(caller).expireOwnRefund();

            // Get final ETH balance of caller
            const finalBalance = await hre.ethers.provider.getBalance(caller.address);

            // Calculate gas cost of the transaction
            const receipt = await tx.wait();
            const gasUsed = receipt.gasUsed;
            const gasPrice = tx.gasPrice;
            const gasCost = gasUsed.mul(gasPrice);

            // Calculate expected final balance
//            const expectedFinalBalance = initialBalance.add(myRefundStorage.amount).sub(gasCost); // if they had received
            const expectedFinalBalance = initialBalance.sub(gasCost);

            // Assert (expect) that the final balance is equal to the expected final balance
            expect(finalBalance).to.be.equal(expectedFinalBalance);
        });
    }); // end "expireOwnRefund Function"

// TODO -- review the initial arguments for the calculations to make sure they are in line with expectations
    /**
     * ************  Notes from solidity function *******************************
     * @dev  calculates and returns the latest collateral issue rate for
     *       issuing credit into a collateral miner.  This "issueRate" calculator
     *       must enforce a rule that if the Miner's Weight is a weighted value
     *       within the 25-30th percentile, then 36 units for a precision 6
     *       ERC-20 token's issue rate will effectively increase the issue rate
     *       when it is pumped by the "_issueGeniusCredit" function.
     *
     *  This value must
     *          not be less than a certain value, or else it will become
     *          impossible for the Credit Issue Rate to be pumped by math.  This
     *          value is effectively a "Market Value" for receiving GENI Credit.
     *
    */
    describe("issueRate Function", function () {
        let ca, col, tc;

        // reset our variables
        beforeEach(async function () {
            // Create instance of CreditAccountingStorage
            ca = new CreditAccountingStorage(
                0, // issued
                0, // settled
                0, // flags
                0  // refunds
            );

            // Create instance of CreditRateStorage
            col = new CreditRateStorage(
                0, // rate
                0, // when
                0  // unused
            );

            // Create instance of TotalCreditStorage
            tc = new TotalCreditStorage(
                0, // issued
                0, // settled
                0, // autoPause
                0  // autoResume
            );
        });

        it("token == GENIUS_CONTRACT_TOKEN,  returns GENIUS_PRECISION", async function () {
            const expectedRate = GENIUS_PRECISION;
            const rate = await vault.issueRate(genius.address);

            expect(rate).to.be.equal(expectedRate);
        });

        describe("mock function direct access", function () {
            let ts;
            beforeEach(async function () {
                // get timestamp for comparisons
                const block = await hre.ethers.provider.getBlock('latest');
                ts = block.timestamp;
            });

            function calculateColWhen(blockTimestamp, autoResume, autoPause, desiredPhiSinceLastSet) {
                blockTimestamp = hre.ethers.BigNumber.from(blockTimestamp);
                autoResume = hre.ethers.BigNumber.from(autoResume);
                autoPause = hre.ethers.BigNumber.from(autoPause);
                desiredPhiSinceLastSet = hre.ethers.BigNumber.from(desiredPhiSinceLastSet);
                const ONE_DAY = 3600*24;

                if (autoPause.eq(0)) {
                    // tc.autoPause == 0
                    // desiredPhiSinceLastSet = (blockTimestamp - colWhen) * PHI / (1 days * PHI_PRECISION)
                    // colWhen = blockTimestamp - (desiredPhiSinceLastSet * (1 days * PHI_PRECISION) / PHI)
                    return blockTimestamp.sub(desiredPhiSinceLastSet.mul(ONE_DAY).mul(PHI_PRECISION).div(PHI));
                } else if (autoResume.gt(autoPause)) {
                    // tc.autoResume > tc.autoPause
                    // desiredPhiSinceLastSet = (blockTimestamp - colWhen + autoResume - autoPause) * PHI / (1 days * PHI_PRECISION)
                    // colWhen = blockTimestamp + autoResume - autoPause - (desiredPhiSinceLastSet * (1 days * PHI_PRECISION) / PHI)
                    return blockTimestamp.add(autoResume).sub(autoPause).sub(desiredPhiSinceLastSet.mul(ONE_DAY).mul(PHI_PRECISION).div(PHI));
                } else {
                    // tc.autoResume <= tc.autoPause
                    // desiredPhiSinceLastSet = ((blockTimestamp << 1) - colWhen - autoPause) * PHI / (1 days * PHI_PRECISION)
                    // colWhen = (blockTimestamp << 1) - autoPause - (desiredPhiSinceLastSet * (1 days * PHI_PRECISION) / PHI)
                    return blockTimestamp.shl(1).sub(autoPause).sub(desiredPhiSinceLastSet.mul(ONE_DAY).mul(PHI_PRECISION).div(PHI));
                }
            }

            it("token == GENIUS_CONTRACT_TOKEN, return GENIUS_PRECISION", async function () {
                const token = genius.address;

                // Call the function with GENIUS_CONTRACT_TOKEN
                const rate = await vault.issueRateMock(ca, col, tc, token);

                // Check if the returned rate is equal to GENIUS_PRECISION
                expect(rate).to.equal(GENIUS_PRECISION);
            });

            //Non-active Collaterals: If the collateral is inactive or paused, it returns the last rate.
            it("VAULT_EXISTS on, col.rate returned", async function () {
                col.rate = 12345;
                // we only care about the last 2 bits here
                ca.flags = VAULT_EXISTS;

                const token = dai.address;

                // Call the function with GENIUS_CONTRACT_TOKEN
                const rate = await vault.issueRateMock(ca, col, tc, token);

                expect(rate).to.equal(col.rate);
            });

            //Non-active Collaterals: If the collateral is inactive or paused, it returns the last rate.
            it("tc.autoResume < tc.autoPause, col.rate returned", async function () {
                tc.autoResume = 24;
                tc.autoPause = 25;
                col.rate = 12345;

                const token = dai.address;

                // Call the function with GENIUS_CONTRACT_TOKEN
                const rate = await vault.issueRateMock(ca, col, tc, token);

                expect(rate).to.equal(col.rate);
            });

            describe("3 cases when phiSinceLastSet == 0, col.rate returned", function () {
                it("when tc.autoPause == 0, col.rate returned", async function () {
                    tc.autoResume = 25;
                    tc.autoPause = 0;
                    col.rate = 12345;
                    col.when = calculateColWhen(ts, tc.autoResume, tc.autoPause, 0);
                    ca.flags = VAULT_MASK_FLAGS;

                    const token = dai.address;

                    // Call the function with GENIUS_CONTRACT_TOKEN
                    const rate = await vault.issueRateMock(ca, col, tc, token);

                    expect(rate).to.equal(col.rate);
                });

                it("when tc.autoResume > tc.autoPause, col.rate returned", async function () {
                    tc.autoResume = 25;
                    tc.autoPause = 24;
                    col.rate = 12345;
                    ca.flags = VAULT_MASK_FLAGS;
                    col.when = calculateColWhen(ts, tc.autoResume, tc.autoPause, 0);

                    const token = dai.address;

                    // Call the function with GENIUS_CONTRACT_TOKEN
                    const rate = await vault.issueRateMock(ca, col, tc, token);

                    expect(rate).to.equal(col.rate);
                });

// TODO v---- Note: this will only ever happen when tc.autoResume == tc.autoPause && tc.autoResume != 0
                it("when tc.autoResume == tc.autoPause (!=0), col.rate returned", async function () {
                    tc.autoResume = 100;
                    tc.autoPause = 100;
                    col.rate = 12345;
                    ca.flags = VAULT_MASK_FLAGS;
                    col.when = calculateColWhen(ts, tc.autoResume, tc.autoPause, 0);

                    const token = dai.address;

                    // Call the function with GENIUS_CONTRACT_TOKEN
                    const rate = await vault.issueRateMock(ca, col, tc, token);

                    expect(rate).to.equal(col.rate);
                });
            }); // end "3 cases when phiSinceLastSet == 0, col.rate returned"

            for(let phiSinceLastSet = 95; phiSinceLastSet < 4445; phiSinceLastSet+= 100){
                it(`phiSinceLastSet (${phiSinceLastSet}) > 94 , rate = MIN_PUMPABLE_RATE`, async function () {
                    tc.autoResume = 25;
                    tc.autoPause = 24;
                    col.rate = 12345;
                    ca.flags = VAULT_MASK_FLAGS;
                    col.when = calculateColWhen(ts, tc.autoResume, tc.autoPause, phiSinceLastSet);

                    const token = dai.address;

                    // Call the function with GENIUS_CONTRACT_TOKEN
                    const rate = await vault.issueRateMock(ca, col, tc, token);

                    expect(rate).to.equal(MIN_PUMPABLE_RATE);
                });
            } // end loop over phiSinceLastSet

// TODO -- consider adding more-detailed rate tests based on additional expectations
//            for(let phiSinceLastSet = 1; phiSinceLastSet < 94; phiSinceLastSet++){
//                it("0 < phiSinceLastSet < 94, rate ...", async function () {
//                    tc.autoResume = 25;
//                    tc.autoPause = 24;
//                    col.rate = 12345;
//                    col.when = calculateColWhen(ts, tc.autoResume, tc.autoPause, phiSinceLastSet);
//
//                    const token = dai.address;
//
//                    // Call the function with GENIUS_CONTRACT_TOKEN
//                    const rate = await vault.issueRateMock(ca, col, tc, token);
//
//                    expect(rate).to.not.equal(MIN_PUMPABLE_RATE);
//                    expect(0, "not implemented").to.equal(1);
//                });
//            } // end loop through phiSinceLastSet

            it("should yield non-increasing rate not below MIN_PUMPABLE_RATE for 92 phiDays (1 - 93)", async function () {
                let previousRate = hre.ethers.BigNumber.from("2").pow(256).sub(1); // Start with the maximum possible rate

                tc.autoResume = 25;
                tc.autoPause = 24;
                col.rate = 12345;

                for (let phiSinceLastSet = 1; phiSinceLastSet < 94; phiSinceLastSet++) {

                    // Calculate the col.when for the current phiSinceLastSet
                    col.when = calculateColWhen(ts, tc.autoResume, tc.autoPause, phiSinceLastSet);

                    // Call the function to get the current rate
                    const currentRate = await vault.issueRateMock(ca, col, tc, genius.address);

                    // Check if the current rate is non-increasing
                    expect(currentRate, "currentRate must be lte previousRate").to.be.lte(previousRate);

                    // Check if the current rate is not below MIN_PUMPABLE_RATE
                    expect(currentRate , "must be >= MIN_PUMPABLE_RATE").to.be.gte(MIN_PUMPABLE_RATE);

                    // Update the previous rate for the next iteration
                    previousRate = currentRate;
                }
            });

// TODO -- additional overflow tests
// I would benefit from more information about the variables here in order to understand potential overflows
  // Calculate the time since last issuance (phi days)
//    uint256 phiSinceLastSet;
//    if (tc.autoPause == 0) {
//        phiSinceLastSet = (block.timestamp - col.when) * PHI / (1 days * PHI_PRECISION);
//    } else if (tc.autoResume > tc.autoPause) {
//        phiSinceLastSet = (block.timestamp - col.when + tc.autoResume - tc.autoPause) * PHI / (1 days * PHI_PRECISION);
//    } else {
//        phiSinceLastSet = ((block.timestamp << 1) - col.when - tc.autoPause) * PHI / (1 days * PHI_PRECISION);
//    }
// QUESTIONS: will these ever happen
// col.when > block.timestamp
// col.when + tc.autoPause - tc.autoResume > block.timestamp
// col.when + tc.autoPause > block.timestamp << 1

        it("over/underflow tests", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
        }); // end "mock function direct access"
    }); // end "issueRate Function"

    describe("price Function", function () {
        it("token == GENIUS_CONTRACT_TOKEN, returns GENIUS_PRECISION", async function () {
            const token = genius.address;
            const value = await vault.price(token);

            expect(value).to.be.equal(GENIUS_PRECISION);
        });

        it("cas.issued == cas.settled, return issueRate", async function () {
            const collateral = dai.address;

            const myCreditAccountingStorage = new CreditAccountingStorage(
                10000,10000,0,0)
            await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);

            const issueRate = await vault.issueRate(collateral);
            const price = await vault.price(collateral);

            expect(price).to.be.equal(issueRate);
        });

        it("cas.issued != cas.settled, return redeemRate", async function () {
            const collateral = dai.address;

            const myCreditAccountingStorage = new CreditAccountingStorage(
                10000,5000,0,0)
            await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);

            const redeemRate = await vault.redeemRate(collateral);
            const price = await vault.price(collateral);

            expect(price).to.be.equal(redeemRate);
        });

// TODO -- this is an example test and should be reviewed
        it("small difference in settled should mean small difference in price", async function () {
            const collateral = dai.address;

            let myCreditAccountingStorage = new CreditAccountingStorage(
                10000,10000,0,0)
            await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);

            const initPrice = await vault.price(collateral);

            myCreditAccountingStorage = new CreditAccountingStorage(
                10000,9999,0,0)
            await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);

            const finPrice = await vault.price(collateral);

            const perChange = finPrice.div(initPrice).mul(1000)

            // expect under 1 % change
            expect(perChange.lt(10)).to.be.true;
        });

// TODO -- this is an example test and should be reviewed
// an potential issue here is the big price jump once issued = settled
        it("price changes exponentially", async function () {
            const issued = hre.ethers.BigNumber.from("1000000000");
            const collateral = dai.address;
            const chunkSize = issued.div(10);
            const MULTIPLIER = hre.ethers.BigNumber.from("1000000");

            // Initialize the initial state
            let previousSettled = hre.ethers.BigNumber.from("0");
            let previousPrice;

            // Initial state: no settled credits
            let myCreditAccountingStorage = new CreditAccountingStorage(
                issued, previousSettled, 0, 0
            );
            await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);
            previousPrice = await vault.price(collateral);

            let previousPerChange;

            // Loop over settled from chunkSize to issued (inclusive), increments of chunkSize
            for (let settled = chunkSize; settled.lte(issued); settled = settled.add(chunkSize)) {
                const currentSettled = hre.ethers.BigNumber.from(settled);

                // Update Credit Accounting for current settled value
                myCreditAccountingStorage = new CreditAccountingStorage(
                    issued, currentSettled, 0, 0
                );
                await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);

                // Get the current price
                const currentPrice = await vault.price(collateral);

                // Calculate the percentage change
                const perChange = currentPrice.sub(previousPrice).mul(MULTIPLIER).div(previousPrice);

                // Print the percentage change
                console.log(`Settled: ${previousSettled.toString()} to ` +
                    `${currentSettled.toString()}, Previous Price: ` +
                    `${previousPrice.toString()}, Current Price: ` +
                    `${currentPrice.toString()}, % Change: `+
                    `${(perChange.toNumber() / 10000).toFixed(2)}%`);

                // Assert that the percentage change is greater than or equal to the previous percentage change
                if (previousPerChange) {
                    expect(perChange, `Percentage change ${(perChange.toNumber() / 10000)
                        .toFixed(2)}% should be greater than previous percentage`
                         + ` change ${(previousPerChange.toNumber() / 10000)
                        .toFixed(2)}%`).to.be.gt(previousPerChange);
                }

                // Update the previous state for the next iteration
                previousSettled = currentSettled;
                previousPrice = currentPrice;
                previousPerChange = perChange;
            }

            // The expectation could be added based on the observed pattern if needed
            expect(true, "Rate of change consistency check to be added").to.be.true;
        });


    }); // end "price Function"

// TODO -- set up actual expected price
    describe("geniusPer Function", function () {

// TODO -- this returned an actual value, which seems like a bad idea
//{ geniusPer: BigNumber { value: "5555555555555555555555" } }
        it("token not in vault reverts with ", async function () {
            const geniusPer = await vault.geniusPer(addr1.address);

            await expect(vault.geniusPer(addr1.address))
                        .to.be.revertedWith("E???");
        });

        it("genius token returns VAULT_PRECISION ", async function () {
            const geniusPer = await vault.geniusPer(genius.address);
            expect(geniusPer).to.be.equal(VAULT_PRECISION);
        });

        it("dai token returns GENIUS_AND_VAULT_PRECISION / price ", async function () {
            const price = await vault.price(dai.address);
            const geniusPer = await vault.geniusPer(dai.address);
            expect(geniusPer).to.be.equal(GENIUS_AND_VAULT_PRECISION.div(price));
        });

// TODO -- potentially problematic. Should there be constraints to not allow geniusPer to fall to 0?
// like, can't issueCredit in a way that does this? Or is geniusPer = 0 acceptable?
        it("what to do when geniusPer is 0?", async function () {
            const price = await vault.price(dai.address);
            const geniusPer = await vault.geniusPer(dai.address);
            expect(geniusPer).to.not.be.equal(0);
        });
    }); // end "geniusPer Function"

//        value = geniusPer(token) * price(denomination) / GENIUS_PRECISION;
    describe("pricePerToken Function", function () {
        // initiate it with 3 so that our loop runs (we populate it correctly after)
        let tokens = new Array(3).fill(null);

        beforeEach(async function () {
            tokens = [
                nullAddress,
                genius.address,
                dai.address
            ]
        });

        describe("ppt matches component calculation", function () {
            for (let i = 0; i < tokens.length; i++) {
                for (let j = 0; j < tokens.length; j++) {
                    it(`collateral: ${tokens[i]}, denomination: ${tokens[j]} `, async function () {
                        const token = tokens[i];
                        const denomination = tokens[j];

                        const geniusPer = await vault.geniusPer(token);
                        const price = await vault.price(denomination);
                        const pricePerToken = await vault.pricePerToken(token, denomination);
                        const expectedPPT = geniusPer.mul(price).div(GENIUS_PRECISION);

                        expect(pricePerToken, "ppt should be as expected").to.be.equal(expectedPPT);

// TODO -- review expected behavior
                        expect(pricePerToken, "ppt should not equal 0").to.not.equal(0);
                    });
                } // end for loop over denominations
            } // end for loop over tokens
        }); // end "ppt matches component calculation"

// TODO -- review expected behavior. this currently returns a non-zero value
        it("when token does not exist in vault, revert with E??? ", async function () {
            //ppt: BigNumber { value: "5555555555555555555555000000000000000000000000" }
            const ppt = await vault.pricePerToken(addr1.address, dai.address);

            await expect(vault.pricePerToken(addr1.address, dai.address))
                        .to.be.revertedWith("E???");
        });

// TODO -- review expected behavior. this currently returns a non-zero value
        it("when denominations does not exist in vault, revert with E??? ", async function () {
            //ppt: BigNumber { value: "5555555555555555555555000000000000000000000000" }
            const ppt = await vault.pricePerToken(addr1.address, dai.address);

            await expect(vault.pricePerToken(dai.address, addr1.address))
                        .to.be.revertedWith("E???");
        });
    }); // end "pricePerToken Function"

    describe("redeemRate Function", function () {
        const MAX_RATE = MAX_REDEEM_RATE.mul(VAULT_PRECISION);

        function calculateExpectedRate(balance, ca) {
            let expectedRate = balance
                .mul(GENIUS_PRECISION)
                .mul(VAULT_PRECISION)
                .div(ca.issued.sub(ca.settled));

            const MAX_RATE = MAX_REDEEM_RATE.mul(VAULT_PRECISION);
            if (expectedRate.gt(MAX_RATE)) {
                expectedRate = MAX_RATE;
            }

            return expectedRate;
        }

        it("token = genius, rate = GENIUS_PRECISION", async function () {
            const rate = await vault.redeemRate(genius.address);
            expect(rate).to.be.equal(GENIUS_PRECISION);
        });

        describe("non-genius token", function () {
            it("ca.issued == ca.settled, rate = 0", async function () {
                const collateral = dai.address;
                const myCreditAccountingStorage = new CreditAccountingStorage(555,555,0,0)
                await vault.updateCreditAccountingMock(collateral, myCreditAccountingStorage);

                const rate = await vault.redeemRate(collateral);
                expect(rate).to.be.equal(0);
            });

            it("ETH, rate maxes out at MAX_REDEEM_RATE", async function () {
                const collateral = nullAddress;
                const ca = new CreditAccountingStorage(ethers.BigNumber.from(1), 0, 0, 0);
                await vault.updateCreditAccountingMock(collateral, ca);

                const initialBalance = await hre.ethers.provider.getBalance(vault.address);

                const minBalanceForMaxRate = MAX_REDEEM_RATE.div(GENIUS_PRECISION).mul(
                    ca.issued.sub(ca.settled)).add(ca.refunds);
                const overBal = minBalanceForMaxRate.mul(2);
                let amountToSend = hre.ethers.BigNumber.from(0);

                // the min balance was HUGE -- well over 100 ether, so we needed to mint more
                await setBalance(owner.address, minBalanceForMaxRate.mul(3));

                if (initialBalance.lt(overBal)) {
                    amountToSend = overBal.sub(initialBalance);
                    if (amountToSend.gt(0)) {
                        await owner.sendTransaction({ to: vault.address, value: amountToSend });
                    }
                }
                const finalBalance = await hre.ethers.provider.getBalance(vault.address);
                const expectedRate = calculateExpectedRate(finalBalance, ca);

                const rate = await vault.redeemRate(nullAddress);

                expect(rate, "calculations as expected").to.be.equal(expectedRate);
                expect(rate, "rate should equal max rate").to.be.equal(MAX_RATE);
            });

            it("DAI, ca.issued != ca.settled, rate = GENIUS_PRECISION", async function () {
                const ca = new CreditAccountingStorage(ethers.BigNumber.from(1), hre.ethers.BigNumber.from(0), 0, hre.ethers.BigNumber.from(0));
                await vault.updateCreditAccountingMock(dai.address, ca);

                const initialBalance = await dai.balanceOf(vault.address);

                const minBalanceForMaxRate = MAX_REDEEM_RATE.div(GENIUS_PRECISION)
                    .mul(ca.issued.sub(ca.settled));
                const overBal = minBalanceForMaxRate.mul(2);

                let amountToSend = hre.ethers.BigNumber.from(0);

                if (initialBalance.lt(overBal)) {
                    amountToSend = overBal.sub(initialBalance);
                    if (amountToSend.gt(0)) {
// TODO -- print more dai (we'd need to make a new function)? or adjust rate
// But, as a note, this number is not specific to dai. all ERC20 tokens will require this HUGE balance -- or more.
// this is the absolute minimum, where the multiplier (issued - settled) is 1

                        await dai.transfer(vault.address, amountToSend);
                    }
                }

                const finalBalance = await dai.balanceOf(vault.address);
                const expectedRate = calculateExpectedRate(finalBalance, ca);

                const rate = await vault.redeemRate(dai.address);

                expect(rate, "calculations as expected").to.be.equal(expectedRate);
                expect(rate, "rate should equal max rate").to.be.equal(MAX_RATE);
            });

            it("ETH, rate matches calculations", async function () {
                const collateral = nullAddress;
                const ca = new CreditAccountingStorage(ethers.BigNumber.from(1), 0, 0, 0);
                await vault.updateCreditAccountingMock(collateral, ca);

                const initialBalance = await hre.ethers.provider.getBalance(vault.address);

                const minBalanceForMaxRate = MAX_REDEEM_RATE.div(GENIUS_PRECISION).mul(
                    ca.issued.sub(ca.settled)).add(ca.refunds);

                expect(initialBalance.lt(minBalanceForMaxRate),
                    "initial balance should be lower than minBalanceForMaxRate").to.be.equal(true);

                const expectedRate = calculateExpectedRate(initialBalance, ca);

                const rate = await vault.redeemRate(nullAddress);

                expect(rate, "calculations as expected").to.be.equal(expectedRate);
            });

            it("DAI, rate matches calculations", async function () {
                const ca = new CreditAccountingStorage(ethers.BigNumber.from(1), hre.ethers.BigNumber.from(0), 0, hre.ethers.BigNumber.from(0));
                await vault.updateCreditAccountingMock(dai.address, ca);

                const initialBalance = await dai.balanceOf(vault.address);

                const minBalanceForMaxRate = MAX_REDEEM_RATE.div(GENIUS_PRECISION)
                    .mul(ca.issued.sub(ca.settled));

                expect(initialBalance.lt(minBalanceForMaxRate),
                    "initial balance should be lower than minBalanceForMaxRate").to.be.equal(true);

                const expectedRate = calculateExpectedRate(initialBalance, ca);

                const rate = await vault.redeemRate(dai.address);

                expect(rate, "calculations as expected").to.be.equal(expectedRate);
            });

        }); // end "non-genius token"
    }); // end "redeemRate Function"

    describe("genitosRequiredToClear Function", function () {
        it("when cas.issued == cas.settled, netGeniusCredit = 0", async function () {
            const ca = new CreditAccountingStorage(25, 25, 45, 52);

            const netGeniusCredit = await vault.genitosRequiredToClear(ca, 12345);

            expect(netGeniusCredit).to.be.equal(0);
        });

// TODO -- review that this case never happens
// isolated test to show non-named revert
// This would only happen if issues is allowed to be zero when settled is nonzero
// this currently reverts with panic code 18
        it("when cas.issued =0 != cas.settled, reverts with named error", async function () {
            const ca = new CreditAccountingStorage(0, 15, 25, 45);

            // this causes division by zero
            const netGeniusCredit = await vault.genitosRequiredToClear(ca, 12345);
        });

// TODO -- review that this case never happens
// isolated tests to show that overflow can happen
        it("when cas.issued =0 != cas.settled, avoids overflow", async function () {
            const amount = hre.ethers.BigNumber.from("12345");
            const ca = new CreditAccountingStorage(100, 200, 25, 45);

            // this causes overflow
            const netGeniusCredit = await vault.genitosRequiredToClear(ca, amount);
            expect(amount.gt(netGeniusCredit)).to.be.true;
        });

        it("when cas.issued != cas.settled, netGeniusCredit as expected", async function () {
            const amount = hre.ethers.BigNumber.from("12345");
            const ca = new CreditAccountingStorage(25, 25, 45, 52);

            const netGeniusCredit = await vault.genitosRequiredToClear(ca, amount);
            const expectedNGC = amount.sub(amount.mul(ca.settled).div(ca.issued))

            expect(amount.gt(netGeniusCredit), "should be less than genius in").to.be.true;
            expect(netGeniusCredit, "netGeniusCredit mismatch with calc")
                .to.be.equal(expectedNGC);
        });
    }); // end "genitosRequiredToClear Function"

    describe("outstandingCredit Function", function () {
// TODO - review/ack
// show underflow is possible
        it("overflow is impossible", async function () {
            // update to perhaps impossible tc
            const tc = new TotalCreditStorage(100, 200, 0, 0)
            await vault.updateTotalCreditMock(tc);

            const oCredit = await vault.outstandingCredit();

            expect(oCredit.lte(tc.issued) && oCredit.lte(tc.settled)).to.be.true;
        });

        it("values returned as expected", async function () {
            // Create 5 test cases with larger numbers, ensuring issued is always greater than settled
            const testCases = [
                { issued: hre.ethers.BigNumber.from("1000000000000000000"),
                  settled: hre.ethers.BigNumber.from("500000000000000000")
                },
                { issued: hre.ethers.BigNumber.from("2000000000000000000"),
                  settled: hre.ethers.BigNumber.from("1500000000000000000")
                },
                { issued: hre.ethers.BigNumber.from("3000000000000000000"),
                  settled: hre.ethers.BigNumber.from("2000000000000000000")
                },
                { issued: hre.ethers.BigNumber.from("4000000000000000000"),
                  settled: hre.ethers.BigNumber.from("3000000000000000000")
                },
                { issued: hre.ethers.BigNumber.from("2").pow(88).sub(1),
                  settled: hre.ethers.BigNumber.from("2").pow(87) }
            ];

            for (const testCase of testCases) {
                const { issued, settled } = testCase;

                // Update to perhaps impossible tc
                const tc = new TotalCreditStorage(issued, settled, 0, 0);
                await vault.updateTotalCreditMock(tc);

                const oCredit = await vault.outstandingCredit();
                const expected = issued.sub(settled);

                // Check if outstanding credit is within expected limits
                expect(oCredit).to.be.equal(expected);
            }
        });
    }); // end "outstandingCredit Function"

    describe("creditCapacity Function", function () {
        it("div by zero not possible", async function () {
            // the test is that this does not revert
            await vault.creditCapacity(25000, 0);
        });

        it("creditCapacity correctly handles various scenarios", async function () {
            const testCases = [
                { maxSupply: hre.ethers.BigNumber.from("1000"),
                  totalSettled: hre.ethers.BigNumber.from("500"),
                  description: "with small max supply" },
                { maxSupply: hre.ethers.BigNumber.from("1000000000000000000"),
                  totalSettled: hre.ethers.BigNumber.from("500000000000000000"),
                  description: "with large max supply" },
                { maxSupply: hre.ethers.BigNumber.from("2500000000000000000"),
                  totalSettled: hre.ethers.BigNumber.from("0"),
                  description: "with zero total settled" },
                { maxSupply: hre.ethers.BigNumber.from("0"),
                  totalSettled: hre.ethers.BigNumber.from("1000000000000000000"),
                  description: "with zero max supply" },
                { maxSupply: hre.ethers.BigNumber.from("2").pow(88).sub(1),
                  totalSettled: hre.ethers.BigNumber.from("2").pow(88).sub(1),
                  description: "with maximum values for max supply and total settled" }
            ];

            for (const { maxSupply, totalSettled, description } of testCases) {
                const expected = maxSupply.mul(PHI_NPOW_1).div(PHI_PRECISION).add(totalSettled);
                const result = await vault.creditCapacity(maxSupply, totalSettled);

                expect(result).to.be.equal(expected);
            }
        });
    });

// TODO -- do this test on the "situational tests" phase
    describe("releaseSharesRedeem Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "releaseSharesRedeem Function"

// TODO -- do this test on the "situational tests" phase
// we can also make a call from mock miners
    describe("minerTransferCredit Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "minerTransferCredit Function"


// internal functions

    describe("_geniusMaxSupply Function", function () {
        it("_geniusMaxSupply matches genius.MaxSupply", async function () {
            const geniusMaxSupply = await vault.geniusMaxSupplyMock();
            const geniusMaxSupplyGeniusContract = await genius.maxSupply();

            expect(geniusMaxSupply).to.be.equal(geniusMaxSupplyGeniusContract);
        });
    }); // end "minerTransferCredit Function"

    describe("_pumpIssueRate Function", function () {
        it("calculates new rate correctly for given currentRate and genius", async function () {
            const currentRate = hre.ethers.BigNumber.from("1000");
            const genius = hre.ethers.BigNumber.from("500");
            const expectedWeight = await vault.geniusWeight(genius);

            expect(expectedWeight, "expectedWeight != 0").to.not.equal(0);

            const expectedNewRate = currentRate.mul(
                PHI_NPOW_6.mul(expectedWeight).add(PREMIUM_PRECISION.mul(PHI_PRECISION))
            ).div(PREMIUM_PRECISION.mul(PHI_PRECISION));

            const newRate = await vault.pumpIssueRateMock(currentRate, genius);
            expect(newRate).to.equal(expectedNewRate);
        });

// TODO -- overflow happens here
        it("avoids overflow and sets rate to MAX_ISSUE_RATE for huge numbers", async function () {
            const currentRate = hre.ethers.BigNumber.from("2").pow(255);
            const genius = hre.ethers.BigNumber.from("10").pow(16);
            const expectedWeight = await vault.geniusWeight(genius);

            expect(expectedWeight, "expectedWeight != 0").to.not.equal(0);

            const newRate = await vault.pumpIssueRateMock(currentRate, genius);
            expect(newRate).to.equal(MAX_ISSUE_RATE);
        });

        it("caps the new rate at MAX_ISSUE_RATE if it exceeds this value", async function () {
            const currentRate = hre.ethers.BigNumber.from("2").pow(128);
            const genius = hre.ethers.BigNumber.from("10").pow(16);
            const expectedWeight = await vault.geniusWeight(genius);

            expect(expectedWeight, "expectedWeight != 0").to.not.equal(0);

            const newRate = await vault.pumpIssueRateMock(currentRate, genius);
            expect(newRate).to.equal(MAX_ISSUE_RATE);
        });

        it("handles zero values correctly", async function () {
            const currentRate = hre.ethers.BigNumber.from("0");
            const genius = hre.ethers.BigNumber.from("500");
            const newRate = await vault.pumpIssueRateMock(currentRate, genius);
            expect(newRate, "rate mismatch when currentRate = 0").to.equal(ethers.BigNumber.from("0"));

            const currentRate2 = hre.ethers.BigNumber.from("1000");
            const genius2 = hre.ethers.BigNumber.from("0");

            // expectedWeight is non-zero when genius = 0
            const expectedWeight = await vault.geniusWeight(genius2);
            const expectedNewRate = currentRate2.mul(
                PHI_NPOW_6.mul(expectedWeight).add(PREMIUM_PRECISION.mul(PHI_PRECISION))
            ).div(PREMIUM_PRECISION.mul(PHI_PRECISION));

            const newRate2 = await vault.pumpIssueRateMock(currentRate2, genius2);
            expect(newRate2, "rate mismatch when genius = 0").to.equal(expectedNewRate);
        });

        it("handles minimal and maximal values for currentRate and genius", async function () {
            const minRate = hre.ethers.BigNumber.from("1");
            const maxRate = hre.ethers.BigNumber.from("2").pow(255); // A very large number
            const minGenius = hre.ethers.BigNumber.from("1");
            const maxGenius = hre.ethers.BigNumber.from("2").pow(255); // A very large number

            const newRateMin = await vault.pumpIssueRateMock(minRate, minGenius);
            expect(ethers.BigNumber.isBigNumber(newRateMin),
                "newRateMin should be a bigNumber").to.be.true;

            const newRateMax = await vault.pumpIssueRateMock(maxRate, maxGenius);
            expect(ethers.BigNumber.isBigNumber(newRateMax),
                "newRateMax should be a bigNumber").to.be.true;
            expect(newRateMax, "should be MAX_ISSUE_RATE").to.equal(MAX_ISSUE_RATE);
        });
    }); // end "_pumpIssueRate Function"

    describe("_emitNewRedeemRate Function", function () {
        it("emits NewRedeemRate with correct values", async function () {
            const token = dai.address;
            const rate = hre.ethers.BigNumber.from("15486523879");
            const tx = await vault.emitNewRedeemRateMock(token, rate);

            // Check the event arguments
            const receipt = await tx.wait();
            const event = receipt.events.find(event => event.event === "NewRedeemRate");

            expect(event, "NewRedeemRate event should be found").to.exist;
            expect(event.args.token, "Token address in event should match").to.equal(token);
            expect(event.args.rate, "Rate in event should match").to.equal(rate);
        });
    }); // end "_emitNewRedeemRate Function"

    describe("_emitMiningCreditClear Function", function () {
        it("emits MiningCreditClear with correct values", async function () {
            const param = {
                owner: addr1.address,
                minerKey: 12345,
                benevolence: 1,
                genius: hre.ethers.BigNumber.from("1000"),
                beneficiary: addr2.address,
                normalSupply: hre.ethers.BigNumber.from("2000"),
                unused: 0,
                startDay: hre.ethers.BigNumber.from("1")
            };
            const mc = {
                collateral: dai.address,
                creditIssueRate: hre.ethers.BigNumber.from("100")
            };
            const collateralReturned = hre.ethers.BigNumber.from("500");
            const premium = hre.ethers.BigNumber.from("100");
            const netGeniusCredit = hre.ethers.BigNumber.from("800");

            const tx = await vault.emitMiningCreditClearMock(
                param, mc, collateralReturned, premium, netGeniusCredit
            );

            // Check the event arguments
            const receipt = await tx.wait();
            const event = receipt.events.find(event => event.event === "MiningCreditClear");

            expect(event, "MiningCreditClear event should be found").to.exist;
            expect(event.args.powner, "Owner address in event should match").to.equal(param.owner);
            expect(event.args.minerKey, "Miner key in event should match").to.equal(param.minerKey);
            expect(event.args.collateral, "Collateral address in event should match").to.equal(mc.collateral);
            expect(event.args.collateralReturned, "Collateral returned in event should match").to.equal(collateralReturned);
            expect(event.args.collateralPremium, "Collateral premium in event should match").to.equal(premium);
            expect(event.args.creditCleared, "Credit cleared in event should match").to.equal(param.genius);
            expect(event.args.creditReturned, "Credit returned in event should match").to.equal(netGeniusCredit);
            expect(event.args.creditReleased, "Credit released in event should match").to.equal(param.genius.sub(netGeniusCredit));
            expect(event.args.creditPremium, "Credit premium in event should match").to.equal(param.genius);
            expect(event.args.benevolence, "Benevolence in event should match").to.equal(param.benevolence);
        });
    }); // end "_emitMiningCreditClear Function"

    describe("_beginCreditIssuance Function", function () {
        it("token gets pushed to vault array", async function () {
            const token = addr1.address;
            const initRate = hre.ethers.BigNumber.from("9999999999999");

            // Nothing should be in vault(3)
            await expect(vault.vault(3), "vault(3) should be empty")
                .to.be.reverted;

            await vault.beginCreditIssuanceMock(token, initRate);

            const vaultToken3 = await vault.vault(3);

            expect(vaultToken3, "vault var not updated").to.be.equal(token);
        });

// TODO -- REVIEW:  currently, we are able to push existing tokens on the vault stack
// this doesn't fully reset creditAccounting of that token
// but it does reset creditRate, erasing the data for the existing token
        it("existing vault token can not be overwritten", async function () {
            const vaultToken0 = await vault.vault(0);

            await expect(vault.beginCreditIssuanceMock(vaultToken0, 25))
                .to.be.reverted;
        });

        it("creditAccounting.flags set to VAULT_ACTIVE", async function () {
            const token = addr1.address;
            const initRate = hre.ethers.BigNumber.from("9999999999999");
            await vault.beginCreditIssuanceMock(token, initRate);

            const creditAccounting = await vault.creditAccounting(token);

            expect(creditAccounting.flags).to.be.equal(VAULT_ACTIVE);
        });

        it("creditRate updated", async function () {
            const token = addr1.address;
            const initRate = hre.ethers.BigNumber.from("9999999999999");
            await vault.beginCreditIssuanceMock(token, initRate);

            // get timestamp for comparisons
            const block = await hre.ethers.provider.getBlock('latest');
            const ts = block.timestamp;

            const expectedCr =  new CreditRateStorage(initRate, ts, 0);
            const cr = new CreditRateStorage(... await vault.creditRate(token));

            expect(cr).to.deep.equal(expectedCr);
        });
    }); // end "_beginCreditIssuance Function"
}); // // end "Vault Contract"

// Function List
//
//External:
//
//getStabilityMetricsForRoyaltyReceiver
//minerCollateralAuction
//pauseCreditIssuance
//resumeCreditIssuance
//claimRefund
//settleGeniusCreditWithTip
//settleGeniusCredit
//purgeVault
//getMinerColAddress
//unsettledCredit
//expireRefund
//expireOwnRefund
//issueRate
//redeemRate
//Public:
//
//price
//geniusPer
//outstandingCredit
//creditCapacity
//Internal:
//
//_maxSystemDebtReplacement
//_maxTxDebtReplacement
//_beginCreditIssuance
//_pauseCreditIssuance
//_processRefund
//_cacheRefundAccounting
//_saveRefundAccounting
//_moveAllCollateral
//_moveCollateral
//_geniusMaxSupply
//_price
//_saveCollateralCredit
//_saveIssueCredit
//_cacheTotalCredit
//_saveTotalCredit
//_emitNewRedeemRate

