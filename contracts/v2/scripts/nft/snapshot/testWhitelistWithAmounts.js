// To run:
// npx mocha contracts/v2/scripts/nft/snapshot/testWhitelistWithAmounts.js

const fs = require('fs');
const path = require('path');
const { expect } = require('chai');
const settings = require('./settings');

const snapshotFilePath = path.join(__dirname, 'snapshot_results.json');
const whitelistFilePath = path.join(__dirname, 'whitelisted_with_amounts.json');

const ULTIMATE_PACK_ID = "57896044618658097711785492504343953926634992332820282019728792003956564819966";
const BOOSTER_PACK_ID = "57896044618658097711785492504343953926634992332820282019728792003956564819967";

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

function calculateNFTs(balances) {
    let totalNFTs = BigInt(0);

    for (const [id, amount] of Object.entries(balances)) {
        const absoluteAmount = BigInt(amount) < 0 ? -BigInt(amount) : BigInt(amount); // Ensure non-negative values
        if (id === ULTIMATE_PACK_ID) {
            totalNFTs += absoluteAmount * BigInt(16);
        } else if (id === BOOSTER_PACK_ID) {
            totalNFTs += absoluteAmount * BigInt(4);
        } else {
            totalNFTs += absoluteAmount;
        }
    }

    return totalNFTs;
}

describe('Whitelist with Amounts Validation', function () {
    const snapshotResults = loadJSON(snapshotFilePath);
    const whitelist = loadJSON(whitelistFilePath);

    for (const [chain, config] of Object.entries(settings)) {
        describe(`${chain}`, function () {
            const balances = snapshotResults[chain]?.balances || {};
            const whitelistedAddresses = whitelist[chain] || {};

            // Test addresses that should be in the whitelist
            for (const [address, amount] of Object.entries(whitelistedAddresses)) {
                it(`should validate that address ${address} owns the correct number of NFTs`, function () {
                    const tokens = balances[address] || {};
                    const totalTokens = calculateNFTs(tokens);
                    expect(totalTokens.toString()).to.equal(amount);
                });
            }

            // Test addresses that should not be in the whitelist
            for (const [address, tokens] of Object.entries(balances)) {
                const totalTokens = calculateNFTs(tokens);

                if (!whitelistedAddresses[address]) {
                    it(`should validate that address ${address} does not qualify for the whitelist`, function () {
                        expect(totalTokens).to.equal(BigInt(0));
                    });
                }
            }
        });
    }
});
