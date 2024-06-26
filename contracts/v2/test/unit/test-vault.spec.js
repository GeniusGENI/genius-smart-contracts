// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedSettleGeniusCredit, PackedNewGeniusMiner, TotalCreditStorage, RefundStorage,
        MinerCreditStorage, CreditAccountingStorage, CreditRateStorage
       } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares, modifyAllContractsFile,
        checkDataFitsClass} = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
//const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
//      } = require("./calculatedResults/calendar")
const path = require('path');
//const { parse } = require("../../utils");


require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;
const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;
const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);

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
//        calendar = myContracts.v2.calendarContractV2;
//        rewards = myContracts.v2.rewardsContractV2;
//        vault = myContracts.v2.vaultContractV2;

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();
        await genius.connect(addr2).mintFree();

//        // advance a day to make colleral viable for auction (must wait a day)
//        await advanceBlockchainTime(ethers.provider, 24*3600);
//
//        await vault.connect(geniusOAWallet)
//             .beginCreditIssuance(dai.address, 1000000000000000);

        // deploy mock miners
        vault = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockVault.sol:MockVault', {signer: owner});
        vault = await vault.deploy(1098039216000);
        await vault.deployed();
//        console.log(vault.address)

//    const grantor = await geniusContractV2.grantor();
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

        it("_v2calendar set correctly", async function () {
            await expect(0, "not implemented").to.be.equal(1);
        });

        it("_beginCreditIssuance ETH results...", async function () {
            await expect(0, "not implemented").to.be.equal(1);
        });

        it("_beginCreditIssuance genius results...", async function () {
            await expect(0, "not implemented").to.be.equal(1);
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
            console.log({creditAccounting})
            checkDataFitsClass(creditAccounting, CreditAccountingStorage);
        });

        it("creditRate exists and is of type CreditRateStorage", async function () {
            const creditRate = await vault.creditRate(addr1.address);
            console.log({creditRate})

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
            // TODO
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
            const expectedLocalMaxSystemDebt = ethers.BigNumber.from("9999999999999");
            expect(stabilityMetrics.localMaxSystemDebt).to.equal(expectedLocalMaxSystemDebt);
            expect(0, "not implemented").to.be.equal(1);
        });

        it("should return correct rate", async function () {
            const expectedRate = ethers.BigNumber.from("1000000000");
            expect(stabilityMetrics.rate).to.equal(expectedRate);
            expect(0, "not implemented").to.be.equal(1);
        });

        it("should return correct totalIssuedGenitos", async function () {
            const expectedTotalIssuedGenitos = ethers.BigNumber.from("2500000000000");
            expect(stabilityMetrics.totalIssuedGenitos).to.equal(expectedTotalIssuedGenitos);
            expect(0, "not implemented").to.be.equal(1);
        });

        it("should return correct maxTxDebt", async function () {
            const expectedMaxTxDebt = ethers.BigNumber.from("9999999999999");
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

    describe("minerCollateralAuction Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "minerCollateralAuction Function"

    describe("pauseCreditIssuance Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "pauseCreditIssuance Function"

    describe("resumeCreditIssuance Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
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

// TODO -- this function looks like it is not fully implemented
    describe("migrationAddMiner Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "migrationAddMiner Function"

    describe("claimRefund Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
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

    describe("purgeVault Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "purgeVault Function"

    describe("expireRefund Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "expireRefund Function"

    describe("expireOwnRefund Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "expireOwnRefund Function"

    describe("issueRate Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "issueRate Function"

    describe("price Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "price Function"

    describe("geniusPer Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "geniusPer Function"

    describe("pricePerToken Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "pricePerToken Function"

    describe("redeemRate Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "redeemRate Function"

    describe("genitosRequiredToClear Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "genitosRequiredToClear Function"

    describe("outstandingCredit Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "outstandingCredit Function"

    describe("creditCapacity Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "creditCapacity Function"

// TODO -- do this test on the "situational tests" phase
    describe("releaseSharesRedeem Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "releaseSharesRedeem Function"

    describe("minerTransferCredit Function", function () {
        it("test1", async function () {
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "minerTransferCredit Function"


// internal functions

//_cacheRefundAccounting
//_saveRefundAccounting
//_geniusMaxSupply
//_pumpIssueRate
//_emitNewRedeemRate
//_emitMiningCreditClear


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

