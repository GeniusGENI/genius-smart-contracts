const { ethers } = require("hardhat");
const fs = require("fs");
require('dotenv').config();


const settings = {
    ethSepolia: {
        rpcUrl: `https://ethereum-rpc.publicnode.com`,
        startBlock: 17903489,
        chunkSize: 500
    },
    polygon: {
        rpcUrl: "https://polygon-rpc.com",
        startBlock: 46237664,
        chunkSize: 500
    },
    binanceSmartChain: {
        rpcUrl: "https://rpc.ankr.com/bsc",
        startBlock: 30806128,
        chunkSize: 500
    },
    pulseChain: {
        rpcUrl: "https://rpc.pulsechain.com",
        startBlock: 18034567,
        chunkSize: 500
    },
    avalancheCChain: {
        rpcUrl: "https://avalanche.drpc.org",
        startBlock: 33849706,
        chunkSize: 50
    }
};

async function main() {
    const results = {};

    for (const [chain, config] of Object.entries(settings)) {
        const provider = new ethers.providers.JsonRpcProvider(config.rpcUrl);
        const contractAddress = "0x0001196f33963B1e3A93836887a8080dF3888888";
        // strangely, the values array was not being recognized, so it was changed to myValues
        const abi = [
            "event TransferSingle(address indexed operator, address indexed from, address indexed to, uint256 id, uint256 value)",
            "event TransferBatch(address indexed operator, address indexed from, address indexed to, uint256[] ids, uint256[] myValues)"
        ];
        const contract = new ethers.Contract(contractAddress, abi, provider);
        const transferSingleFilter = contract.filters.TransferSingle();
        const transferBatchFilter = contract.filters.TransferBatch();
//        const endBlock = await provider.getBlockNumber();
        let currentBlock = config.startBlock;
        const endBlock = currentBlock + 500;

        const balances = {};

        while (currentBlock <= endBlock) {
            const toBlock = Math.min(currentBlock + config.chunkSize - 1, endBlock);
            const [singleTransfers, batchTransfers] = await Promise.all([
                contract.queryFilter(transferSingleFilter, currentBlock, toBlock),
                contract.queryFilter(transferBatchFilter, currentBlock, toBlock)
            ]);

            processEvents(singleTransfers, balances);
            processEvents(batchTransfers, balances, true);

            currentBlock += config.chunkSize;
        }

        results[chain] = balances;
    }

    fs.writeFileSync('snapshot_results.json', JSON.stringify(results, (key, value) => {
        return typeof value === 'bigint' ? value.toString() : value; // Convert BigInt to string
    }, 2));
    console.log("Snapshot created successfully for all blockchains.");
}

//function processEvents(events, balances, isBatch = false) {
//    for (const event of events) {
//        const { from, to, ids, values } = isBatch ? event.args : { ...event.args, ids: [event.args.id], values: [event.args.value] };
//        ids.forEach((id, index) => {
//            const value = BigInt(values[index]); // Use BigInt for value handling
//            adjustBalance(balances, from, id, -value);
//            adjustBalance(balances, to, id, value);
//        });
//    }
//}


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
