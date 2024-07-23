// Test via: npx hardhat test contracts/v2/test/unit/test-collateral-auctions.spec.js
// or npx hardhat test contracts/v2/test/unit/test-collateral-auctions.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage, PackedNewGeniusMiner, ERC1618Supply, OwnerCappedDistCredit,
        MinerAccountStorage, TodayStorage, MinerStorage, MinerCollateralAuctionStorage,
        MinerOwnershipStorage } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, advanceBlockchainTime, ownerCappedDistCredit,
        getCurrentBlockTimestamp, currentGeniusDayGivenTempo, analyzeAndPrintEvents, GeniusCalculator,
        getEventsByName, modifyAllContractsFile} = require('../../utils/index.js');
const { PHI_CALCULATED, GENFT_READY_BLOCKS, PHI_NPOW_5, PHI_PRECISION, GENIUS_PRECISION,
        NULL_ADDRESS, PHI_NPOW_15
        } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const { auctionTransferResults } = require("./calculatedResults/auctions.js")
const path = require('path');

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

describe("Collateral Auctions Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, cAuctions, vault, dai,
    nftContract, controller, rewardsContract, royalty, v2Contracts;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;

    const nftId = 1;
    const nftValue = 10;

    const geniusCalculator = new GeniusCalculator();

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        const modifications = [
//            { contractName: 'GENIUS_CONTRACT_AUCTIONS', address: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f" },
            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0x4A679253410272dd5232B3Ff7cF5dbB88f295319" },
//            { contractName: 'GENIUS_CONTRACT_TRUST', address: "0x9bAaB117304f7D6517048e371025dB8f89a8DbE5" },
//            { contractName: 'GENIUS_CONTRACT_NFT_ROYALTIES', address: "0x95bD8D42f30351685e96C62EDdc0d0613bf9a87A" }
        ];

        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)


        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        cAuctions = myContracts.v2.collateralAuctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        vault = myContracts.v2.vaultContractV2
        dai = myContracts.v2.daiContract;
        controller = myContracts.v2.genftContractV2;
        nftContract = myContracts.v2.editionContractV2;
        trustManager = myContracts.v2.trustManagerContractV2;
        royalty = myContracts.v2.royaltyReceiverContractV2;
        v2Contracts = myContracts.v2;

        // deploy mock auction
        cAuctions = await hre.ethers.getContractFactory(
            'contracts/v2/contracts/mock/MockCollateralAuctions.sol:MockCollateralAuctions',
             {signer: owner});
        cAuctions = await cAuctions.deploy(); // Grantor address as parameters for grantor, treasury
        await cAuctions.deployed();

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        // advance a day to make colleral viable for auction (must wait a day)
        await advanceBlockchainTime(ethers.provider, 24*3600);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.connect(owner)
            .transfer(addr1.address, daiBal.div(4));
        await dai.connect(owner)
            .transfer(addr2.address, daiBal.div(4));

        amountForMiner = 1000000// daiBal.div(10000000); // daiBal.div(1000);

        // mint NFT with dev function
        await nftContract.freeMint(addr1.address, nftId, nftValue);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        packedNewGeniusMiner = new PackedNewGeniusMiner(
            dai.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            49152,                // flags (uint16) auctions: 32768; cAuctions: 49152
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            NULL_ADDRESS,     // coAccess address
            0                 // unused2 (uint96)
        );

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });


    describe("getMinBid function", function () {

        it("min bid equals highestBid when highestBidder == NULL_ADDRESS ", async function () {
            let myMas = new MinerCollateralAuctionStorage();
            myMas.highestBid = 100;

            console.log({myMas});
            console.log(cAuctions.address)

            let minBid = await cAuctions.getMinBidMock(myMas);
            console.log({minBid})

            await expect(minBid).to.be.equal(myMas.highestBid);
        });

        it("overflow does not happen", async function () {
            let myMas = new MinerCollateralAuctionStorage();
            const MAX_HIGHEST_BID = hre.ethers.BigNumber.from(2).pow(104).sub(1);

            myMas.highestBid = MAX_HIGHEST_BID;
            myMas.highestBidder = addr1.address;
            myMas.totalBids = ethers.BigNumber.from(1);

            let minBid = await cAuctions.getMinBidMock(myMas);

            // expect no overflow
            await expect(minBid, "should not overflow").to.be.gt(myMas.highestBid);

            // expect reversion if higher ( from being higher than data type in parameter)
            myMas.highestBid = MAX_HIGHEST_BID.add(1);
            //  Error: value out-of-bounds
            await expect(cAuctions.getMinBidMock(myMas))
                .to.be.reverted;
        });

        const highestBidValues = [
            hre.ethers.BigNumber.from(0),
            hre.ethers.BigNumber.from(1),
            hre.ethers.BigNumber.from(2),
            hre.ethers.BigNumber.from(3),
            hre.ethers.BigNumber.from(4),
            hre.ethers.BigNumber.from(5),
            hre.ethers.BigNumber.from(100),
            hre.ethers.BigNumber.from(25000),
            ethers.utils.parseEther("1"),
            ethers.utils.parseEther("1000000")
        ];

        it("min bid always greater than highestBid for totalBids > 0", async function () {

            for (const highestBid of highestBidValues) {
                let myMas = new MinerCollateralAuctionStorage();
                myMas.totalBids = ethers.BigNumber.from(1);
                myMas.highestBidder = addr1.address;
                myMas.highestBid = ethers.BigNumber.from(highestBid);

                let minBid = await cAuctions.getMinBidMock(myMas);

                expect(minBid).to.be.gt(myMas.highestBid,
                 `Failed for highestBid: ${highestBid.toString()}`);
            } // end for loop over highestBid
        });

        it("min bid 0.11% higher than highestBid for totalBids > 0", async function () {

            for (const highestBid of highestBidValues) {
                let myMas = new MinerCollateralAuctionStorage();
                myMas.totalBids = hre.ethers.BigNumber.from(1);
                myMas.highestBidder = addr1.address;
                myMas.highestBid = hre.ethers.BigNumber.from(highestBid);

                let minBid = await cAuctions.getMinBidMock(myMas);

                // values above 100 should match our percentage
                if(highestBid>100){

                    const expPerChange = PHI_PRECISION.add(PHI_NPOW_15).mul(highestBid)
                        .div(PHI_PRECISION).add(1).mul(10000).div(highestBid);

                    expect(expPerChange, "expPerChange should be 10011")
                        .to.be.closeTo(ethers.BigNumber.from("10011"), 1);
                }

                // Calculate expected minBid as 1.0081 * highestBid
                let expectedMinBid = highestBid.mul(PHI_PRECISION.add(PHI_NPOW_15))
                    .div(PHI_PRECISION).add(1);

                expect(minBid, `Failed for highestBid: ${highestBid.toString()}`)
                    .to.be.equal(expectedMinBid);
            } // end for loop over highestBid
        });

    }); // end "getMinBid function"


}); // // end "Collateral Auctions Contract"
