const { ethers } = require("hardhat");
const fs = require("fs");
const path = require("path");
require('dotenv').config();
const settings = require('./settings');  // Import settings

const MAX_RETRIES = 3;
const RETRY_DELAY_MS = 30000;

// Define the path for the snapshot results
const snapshotFilePath = path.join(__dirname, 'snapshot_results.json');

async function main() {
    const results = loadResults();
    let allValid = true;

    for (const [chain, config] of Object.entries(settings)) {
        const provider = new ethers.providers.JsonRpcProvider(config.rpcUrl);
        const contractAddress = "0x0001196f33963B1e3A93836887a8080dF3888888";
        const abi = [
            "function balanceOf(address account, uint256 id) view returns (uint256)",
            "function totalSupply(uint256 id) view returns (uint256)"
        ];
        const contract = new ethers.Contract(contractAddress, abi, provider);

        console.log(`Validating balances for ${chain}...`);

        if (!results[chain]?.balances) {
            console.error(`No data found for ${chain}`);
            allValid = false;
            continue;
        }

        const balances = results[chain].balances;
        const balanceChecks = [];
        const totalSupplyChecks = [];
        const tokenSupplyMap = {};

        for (const [address, tokenBalances] of Object.entries(balances)) {
            for (const [tokenId, savedBalance] of Object.entries(tokenBalances)) {
                balanceChecks.push(
                    runTest(`Balance for ${chain}, address ${address}, token ${tokenId}`, async () => {
                        const onChainBalance = await retry(() => contract.balanceOf(address, tokenId), MAX_RETRIES, RETRY_DELAY_MS);
                        if (onChainBalance.toString() !== savedBalance) {
                            throw new Error(`Mismatch: expected ${savedBalance}, got ${onChainBalance}`);
                        }
                    })
                );

                tokenSupplyMap[tokenId] = (tokenSupplyMap[tokenId] || BigInt(0)) + BigInt(savedBalance);
            }
        }

        await Promise.all(balanceChecks);

        for (const [tokenId, savedTotalSupply] of Object.entries(tokenSupplyMap)) {
            totalSupplyChecks.push(
                runTest(`Total supply for ${chain}, token ${tokenId}`, async () => {
                    const onChainTotalSupply = await retry(() => contract.totalSupply(tokenId), MAX_RETRIES, RETRY_DELAY_MS);
                    if (onChainTotalSupply.toString() !== savedTotalSupply.toString()) {
                        throw new Error(`Mismatch: expected ${savedTotalSupply}, got ${onChainTotalSupply}`);
                    }
                })
            );
        }

        await Promise.all(totalSupplyChecks);
    }

    if (allValid) {
        console.log("All balances and total supplies are valid.");
    } else {
        console.log("There were some discrepancies found.");
    }
}

function loadResults() {
    try {
        const data = fs.readFileSync(snapshotFilePath);
        return JSON.parse(data, (key, value) => (key && typeof value === 'string' && value.match(/^\d+n$/)) ? BigInt(value.slice(0, -1)) : value);
    } catch (error) {
        console.error("Error loading results:", error);
        return {};
    }
}

async function retry(fn, retries, delay) {
    for (let i = 0; i < retries; i++) {
        try {
            return await fn();
        } catch (error) {
            if (i === retries - 1) {
                throw error;
            }
            console.log(`Retrying in ${delay / 1000} seconds... (${i + 1}/${retries})`);
            await new Promise(resolve => setTimeout(resolve, delay));
        }
    }
}

async function runTest(name, fn) {
    try {
        await fn();
        console.log(`✔️ ${name}`);
    } catch (error) {
        console.error(`❌ ${name} - ${error.message}`);
        allValid = false;
    }
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
