// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { } = require('../../utils/index.js');
const { } = require('../../utils/constants.js');

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;
var geniusContractAuctionsAddress = process.env.GENIUS_CONTRACT_AUCTIONS;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

////Local
geniusContractGiftTokenAddress='0xc5a5C42992dECbae36851359345FE25997F5C42d';
geniusContractMinersAddress = '0x67d269191c92Caf3cD7723F116c85e6E9bf55933';
geniusContractGeniusTokenAddress = '0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f';
const geniusContractCalendarAddress = '0x09635F643e140090A9A8Dcd712eD6285858ceBef';
const geniusContractLibGeniusAddress = '0x59b670e9fA9D0A427751Af201D676719a970857b';

console.log("HELLO?")

describe("Auctions Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar;
    let owner, addr1, addr2, addrs;
    const initialAmountToGive = ethers.utils.parseUnits("1000", 18);
    const nullAddress = '0x0000000000000000000000000000000000000000';

    beforeEach(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        // Attach Miners
        Miners = await ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners");
        miners = await Miners.attach(geniusContractMinersAddress);

        // Attach Auctions
        Auctions = await ethers.getContractFactory("contracts/v2/contracts/Auctions.sol:Auctions");
        auctions = await Auctions.attach(geniusContractAuctionsAddress);
    }); // end beforeEach


//    auctionStorage: An array of MinerAuctionStorage structs, which stores all the currently active auctions.
//    cacheTreasury: An address variable that presumably caches the treasury address for gas optimization purposes.

    describe("Basic Tests", function () {
        it("auctionStorage initialized to one", async function () {
            console.log("auctionStorage");
            let auctionStorage = MinerAuctionStorage(.. (await auctions.auctionStorage(0));
            console.log(auctionStorage);
            expect(0, "test not implemented").to.be.equal(1)
        });
    }); // end "Basic Tests"

    describe("offerMiner", function () {
        let minerKey = 1;

        it("todo", async function () {
//            await auctions.offerMiner(0);
            expect(0, "test not implemented").to.be.equal(1)
        });

        describe("correct values saved in auctionStorage", function () {
            it("value 1", async function () {
    //            await auctions.offerMiner(0);
                expect(0, "test not implemented").to.be.equal(1)
            });


            it("should emit MinerAuctionOffered event when a miner is offered for auction", async function () {
                // Expect the function call to emit the MinerAuctionOffered event with the specified arguments
                await expect(auctions.offerMiner(minerKey))
                    .to.emit(auctions, "MinerAuctionOffered")
                    .withArgs(owner.address, minerKey);
            });
        }); //end "correct values saved in auctionStorage"
    }); // end "offerMiner

    describe("cancel (function)", function () {
        let minerKey = 1; // todo -- confirm
        let auctionIndex = 1; // todo -- confirm
        beforeEach(async function () {
            await auctions.offerMiner(minerKey);
        });

        describe("Thwards attack vectors:", function () {
            it("can not remove auctions by sending in null data", async function () {
                // todo -- may need to make a contract to do this, since owner is 0
                // todo -- get count of auctions, send null data, get count, compare
                await auctions.cancel(0, nullAddress, 0);
                expect(0, "test not implemented").to.be.equal(1);
            });

        });

        describe("can not cancel with condition:", function () {
            // todo -- does this include the 'bid' by the miners contract?

            it("index is 0", async function () {
                await expect(auctions.cancel(0, owner.address, minerKey)).to.be.revertedWith("EFirstIndexProhibited");
            });

            it("auction has one bid", async function () {
                await expect(auctions.cancel(auctionIndex, owner.address, minerKey)).to.be.revertedWith("EFirstIndexProhibited");
            });

            it("sender is GENIUS_CONTRACT_AUCTIONS", async function () {
//                await auctions.cancel(auctionIndex, owner.address, minerKey).to.be.revertedWith("EUnauthorized");
                expect(0, "test not implemented").to.be.equal(1);
            });

            it("sender is GENIUS_CONTRACT_COLLATERAL_AUCTIONS", async function () {
//                await auctions.cancel(auctionIndex, owner.address, minerKey).to.be.revertedWith("EUnauthorized");
                expect(0, "test not implemented").to.be.equal(1);
            });

            // todo -- not sure if viable. However, miners contract gives warning
            it("miner that is not at auction", async function () {
//                await auctions.cancel(auctionIndex, owner.address, minerKey).to.be.revertedWith("EUnauthorized");
                expect(0, "test not implemented").to.be.equal(1);
            });


        });

        it("should emit MinerAuctionCancel event when an auction is cancelled", async function () {
            // Assuming the first auction has index 1 (as index 0 is reserved)
            const auctionIndex = 1;

            // Expect the function call to emit the MinerAuctionCancel event with the specified arguments
            await expect(auctions.cancel(auctionIndex, owner.address, minerKey))
                .to.emit(auctions, "MinerAuctionCancel")
                .withArgs(owner.address, minerKey);
        });
    }); // end "cancel (function)"

    describe("firstBid", function () {
        // todo -- adjust
        let index = 0;
            it("can't bid on index 0", async function () {
                await expect(auctions.firstBid(0, 1)).to.be.revertedWith("EFirstIndexProhibited");
            });

            it("can't call when already bid", async function () {
//                expect(0, "test not implemented").to.be.equal(1);
                await expect(auctions.firstBid(0, 1)).to.be.revertedWith("EFirstIndexProhibited");
            });

    }); // end "firstBid"


}); // // end "Auctions Contract"



