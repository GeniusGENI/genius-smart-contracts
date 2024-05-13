const { ethers } = require("hardhat");
const fs = require("fs");
require('dotenv').config();


const settings = {
    ethereum: {
        rpcUrl: `https://sepolia.gateway.tenderly.co/${process.env.TENDERLY_KEY}`,
        startBlock: 17903489,
        chunkSize: 50
    },
    polygon: {
        rpcUrl: "https://polygon-rpc.com",
        startBlock: 46237664,
        chunkSize: 50
    }
};
//    binanceSmartChain: {
//        rpcUrl: "https://bsc-dataseed.binance.org/",
//        startBlock: 1234567,
//        chunkSize: 50
//    },
//    pulseChain: {
//        rpcUrl: "YOUR_PULSE_CHAIN_RPC_URL",
//        startBlock: 1234567,
//        chunkSize: 50
//    },
//    avalancheCChain: {
//        rpcUrl: "https://api.avax.network/ext/bc/C/rpc",
//        startBlock: 1234567,
//        chunkSize: 50
//    }
//};

console.log(settings);

async function main() {
    const results = {};

    for (const [chain, config] of Object.entries(settings)) {
        const provider = new ethers.providers.JsonRpcProvider(config.rpcUrl);
        const contractAddress = "0x0001196f33963B1e3A93836887a8080dF3888888";
        const abi = [
            "event TransferSingle(address indexed operator, address indexed from, address indexed to, uint256 id, uint256 value)",
            "event TransferBatch(address indexed operator, address indexed from, address indexed to, uint256[] ids, uint256[] values)"
        ];
        const contract = new ethers.Contract(contractAddress, abi, provider);
        const transferSingleFilter = contract.filters.TransferSingle();
        const transferBatchFilter = contract.filters.TransferBatch();
        const endBlock = await provider.getBlockNumber();
        let currentBlock = config.startBlock;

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

    fs.writeFileSync('snapshot_results.json', JSON.stringify(results, null, 2));
    console.log("Snapshot created successfully for all blockchains.");
}

function processEvents(events, balances, isBatch = false) {
    for (const event of events) {
        const { from, to, ids, values } = isBatch ? event.args : { ...event.args, ids: [event.args.id], values: [event.args.value] };
        ids.forEach((id, index) => {
            const value = values[index];
            adjustBalance(balances, from, id, -value);
            adjustBalance(balances, to, id, value);
        });
    }
}

function adjustBalance(balances, address, id, change) {
    if (address === ethers.constants.AddressZero) return;
    if (!balances[address]) balances[address] = {};
    if (!balances[address][id]) balances[address][id] = 0;
    balances[address][id] += change;
    if (balances[address][id] === 0) delete balances[address][id];
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
