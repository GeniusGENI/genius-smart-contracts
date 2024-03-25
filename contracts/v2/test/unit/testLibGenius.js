// Test via: npx hardhat test contracts/v2/test/unit/testLibGenius
// or npx hardhat test contracts/v2/test/unit/testLibGenius.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedNewGeniusMiner, PackedGiftRedeem } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, calculateExpectedGiftAfterMintingWithGenius,
        currentGeniusDayGivenTempo, getCurrentBlockTimestamp } = require('../../utils/index.js');
const { INITIAL_SHARE_RATE, SHARE_PRECISION, PHI_PRECISION, PHI_DIV_100, MIN_GENIUS_FOR_GIFT,
        MINER_MAX_GENIUS} = require('../../utils/constants.js');

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

////Local
geniusContractGiftTokenAddress='0xc5a5C42992dECbae36851359345FE25997F5C42d';
geniusContractMinersAddress = '0x67d269191c92Caf3cD7723F116c85e6E9bf55933';
geniusContractGeniusTokenAddress = '0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f';
const geniusContractCalendarAddress = '0x09635F643e140090A9A8Dcd712eD6285858ceBef';
const geniusContractLibGeniusAddress = '0x59b670e9fA9D0A427751Af201D676719a970857b';

describe("Lib Genius Contract Tests", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar;
    let owner, addr1, addr2, addrs;
    const initialAmountToGive = ethers.utils.parseUnits("1000", 18);
    const nullAddress = '0x0000000000000000000000000000000000000000';
    const GENIUS_OA = '0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266';

    beforeEach(async function () {

        // TODO -- consider creating/importing a deployment function that returns the contracts or contract-holding class
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        // Deploy Genius
//        Genius = await ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius");
//        genius = await Genius.deploy(GENIUS_OA, GENIUS_OA); // params: grantor, treasury
//        await genius.deployed();
//
//        // Deploy Gift
//        Gift = await ethers.getContractFactory("contracts/v2/contracts/Gift.sol:Gift");
//        gift = await Gift.deploy();
//        await gift.deployed();
//
//        // Deploy Miners
//        Miners = await ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners"); // path needed as there are multiple instances of Miners
//        miners = await Miners.deploy(); // can not deploy due to gas limit
//        await miners.deployed();


//        //// Attaching

        // Attach Gift
        Gift = await ethers.getContractFactory("contracts/v2/contracts/Gift.sol:Gift");
        gift = await Gift.attach(geniusContractGiftTokenAddress);

        // Attach Miners
        Miners = await ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners");
        miners = await Miners.attach(geniusContractMinersAddress);

        // Attach Genius
        Genius = await ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius");
        genius = await Genius.attach(geniusContractGeniusTokenAddress);

        // Attach Calendar
        Calendar = await ethers.getContractFactory("contracts/v2/contracts/Calendar.sol:Calendar");
        calendar = await Calendar.attach(geniusContractCalendarAddress);

        // Mint tokens to owner -- 4960804579243055025665 tokens
        const bal = await gift.balanceOf(owner.address)
        if (bal < 4960804579243055025665){
            await gift.mintFree();
        }

        // Transfer tokens from owner to addr1
        await gift.transfer(addr1.address, initialAmountToGive);
    });

    describe("libGenius.currentGeniusDay", function () {
        it("off-chain == onchain calculations", async function () {
            // const tempo = calendar.getTempo();
            // const {timestamp} = await getCurrentBlockTimestamp(ethers);
            const tempo = 0;
            const timestamp = 1707237006;
            const geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);
            expect(geniusDay, "test not implemented").to.equal(419);
        });
    });
});
