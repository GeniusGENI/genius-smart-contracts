// Run via either
// node contracts/v2/scripts/nft/snapshot/createWhitelistWithAmounts.js
// npx hardhat run contracts/v2/scripts/nft/snapshot/createWhitelistWithAmounts.js

const fs = require('fs');
const path = require('path');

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

function saveJSON(filePath, data) {
    fs.writeFileSync(filePath, JSON.stringify(data, (key, value) => {
        return typeof value === 'bigint' ? value.toString() : value;
    }, 2));
}

function calculateNFTs(balances) {
    let totalNFTs = BigInt(0);

    for (const [id, amount] of Object.entries(balances)) {
        if (id === ULTIMATE_PACK_ID) {
            totalNFTs += BigInt(amount) * BigInt(16);
        } else if (id === BOOSTER_PACK_ID) {
            totalNFTs += BigInt(amount) * BigInt(4);
        } else {
            totalNFTs += BigInt(amount);
        }
    }

    return totalNFTs;
}

function createWhitelistWithAmounts(snapshotResults) {
    const whitelist = {};

    for (const [chain, data] of Object.entries(snapshotResults)) {
        whitelist[chain] = {};

        for (const [address, balances] of Object.entries(data.balances)) {
            const nftAmount = calculateNFTs(balances);

            if (nftAmount > 0) {
                whitelist[chain][address] = nftAmount.toString(); // Convert BigInt to string
            }
        }
    }

    return whitelist;
}

function main() {
    const snapshotResults = loadJSON(snapshotFilePath);
    const whitelist = createWhitelistWithAmounts(snapshotResults);
    saveJSON(whitelistFilePath, whitelist);
    console.log(`Whitelist with amounts saved to ${whitelistFilePath}`);
}

main();
