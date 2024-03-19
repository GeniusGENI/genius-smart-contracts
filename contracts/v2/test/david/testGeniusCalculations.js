const { expect } = require('chai');
const { ethers } = require('hardhat');
const { GeniusCalculator } = require('../../utils/index');

describe('GeniusCalculator', function () {
    let calculator;

    before(async function () {
        calculator = new GeniusCalculator();
    });


    const testCases = [
        { genius: 100, promiseDays: 10, tolerance: 0.01 },
        { genius: 200, promiseDays: 20, tolerance: 0.01 },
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
});
