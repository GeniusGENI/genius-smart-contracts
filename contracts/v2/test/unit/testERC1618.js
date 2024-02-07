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


describe("Genius Contract Tests", function () {
    describe("libGenius.currentGeniusDay", function () {
        it("example", async function () {
            expect(1, "test not implemented").to.equal(0);
        });
    });
});