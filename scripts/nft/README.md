# Deployment script to deploy and set up Edition contract

This script will be used to deploy Genius Edition contracts according to their version. There is no need to edit and modify the script, unless extra transactions need to be automated.

If the edition already is deployed, the script will never deploy it again, but will update the user mint settings.

If you would like to re-deploy an edition to replace it with new one, you can simply remove the item with edition name in given network in `contracts-genius.json` in `data` folder and run the script on the network.

If you would like to create a new edition, create a `editionXXX.conf.js` file in `scripts/config` folder and set up the config parameters like below.


## Pre-requirements

Make sure lowdb version 1.0.0 is installed

`
    npm install lowdb@1.0.0
`


## How to Use

Whenever you need to create a new version edition, you should create edition config file called `editionXXX.conf.js` in `scripts/config` folder.

And nothing else to do, excepting for running the command.

### Structure of Edition config file

It is a json file involving edition configuration elements over the networks supported by Genius

```
{
    name: "Place Edition name", //  e.g: `Edition001`

    baseURI: "Place base uri for token metadata", // e.g: `ipfs://QmWC8LdFkE5dJQDjfu92EXKNt1Fy5k4dT9pXtTAdokVMC3/`
    ...

    // List edition deployment parameters per each network which needs to be deployed in.
    // Ethereum mainnet
    eth: {
        publicKey: "account address used to deploy edition contract, edition deployer address",
        genftPublicKey: "Genft controller contract address",
        geniusPublicKey: "Genius contract address",
        geniusUltimateCost: "Ultimate cost for Genius token",  // raw unit
        geniusBoosterCost: "Booster cost for Genius token",  // raw unit
        nativeTokenUltimateCost: "Ultimate cost for native token Ether",  // raw unit
        nativeTokenBoosterCost: "Booster cost for native token Ether",  // raw unit
        stableCoinAddress: "Stable coin contract address", // e.g `DAI contract address`
        stableCoinUltimateCost: "Ultimate cost for stable coin",  // raw unit
        stableCoinBoosterCost: "Booster cost for stable coin",  // raw unit
        stabilityPublicKey: "Stability pool contract address",
    },

    // Binance Smart Chain mainnet
    bsc: {
        // same parameters as eth, but values might be different
        ...
    },

    ...

}

```
The network names such as `eth` or `bsc` should be identical to ones which are indicated in hardhat config.

`publicKey` should be an account address that can be used for deployment that listed already in hardhat config, with its private key.

Warning: Do not save `private key` into any source file, keep them in `.env` file.

### Run the script

Move your terminal path to the project root folder `gsfc`.

You can use either commands below on the terminal.

- Full command

    `npx hardhat run scripts/nft/deploy-edition-spec.js --network <network name>`

    or

- Short command

    `short command: yarn deploy-edition-<network name>`

You will be able to monitor deploying progresses.

Edition contract address deployed can be checked and read on the terminal or ` /data/contracts-genius.json`


## Example on Ethereum mainnet

### Creating new Edition contract

1. Determine edition name - `Edition001`

2. Create `edition001.conf.js` in `scripts/config` folder

3. Set up parameter values on `eth: {... }`

Make sure that you have got correct contract addresses on eth mainnet

4. Make sure you have imported correct config file `edition001.conf` in deploy-edition-spec.js in scripts/nft folder

```
...
const { edition } = require('../config/edition001.conf');
...

```

5. Run a deployment command

`npx hardhat run scripts/nft/deploy-edition-spec.js --network eth`

Or

`yarn deploy-edition-eth`

6. DONE

Check the edition001 address in the terminal or `contracts-genius.json` in data folder.


### Updating/Redepoying Edition001 contract

1. Go to data folder and open contracts-genius.json file.

2. Seek `{}` named with `Edition001` in `eth` section

You will see `address` and `deployer`

3. Remove the `Edition001` section or Leave empty string for `address` item

4. Run deployment command above

5. Done

Check the edition001 address in the terminal or `contracts-genius.json` in data folder.
