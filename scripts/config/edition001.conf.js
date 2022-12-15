/**
 * @dev network name should be the same as one in hardhat config.
 * All costs are based on ETH unit
 * 
 * baseURI: base uri for token metadat
 * privateKey: private key to the account used to deploy Edition001 contract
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
    hardhat: {
        privateKey: "0x4970732a871d08489798f9736a722c825d33c1cfd79a013ddff6d409c63bf4cc",
        genftPublicKey: "0x43626f0246E268983fd5439F21fd46f2eA745634",
        geniusPublicKey: "0xfd5439F21fd46f2eA74563443626f0246E268983",
        geniusUltimateCost: "1000000000",
        geniusBoosterCost: "1000000000",
        nativeTokenUltimateCost: "1000000000",
        nativeTokenBoosterCost: "1000000000",
        stableCoinAddress: "0x85630083e5284c4F33700cD2699038B35607beB0",
        stableCoinUltimateCost: "1000000000",
        stableCoinBoosterCost: "1000000000",
        stabilityPublicKey: "0x3fd5439643626f0246E2689834F21fd46f2eA745",
    },
    tbsc: {
        privateKey: "replace_me",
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
        privateKey: "replace_me",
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
        privateKey: "replace_me",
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
        privateKey: "replace_me",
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
        privateKey: "replace_me",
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
        privateKey: "replace_me",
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
        privateKey: "replace_me",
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
        privateKey: "replace_me",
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
        privateKey: "replace_me",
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
