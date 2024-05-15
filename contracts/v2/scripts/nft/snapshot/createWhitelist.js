// Run via either
// node contracts/v2/scripts/nft/snapshot/createWhitelist.js
// npx hardhat run contracts/v2/scripts/nft/snapshot/createWhitelist.js

const fs = require('fs');
const path = require('path');

// Load snapshot results
const snapshotFilePath = path.join(__dirname, 'snapshot_results.json');
const whitelistFilePath = path.join(__dirname, 'whitelisted.json');

function loadResults() {
    try {
        if (fs.existsSync(snapshotFilePath)) {
            const data = fs.readFileSync(snapshotFilePath);
            return JSON.parse(data, (key, value) => (key && typeof value === 'string' && value.match(/^\d+n$/)) ? BigInt(value.slice(0, -1)) : value);
        } else {
            throw new Error('Snapshot results file not found');
        }
    } catch (error) {
        console.error("Error loading results:", error);
        throw error;
    }
}

function createWhitelist(results) {
    const whitelist = {};

    for (const [chain, { balances }] of Object.entries(results)) {
        whitelist[chain] = [];

        for (const [address, tokens] of Object.entries(balances)) {
            const totalTokens = Object.values(tokens).reduce((acc, value) => acc + BigInt(value), BigInt(0));

            if (totalTokens >= 5n) {
                whitelist[chain].push(address);
            }
        }
    }

    return whitelist;
}

function saveWhitelist(whitelist) {
    fs.writeFileSync(whitelistFilePath, JSON.stringify(whitelist, null, 2));
    console.log("Whitelist saved successfully.");
}

function main() {
    const results = loadResults();
    const whitelist = createWhitelist(results);
    saveWhitelist(whitelist);
}

main();
