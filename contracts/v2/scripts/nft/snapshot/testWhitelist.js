// To run:
// npx mocha contracts/v2/scripts/nft/snapshot/testWhitelist.js

const fs = require('fs');
const path = require('path');
const { expect } = require('chai');
const BigNumber = require('bignumber.js');  // Import BigNumber library
const settings = require('./settings');

const snapshotFilePath = path.join(__dirname, 'snapshot_results.json');
const whitelistFilePath = path.join(__dirname, 'whitelisted.json');

function loadJSON(filePath) {
    try {
        if (fs.existsSync(filePath)) {
            const data = fs.readFileSync(filePath);
            return JSON.parse(data, (key, value) => (key && typeof value === 'string' && value.match(/^\d+n$/)) ? BigInt(value.slice(0, -1)) : value);
        } else {
            throw new Error(`File not found: ${filePath}`);
        }
    } catch (error) {
        console.error(`Error loading file: ${filePath}`, error);
        throw error;
    }
}

describe('Whitelist Validation', function () {
    const snapshotResults = loadJSON(snapshotFilePath);
    const whitelist = loadJSON(whitelistFilePath);

    for (const [chain, config] of Object.entries(settings)) {
        describe(`${chain}`, function () {
            const balances = snapshotResults[chain]?.balances || {};
            const whitelistedAddresses = whitelist[chain] || [];

            // Test addresses that should be in the whitelist
            whitelistedAddresses.forEach(address => {
                it(`should validate that address ${address} owns 5 or more NFTs`, function () {
                    const tokens = balances[address] || {};
                    const totalTokens = Object.values(tokens).reduce((acc, value) => acc.plus(new BigNumber(value)), new BigNumber(0));
                    expect(totalTokens.isGreaterThanOrEqualTo(new BigNumber(5))).to.be.true;
                });
            });

            // Test addresses that should not be in the whitelist
            for (const [address, tokens] of Object.entries(balances)) {
                const totalTokens = Object.values(tokens).reduce((acc, value) => acc.plus(new BigNumber(value)), new BigNumber(0));
                if (totalTokens.isLessThan(new BigNumber(5))) {
                    it(`should validate that address ${address} owns less than 5 NFTs`, function () {
                        expect(whitelistedAddresses).to.not.include(address);
                    });
                }
            }
        });
    }
});
