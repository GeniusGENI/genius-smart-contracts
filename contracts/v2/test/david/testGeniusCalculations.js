const { expect } = require('chai');
const { ethers } = require('hardhat');
const { PackedNewGeniusMiner  } = require('../../utils/structures.js');
const { GeniusCalculator, calculateRewardShares } = require('../../utils/index');
const { NULL_ADDRESS } = require('../../utils/constants');
const { deploy, deployAll } = require("../../utils/deployment")

describe('GeniusCalculator', function () {
    let calculator, genius, miners;
    let owner, addr1, addr2, addrs;

    before(async function () {
        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;

        calculator = new GeniusCalculator();
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

    });


    const testCases = [
        { geniusAmount: 100, promiseDays: 90,  shareRate: 20000, tolerance: 0.01 },
        { geniusAmount: 200, promiseDays: 900,  shareRate: 20000, tolerance: 0.01 },
        { geniusAmount: 123456789, promiseDays: 490,  shareRate: 20000, tolerance: 0.01 },
        { geniusAmount: 123456789, promiseDays: 4444,  shareRate: 20000, tolerance: 0.01 },
        { geniusAmount: 123456789, promiseDays: 290,  shareRate: 20000, tolerance: 0.01 },
        { geniusAmount: 123456789, promiseDays: 490,  shareRate: 9999999, tolerance: 0.01 },
        { geniusAmount: 123456789, promiseDays: 1234,  shareRate: 9999999, tolerance: 0.01 },
        // Add more test cases as needed
    ];

    testCases.forEach(({ geniusAmount, promiseDays, tolerance }) => {
        it(`should convert geniusAmount ${geniusAmount} to rewards and back within a tolerance of ${tolerance}`, async function () {
            const geniusAmountBN = ethers.BigNumber.from(geniusAmount);
            const effectiveGenius = calculator.calculateEffectiveGenius(geniusAmountBN, promiseDays);
            const originalGenius = calculator.approximateGenius(effectiveGenius, promiseDays);

            // Use BigNumber methods for comparison
            const difference = originalGenius.sub(geniusAmountBN).abs();
            const percentageDifference = difference.mul(100).div(geniusAmountBN);

            // Convert the final result to a number for comparison with the tolerance
            expect(percentageDifference.toNumber() / 100).to.be.lessThanOrEqual(tolerance);
        });
    });


    testCases.forEach(({ geniusAmount, promiseDays, shareRate, tolerance }) => {
        it(`should convert geniusAmount ${geniusAmount} to rewardShares and back within a tolerance of ${tolerance}`, async function () {
            const geniusAmountBN = ethers.BigNumber.from(geniusAmount);
            const shareRateBN = ethers.BigNumber.from(shareRate);

            const rewardShares = calculator.calculateRewardShares(geniusAmountBN, promiseDays, shareRateBN);
            const originalGenius = calculator.calculateGeniusFromRewardShares(rewardShares, promiseDays, shareRateBN);

            console.log({rewardShares});
            console.log({originalGenius});
            console.log({geniusAmount});

            const difference = originalGenius.sub(geniusAmountBN).abs();
            const percentageDifference = difference.mul(100).div(geniusAmountBN);

            expect(percentageDifference.toNumber() / 100).to.be.lessThanOrEqual(tolerance);
        });
    });


//            let functionTx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, amountForMiner);
    testCases.forEach(({ geniusAmount, promiseDays, shareRate, tolerance }) => {
        it(`should convert geniusAmount ${geniusAmount} to rewardShares and match contract`, async function () {
            const geniusAmountBN = ethers.BigNumber.from(geniusAmount);
//            const shareRateBN = ethers.BigNumber.from(shareRate);
            await genius.connect(addr1).mintFree();

            let packedNewGeniusMiner = new PackedNewGeniusMiner(
                genius.address, // token address
                geniusAmount,            // amount (uint96)
                addr1.address,  // beneficiary address
                32768,                // flags (uint16)
                promiseDays,              // promiseDays (uint16)
                0,                // unused1 (uint64)
                NULL_ADDRESS,     // coAccess address
                0                 // unused2 (uint96)
            );

            const shareRateActual = await miners.shareRate();
            const calculatedRewardShares = calculator.calculateRewardShares(geniusAmountBN, promiseDays, shareRateActual);
            const calculatedRewardSharesV2 = calculateRewardShares(geniusAmountBN, promiseDays, shareRateActual);

            const retData = await miners.connect(addr1).callStatic.newGeniusMiner(
                                  packedNewGeniusMiner, addr1.address, geniusAmount);
            const rewardSharesReceived = retData.rewardShares;
            console.log({geniusAmount});
            console.log({calculatedRewardShares});
            console.log({calculatedRewardSharesV2});
            console.log({retData});
            console.log({rewardSharesReceived});

            expect(rewardSharesReceived).to.be.closeTo(calculatedRewardShares,5);
        });
    });



    // TODO -- now make sure our estimates are accurate  -- that the miner creates that amount

});
