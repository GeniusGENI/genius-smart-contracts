// npx hardhat run contracts/v2/scripts/nft/snapshot/createSnapshot.js

const { ethers } = require("hardhat");
const fs = require("fs");
const path = require("path");
require('dotenv').config();
const cliProgress = require('cli-progress');
const readline = require('readline');
const settings = require('./settings');  // Import settings

const snapshotFilePath = path.join(__dirname, 'snapshot_results.json');

async function main() {
    const results = loadResults();
    const endBlocks = {};

    // Initialize end blocks
    for (const chain of Object.keys(settings)) {
        endBlocks[chain] = await getEndBlock(chain, settings[chain].rpcUrl);
    }

    const maxChainNameLength = Math.max(...Object.keys(settings).map(name => name.length));
    const padChainName = (name, length) => name + ' '.repeat(length - name.length);

    for (const [chain, config] of Object.entries(settings)) {
        if (results[chain]?.completed) {
            customLog(`${chain} already completed. Skipping.`);
            continue;
        }

        const provider = new ethers.providers.JsonRpcProvider(config.rpcUrl);
        const contractAddress = "0x0001196f33963B1e3A93836887a8080dF3888888";
        const abi = [
            "event TransferSingle(address indexed operator, address indexed from, address indexed to, uint256 id, uint256 value)",
            "event TransferBatch(address indexed operator, address indexed from, address indexed to, uint256[] ids, uint256[] myValues)"
        ];
        const contract = new ethers.Contract(contractAddress, abi, provider);
        const transferSingleFilter = contract.filters.TransferSingle();
        const transferBatchFilter = contract.filters.TransferBatch();

        let currentBlock = results[chain]?.currentBlock || config.startBlock;
        const endBlock = endBlocks[chain];
        const balances = results[chain]?.balances || {};

        const progressBar = new cliProgress.SingleBar({
            format: `${padChainName(chain, maxChainNameLength)} | {bar} | {percentage}% || {value}/{total} Blocks`
        }, cliProgress.Presets.shades_classic);

        progressBar.start(endBlock - config.startBlock, currentBlock - config.startBlock);
        let success = false;

        while (currentBlock <= endBlock) {
            const toBlock = Math.min(currentBlock + config.chunkSize - 1, endBlock);
            let retryCount = 0;

            while (!success && retryCount < 3) {
                try {

                    throw Error("WHOOPS");

                    const [singleTransfers, batchTransfers] = await Promise.all([
                        contract.queryFilter(transferSingleFilter, currentBlock, toBlock),
                        contract.queryFilter(transferBatchFilter, currentBlock, toBlock)
                    ]);

                    processEvents(singleTransfers, balances);
                    processEvents(batchTransfers, balances, true);
                    success = true;
                } catch (error) {
                    retryCount++;
//                    customLog(`Error fetching data for ${chain} from block ${currentBlock} to ${toBlock}. Retry ${retryCount}/3`, 'red');
                    if (retryCount < 3) {
                        await new Promise(resolve => setTimeout(resolve, 3000)); // Pause for 30 seconds
                    }
                }
            }

            if (!success) {
//                customLog(`Failed to fetch data for ${chain} after 3 retries. Moving to the next blockchain.`, 'red');
                break;
            }

            currentBlock += config.chunkSize;
            progressBar.update(currentBlock - config.startBlock);

            // Save intermediate results
            saveResults(results, chain, balances, currentBlock, endBlock, false);
        }

        if (currentBlock > endBlock) {
            saveResults(results, chain, balances, currentBlock, endBlock, true);
        }

        if (success) {
            progressBar.update(endBlock - config.startBlock);
        }

        progressBar.stop();
    }

    fs.writeFileSync(snapshotFilePath, JSON.stringify(results, (key, value) => {
        return typeof value === 'bigint' ? value.toString() : value;
    }, 2));
    customLog("Snapshot created successfully for all blockchains.");

    // Ensure the script exits
    process.exit(0);
}

function customLog(message, color) {
    readline.clearLine(process.stdout, 0);
    readline.cursorTo(process.stdout, 0);
    if (color === 'red') {
        process.stdout.write(`\x1b[31m${message}\x1b[0m\n`);
    } else {
        process.stdout.write(`${message}\n`);
    }
}

function processEvents(events, balances, isBatch) {
    for (const event of events) {
        const { operator, from, to } = event.args;

        if (isBatch) {
            const ids = event.args.ids.map(id => id.toString()); // Convert BigNumber to string
            const values = event.args.myValues.map(value => BigInt(value._hex)); // Convert hex BigNumber to BigInt using myValues

            ids.forEach((tokenId, index) => {
                const value = values[index];
                adjustBalance(balances, from, tokenId, -value);
                adjustBalance(balances, to, tokenId, value);
            });
        } else {
            const tokenId = event.args.id.toString(); // Convert BigNumber to string
            const valueBigInt = BigInt(event.args.value._hex); // Convert hex BigNumber to BigInt
            adjustBalance(balances, from, tokenId, -valueBigInt);
            adjustBalance(balances, to, tokenId, valueBigInt);
        }
    }
}

function adjustBalance(balances, address, tokenId, change) {
    if (address === ethers.constants.AddressZero) return;
    if (!balances[address]) balances[address] = {};
    if (!balances[address][tokenId]) balances[address][tokenId] = BigInt(0);
    balances[address][tokenId] += change;
    if (balances[address][tokenId] === BigInt(0)) delete balances[address][tokenId];
}

function loadResults() {
    try {
        if (fs.existsSync(snapshotFilePath)) {
            const data = fs.readFileSync(snapshotFilePath);
            return JSON.parse(data, (key, value) => (key && typeof value === 'string' && value.match(/^\d+n$/)) ? BigInt(value.slice(0, -1)) : value);
        } else {
            return {}; // Return an empty object if the file does not exist
        }
    } catch (error) {
        customLog("Error loading results:", 'red');
        return {};
    }
}

function saveResults(results, chain, balances, currentBlock, endBlock, completed) {
    results[chain] = { balances, currentBlock, endBlock, completed };
    fs.writeFileSync(snapshotFilePath, JSON.stringify(results, (key, value) => {
        return typeof value === 'bigint' ? `${value}n` : value; // Convert BigInt to string with 'n' suffix
    }, 2));
}

async function getEndBlock(chain, rpcUrl) {
    const provider = new ethers.providers.JsonRpcProvider(rpcUrl);
    return withTimeout(provider.getBlockNumber(), 60000);  // 60-second timeout
}

async function withTimeout(promise, ms) {
    const timeout = new Promise((_, reject) => setTimeout(() => reject(new Error('Request timed out')), ms));
    return Promise.race([promise, timeout]);
}

main().catch((error) => {
    customLog(error, 'red');
    process.exit(1);
});
