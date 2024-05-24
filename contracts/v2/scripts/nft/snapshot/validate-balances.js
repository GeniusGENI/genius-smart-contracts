//npx mocha contracts/v2/scripts/nft/snapshot/validate-balances.js

const { ethers } = require("hardhat");
const fs = require("fs");
const path = require("path");
const chai = require('chai');
const { describe, it, before } = require('mocha');
require('dotenv').config();
const settings = require('./settings');

const expect = chai.expect;

const MAX_CONCURRENT_CALLS = 5; // Adjust this number based on your rate limits
const BATCH_DELAY_MS = 1000; // 1 second delay between batches
const MAX_RETRIES = 3;
const RETRY_DELAY_MS = 30000; // 30 seconds delay for retries
const geniusCollectablesAddress = "0x0001196f33963B1e3A93836887a8080dF3888888";


const snapshotFilePath = path.join(__dirname, 'snapshot_results.json');


const results = loadResults();
//const pLimit = (await import('p-limit')).default; // Dynamic import for p-limit

describe('Validate NFT Balances', function () {
    this.timeout(0); // Disable timeout for Mocha

    let pLimit;
//    let results;

    before(async () => {
      pLimit = (await import('p-limit')).default; // Dynamic import for p-limit
      const limit = pLimit(MAX_CONCURRENT_CALLS);

    });

    for (const [chain, config] of Object.entries(settings)) {
        describe(`${chain}`, function () {
            const provider = new ethers.providers.JsonRpcProvider(config.rpcUrl);
            const abi = [
                "function balanceOf(address account, uint256 id) view returns (uint256)",
                "function totalSupply(uint256 id) view returns (uint256)"
            ];
            const contract = new ethers.Contract(geniusCollectablesAddress, abi, provider);

            describe('Addresses have correct balances', function () {
                if (!results[chain]?.balances) {
                    it('No balances to validate', function () {
                        this.skip();
                    });
                } else {
                    const balances = results[chain].balances;
//                    const limit = pLimit(MAX_CONCURRENT_CALLS);

                    for (const [address, tokenBalances] of Object.entries(balances)) {
                        describe(`Address ${address}`, function () {
                            for (const [tokenId, savedBalance] of Object.entries(tokenBalances)) {
                                it(`should have correct balance for token ${tokenId}`, async function () {
                                    const onChainBalance = await retry(() => contract.balanceOf(address, tokenId), MAX_RETRIES, RETRY_DELAY_MS);
                                    expect(onChainBalance.toString()).to.equal(savedBalance, `Mismatch: expected ${savedBalance}, got ${onChainBalance}`);
                                });
                            }
                        });
                    }
                }
            });

            describe('Total Supply is correct for each token id', function () {
                if (!results[chain]?.balances) {
                    it('No total supply to validate', function () {
                        this.skip();
                    });
                } else {
                    const tokenSupplyMap = {};

                    for (const [address, tokenBalances] of Object.entries(results[chain].balances)) {
                        for (const [tokenId, savedBalance] of Object.entries(tokenBalances)) {
                            tokenSupplyMap[tokenId] = (tokenSupplyMap[tokenId] || BigInt(0)) + BigInt(savedBalance);
                        }
                    }

//                    const limit = pLimit(MAX_CONCURRENT_CALLS);

                    for (const [tokenId, savedTotalSupply] of Object.entries(tokenSupplyMap)) {
                        it(`should have correct total supply for token ${tokenId}`, async function () {
                            const onChainTotalSupply = await retry(() => contract.totalSupply(tokenId), MAX_RETRIES, RETRY_DELAY_MS);
                            expect(onChainTotalSupply.toString()).to.equal(savedTotalSupply.toString(), `Mismatch: expected ${savedTotalSupply}, got ${onChainTotalSupply}`);
                        });
                    }
                }
            });
        });
    }
});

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
        throw error;
    }
}

async function executeWithBatchDelay(tasks, delay) {
    for (const task of tasks) {
        await task;
    }
    if (delay > 0) {
        await new Promise(resolve => setTimeout(resolve, delay));
    }
}

if (require.main === module) {
    require('mocha/bin/_mocha');
}
