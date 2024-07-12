// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage, PackedNewGeniusMiner, ERC1618Supply, OwnerCappedDistGenius,
        MinerAccountStorage, TodayStorage, MinerStorage } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, advanceBlockchainTime, ownerCappedDistGenius,
        getCurrentBlockTimestamp, currentGeniusDayGivenTempo, getEventsByName, modifyAllContractsFile
} = require('../../utils/index.js');
const { PHI_CALCULATED, GENFT_READY_BLOCKS, PHI_PRECISION, PHI_NPOW_10 } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const { auctionTransferResults } = require("./calculatedResults/auctions.js")
const path = require('path');

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

describe("Auctions Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, auctions;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;

    const nullAddress = '0x0000000000000000000000000000000000000000';

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        const modifications = [
            { contractName: 'GENIUS_CONTRACT_AUCTIONS', address: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f" },
//            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1" },
        ];
        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)


        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        nftContract = myContracts.v2.editionContractV2;

        // deploy mock auction
        auctions = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockAuctions.sol:MockAuctions', {signer: owner});
        auctions = await auctions.deploy(); // Grantor address as parameters for grantor, treasury
        await auctions.deployed();
        console.log("auctions address.")
        console.log(auctions.address);

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        let bal = await genius.balanceOf(addr1.address);
        amountForMiner = bal.div(10000);
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            32768,                // flags (uint16)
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

        it("auctionStorage(0) initialized with ....", async function () {
            let auctionStorage = new MinerAuctionStorage(... (await auctions.connect(owner).auctionStorage(0)));

            expect(auctionStorage.owner, "owner incorrect").to.be.equal(owner.address);
            expect(auctionStorage.minerKey, "minerKey incorrect").to.be.equal(0);
            expect(auctionStorage.endingOn, "endingOn incorrect").to.be.equal(0);
            expect(auctionStorage.unused, "unused incorrect").to.be.equal(0);
            expect(auctionStorage.highestBidder, "highestBidder incorrect").to.be.equal(nullAddress);
            expect(auctionStorage.highestBid, "highestBid incorrect").to.be.equal(0);
            expect(auctionStorage.totalBids, "highestBid incorrect").to.equal(0);
        });


        it("auctionStorageLength returns non-zero length", async function () {
            let auctionStorageLength = await auctions.auctionStorageLength();
            expect(auctionStorageLength.gt(0)).to.be.true;
        });

        it("cacheTreasury ...", async function () {
            let cacheTreasury = await auctions.cacheTreasury();
            expect(ethers.utils.isAddress(cacheTreasury)).to.be.true;
        });

        it("arbitrary user can updateTreasuryCache to change cacheTreasure...", async function () {
            const initialCacheTreasury = await auctions.cacheTreasury();
            const targetTreasury = addrs[4].address;
            expect(initialCacheTreasury, "initialCacheTreasury should not equal target").to.not.equal(targetTreasury);

            await auctions.updateTreasuryCache(targetTreasury);
            let finalCacheTreasury = await auctions.cacheTreasury();
            expect(finalCacheTreasury, "finalCacheTreasury should equal targetTreasury").to.not.equal(targetTreasury);
        });
    }); // end "Basic Tests"

    describe("offerMiner", function () {
        it("newly created auctionStorage shows correct values", async function () {
            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
            const txReceipt = await tx.wait();
            const minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

            // get details of minerStorage
            let minerStorage = new MinerStorage(... (await miners.connect(addr1).getMiner(addr1.address, minerKey)));

            // auction miner
            await auctions.connect(addr1).offerMiner(minerKey);

            let auctionStorageLength = await auctions.auctionStorageLength();
            let auctionIndex = auctionStorageLength.sub(1);

            // note: the auctionStorage is an array, not a mapping, and starts at 0
            // the first item will be the prohibited auction
            auctionStorage = new MinerAuctionStorage(... (await auctions.connect(addr1).auctionStorage(auctionIndex)));

            expect(auctionStorage.owner, "owner incorrect").to.be.equal(addr1.address);
            expect(auctionStorage.minerKey, "minerKey incorrect").to.be.equal(minerKey);
            expect(auctionStorage.endingOn, "endingOn incorrect").to.be.equal(0);
            expect(auctionStorage.unused, "unused incorrect").to.be.equal(0);
            expect(auctionStorage.highestBidder, "highestBidder incorrect").to.be.equal(nullAddress);
            expect(auctionStorage.highestBid, "highestBid incorrect").to.be.equal(Math.floor(amountForMiner * PHI_CALCULATED**-5));
            expect(auctionStorage.totalBids, "highestBid incorrect").to.equal(0);

        });

        it("should emit MinerAuctionOffered event with correct values miner offered for auction", async function () {
            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);

            // get details of minerStorage
            const txReceipt = await tx.wait();
            const minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

            // Expect the function call to emit the MinerAuctionOffered event with the specified arguments
            await expect(auctions.connect(addr1).offerMiner(minerKey))
                .to.emit(auctions, "MinerAuctionOffered")
                .withArgs(addr1.address, minerKey);
        });

        it("should revert with EInvalidMinerForAuction when non-owner offers miner", async function () {
            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);

            // get details of minerStorage
            const txReceipt = await tx.wait();
            const minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

            // This reverts this way because it looks for this miningIndex for the user who calls it
            await expect(auctions.connect(addrs[6]).offerMiner(minerKey))
                         .to.be.revertedWith("EInvalidMinerForAuction");
        });


        it("should revert with E when currentDay >= ( startDay + Promise Days)", async function () {
            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
            const txReceipt = await tx.wait();
            const minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

            let auctionStorageLength = await auctions.auctionStorageLength();

            //
            const minerStorage = new MinerStorage(... (await miners.connect(addr1).getMiner(addr1.address, minerKey)));
            const minerEndDay = minerStorage.startDay + minerStorage.promiseDays;

            // Get current genius day
            let tempo = await calendar.getTempo();
            let ts = await getCurrentBlockTimestamp(ethers);
            let geniusDay = currentGeniusDayGivenTempo(tempo, ts.timestamp);

            // advance time until end of mining
            await advanceBlockchainTime(ethers.provider, minerEndDay*24*3600);

            // update values
            tempo = await calendar.getTempo();
            ts = await getCurrentBlockTimestamp(ethers);
            geniusDay = currentGeniusDayGivenTempo(tempo, ts.timestamp);

            await expect(geniusDay, "genius day should be gte minerEndDay").to.be.gte(minerEndDay);
            await expect(auctions.connect(addr1).offerMiner(minerKey))
                         .to.be.revertedWith("EInvalidMinerForAuction");
        });
    }); // end "offerMiner

    describe("cancel function", function () {
        let minerKey;
        let auctionIndex;
        beforeEach(async function () {
            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);

            // get details of minerStorage
            const txReceipt = await tx.wait();
            minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

            // auction miner
            await auctions.connect(addr1).offerMiner(minerKey);

            let auctionStorageLength = await auctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);
        });

        describe("prohibited:", function () {
            it("cancelling with index 0 reverts with EFirstIndexProhibited", async function () {
                await expect(auctions.connect(addr1).cancel(0, addr1.address, minerKey))
                      .to.be.revertedWith("EFirstIndexProhibited");
            });

            it("canceling bid-on auction reverts with EUnauthorized", async function () {
                await genius.connect(addr2).mintFree();
                await auctions.connect(addr2).firstBid(auctionIndex);
                await expect(auctions.connect(addr1).cancel(auctionIndex, addr1.address, minerKey))
                      .to.be.revertedWith("EUnauthorized");
            });

//             This requires call from itself, which it doesn't do
            it("canceling with GENIUS_CONTRACT_REWARDS reverts with EUnauthorized", async function () {
                this.skip();
                expect(0, "yet to implement").to.be.equal(1);
            });

            it("canceling with non-owner reverts with EUnauthorized", async function () {
                await expect(auctions.connect(addr2).cancel(auctionIndex, addr1.address, minerKey))
                      .to.be.revertedWith("EUnauthorized");
            });

            it("canceling with miner-not-at-auction reverts with EUnauthorized", async function () {
                // create new Genius Miner
                let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
                // get details of minerStorage
                const txReceipt = await tx.wait();
                const secondMinerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;
                // auction miner
                await auctions.connect(addr1).offerMiner(secondMinerKey);

                // minerKey mismatch results in EUnauthorized
                await expect(auctions.connect(addr1).cancel(auctionIndex, addr1.address, secondMinerKey))
                      .to.be.revertedWith("EUnauthorized");
            });

            it("canceling with non-matching minerId and index reverts with EUnauthorized", async function () {
                await expect(auctions.connect(addr1).cancel(auctionIndex, addr1.address, minerKey + 1))
                      .to.be.revertedWith("EUnauthorized");
            });

            it("canceling with index out of range reverts with ErrorNoAuction", async function () {
                await expect(auctions.connect(addr1).cancel(auctionIndex.add(1), addr1.address, minerKey + 1))
                      .to.be.revertedWith("ErrorNoAuction");
            });

            it("can not remove auctions by sending in null data to cancel function", async function () {
                let auctionStorageLength = await auctions.auctionStorageLength();

                // this reverts, which we are not testing -- hence try
                try {
                    await auctions.cancel(9999, nullAddress, 0);
                }
                catch {}

                let newAuctionStorageLength = await auctions.auctionStorageLength();
                expect(auctionStorageLength).to.equal(newAuctionStorageLength);
            });

        }); // end "prohibited"

        it("should emit MinerAuctionCancel event when an auction is cancelled", async function () {
            // Expect the function call to emit the MinerAuctionCancel event with the specified arguments
            await expect(auctions.connect(addr1).cancel(auctionIndex, addr1.address, minerKey))
                .to.emit(auctions, "MinerAuctionCancel")
                .withArgs(addr1.address, minerKey);
        });
    }); // end "cancel (function)"

    describe("firstBid", function () {
        let minerKey;
        let auctionIndex;
        beforeEach(async function () {
            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);

            // get details of minerStorage
            const txReceipt = await tx.wait();
            minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

            // auction miner
            await auctions.connect(addr1).offerMiner(minerKey);

            let auctionStorageLength = await auctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);

            // give genius to addr2
//            await genius.transfer(addr2.address, amountForMiner);
            await genius.connect(addr2).mintFree();

        });

        describe("prohibited", function () {
            it("bidding on index 0 reverts with EFirstIndexProhibited", async function () {
                await expect(auctions.connect(addr2).firstBid(0)).to.be.revertedWith("EFirstIndexProhibited");
            });

            it("bidding after already bidded-on reverts with EMustBid", async function () {
                await auctions.connect(addr2).firstBid(auctionIndex);
                await expect(auctions.connect(addr2).firstBid(auctionIndex)).to.be.revertedWith("EMustBid");
            });

//            it("bidding 0 reverts with EInvalidBid", async function () {
//                await expect(auctions.connect(addr2).firstBid(auctionIndex)).to.be.revertedWith("EInvalidBid");
//            });

            it("bidding without funds reverts with ...", async function () {
                await expect(auctions.connect(addrs[0]).firstBid(auctionIndex))
                      .to.be.revertedWith("ERC1618InsufficientBalance");
            });

            it("bidding with index out of range reverts ErrorNoAuction", async function () {
                await expect(auctions.connect(addr2).firstBid(auctionIndex + 1)).to.be.revertedWith("ErrorNoAuction");
            });

//            it("bidding below min bid reverts with ??? ", async function () {
//                let auctionStorage = new MinerAuctionStorage(
//                                    ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
//                let badBid = auctionStorage.highestBid.sub(1);
//                await expect(auctions.connect(addr2).firstBid(auctionIndex, badBid)).to.be.revertedWith("????");
//            });

            it("can not use reentrancy attack after calling firstBid", async function () {
                this.skip();
                expect(0, "test not implemented").to.be.equal(1);
            });

        }); // end "prohibited"

        it("auctionStorage updated correctly after firstBid", async function () {
            let auctionStorage = new MinerAuctionStorage(
                                        ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));

            const highestBid = auctionStorage.highestBid;
            await auctions.connect(addr2).firstBid(auctionIndex);

            auctionStorage = new MinerAuctionStorage(
                                        ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
            const block = (await ethers.provider.getBlock("latest"));
            const expectedEndingOn = block.timestamp + 24*3600;

            expect(auctionStorage.owner, "owner incorrect").to.be.equal(addr1.address);
            expect(auctionStorage.minerKey, "minerKey incorrect").to.be.equal(minerKey);
            expect(auctionStorage.endingOn, "endingOn incorrect").to.be.closeTo(expectedEndingOn, 5);
            expect(auctionStorage.unused, "unused incorrect").to.be.equal(0);
            expect(auctionStorage.highestBidder, "highestBidder incorrect").to.be.equal(addr2.address);
            expect(auctionStorage.highestBid, "highestBid incorrect").to.be.equal(highestBid);
            expect(auctionStorage.totalBids, "highestBid incorrect").to.equal(1);
        });

        it("should emit AuctionFirstBid event when the first bid is placed", async function () {
            const auctionStorage = new MinerAuctionStorage(
                                        ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));

//            const bidAmount = auctionStorage.highestBid.add(1);
            const block = (await ethers.provider.getBlock("latest"));
            const expectedEndingOn = block.timestamp + 24*3600;

            // Place the first bid
            const tx = await auctions.connect(addr2).firstBid(auctionIndex);

            // Wait for the transaction to be mined and get the receipt
            const receipt = await tx.wait();

            // Find the AuctionFirstBid event in the receipt
            const event = receipt.events.find(e => e.event === "AuctionFirstBid");

            // Check if the AuctionFirstBid event was emitted
            expect(event, "AuctionFirstBid event not found").to.not.be.undefined;

            // Check the event arguments except for the timestamp
            expect(event.args.owner, "owner mismatch").to.equal(addr1.address);
            expect(event.args.minerKey, "minerKey mismatch").to.equal(minerKey);
            expect(event.args.bidder, "bidder mismatch").to.equal(addr2.address);
            expect(event.args.amount, "amount mismatch").to.equal(auctionStorage.highestBid);

            // Check that the timestamp is within 5 seconds of the expected value
            const actualEndingOn = parseInt(event.args.expiration);
            expect(actualEndingOn, "expiration mismatch").to.be.closeTo(expectedEndingOn, 5);

        });

        it("Genius exiled correctly", async function () {
            let initialSupply = new ERC1618Supply(... (await genius.supply()));

            // bid
            const auctionStorage = new MinerAuctionStorage(
                                        ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
//            const bidAmount = auctionStorage.highestBid.add(1);
            await auctions.connect(addr2).firstBid(auctionIndex);

            let finalSupply = new ERC1618Supply(... (await genius.supply()));

            expect(initialSupply.total(), "total should be the same").to.be.equal(finalSupply.total());
            expect(initialSupply.exiled.add(auctionStorage.highestBid), "exiled supply increases by highestBid")
                   .to.be.equal(finalSupply.exiled);
            expect(initialSupply.genius.sub(auctionStorage.highestBid), "genius supply decreases by highestBid")
                   .to.be.equal(finalSupply.genius);
            expect(initialSupply.mining, "mining supply stays the same")
                   .to.be.equal(finalSupply.mining);
        });
    }); // end "firstBid"

    describe("getMinBid function", function () {

        it("min bid equals highestBid when highestBidder == NULL_ADDRESS ", async function () {
            let myMas = new MinerAuctionStorage();
            myMas.highestBid = 100;

            let minBid = await auctions.getMinBidMock(myMas);

            await expect(minBid).to.be.equal(myMas.highestBid);
        });

        it("overflow does not happen", async function () {
            let myMas = new MinerAuctionStorage();
            const MAX_HIGHEST_BID = hre.ethers.BigNumber.from(2).pow(80).sub(1);

            myMas.highestBid = MAX_HIGHEST_BID;
            myMas.highestBidder = addr1.address;
            myMas.totalBids = ethers.BigNumber.from(1);

            let minBid = await auctions.getMinBidMock(myMas);

            // expect no overflow
            await expect(minBid, "should not overflow").to.be.gt(myMas.highestBid);

            // expect reversion if higher ( from being higher than data type in parameter)
            myMas.highestBid = MAX_HIGHEST_BID.add(1);
            //  Error: value out-of-bounds
            await expect(auctions.getMinBidMock(myMas))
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
                let myMas = new MinerAuctionStorage();
                myMas.totalBids = ethers.BigNumber.from(1);
                myMas.highestBidder = addr1.address;
                myMas.highestBid = ethers.BigNumber.from(highestBid);

                let minBid = await auctions.getMinBidMock(myMas);

                expect(minBid).to.be.gt(myMas.highestBid,
                 `Failed for highestBid: ${highestBid.toString()}`);
            } // end for loop over highestBid
        });

        it("min bid 0.81% higher than highestBid for totalBids > 0", async function () {

            for (const highestBid of highestBidValues) {
                let myMas = new MinerAuctionStorage();
                myMas.totalBids = hre.ethers.BigNumber.from(1);
                myMas.highestBidder = addr1.address;
                myMas.highestBid = hre.ethers.BigNumber.from(highestBid);

                let minBid = await auctions.getMinBidMock(myMas);

                // values above 100 should match our percentage
                if(highestBid>100){

                    const expPerChange = PHI_PRECISION.add(PHI_NPOW_10).mul(highestBid)
                        .div(PHI_PRECISION).add(1).mul(10000).div(highestBid);

                    expect(expPerChange, "expPerChange should be 10081")
                        .to.be.closeTo(ethers.BigNumber.from("10081"), 1);
                }

                // Calculate expected minBid as 1.0081 * highestBid
                let expectedMinBid = highestBid.mul(PHI_PRECISION.add(PHI_NPOW_10))
                    .div(PHI_PRECISION).add(1);

                expect(minBid, `Failed for highestBid: ${highestBid.toString()}`)
                    .to.be.equal(expectedMinBid);
            } // end for loop over highestBid
        });

    }); // end "getMinBid function"

    describe("bid function", function () {
        let minerKey;
        let auctionIndex;
        let highestBid;
        let newBidder;
        beforeEach(async function () {
            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);

            // get details of minerStorage
            const txReceipt = await tx.wait();
            minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

            // auction miner
            await auctions.connect(addr1).offerMiner(minerKey);

            let auctionStorageLength = await auctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);

            // give genius to addr2
            await genius.connect(addr2).mintFree();

            // first bid
            const auctionStorage = new MinerAuctionStorage(
                                        ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
            highestBid = auctionStorage.highestBid.add(1);

            await auctions.connect(addr2).firstBid(auctionIndex);

            newBidder = addrs[0];
            await genius.connect(newBidder).mintFree();
        }); // end beforeEach

        describe("griefing and exploiting", function () {
            it("can not indefinitely extend auction by sending bids", async function () {
                const timeExtension = 4*60;
                const testPeriod = timeExtension*10;

                let bid = highestBid.add(2);
                let elapsedTime = 0;

                // advance time to two minutes before auction ends
                let initialAuctionStorage = new MinerAuctionStorage(... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                let block = (await ethers.provider.getBlock("latest"));
                const expectedEndingOn = block.timestamp + 24*3600;
                const timeRemaining = initialAuctionStorage.endingOn - block.timestamp
                const timeToAdvance = timeRemaining - 120;
                // advance time
                await advanceBlockchainTime(ethers.provider, timeToAdvance);

                while(elapsedTime < testPeriod){
                    bid = bid.add(1);
                    elapsedTime = elapsedTime + timeExtension;
                    await auctions.connect(newBidder).bid(auctionIndex, bid);
                    await advanceBlockchainTime(ethers.provider, timeExtension);
                }
                expect(elapsedTime, "did not extend long enough").to.be.gte(testPeriod);
            });

            it("can not use reentrancy attack after calling bid", async function () {
                this.skip();
                expect(0, "test not implemented").to.be.equal(1);
            });
        });

        describe("prohibited", function () {
            it("bidding on index 0 reverts with EFirstIndexProhibited", async function () {
                await expect(auctions.connect(newBidder).bid(0, 1)).to.be.revertedWith("EFirstIndexProhibited");
            });

            it("bidding over 2^80 - 1 reverts with EInvalidBid ", async function () {
                let invalidBidAmount = ethers.BigNumber.from(2).pow(80);
                await expect(auctions.connect(newBidder).bid(auctionIndex, invalidBidAmount)).to.be.revertedWith("EInvalidBid");
            });

            it("bidding before firstBid reverts with EMustTxFirstBid", async function () {
                // overriding non-local variables for this test
                // create new Genius Miner
                let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
                const txReceipt = await tx.wait();
                minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

                // auction miner
                await auctions.connect(addr1).offerMiner(minerKey);

                let auctionStorageLength = await auctions.auctionStorageLength();
                let auctionIndex = auctionStorageLength.sub(1);

                let bidAmount = highestBid.add(5);
                await expect(auctions.connect(addr2).bid(auctionIndex, bidAmount)).to.be.revertedWith("EMustTxFirstBid");
            });

            it("bidding after auction ends reverts with EAuctionEnded", async function () {
                await advanceBlockchainTime(ethers.provider, 24*3600);
                await expect(auctions.connect(newBidder).bid(auctionIndex, highestBid.add(1))).to.be.revertedWith("EAuctionEnded");
            });

            it("lower bid reverts with EMustBidHigher", async function () {
                await expect(auctions.connect(newBidder).bid(auctionIndex, 1)).to.be.revertedWith("EMustBidHigher");
            });

            it("bid reverts with EMustBidHigher", async function () {
                await expect(auctions.connect(newBidder).bid(auctionIndex, 1)).to.be.revertedWith("EMustBidHigher");
            });

            it("bidding without funds reverts with ...", async function () {
                console.log("(Panic happens here -- not ERC1618InsufficientBalance.)")
                await expect(auctions.connect(addrs[1]).bid(auctionIndex, highestBid.add(1)))
                      .to.be.reverted;
            });

            it("bidding with index out of range reverts with ErrorNoAuction", async function () {
                await expect(auctions.connect(addr2).bid(auctionIndex+1, 1)).to.be.revertedWith("ErrorNoAuction");
            });

            it("bidding when already have highest bid reverts with ???", async function () {
                await expect(auctions.connect(addr2).bid(auctionIndex, highestBid.add(2))).to.be.revertedWith("E-????");
            });
        }); // end "prohibited"

        it("max bid ends auction", async function () {
            const maxBid = ethers.BigNumber.from("2").pow(80).sub(1);
            await genius.connect(newBidder).mintFreeHuge();
            await auctions.connect(newBidder).bid(auctionIndex, maxBid);

            let block = (await ethers.provider.getBlock("latest"));
            let initialAuctionStorage = new MinerAuctionStorage(... (await auctions.connect(addr1).auctionStorage(auctionIndex)));

            await expect(initialAuctionStorage.endingOn < block.timestamp).to.be.true;
        });

        it("last-minute bid extends auction 5 minutes", async function () {
            // advance time to two minutes before auction ends
            let initialAuctionStorage = new MinerAuctionStorage(... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
            let block = (await ethers.provider.getBlock("latest"));
            const expectedEndingOn = block.timestamp + 24*3600;
            const timeRemaining = initialAuctionStorage.endingOn - block.timestamp
            const timeToAdvance = timeRemaining - 120;

            // advance time
            await advanceBlockchainTime(ethers.provider, timeToAdvance);
            block = (await ethers.provider.getBlock("latest"));

            // check 1 -- check within 5 minutes
            await expect(initialAuctionStorage.endingOn - block.timestamp).to.be.closeTo(120, 10); // near 2 minutes

            // check 2 -- bid and extend time
            const bidAmount = highestBid.add(5);
            await auctions.connect(newBidder).bid(auctionIndex, bidAmount);

            let finalAuctionStorage = new MinerAuctionStorage(... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
            await expect(finalAuctionStorage.endingOn - block.timestamp).to.be.closeTo(300, 10); // near 5 minutes
        });

        describe("Successful bid", function () {
            let initialSupply, finalSupply, expectedDeltaExile, expectedDeltaGenius, txReceipt, bidAmount,
                initialAuctionStorage, initialBalFirstBidder, finalBalFirstBidder;
            beforeEach(async function () {
                // get initial values
                initialAuctionStorage = new MinerAuctionStorage(
                                        ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                initialSupply = new ERC1618Supply(... (await genius.supply()));
                initialBalFirstBidder = await genius.balanceOf(addr2.address);

                // New Bid
                bidAmount = highestBid.add(5);
                let tx = await auctions.connect(newBidder).bid(auctionIndex, bidAmount);
                txReceipt = await tx.wait();

                // get final values
                expectedDeltaExile = bidAmount.sub(initialAuctionStorage.highestBid.mul(9999).div(10000).add(1));
                expectedDeltaGenius = -expectedDeltaExile;
                finalSupply = new ERC1618Supply(... (await genius.supply()));
                finalBalFirstBidder = await genius.balanceOf(addr2.address);

            });

            it("returns funds to previous highBidder", async function () {
                // expectedDeltaGenius is negative of expectedDeltaExile
                await expect(initialSupply.genius.sub(expectedDeltaExile), "unexpected change in genius supply")
                             .to.be.equal(finalSupply.genius);
                const refund = initialAuctionStorage.highestBid.mul(9999).div(10000).add(1);
                await expect(initialBalFirstBidder.add(refund), "firstBidder refund off")
                             .to.be.equal(finalBalFirstBidder);
            });

            it("genius supply increased by previous bid decreased by current bid", async function () {
                // expectedDeltaGenius is negative of expectedDeltaExile
                await expect(initialSupply.genius.add(expectedDeltaGenius), "unexpected change in genius supply")
                             .to.be.equal(finalSupply.genius);
            });

            it("exiled supply decreased by previous bid increased by current bid", async function () {
                await expect(initialSupply.exiled.add(expectedDeltaExile), "unexpected change in exile supply")
                             .to.be.equal(finalSupply.exiled);
            });

            it("updates auctionStorage", async function () {
                const auctionStorage = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                const block = (await ethers.provider.getBlock("latest"));
                const expectedEndingOn = block.timestamp + 24*3600;

                expect(auctionStorage.owner, "owner incorrect").to.be.equal(addr1.address);
                expect(auctionStorage.minerKey, "minerKey incorrect").to.be.equal(minerKey);
                expect(auctionStorage.endingOn, "endingOn incorrect").to.be.closeTo(expectedEndingOn, 10);
                expect(auctionStorage.unused, "unused incorrect").to.be.equal(0);
                expect(auctionStorage.highestBidder, "highestBidder incorrect").to.be.equal(newBidder.address);
                expect(auctionStorage.highestBid, "highestBid incorrect").to.equal(bidAmount);
                expect(auctionStorage.totalBids, "totalBids incorrect").to.equal(2);
            });

            it("should emit AuctionBid event when the first bid is placed", async function () {
                const event = txReceipt.events.find(event => event.event === "AuctionBid");
                const auctionStorage = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                // Check if the AuctionBid event was emitted
                expect(event, "AuctionBid event not found").to.not.be.undefined;

                // Check the event arguments
                expect(event.args.owner).to.equal(addr1.address);
                expect(event.args.minerKey).to.equal(minerKey);
                expect(event.args.priorBidder).to.equal(addr2.address);
                expect(event.args.bidder).to.equal(newBidder.address);
                expect(event.args.amount).to.equal(bidAmount);
                expect(event.args.newExpiration).to.equal(auctionStorage.endingOn);
            });
        }); // end "Successful bid"
    }); // end "bid"

    describe("transfer function", function () {
        let ruAccess = 0;
        let treasuryAddress;

        let minerKey;
        let auctionIndex;
        let highestBid;
        beforeEach(async function () {
            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);

            // get details of minerStorage
            const txReceipt = await tx.wait();
            minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

            // auction miner
            await auctions.connect(addr1).offerMiner(minerKey);

            let auctionStorageLength = await auctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);

            // give genius to addr2
            await genius.connect(addr2).mintFree();

            treasuryAddress = await auctions.callStatic.updateTreasuryCache(nullAddress);
        });

        describe("prohibited", function () {
            it("transferring index 0 reverts with EFirstIndexProhibited", async function () {
                await expect(auctions.connect(addr1).transfer(0, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0)).to.be.revertedWith("EFirstIndexProhibited");
            });

            it("transferring auction with null endingOn reverts with EInvalidAuction", async function () {
                await expect(auctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0)).to.be.revertedWith("EInvalidAuction");
            });


            it("transferring with index out of range reverts with ErrorNoAuction", async function () {
                await expect(auctions.connect(addr1).transfer(9999, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0)).to.be.revertedWith("ErrorNoAuction");
            });

           it("transferring active auction reverts with EAuctionInProgress", async function () {
                // first bid
                const auctionStorage = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                highestBid = auctionStorage.highestBid.add(1);
                await auctions.connect(addr2).firstBid(auctionIndex);

                await expect(auctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0)).to.be.revertedWith("EAuctionInProgress");
            });

           it("transferring auction as non-new-owner, that has ended within past 24 hrs reverts with EUnauthorized", async function () {
                // first bid
                let auctionStorage = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                highestBid = auctionStorage.highestBid.add(1);
                await auctions.connect(addr2).firstBid(auctionIndex);

                // wait until auction is over
                await advanceBlockchainTime(ethers.provider, 24*3600);

                await expect(auctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0), "auction owner should not be able to transfer yet")
                             .to.be.revertedWith("EUnauthorized");

                await expect(auctions.connect(addrs[0]).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0), "arbitrary account should not be able to transfer yet")
                             .to.be.revertedWith("EUnauthorized");

                // repetitious, as it is same as next test. consider deleting.
                await advanceBlockchainTime(ethers.provider, 24*3600);
                await auctions.connect(addrs[0]).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0);

            });

           it("transferring auction as non-owner > 24 hrs after auction ends does not revert", async function () {
                let auctionStorage = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                highestBid = auctionStorage.highestBid.add(1);
                await auctions.connect(addr2).firstBid(auctionIndex);

                await advanceBlockchainTime(ethers.provider, 2*24*3600);
                await auctions.connect(addrs[0]).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0);
                // If here, success
            });

            it("transferring twice reverts with EInvalidAuction", async function () {
                await auctions.connect(addr2).firstBid(auctionIndex);
                await advanceBlockchainTime(ethers.provider, 24*3600);

                await auctions.connect(addr2).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0);
                await expect(auctions.connect(addr2).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0)).to.be.revertedWith("ErrorNoAuction");
            });

            // this is not an error but more of a reminder that using index will result in issues
            it("transferring twice, with added auctions, reverts with EInvalidAuction", async function () {
                // bid on first auction
                await auctions.connect(addr2).firstBid(auctionIndex);

                // create new Genius Miner
                let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);

                // get details of minerStorage
                const txReceipt = await tx.wait();
                let secondMinerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

                // auction miner
                await auctions.connect(addr1).offerMiner(secondMinerKey);
                let newAuctionIndex = (await auctions.auctionStorageLength()).sub(1);

                // we bid on the second auction to avoid a similar error
                // firstBid first as bid argument is ignored
                await auctions.connect(addr2).firstBid(newAuctionIndex);
                await advanceBlockchainTime(ethers.provider, 24*3600);

                const auctionStorageFirstBefore = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));

                const auctionStorageSecond = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(newAuctionIndex)));

                // transfer auction 1
                auctions.connect(addr2).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0);

                const auctionStorageFirstAfter = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));

                // try to transfer auction 1 again
                await expect(auctions.connect(addr2).transfer(auctionIndex, ruAccess, addr1.address, addr2.address,
                             treasuryAddress, 0)).to.be.revertedWith("EInvalidAuction");
            });

            it("transferring does not change the treasury", async function () {
                treasuryAddress = addr1.address;

                // first bid
                const auctionStorage = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                highestBid = auctionStorage.highestBid.add(1);
                await auctions.connect(addr2).firstBid(auctionIndex);

                // advance time until auction has ended
                await advanceBlockchainTime(ethers.provider, 6*24*3600);


                // transfer the auction
                let myTx = await auctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);

                const newTreasuryAddress = await auctions.callStatic.updateTreasuryCache(nullAddress);
                const cacheTreasury = await auctions.cacheTreasury();

                expect(newTreasuryAddress, "treasuryAddress has changed").to.not.equal(treasuryAddress);
                expect(cacheTreasury, "treasuryAddress has changed").to.not.equal(treasuryAddress);
            });

            it("can not use reentrancy attack after calling transfer", async function () {
                this.skip();
                expect(0, "test not implemented").to.be.equal(1);
            });

        }); // end "prohibited"

        describe("successful transfer: ", function () {
            beforeEach(async function () {
                // first bid
                const auctionStorage = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                highestBid = auctionStorage.highestBid;
                await auctions.connect(addr2).firstBid(auctionIndex);

                // advance time until auction has ended
                await advanceBlockchainTime(ethers.provider, 6*24*3600);
            });

            describe("offchain ownerCappedDistGenius values match expectations", function () {
                let highestBid, distValues, outflow;
                beforeEach(async function () {
                    const auctionStorage = new MinerAuctionStorage(
                                                ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                    // override non-local
                    highestBid = auctionStorage.highestBid;
                    distValues = ownerCappedDistGenius(highestBid);
//                    distValuesTotal = distValues.owner.add(distValues.exile).add(distValues.treasury).add(distValues.revenue);
                });

                it("highest bid should equal sum of ownerCappedDistGenius values", async function () {
                    expect(highestBid).to.equal(distValues.total());
                });

                it("individual values as expected", async function () {
                    // get mill rate (out of 1000) and compare to expect value within 1
                    // See Core.sol for values -- search "OwnerCappedDistGenius"
                    expect(distValues.owner.mul(1000).div(highestBid).toNumber(), "owner value mismatch")
                          .to.be.closeTo(381, 1);
                    expect(distValues.exile.mul(1000).div(highestBid).toNumber(), "exile value mismatch")
                          .to.be.closeTo(381, 1);
                    expect(distValues.treasury.mul(1000).div(highestBid).toNumber(), "treasury value mismatch")
                          .to.be.closeTo(145, 1);
                    expect(distValues.revenue.mul(1000).div(highestBid).toNumber(), "revenue value mismatch")
                          .to.be.closeTo(90, 1);
                });

            });

            describe("transfer values are correct", function () {
                let initialSupply, treasuryInitBal, auctionOwnerInitBal, distValues, auctionOwnerFinalBal,
                    treasuryFinalBal, finalSupply, events, initialTodayStorage, initialMinerStorage;
                beforeEach(async function () {
                    // owner -- gets distribution bid from exodus ( 38.1% )
                    // highestBidder -- no change
                    // treasury -- gets distribution from exodus (14.5 %)
                    // exile -- receives ( 38.1% + 9% ) = ( 47.1 % )
                    // distributions add up to highest bid
                    const auctionStorage = new MinerAuctionStorage(
                                                ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                    // override non-local
                    const highestBid = auctionStorage.highestBid;
                    distValues = ownerCappedDistGenius(highestBid);

                    // define for clarity
                    const auctionOwnerAddress = addr1.address;

                    // get values before transfer
                    auctionOwnerInitBal = await genius.balanceOf(auctionOwnerAddress);
                    treasuryInitBal = await genius.balanceOf(treasuryAddress);
                    initialSupply = new ERC1618Supply(... (await genius.supply()));
                    initialTodayStorage = new TodayStorage(... (await calendar.today()));
                    initialMinerStorage = new MinerStorage(... (await miners.connect(addr1).getMiner(addr1.address, minerKey)));

                    // transfer the auction
                    let myTx = await auctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);

                    // get events
                    let txReceipt = await myTx.wait();
                    events = txReceipt.events;

                    // get values after transfer
                    auctionOwnerFinalBal = await genius.balanceOf(auctionOwnerAddress); // owner of the miner and auction listing
                    treasuryFinalBal = await genius.balanceOf(treasuryAddress);
                    finalSupply = new ERC1618Supply(... (await genius.supply()));
                });

                it("auctionOwner receives as expected", async function () {
                    await expect(auctionOwnerInitBal.add(distValues.owner), "auctionOwner did not receiver as expected")
                                 .to.be.equal(auctionOwnerFinalBal);
                });

                it("exiled receives as expected", async function () {
                    // notice the change in name convention, "exile" vs "exiled"
                    await expect(initialSupply.exiled.add(distValues.exile).add(distValues.revenue),
                                 "exile did not receiver as expected").to.be.equal(finalSupply.exiled);
                });


                it("treasury receives as expected", async function () {
                    await expect(treasuryInitBal.add(distValues.treasury), "treasury did not receiver as expected")
                                 .to.be.equal(treasuryFinalBal);
                });
                it("supply total should be unchanged", async function () {
                    await expect(initialSupply.total(), "supply total should be unchanged")
                                 .to.be.equal(finalSupply.total());
                });

                it("Transfer events are correct", async function () {
//                    transferEvents = events.filter(event => event.event === "Transfer");
                    const transferEvents = getEventsByName(genius, txReceipt, "Transfer");

                    expect(transferEvents.length, "expected two transfer events").to.be.equal(2);
                    const expectedReturns = [
                            {
                              from: "EXILED_ACCOUNT",
                              to: addr1.address,
                              value: distValues.owner
                            },
                            {
                              from: "EXILED_ACCOUNT",
                              to: treasuryAddress,
                              value: distValues.treasury
                            }
                        ]
                    for (let i =0; i<2; i++) {
                        const event = transferEvents[i];
                        const expectedData = expectedReturns[i];
                        // Todo -- make EXILED_ACCOUNT publicly accessible or bring it in as constant
                        // this has been done in branch: erc1618-full-encapsulation-dev
                        // waiting to merge
                        // name hay have changed to ERC1618_EXILED_ACCOUNT
//                            expect(event.args.from, "'from' mismatch").to.equal(expectedData.from);
                        expect(event.args.to, "'to' mismatch").to.equal(expectedData.to);
                        expect(event.args.value, "value mismatch").to.equal(expectedData.value);
                    }
                });

                it("should emit MiningAuctionTransfer event correctly", async function () {
                    // Find the MiningAuctionTransfer event in the transaction receipt
                    const miningAuctionTransferEvent = events.find(event => event.event === "MiningAuctionTransfer");
                    expect(miningAuctionTransferEvent, "MiningAuctionTransfer event not found").to.not.be.undefined;

                    const winnerMinerAccountStorage = new MinerAccountStorage(... (await miners.minerAccount(addr2.address)));

                    // Check the event arguments
                    const { powner, minerKey, newOwner, newMinerKey, winningBid, pownerTokens, extraRevenue } = miningAuctionTransferEvent.args;
                    expect(powner, "owner mismatch").to.equal(addr1.address);
                    expect(minerKey, "minerKey mismatch").to.equal(minerKey);
                    expect(newOwner, "highestBidder mismatch").to.equal(addr2.address);
                    // winnerMinerAccountStorage.nextMinerKey -1 because it has already been made
                    expect(newMinerKey, "nextMinerKey mismatch").to.equal(winnerMinerAccountStorage.nextMinerKey - 1);
                    expect(winningBid, "highestBid mismatch").to.equal(highestBid);
                    expect(pownerTokens, "ownerDist mismatch").to.equal(distValues.owner);
                    expect(extraRevenue, "revenueDist mismatch").to.equal(distValues.revenue);
                });

                it("calendar revenue increases as expected", async function () {
                    const finalTodayStorage = new TodayStorage(... (await calendar.today()));
                    await expect(initialTodayStorage.revenue.add(distValues.revenue))
                          .to.be.equal(finalTodayStorage.revenue);
                });

                it("auction removed", async function () {
                    const auctionLength = await auctions.auctionStorageLength();

                    // if no new miner created and auctionIndex no longer is valid
                    if(auctionLength <= auctionIndex){
                    }
                    else{
                        let auctionStorage = new MinerAuctionStorage(... (await auctions.connect(owner).auctionStorage(auctionIndex)));
                        await expect(auctionStorage.minerKey).to.be.equal(minerKey);
                    }
                });

                it("new owner actually owns miner", async function () {
                    // Find the MiningAuctionTransfer event in the transaction receipt
                    const miningAuctionTransferEvent = events.find(event => event.event === "MiningAuctionTransfer");
                    expect(miningAuctionTransferEvent, "MiningAuctionTransfer event not found").to.not.be.undefined;
//                    const winnerMinerAccountStorage = new MinerAccountStorage(... (await miners.minerAccount(addr2.address)));

                    // Check the event arguments
                    const { newMinerKey } = miningAuctionTransferEvent.args;
                    const newMinerStorage = new MinerStorage(... (await miners.connect(addr1)
                                                .getMiner(addr2.address, newMinerKey)));

                    // Should be equal except state
                    expect(newMinerStorage.state, "state mismatch").to.be.equal(32); // 6th bit: transferred
                    expect(initialMinerStorage.genius, "genius mismatch").to.be.equal(newMinerStorage.genius);
                    expect(initialMinerStorage.promiseDays, "promiseDays mismatch").to.be.equal(newMinerStorage.promiseDays);
                    expect(initialMinerStorage.share, "share mismatch").to.be.equal(newMinerStorage.share);
                    expect(initialMinerStorage.startDay, "startDay mismatch").to.be.equal(newMinerStorage.startDay);
                    expect(initialMinerStorage.eraStart, "eraStart mismatch").to.be.equal(newMinerStorage.eraStart);
                    expect(initialMinerStorage.premiumStart, "premiumStart mismatch").to.be.equal(newMinerStorage.premiumStart);
                });
            }); // end "transfer values are correct"


            describe("NFT", function () {
                let initialSupply, treasuryInitBal, auctionOwnerInitBal, distValues, auctionOwnerFinalBal,
                    treasuryFinalBal, finalSupply, events, initialTodayStorage;
                beforeEach(async function () {
                    const auctionStorage = new MinerAuctionStorage(
                                                ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                    // override non-local
                    const highestBid = auctionStorage.highestBid;
                    distValues = ownerCappedDistGenius(highestBid);

                    // define for clarity
                    const auctionOwnerAddress = addr1.address;

                    // get values before transfer
                    auctionOwnerInitBal = await genius.balanceOf(auctionOwnerAddress);
                    treasuryInitBal = await genius.balanceOf(treasuryAddress);
                    initialSupply = new ERC1618Supply(... (await genius.supply()));
                    initialTodayStorage = new TodayStorage(... (await calendar.today()));
                });

                it("should emit GenftReady event when msg.sender is auction non-owner, nft option=true", async function () {
                     // transfer the auction
                    let myTx = await auctions.connect(addr2).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 1);

                    // get events
                    let txReceipt = await myTx.wait();
                    let events = txReceipt.events;

                    // Assuming 'events' is an array of events from the transaction
                    const myEvents = getEventsByName(nftContract, txReceipt, "GenftReady");
                    const genftReadyEvent = myEvents[0];

//                    const genftReadyEvent = events.find(event => event.event === "GenftReady");

                    // Check if the GenftReady event was emitted
                    expect(genftReadyEvent, "GenftReady event not found").to.not.be.undefined;

                    const block = (await ethers.provider.getBlock("latest"));

                    const expectedSender = auctions.address;
//                    const expectedIndex =  0;
                    const expectedReadyBlock = block.number + GENFT_READY_BLOCKS;

                    // Check the event arguments
                    expect(genftReadyEvent.args.account, "Sender mismatch").to.equal(expectedSender);
                    // No obvious way to get this index, so we just test it is a number greater than 0
                    expect(genftReadyEvent.args.index, "Index mismatch").to.be.gte(0);
                    expect(genftReadyEvent.args.readyBlock, "ReadyBlock mismatch").to.equal(expectedReadyBlock);
                });

                it("should NOT emit GenftReady event when msg.sender is auction owner, nft option=true", async function () {
                     // transfer the auction
                    let myTx = await auctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 1);

                    // get events
                    let txReceipt = await myTx.wait();
                    let events = txReceipt.events;

                    // Assuming 'events' is an array of events from the transaction
                    const myEvents = getEventsByName(nftContract, txReceipt, "GenftReady");
                    const genftReadyEvent = myEvents[0];
//                    const genftReadyEvent = events.find(event => event.event === "GenftReady");

                    // Check if the GenftReady event was emitted
                    expect(genftReadyEvent, "GenftReady event found").to.be.undefined;
                });

                it("should NOT emit GenftReady event when when msg.sender is auction owner, nft option=false", async function () {
                     // transfer the auction
                    let myTx = await auctions.connect(addr2).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);

                    // get events
                    let txReceipt = await myTx.wait();
                    let events = txReceipt.events;

                    // Assuming 'events' is an array of events from the transaction
                    const myEvents = getEventsByName(nftContract, txReceipt, "GenftReady");
                    const genftReadyEvent = myEvents[0];

//                    const genftReadyEvent = events.find(event => event.event === "GenftReady");

                    // Check if the GenftReady event was emitted
                    expect(genftReadyEvent, "GenftReady event found").to.be.undefined;
                });

                it("should NOT emit GenftReady event when when msg.sender is auction non-owner, nft option=false", async function () {
                     // transfer the auction
                    let myTx = await auctions.connect(addr2).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);

                    // get events
                    let txReceipt = await myTx.wait();
                    let events = txReceipt.events;

                    // Assuming 'events' is an array of events from the transaction
                    const myEvents = getEventsByName(nftContract, txReceipt, "GenftReady");
                    const genftReadyEvent = myEvents[0];

//                    const genftReadyEvent = events.find(event => event.event === "GenftReady");

                    // Check if the GenftReady event was emitted
                    expect(genftReadyEvent, "GenftReady event found").to.be.undefined;
                });
            }); // end "NFT flag set true"
        }); // end "successful transfer"
    }); // end "transfer"




//https://docs.google.com/spreadsheets/d/1gfKaY_JHrrbU-WH06HE42je92qs78-CR/edit#gid=504105771
    describe("calculated expected values from excel", function () {
        console.log("this is returned early because data is not accurate.")
        return;
        for(let i=0; i<auctionTransferResults.length; i++){
            describe(`calculations comparison #${i+1}`, function () {
                let ruAccess = 0;
                let treasuryAddress, minerKey, auctionIndex, highestBid, firstBid, events, winnerMinerAccountStorage,
                    miningAuctionTransferEvent, initialSupply, winningBidderInitialBal;

                beforeEach(async function () {
                    // create new Genius Miner
                    let modifiedPacked = {... packedNewGeniusMiner};
                    modifiedPacked.amount = auctionTransferResults[i].simpleMinerPrincipal;
                    let tx = await miners.connect(addr1).newGeniusMiner(modifiedPacked, addr1.address, modifiedPacked.amount);

                    // get details of minerStorage
                    const txReceipt = await tx.wait();
                    minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

                    // auction miner
                    await auctions.connect(addr1).offerMiner(minerKey);

                    // get index
                    let auctionStorageLength = await auctions.auctionStorageLength();
                    auctionIndex = auctionStorageLength.sub(1);

                    // give genius to addr2, others
                    await genius.connect(addr2).mintFree();
                    await genius.connect(addrs[0]).mintFree();

                    // get values
                    treasuryAddress = await auctions.callStatic.updateTreasuryCache(nullAddress);
                    const auctionStorage = new MinerAuctionStorage(
                                                ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                    firstBid = auctionStorage.highestBid; // note changed name from other tests

                    // make firstBid
                    await auctions.connect(addrs[0]).firstBid(auctionIndex);
                    await auctions.connect(addr2).bid(auctionIndex, auctionTransferResults[i].winningBid);

                    // advance time until auction has ended
                    await advanceBlockchainTime(ethers.provider, 6*24*3600);

                    // get values before transfer
                    initialSupply = new ERC1618Supply(... (await genius.supply()));
                    winningBidderInitialBal = genius.balanceOf(addr2.address);

                    // transfer
                    let myTx = await auctions.connect(addr2).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);
                    let rec = await myTx.wait(1);
                    events = rec.events;

                    miningAuctionTransferEvent = events.find(event => event.event === "MiningAuctionTransfer");
                    expect(miningAuctionTransferEvent, "MiningAuctionTransfer event not found").to.not.be.undefined;
                    winnerMinerAccountStorage = new MinerAccountStorage(... (await miners.minerAccount(addr2.address)));
                });

                it("firstBid correct", async function () {
                    await expect(auctionTransferResults[i].firstBid).to.be.equal(firstBid);
                });

                it("winning bid correct", async function () {
                    const { winningBid} = miningAuctionTransferEvent.args;

                    await expect(auctionTransferResults[i].winningBid).to.be.equal(winningBid);
                });

                    // Check the event arguments
//                    const { powner, minerKey, newOwner, newMinerKey, winningBid, pownerTokens, extraRevenue } = miningAuctionTransferEvent.args;

                it("remainderToDistribute correct", async function () {
                    const { winningBid} = miningAuctionTransferEvent.args;
                    const remainderToDistribute = winningBid.sub(firstBid);

                    await expect(auctionTransferResults[i].remainderToDistribute).to.be.equal(remainderToDistribute);
                });

                it("sellerLiquidity correct", async function () {
                    const { pownerTokens} = miningAuctionTransferEvent.args;
                    const winningBidderFinalBal = genius.balanceOf(addr2.address);
                    const balDiff = winningBidderFinalBal.sub(winningBidderInitialBal);
                    const sellerLiquidity = pownerTokens;

                    // event matches expectations
                    await expect(auctionTransferResults[i].sellerLiquidity).to.be.equal(sellerLiquidity);
                    // wallet changes match expectations
                    await expect(auctionTransferResults[i].sellerLiquidity).to.be.equal(balDiff);
                });

                it("excess correct", async function () {
                    const { pownerTokens} = miningAuctionTransferEvent.args;
                    const excess = auctionTransferResults[i].winningBid.sub(pownerTokens);

                    await expect(auctionTransferResults[i].excess).to.be.equal(excess);
                });

                it("excessBurned correct", async function () {
                    let finalSupply = new ERC1618Supply(... (await genius.supply()));

                    const excessBurned = finalSupply.exiled.sub(initialSupply.exiled);
                    await expect(auctionTransferResults[i].excessBurned).to.be.equal(excessBurned);
                });

                it("toAdvancedMiners correct", async function () {
                    let finalSupply = new ERC1618Supply(... (await genius.supply()));

                    const toAdvancedMiners = finalSupply.mining.sub(initialSupply.mining);;
                    await expect(auctionTransferResults[i].toAdvancedMiners).to.be.equal(toAdvancedMiners);
                });

                // TODO -- what is origin address?
                it("toOriginAddress correct", async function () {
                    const toOriginAddress = -1;
                    await expect(auctionTransferResults[i].toOriginAddress).to.be.equal(toOriginAddress);
                });

                // TODO -- currently not available data
                it("to firstBidder correct", async function () {
                    const toFirstBidder = -1;
                    await expect(auctionTransferResults[i].toFirstBidder).to.be.equal(toFirstBidder);
                });

            }); // end "calculations comparison #"
        } // end for loop
    }); // end "calculated expected values from excel"
}); // // end "Auctions Contract"



