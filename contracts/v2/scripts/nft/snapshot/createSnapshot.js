const { ethers } = require("hardhat");
const fs = require("fs");
require('dotenv').config();
const cliProgress = require('cli-progress');


const settings = {
    eth: {
//        rpcUrl: `https://ethereum-rpc.publicnode.com`, // 50000 block size
        rpcUrl: `https://rpc.ankr.com/eth`,
        startBlock: 17903489,
        chunkSize: 3000
    },
    polygon: {
        rpcUrl: "https://polygon-rpc.com",
        startBlock: 46237664,
        chunkSize: 3000
    },
    binanceSmartChain: {
        rpcUrl: "https://rpc.ankr.com/bsc",
        startBlock: 30806128,
        chunkSize: 3000
    },
    pulseChain: {
        rpcUrl: "https://rpc.pulsechain.com",
        startBlock: 18034567,
        chunkSize: 50000
    },
    avalancheCChain: {
        rpcUrl: "https://avalanche.drpc.org",
        startBlock: 33849706,
        chunkSize: 2048
    }
};

// Calculate the maximum length of chain names
const maxChainNameLength = Math.max(...Object.keys(settings).map(name => name.length));

// Function to pad chain names to the maximum length
const padChainName = (name, length) => name + ' '.repeat(length - name.length);

async function main() {
    const results = {};

    for (const [chain, config] of Object.entries(settings)) {
        const provider = new ethers.providers.JsonRpcProvider(config.rpcUrl);
        const contractAddress = "0x0001196f33963B1e3A93836887a8080dF3888888";
        const abi = [
            "event TransferSingle(address indexed operator, address indexed from, address indexed to, uint256 id, uint256 value)",
            "event TransferBatch(address indexed operator, address indexed from, address indexed to, uint256[] ids, uint256[] myValues)"
        ];
        const contract = new ethers.Contract(contractAddress, abi, provider);
        const transferSingleFilter = contract.filters.TransferSingle();
        const transferBatchFilter = contract.filters.TransferBatch();
        const endBlock = await provider.getBlockNumber();
        let currentBlock = config.startBlock;
//        const endBlock = currentBlock + 7777;

        const balances = {};
        const progressBar = new cliProgress.SingleBar({
            format: `${padChainName(chain, maxChainNameLength)} | {bar} | {percentage}% || {value}/{total} Blocks`
        }, cliProgress.Presets.shades_classic);

        progressBar.start(endBlock - config.startBlock, 0);

        while (currentBlock <= endBlock) {
            const toBlock = Math.min(currentBlock + config.chunkSize - 1, endBlock);
            const [singleTransfers, batchTransfers] = await Promise.all([
                contract.queryFilter(transferSingleFilter, currentBlock, toBlock),
                contract.queryFilter(transferBatchFilter, currentBlock, toBlock)
            ]);

            processEvents(singleTransfers, balances);
            processEvents(batchTransfers, balances, true);

            currentBlock += config.chunkSize;
            progressBar.update(currentBlock - config.startBlock);
        }

        // Final update to ensure the progress bar reaches 100%
        progressBar.update(endBlock - config.startBlock);
        progressBar.stop();
        results[chain] = balances;
    }

    fs.writeFileSync('snapshot_results.json', JSON.stringify(results, (key, value) => {
        return typeof value === 'bigint' ? value.toString() : value; // Convert BigInt to string
    }, 2));
    console.log("Snapshot created successfully for all blockchains.");
}


function processEvents(events, balances, isBatch) {
    for (const event of events) {
        const { operator, from, to } = event.args;

        if (isBatch) {
            // Handle batch transfers
            const ids = event.args.ids.map(id => id.toString()); // Convert BigNumber to string
            const values = event.args.myValues.map(value => BigInt(value._hex)); // Convert hex BigNumber to BigInt using myValues

            ids.forEach((tokenId, index) => {
                const value = values[index];
                adjustBalance(balances, from, tokenId, -value);
                adjustBalance(balances, to, tokenId, value);
            });
        } else {
            // Handle single transfers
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


main().catch((error) => {
    console.error(error);
    process.exit(1);
});
