# NFT Snapshot and Validation Scripts

This repository contains scripts to create a snapshot of NFT balances and validate those balances across multiple blockchain networks. The scripts are written in JavaScript and utilize the Hardhat framework, Ethers.js, and various RPC providers.

## Files Overview

1. **settings.js**: Contains the configuration settings for different blockchain networks, including RPC URLs, start blocks, and chunk sizes.
2. **createSnapshot.js**: Creates a snapshot of NFT balances by querying transfer events from the specified blockchains.
3. **validateBalances.js**: Validates the NFT balances in the snapshot by comparing them with the current balances on the blockchain.
4. **createWhitelist.js**: Transforms the JSON list of blockchains, addresses, and tokens into a list of blockchains and addresses owning 5 or more NFTs.
5. **createWhitelistWithAmounts.js**
6. **testWhitelist.js**: Tests the whitelist to ensure it only includes addresses owning 5 or more NFTs. 
7. **snapshot_results.json**: The output file where the snapshot results are stored. This file contains the NFT balances for each address and token ID
8. **whitelisted.json**: The output file where the whitelist results are stored. This file contains the addresses that own 5 or more NFTs.
9. **whitelisted.json**: The output file where the whitelist results are stored. This file contains the addresses that own 5 or more NFTs.

## How to Run the Scripts

### Prerequisites

1. **Node.js**: Ensure you have Node.js installed.
2. **Hardhat**: Install Hardhat globally using `npm install --global hardhat`.
3. **Dependencies**: Install the necessary dependencies using:
    ```bash
    npm install
    ```

### Running the Scripts

1. **Create Snapshot**:
    ```bash
    npx hardhat run contracts/v2/scripts/nft/snapshot/createSnapshot.js
    ```

2. **Validate Balances**:
    ```bash
    npx mocha contracts/v2/scripts/nft/snapshot/validateBalances.js
    ```

3. **Create Whitelist**:
    ```bash
    node contracts/v2/scripts/nft/snapshot/createWhitelist.js
    ```

4. **Test Whitelist**:
    ```bash
    npx mocha contracts/v2/scripts/nft/snapshot/testWhitelist.js
    ```

## settings.js

This file contains the configuration settings for different blockchains. Each blockchain configuration includes:
- `rpcUrl`: The RPC URL for connecting to the blockchain.
- `startBlock`: The block number from where to start fetching events.
- `chunkSize`: The number of blocks to process per request.

Example:
```javascript
module.exports = {
    ethSepolia: {
        rpcUrl: "https://sepolia.gateway.tenderly.co/YOUR_TENDERLY_KEY",
        startBlock: 17903489,
        chunkSize: 500
    },
    polygon: {
        rpcUrl: "https://polygon-rpc.com",
        startBlock: 46237664,
        chunkSize: 500
    },
    // Add other blockchain configurations as needed
};
```

## createSnapshot.js

This script creates a snapshot of NFT balances by querying transfer events (`TransferSingle` and `TransferBatch`) from the specified blockchains. It saves the results in `snapshot_results.json`.

### How it Works

1. **Load Previous Results**: If a previous snapshot exists, the script loads it to resume from where it left off.
2. **Fetch End Blocks**: The script fetches the latest block number for each configured blockchain.
3. **Initialize Progress Bar**: A progress bar is initialized for visual feedback on the script's progress.
4. **Query Events**: The script queries transfer events in chunks, retrying up to 3 times if a query fails. Intermediate results are saved to avoid data loss.
5. **Process Events**: Transfer events are processed to update balances.
6. **Save Results**: Intermediate results are saved after processing each chunk, and final results are saved at the end.

### Script Details

- **Intermediate Results**: The script saves intermediate results to avoid data loss in case of errors.
- **Error Handling**: The script retries failed requests up to 3 times with a 30-second pause between retries.
- **Progress Bar**: The progress bar provides real-time feedback on the script's progress.

### Running the Script

To run the script, use the following command:

```bash
npx hardhat run contracts/v2/scripts/nft/snapshot/createSnapshot.js
```

Example Output:

```
{
  "ethSepolia": {
    "balances": {
      "0xa0608C1F820F486013457816c293e372A09468Cc": {},
      "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50": {
        "5": "1",
        "57896044618658097711785492504343953926634992332820282019728792003956564819966": "1",
        "57896044618658097711785492504343953926634992332820282019728792003956564819967": "1"
      }
    },
    "currentBlock": 18000000,
    "endBlock": 18050000,
    "completed": true
  },
  "polygon": {
    "balances": {
      "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50": {
        "5": "1",
        "57896044618658097711785492504343953926634992332820282019728792003956564819966": "1"
      }
    },
    "currentBlock": 46237664,
    "endBlock": 46242664,
    "completed": true
  }
  // Other blockchain results
}
```

## validateBalances.js

This script validates the NFT balances in the snapshot by comparing them with the current balances on the blockchain. It uses the snapshot from `snapshot_results.json`.

### How it Works

1. **Load Snapshot Results**: The script loads the snapshot results from `snapshot_results.json`.
2. **Validate Balances**: For each address and token ID, the script compares the recorded balance in the snapshot with the current balance on the blockchain. This means that each addresses in the snapshot matches up with the current state and that the totalSupply for each tokenId matches that totals in the snapshot.
3. **Mocha and Chai**: The script uses Mocha and Chai for setting up tests and assertions to ensure that balances match and total supplies are correct.

### Script Details

- **Parallel Execution**: The script uses the `p-limit` library to limit the number of concurrent RPC calls to avoid rate limits.
- **Error Handling**: The script catches and reports errors during the validation process.
- **Comprehensive Testing**: The script tests each address's balance and verifies the total supply for each token ID.

### Running the Script

To run the script, use the following command:

```bash
npx mocha contracts/v2/scripts/nft/snapshot/validateBalances.js
```

## testWhitelist.js

This script tests the `whitelisted.json` file to ensure it only includes addresses owning 5 or more NFTs. It compares the whitelist against the balances in `snapshot_results.json`.

### How it Works

1. **Load Snapshot Results**: The script loads the snapshot results from `snapshot_results.json`.
2. **Load Whitelist**: The script loads the whitelist from `whitelisted.json`.
3. **Validate Whitelist**: For each blockchain and address in the whitelist, the script checks if the total NFT balance is 5 or more. It also checks that addresses owning less than 5 NFTs are not included in the whitelist.
4. **Mocha and Chai**: The script uses Mocha and Chai for setting up tests and assertions to ensure the whitelist is accurate.

### Script Details

- **Positive Test**: For each address in the whitelist, the script validates that the address owns 5 or more NFTs.
- **Negative Test**: For each address in the snapshot that owns less than 5 NFTs, the script ensures that the address is not included in the whitelist.

### Running the Script

To run the script, use the following command:

```bash
npx mocha contracts/v2/scripts/nft/snapshot/testWhitelist.js
```

## createWhitelist.js

This script transforms the JSON list of blockchains, addresses, and tokens into a list of blockchains and addresses owning 5 or more NFTs. The result is saved as `whitelisted.json`.

### How it Works

1. **Load Snapshot Results**: The script loads the snapshot results from `snapshot_results.json`.
2. **Filter Addresses**: The script iterates through each blockchain and address, calculating the total number of NFTs owned by each address. If the total is 5 or more, the address is added to the whitelist.
3. **Save Whitelist**: The script saves the whitelist to `whitelisted.json`.

### Script Details

- **Loading Snapshot**: The script loads the snapshot results from a file named `snapshot_results.json`.
- **Filtering Logic**: It sums up the NFTs for each address and includes addresses with a total of 5 or more NFTs in the whitelist.
- **Saving Whitelist**: The whitelist is saved to a file named `whitelisted.json`.

### Running the Script

To run the script, use the following command:

```bash
node contracts/v2/scripts/nft/snapshot/createWhitelist.js
```

### Example Output

```
{
  "ethSepolia": [
    "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50",
    "0x381E1B6cdF90cb3868E4e36c5D236d9E9f02F5B8"
  ],
  "polygon": [
    "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50"
  ]
}
```

## createWhitelistWithAmounts.js

This script transforms the JSON list of blockchains, addresses, and tokens into a list of blockchains and addresses paired with the number of NFTs they are eligible to receive. The result is saved as `whitelisted_with_amounts.json`.

### How it Works

1. **Load Snapshot Results**: The script loads the snapshot results from `snapshot_results.json`.
2. **Calculate NFTs**: For each address, the script calculates the total number of NFTs based on the types they own:
   - **Ultimate Pack**: Grants 16 NFTs.
   - **Booster Pack**: Grants 4 NFTs.
   - **Regular NFTs**: Grant 1 NFT each.
3. **Create Whitelist**: The script iterates through each blockchain and address, calculating the total number of NFTs owned by each address. Each address is paired with the calculated number of NFTs.
4. **Save Whitelist**: The script saves the whitelist to `whitelisted_with_amounts.json`.

### Script Details

- **Loading Snapshot**: The script loads the snapshot results from a file named `snapshot_results.json`.
- **Calculating NFT Amounts**: It sums up the NFTs for each address using the specified logic and includes the address in the whitelist with the calculated amount.
- **Saving Whitelist**: The whitelist is saved to a file named `whitelisted_with_amounts.json`.

### Running the Script

To run the script, use the following command:

```bash
node contracts/v2/scripts/nft/snapshot/createWhitelistWithAmounts.js
```

### Example Output

```
{
  "ethSepolia": {
    "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50": "21",
    "0x381E1B6cdF90cb3868E4e36c5D236d9E9f02F5B8": "7"
  },
  "polygon": {
    "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50": "21"
  }
}

```

## testWhitelistWithAmounts.js

This script tests the `whitelisted_with_amounts.json` file to ensure it only includes addresses with the correct number of NFTs they are eligible to receive. It compares the whitelist against the balances in `snapshot_results.json`.

### How it Works

1. **Load Snapshot Results**: The script loads the snapshot results from `snapshot_results.json`.
2. **Load Whitelist**: The script loads the whitelist from `whitelisted_with_amounts.json`.
3. **Validate Whitelist**:
   - For each address in the whitelist, the script checks if the total NFT balance is correctly calculated.
   - For each address in the snapshot that is not in the whitelist, the script ensures that the address does not qualify for the whitelist by confirming their balance is `0`.
4. **Mocha and Chai**: The script uses Mocha and Chai for setting up tests and assertions to ensure the whitelist is accurate.

### Script Details

- **Positive Test**: For each address in the whitelist, the script validates that the address owns the correct number of NFTs based on the specified logic.
- **Negative Test**: For each address in the snapshot that is not in the whitelist, the script ensures that the address does not qualify by checking that the total NFT count is `0`.

### Running the Script

To run the script, use the following command:

```bash
npx mocha contracts/v2/scripts/nft/snapshot/testWhitelistWithAmounts.js
```

### Example Output

```
  Whitelist with Amounts Validation
    ethSepolia
      ✔️ should validate that address 0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50 owns the correct number of NFTs
      ✔️ should validate that address 0x381E1B6cdF90cb3868E4e36c5D236d9E9f02F5B8 owns the correct number of NFTs
      ✔️ should validate that address 0xa0608C1F820F486013457816c293e372A09468Cc does not qualify for the whitelist
```


## createWhitelistWithAmounts.js

This script transforms the JSON list of blockchains, addresses, and tokens into a list of blockchains and addresses paired with the number of NFTs they are eligible to receive. The result is saved as `whitelisted_with_amounts.json`.

### How it Works

1. **Load Snapshot Results**: The script loads the snapshot results from `snapshot_results.json`.
2. **Calculate NFTs**: For each address, the script calculates the total number of NFTs based on the types they own:
   - **Ultimate Pack**: Grants 16 NFTs.
   - **Booster Pack**: Grants 4 NFTs.
   - **Regular NFTs**: Grant 1 NFT each.
3. **Create Whitelist**: The script iterates through each blockchain and address, calculating the total number of NFTs owned by each address. Each address is paired with the calculated number of NFTs.
4. **Save Whitelist**: The script saves the whitelist to `whitelisted_with_amounts.json`.

### Script Details

- **Loading Snapshot**: The script loads the snapshot results from a file named `snapshot_results.json`.
- **Calculating NFT Amounts**: It sums up the NFTs for each address using the specified logic and includes the address in the whitelist with the calculated amount.
- **Saving Whitelist**: The whitelist is saved to a file named `whitelisted_with_amounts.json`.

### Running the Script

To run the script, use the following command:

```
node contracts/v2/scripts/nft/snapshot/createWhitelistWithAmounts.js
```

### Example Output

```
{
  "ethSepolia": {
    "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50": "21",
    "0x381E1B6cdF90cb3868E4e36c5D236d9E9f02F5B8": "7"
  },
  "polygon": {
    "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50": "21"
  }
}

```

## whitelisted_with_amounts.json

This file contains the list of blockchain addresses paired with the number of NFTs they are eligible to receive, calculated based on the types of NFTs they own. The file is generated by the `createWhitelistWithAmounts.js` script.

### Format

The `whitelisted_with_amounts.json` file is structured as follows:

{
  "ethSepolia": {
    "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50": "21",
    "0x381E1B6cdF90cb3868E4e36c5D236d9E9f02F5B8": "7"
  },
  "polygon": {
    "0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50": "21"
  }
}

### Details

- **Blockchain Networks**: The file includes multiple blockchain networks as keys (e.g., `ethSepolia`, `polygon`).
- **Addresses**: Under each network, addresses are listed as keys.
- **NFT Amounts**: Each address is paired with the number of NFTs they are eligible to receive, based on the calculation rules specified in `createWhitelistWithAmounts.js`.

### Generation

The file is generated by running the `createWhitelistWithAmounts.js` script:

node contracts/v2/scripts/nft/snapshot/createWhitelistWithAmounts.js

### Calculation Rules

The script calculates the number of NFTs for each address based on the following rules:

- **Ultimate Pack** (`57896044618658097711785492504343953926634992332820282019728792003956564819966`): Grants 16 NFTs.
- **Booster Pack** (`57896044618658097711785492504343953926634992332820282019728792003956564819967`): Grants 4 NFTs.
- **Regular NFTs**: Grant 1 NFT each.

For every `z` Ultimate Pack NFTs, `y` Booster Pack NFTs, and `x` other NFTs owned by an account, the account is eligible to receive `x + 4y + 16z` new NFTs.

### Validation

To validate the contents of `whitelisted_with_amounts.json`, use the `testWhitelistWithAmounts.js` script. This script ensures that each address in the whitelist has the correct number of NFTs as calculated from the snapshot.

### Running the Validation Script

To run the validation script, use the following command:

```
npx mocha contracts/v2/scripts/nft/snapshot/testWhitelistWithAmounts.js
```
Example Output:

```
Whitelist with Amounts Validation
  ethSepolia
    ✔️ should validate that address 0x3128CDa646bb1C8dE181AF362c9BDA2fF61f8C50 owns the correct number of NFTs
    ✔️ should validate that address 0x381E1B6cdF90cb3868E4e36c5D236d9E9f02F5B8 owns the correct number of NFTs
    ✔️ should validate that address 0xa0608C1F820F486013457816c293e372A09468Cc does not qualify for the whitelist

```
