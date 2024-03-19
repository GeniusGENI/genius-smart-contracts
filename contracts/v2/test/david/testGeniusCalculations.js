const { expect } = require('chai');
const { ethers } = require('hardhat');
const { GeniusCalculator } = require('../../utils/index');

describe('GeniusCalculator', function () {
    let calculator;

    before(async function () {
        calculator = new GeniusCalculator();
    });


    const testCases = [
        { genius: 100, promiseDays: 10,  shareRate: 20000, tolerance: 0.01 },
        { genius: 200, promiseDays: 20,  shareRate: 20000, tolerance: 0.01 },
        { genius: 123456789, promiseDays: 20,  shareRate: 20000, tolerance: 0.01 },
        { genius: 123456789, promiseDays: 4444,  shareRate: 20000, tolerance: 0.01 },
        { genius: 123456789, promiseDays: 90,  shareRate: 20000, tolerance: 0.01 },
        { genius: 123456789, promiseDays: 90,  shareRate: 9999999, tolerance: 0.01 },
        { genius: 123456789, promiseDays: 1234,  shareRate: 9999999, tolerance: 0.01 },
        // Add more test cases as needed
    ];

    testCases.forEach(({ genius, promiseDays, tolerance }) => {
        it(`should convert genius ${genius} to rewards and back within a tolerance of ${tolerance}`, async function () {
            const geniusBN = ethers.BigNumber.from(genius);
            const effectiveGenius = calculator.calculateEffectiveGenius(geniusBN, promiseDays);
            const originalGenius = calculator.approximateGenius(effectiveGenius, promiseDays);

            // Use BigNumber methods for comparison
            const difference = originalGenius.sub(geniusBN).abs();
            const percentageDifference = difference.mul(100).div(geniusBN);

            // Convert the final result to a number for comparison with the tolerance
            expect(percentageDifference.toNumber() / 100).to.be.lessThanOrEqual(tolerance);
        });
    });


    testCases.forEach(({ genius, promiseDays, shareRate, tolerance }) => {
        it(`should convert genius ${genius} to rewardShares and back within a tolerance of ${tolerance}`, async function () {
            const geniusBN = ethers.BigNumber.from(genius);
            const shareRateBN = ethers.BigNumber.from(shareRate);

            const rewardShares = calculator.calculateRewardShares(geniusBN, promiseDays, shareRateBN);
            const originalGenius = calculator.calculateGeniusFromRewardShares(rewardShares, promiseDays, shareRateBN);

            console.log({rewardShares});
            console.log({originalGenius});
            console.log({genius});

            const difference = originalGenius.sub(geniusBN).abs();
            const percentageDifference = difference.mul(100).div(geniusBN);

            expect(percentageDifference.toNumber() / 100).to.be.lessThanOrEqual(tolerance);
        });
    });

    // TODO -- now make sure our estimates are accurate  -- that the miner creates that amount

});
