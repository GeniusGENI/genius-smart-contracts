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
            let auctionStorage = await auctions.auctionStorage(0);
            console.log(auctionStorage);
            expect(0, "test not implemented").to.be.equal(1)
        });
    }); // end "Basic Tests"

    describe("offerMiner", function () {
        it("todo", async function () {
//            await auctions.offerMiner(0);
            expect(0, "test not implemented").to.be.equal(1)
        });
    }); // end "offerMiner
}); // // end "Auctions Contract"

