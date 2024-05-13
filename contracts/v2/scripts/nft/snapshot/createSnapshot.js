const { ethers } = require("hardhat");
const fs = require("fs");

async function main() {
    const chainId = await ethers.provider.getNetwork().then(net => net.chainId);

    // Change blockNumber if we want a historical -- not current -- record
    const blockNumber = await ethers.provider.getBlockNumber();
    const contractAddress = "0x0001196f33963B1e3A93836887a8080dF3888888";
    const abi = [ // Minimal ABI for ERC1155 Transfer events
        "event TransferSingle(address indexed operator, address indexed from, address indexed to, uint256 id, uint256 value)",
        "event TransferBatch(address indexed operator, address indexed from, address indexed to, uint256[] ids, uint256[] values)"
    ];

    const contract = new ethers.Contract(contractAddress, abi, ethers.provider);
    const transferSingleFilter = contract.filters.TransferSingle();
    const transferBatchFilter = contract.filters.TransferBatch();
    const fromBlock = 0; // Change as needed

    const [singleTransfers, batchTransfers] = await Promise.all([
        contract.queryFilter(transferSingleFilter, fromBlock, blockNumber),
        contract.queryFilter(transferBatchFilter, fromBlock, blockNumber)
    ]);

    const balances = {}; // Object to store balances

    for (const event of singleTransfers) {
        const { from, to, id, value } = event.args;
        adjustBalance(balances, from, id, -value);
        adjustBalance(balances, to, id, value);
    }

    for (const event of batchTransfers) {
        const { from, to, ids, values } = event.args;
        ids.forEach((id, index) => {
            const value = values[index];
            adjustBalance(balances, from, id, -value);
            adjustBalance(balances, to, id, value);
        });
    }

    fs.writeFileSync(`snapshot_${chainId}_${blockNumber}.json`, JSON.stringify(balances, null, 2));
    console.log("Snapshot created successfully.");
}

function adjustBalance(balances, address, id, change) {
    if (address === ethers.constants.AddressZero) return; // Ignore mint/burn to/from zero address
    if (!balances[address]) balances[address] = {};
    if (!balances[address][id]) balances[address][id] = 0;
    balances[address][id] += change;
    if (balances[address][id] === 0) delete balances[address][id];
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
