const { expect } = require('chai');
const { ethers } = require('hardhat');
const { PackedNewGeniusMiner, MinerFlags  } = require('../../utils/structures.js');
const { GeniusCalculator, getSharesFlags, constructShareFlags } = require('../../utils/index');
const { NULL_ADDRESS } = require('../../utils/constants');
const { deploy, deployAll } = require("../../utils/deployment")

describe('GeniusCalculator', function () {
    let calculator, genius, miners;
    let owner, addr1, addr2, addrs;

    before(async function () {
        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;

//        calculator = new GeniusCalculator();
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

    });

    // Overflow cases will come out incorrect but will output "OVERFLOW"
    const testCases = [
        { geniusAmount: 100, promiseDays: 90,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 200, promiseDays: 900,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 490,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 4444,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 290,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 490,  shareRate: 9999999, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 1234,  shareRate: 9999999, tolerance: 0.001 },
        { geniusAmount: 9876543210123, promiseDays: 1000,  shareRate: 99999999, tolerance: 0.001 },
        { geniusAmount: 98765432101234, promiseDays: 90,  shareRate: 88889999999, tolerance: 0.001 },
        { geniusAmount: 98765432101234, promiseDays: 4444,  shareRate: 777788889999999, tolerance: 0.001 },
    ];

/*
    | bit 88 | bit 87 | bit 86   | bit 85	   | bit 84  	     | bit 83 ... bit 1  |
    | Policy | Credit | Released | CO Access   | Beneficiary     | Amount            |
*/


    describe('getSharesFlags Function Tests', function () {
        // Loop over all 32 possible combinations of the 5 flags
        for (let i = 0; i < 32; i++) {
            // Add varying shares for each test case to test different scenarios
            const sharesExample = BigInt(i);  // Use the loop index as an example shares amount
            const flagsBigNumber = BigInt(i) << BigInt(83);  // Set flags at high positions
            const bigNumber = flagsBigNumber + sharesExample;  // Combine shares and flags
            const binaryString = bigNumber.toString(2);  // Convert to binary string for logging

            it(`Test with flags and shares: ${binaryString}`, async function () {
                const { shares, beneficiary, coAccess, released, credit, policy } = getSharesFlags(bigNumber);

                // Convert each bit to boolean and compare
                const expectedBeneficiary = Boolean((i >> 0) & 1);
                const expectedCoAccess = Boolean((i >> 1) & 1);
                const expectedReleased = Boolean((i >> 2) & 1);
                const expectedCredit = Boolean((i >> 3) & 1);
                const expectedPolicy = Boolean((i >> 4) & 1);

                expect(beneficiary, "beneficiary mismatch").to.equal(expectedBeneficiary);
                expect(coAccess, "coAccess mismatch").to.equal(expectedCoAccess);
                expect(released, "released mismatch").to.equal(expectedReleased);
                expect(credit, "credit mismatch").to.equal(expectedCredit);
                expect(policy, "policy mismatch").to.equal(expectedPolicy);
                expect(shares).to.equal(sharesExample, "Shares mismatch");  // Verify that the shares are correctly extracted
            });
        }
    });


    // This is a simpler tests for the 5 flags
    describe('constructShareFlags Function Tests', function () {
        // Loop over all 32 possible combinations of the 5 flags
        for (let i = 0; i < 32; i++) {
            it(`Test scenario #${i} with flag configuration: ${i.toString(2).padStart(5, '0')}`, function () {
                // Construct flag object based on the bits in i
                const flags = {
                    policy: Boolean(i & (1 << 4)),       // Bit 4
                    credit: Boolean(i & (1 << 3)),       // Bit 3
                    released: Boolean(i & (1 << 2)),     // Bit 2
                    coAccess: Boolean(i & (1 << 1)),     // Bit 1
                    beneficiary: Boolean(i & 1)          // Bit 0
                };

                const expectedFlagsBigInt = i;  // The expected result is simply the number i
                const constructedFlags = constructShareFlags(flags);

                // Check if constructed BigInt matches expected BigInt
                expect(constructedFlags).to.equal(expectedFlagsBigInt, `Mismatch for configuration: ${i.toString(2).padStart(5, '0')}`);
            });
        }
    });

    // This takes a 100 random possibilities and tests them. 16 flags.
    describe('MinerFlags Class Tests', function () {
        for (let testIndex = 0; testIndex < 100; testIndex++) {
            it(`Random test scenario #${testIndex}`, function () {
                let randomFlags = Math.floor(Math.random() * 65536);

                // Explicitly clear bits 9, 10
                randomFlags &= ~( (1 << 9) | (1 << 10));

                const minerFlags = new MinerFlags();
                // Set each flag based on its bit position
                minerFlags.era = Boolean(randomFlags & (1 << 0));
                minerFlags.exodus = Boolean(randomFlags & (1 << 1));
                minerFlags.reserved = Boolean(randomFlags & (1 << 2));
                minerFlags.lemClaim = Boolean(randomFlags & (1 << 3));
                minerFlags.noTx = Boolean(randomFlags & (1 << 4));
                minerFlags.ruAccess = Boolean(randomFlags & (1 << 5));
                minerFlags.auction = Boolean(randomFlags & (1 << 6));
                minerFlags.guaranteed = Boolean(randomFlags & (1 << 7));
                minerFlags.mintNft = Boolean(randomFlags & (1 << 8));
                // Make sure to handle all defined flags
                minerFlags.beneficiary = Boolean(randomFlags & (1 << 11));
                minerFlags.coAccess = Boolean(randomFlags & (1 << 12));
                minerFlags.released = Boolean(randomFlags & (1 << 13));
                minerFlags.credit = Boolean(randomFlags & (1 << 14));
                minerFlags.policy = Boolean(randomFlags & (1 << 15));

                const encodedFlags = minerFlags.encodeFlags();

                // Detailed logging
                console.log(`Test #${testIndex}:`);
                console.log(`Random flags = ${randomFlags.toString(2).padStart(16, '0')}`);
                console.log(`Encoded flags = ${encodedFlags.toString(2).padStart(16, '0')}`);
                console.log(`Flag settings: ${JSON.stringify(minerFlags)}`);

                expect(encodedFlags).to.equal(randomFlags, `Mismatch for random configuration: ${randomFlags.toString(2).padStart(16, '0')}`);
            });
        }
    });


//    testCases.forEach(({ geniusAmount, promiseDays, shareRate, tolerance }) => {
//        it(`OFF CHAIN CALC - should convert geniusAmount ${geniusAmount} to rewardShares and back within a tolerance of ${tolerance}`, async function () {
//            const geniusAmountBN = ethers.BigNumber.from(geniusAmount);
//            const shareRateBN = ethers.BigNumber.from(shareRate);
//
//            // calculate reward shares
//            const calculatedRewardShares = calculator.calculateRewardShares(geniusAmountBN, promiseDays, shareRateBN);
//            // calculate back to original genius
//            const calculatedOriginalGenius = calculator.calculateGeniusFromRewardShares(calculatedRewardShares, promiseDays, shareRateBN);
//
//            // calculate difference
//            const difference = calculatedOriginalGenius.sub(geniusAmountBN).abs();
//            const percentageDifference = difference.mul(100).div(geniusAmountBN);
//
//            expect(percentageDifference.toNumber() / 100).to.be.lessThanOrEqual(tolerance);
//
//        });
//    });
//
//        it(`Genius Miner`, async function () {
//            const geniusAmountBN = ethers.BigNumber.from(geniusAmount);
//            await genius.connect(addr1).mintFree();
//
//            let packedNewGeniusMiner = new PackedNewGeniusMiner(
//                genius.address, // token address
//                geniusAmount,            // amount (uint96)
//                addr1.address,  // beneficiary address
//                32768,                // flags (uint16)
//                promiseDays,              // promiseDays (uint16)
//                0,                // unused1 (uint64)
//                NULL_ADDRESS,     // coAccess address
//                0                 // unused2 (uint96)
//            );
//
//            const shareRateActual = await miners.shareRate();
//            const calculatedRewardShares = calculator.calculateRewardShares(geniusAmountBN, promiseDays, shareRateActual);
//            const retData = await miners.connect(addr1).callStatic.newGeniusMiner(
//                                  packedNewGeniusMiner, addr1.address, geniusAmount);
//            const rewardSharesReceived = retData.rewardShares;
//
//            expect(rewardSharesReceived, "reward shares mismatch").to.be.closeTo(calculatedRewardShares,5);
//
//            // calculate back to original genius
//            const calculatedOriginalGenius = calculator.calculateGeniusFromRewardShares(rewardSharesReceived, promiseDays, shareRateActual);
//
//
//            // calculate difference
//            const difference = calculatedOriginalGenius.sub(geniusAmountBN).abs();
//            const percentageDifference = difference.mul(100).div(geniusAmountBN);
//
//            expect(percentageDifference.toNumber() / 100).to.be.lessThanOrEqual(tolerance);
//        });
//
//
});
