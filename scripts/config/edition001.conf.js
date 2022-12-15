// network name should be same as one in hardhat config
const edition001 = {
    baseURI: "ipfs://QmWC8LdFkE5dJQDjfu92EXKNt1Fy5k4dT9pXtTAdokVMC3",
    eth:{
        privateKey: "0x00",
        genftPublicKey: "",
        geniusPublicKey: "",
        geniusUltimateCost: 1, // unit: 10*18
        geniusCoinBoosterCost: 1,
        nativeTokenUltimateCost: 1,
        nativeTokenBoosterCost: 1,
        stableCoinAddress: "",
        stableCoinUltimateCost: 1,
        stableCoinBoosterCost: 1,
        stabilityPublicKey: "",
    },
    bsc:{
        privateKey: "0x00",
        genftPublicKey: "",
        geniusPublicKey: "",
        geniusUltimateCost: 1,
        geniusCoinBoosterCost: 1,
        nativeTokenUltimateCost: 1,
        nativeTokenBoosterCost: 1,
        stableCoinAddress: "",
        stableCoinUltimateCost: 1,
        stableCoinBoosterCost: 1,
        stabilityPublicKey: "",
    }
}

module.exports = {
    edition001
}