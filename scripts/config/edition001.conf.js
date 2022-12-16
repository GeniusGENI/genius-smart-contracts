/**
 * @dev network name should be the same as one in hardhat config.
 * All costs are based on ETH unit
 * 
 * baseURI: base uri for token metadat
 * publicKey: account address used to deploy Edition001 contract
 * genftPublicKey: Genft controller contract address
 * geniusPublicKey: Genius contract address
 * geniusUltimateCost: Ultimate cost for Genius
 * geniusBoosterCost: Booster cost for Genius
 * nativeTokenUltimateCost: Ultimate cost for native token
 * nativeTokenBoosterCost: Booster cost for native token
 * stableCoinAddress: stable coin address
 * stableCoinUltimateCost: Ultimate cost for stable coin
 * stableCoinBoosterCost: Booster cost for stable coin
 * stabilityPublicKey: Stability pool contract address 
 */

const edition = {
    name: "Edition001",
    baseURI: "ipfs://QmWC8LdFkE5dJQDjfu92EXKNt1Fy5k4dT9pXtTAdokVMC3/",
    localhost: {
        publicKey: "0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC",
        genftPublicKey: "0x2279B7A0a67DB372996a5FaB50D91eAA73d2eBe6",
        geniusPublicKey: "0x5FbDB2315678afecb367f032d93F642f64180aa3",
        geniusUltimateCost: "1000000000",
        geniusBoosterCost: "1000000000",
        nativeTokenUltimateCost: "1000000000",
        nativeTokenBoosterCost: "1000000000",
        stableCoinAddress: "0x9A9f2CCfdE556A7E9Ff0848998Aa4a0CFD8863AE",
        stableCoinUltimateCost: "1000000000",
        stableCoinBoosterCost: "1000000000",
        stabilityPublicKey: "0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0",
    },
    tbsc: {
        publicKey: "replace_me",
        genftPublicKey: "replace_me",
        geniusPublicKey: "replace_me",
        geniusUltimateCost: "replace_me",
        geniusBoosterCost: "replace_me",
        nativeTokenUltimateCost: "replace_me",
        nativeTokenBoosterCost: "replace_me",
        stableCoinAddress: "replace_me",
        stableCoinUltimateCost: "replace_me",
        stableCoinBoosterCost: "replace_me",
        stabilityPublicKey: "replace_me",
    },
    tpls: {
        publicKey: "replace_me",
        genftPublicKey: "replace_me",
        geniusPublicKey: "replace_me",
        geniusUltimateCost: "replace_me",
        geniusBoosterCost: "replace_me",
        nativeTokenUltimateCost: "replace_me",
        nativeTokenBoosterCost: "replace_me",
        stableCoinAddress: "replace_me",
        stableCoinUltimateCost: "replace_me",
        stableCoinBoosterCost: "replace_me",
        stabilityPublicKey: "replace_me",
    },
    goerli: {
        publicKey: "replace_me",
        genftPublicKey: "replace_me",
        geniusPublicKey: "replace_me",
        geniusUltimateCost: "replace_me",
        geniusBoosterCost: "replace_me",
        nativeTokenUltimateCost: "replace_me",
        nativeTokenBoosterCost: "replace_me",
        stableCoinAddress: "replace_me",
        stableCoinUltimateCost: "replace_me",
        stableCoinBoosterCost: "replace_me",
        stabilityPublicKey: "replace_me",
    },
    mumbai: {
        publicKey: "replace_me",
        genftPublicKey: "replace_me",
        geniusPublicKey: "replace_me",
        geniusUltimateCost: "replace_me",
        geniusBoosterCost: "replace_me",
        nativeTokenUltimateCost: "replace_me",
        nativeTokenBoosterCost: "replace_me",
        stableCoinAddress: "replace_me",
        stableCoinUltimateCost: "replace_me",
        stableCoinBoosterCost: "replace_me",
        stabilityPublicKey: "replace_me",
    },
    fuji: {
        publicKey: "replace_me",
        genftPublicKey: "replace_me",
        geniusPublicKey: "replace_me",
        geniusUltimateCost: "replace_me",
        geniusBoosterCost: "replace_me",
        nativeTokenUltimateCost: "replace_me",
        nativeTokenBoosterCost: "replace_me",
        stableCoinAddress: "replace_me",
        stableCoinUltimateCost: "replace_me",
        stableCoinBoosterCost: "replace_me",
        stabilityPublicKey: "replace_me",
    },
    eth: {
        publicKey: "replace_me",
        genftPublicKey: "replace_me",
        geniusPublicKey: "replace_me",
        geniusUltimateCost: "replace_me",
        geniusBoosterCost: "replace_me",
        nativeTokenUltimateCost: "replace_me",
        nativeTokenBoosterCost: "replace_me",
        stableCoinAddress: "replace_me",
        stableCoinUltimateCost: "replace_me",
        stableCoinBoosterCost: "replace_me",
        stabilityPublicKey: "replace_me",
    },
    bsc: {
        publicKey: "replace_me",
        genftPublicKey: "replace_me",
        geniusPublicKey: "replace_me",
        geniusUltimateCost: "replace_me",
        geniusBoosterCost: "replace_me",
        nativeTokenUltimateCost: "replace_me",
        nativeTokenBoosterCost: "replace_me",
        stableCoinAddress: "replace_me",
        stableCoinUltimateCost: "replace_me",
        stableCoinBoosterCost: "replace_me",
        stabilityPublicKey: "replace_me",
    },
    polygon: {
        publicKey: "replace_me",
        genftPublicKey: "replace_me",
        geniusPublicKey: "replace_me",
        geniusUltimateCost: "replace_me",
        geniusBoosterCost: "replace_me",
        nativeTokenUltimateCost: "replace_me",
        nativeTokenBoosterCost: "replace_me",
        stableCoinAddress: "replace_me",
        stableCoinUltimateCost: "replace_me",
        stableCoinBoosterCost: "replace_me",
        stabilityPublicKey: "replace_me",
    },
    avax: {
        publicKey: "replace_me",
        genftPublicKey: "replace_me",
        geniusPublicKey: "replace_me",
        geniusUltimateCost: "replace_me",
        geniusBoosterCost: "replace_me",
        nativeTokenUltimateCost: "replace_me",
        nativeTokenBoosterCost: "replace_me",
        stableCoinAddress: "replace_me",
        stableCoinUltimateCost: "replace_me",
        stableCoinBoosterCost: "replace_me",
        stabilityPublicKey: "replace_me",
    },
}

module.exports = {
    edition
}
