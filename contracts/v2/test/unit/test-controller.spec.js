// Test via: npx hardhat test contracts/v2/test/unit/test-auctions.spec.js
// or npx hardhat test contracts/v2/test/unit/test-auctions.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage, PackedNewGeniusMiner, ERC1618Supply, OwnerCappedDistGenius,
        MinerAccountStorage, TodayStorage, MinerStorage, PackedMintNft, PackedNewGeniusMinerMeta
      } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, advanceBlockchainTime, ownerCappedDistGenius,
        getCurrentBlockTimestamp, currentGeniusDayGivenTempo, getEventsByName, modifyAllContractsFile
} = require('../../utils/index.js');
const { PHI_CALCULATED, GENFT_READY_BLOCKS, PHI_PRECISION, PHI_NPOW_15, NULL_ADDRESS } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const { auctionTransferResults } = require("./calculatedResults/auctions.js")
const path = require('path');

require('dotenv').config();

describe("Controller Contract", function () {
    let gift, miners, genius, calendar, auctions, controller, vault;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;
    const nftId = 1;
    const nftQuantity = 2;


    before(async function () {
        let Gift, Miners, Genius;
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        const modifications = [
            { contractName: 'GENIUS_CONTRACT_TRUST', address: "0x9bAaB117304f7D6517048e371025dB8f89a8DbE5" },
//            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1" },
        ];
        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)


        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        const myContracts = await deployAll(false);

        dai = myContracts.v2.daiContract;
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        vault = myContracts.v2.vaultContractV2;
        nftContract = myContracts.v2.editionContractV2;
        controller = myContracts.v2.genftContractV2;

//        // deploy mock auction
//        auctions = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockAuctions.sol:MockAuctions', {signer: owner});
//        auctions = await auctions.deploy(); // Grantor address as parameters for grantor, treasury
//        await auctions.deployed();
//        console.log("auctions address.")
//        console.log(auctions.address);


        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        // advance a day to make colleral viable for auction (must wait a day)
        await advanceBlockchainTime(ethers.provider, 24*3600);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        await dai.transfer(addr2.address, daiBal.div(4));

        amountForMiner = ethers.BigNumber.from("1000000000000"); // daiBal.div(100000000000000); // daiBal.div(1000);

        // mint NFT with dev function
        await nftContract.freeMint(addr1.address, nftId, nftQuantity);

        // create miner
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            32768,                // flags (uint16)
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            NULL_ADDRESS,     // coAccess address
            0                 // unused2 (uint96)
        );

        packedNewGeniusMinerMeta = new PackedNewGeniusMinerMeta(addr1.address, amountForMiner);

        console.log("miners addy: ");
        console.log(miners.address)

        // give miners allowance to transfer
//        await genius.connect(addr1).approve(miners.address, amountForMiner);

        console.log({packedNewGeniusMiner})

        let tx = await miners.connect(addr1).newGeniusMiner(
            packedNewGeniusMiner,
            packedNewGeniusMinerMeta,
            "0x0000000000000000000000000000000000000000000000000000000000000000");


        // create collateral miner
        const packedNewGeniusCollateralMiner = new PackedNewGeniusMiner(
            dai.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            49152,                // flags (uint16) auctions: 32768; cAuctions: 49152
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            NULL_ADDRESS,     // coAccess address
            0                 // unused2 (uint96)
        );

        console.log("--------C");
        console.log({packedNewGeniusCollateralMiner})

        // approve vault to transfer dai
        await dai.approve(vault.address, amountForMiner);
        await dai.connect(addr1).approve(vault.address, amountForMiner);

        // create miner through vault
        tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusCollateralMiner);

        // save snapshot, which resets after each test
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });


    describe("abilitySummarizeDay function", function () {
        let ruAccess = 0;
        let treasuryAddress, minerKey, auctionIndex, highestBid;

        // offer miner for auction
//        const txOfferMiner = await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);

        // create a miner and then wait for x days
        // create a collateral miner (different version) and then wait for x days
        before(async function () {

        });

        it("gas fully refunded via genius", async function () {

            // Step 1: Capture ETH balance of addr1 before the transaction
            const beforeBalance = await genius.balanceOf(addr1.address);

            // Step 2: Call the gasTest function (which includes the fullGasRefund logic)
            const tx = await controller.connect(addr1).abilitySummarizeDay(nftId);
            await tx.wait(); // Wait for the transaction to be mined

            // Step 3: Capture ETH balance of addr1 after the transaction
            const afterBalance = await genius.balanceOf(addr1.address);

            // Step 4: Compare the balances to ensure they are within 100 wei of each other
            expect(afterBalance).to.be.closeTo(beforeBalance, 100, "Balance after refund is not within the expected range");

        });

        it("num PerformanceSummary events emitted correct", async function () {
// TODO -- calculate number of days correctly
            const expectedDays = 5;
            const tx = await controller.connect(addr1).abilitySummarizeDay(nftId);
            const txReceipt = await tx.wait();
            const myEvents = await getEventsByName(calendar, txReceipt, "PerformanceSummary");
            await expect(myEvents.length).to.be.equal(expectedDays);
        });


        // Assuming that the contract instance is `controller` and `vault`, and `addr1` is an account
        it("GasRefunded emitted with correct values", async function () {
            // Step 1: Estimate gas for the transaction
            const gasEstimate = await controller.connect(addr1).estimateGas.abilitySummarizeDay(nftId);

            // Step 2: Get the gas price
            const gasPrice = await ethers.provider.getGasPrice();

            // Step 3: Calculate expected gas paid
            const expectedGasPaid = gasEstimate.mul(gasPrice);

            // Step 4: Get the geniusPerEth value
            const geniusPerEth = await vault.geniusPer(NULL_ADDRESS);

            // Step 5: Calculate expected genius given
            const expectedGeniusGiven = expectedGasPaid.mul(geniusPerEth);

            // Step 6: Call the abilitySummarizeDay function
            const tx = await controller.connect(addr1).abilitySummarizeDay(nftId);
            const receipt = await tx.wait();

            // Step 7: Check the GasRefunded event
            await expect(tx)
                .to.emit(controller, "GasRefunded")
                .withArgs(
                    addr1.address,
                    expectedGasPaid,
                    expectedGeniusGiven
                );
        });

    }); // end "" function

}); // end "Controller Contract"



