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
    baseURI: "ipfs://QmREBr7uRAL1bCRnSVRv4mGfMHV2b4YaEX7gAuLYdvzxwF/",

    localhost: {
        publicKey: "0x049b4b5fA9fA9f985C97543f30559cE79Dd35141",
        genftPublicKey: "0x4444444444329C1eC1E8e5aC8903d183F91f3A3f",
        geniusPublicKey: "0x444444444444C1a66F394025Ac839A535246FCc8",
        geniusUltimateCost: "88800000000000",
        geniusBoosterCost: "22220000000000",
        nativeTokenUltimateCost: "13947351887918600",
        nativeTokenBoosterCost: "3489979267449900",
        stableCoinAddress: "0x9A9f2CCfdE556A7E9Ff0848998Aa4a0CFD8863AE",
        stableCoinUltimateCost: "1000000000",
        stableCoinBoosterCost: "1000000000",
        stabilityPublicKey: "0x9fE46736679d2D9a65F0992F2272dE9f3c7fa6e0",
    },
//    tbsc: {
//        publicKey: "replace_me",
//        genftPublicKey: "replace_me",
//        geniusPublicKey: "replace_me",
//        geniusUltimateCost: "replace_me",
//        geniusBoosterCost: "replace_me",
//        nativeTokenUltimateCost: "replace_me",
//        nativeTokenBoosterCost: "replace_me",
//        stableCoinAddress: "replace_me",
//        stableCoinUltimateCost: "replace_me",
//        stableCoinBoosterCost: "replace_me",
//        stabilityPublicKey: "replace_me",
//    },
//    tpls: {
//        publicKey: "replace_me",
//        genftPublicKey: "replace_me",
//        geniusPublicKey: "replace_me",
//        geniusUltimateCost: "replace_me",
//        geniusBoosterCost: "replace_me",
//        nativeTokenUltimateCost: "replace_me",
//        nativeTokenBoosterCost: "replace_me",
//        stableCoinAddress: "replace_me",
//        stableCoinUltimateCost: "replace_me",
//        stableCoinBoosterCost: "replace_me",
//        stabilityPublicKey: "replace_me",
//    },
   goerli: {
       publicKey: "0x70884C20F9C057A7B396719fa0bf1F659C98D0Bf",
       genftPublicKey: "0xE5bF09BC61E440C4A15686bE37899F79b98912dD",
       geniusPublicKey: "0x1448cf0e964460CA18a2E2d8D56eb1eD5Aae085f",
       geniusUltimateCost: "88800000000000",
       geniusBoosterCost: "22220000000000",
       nativeTokenUltimateCost: "1000000000000000",
       nativeTokenBoosterCost: "100000000000000",
       stableCoinAddress: "0xeF5C6b0e42ca730264779F65A8CE0Ca192ff2723",
       stableCoinUltimateCost: "1000000000",
       stableCoinBoosterCost: "1000000000",
       stabilityPublicKey: "0x9b122945152Db5EdF42A09b3eabf93C9b9b17490",
   },
//    mumbai: {
//        publicKey: "replace_me",
//        genftPublicKey: "replace_me",
//        geniusPublicKey: "replace_me",
//        geniusUltimateCost: "replace_me",
//        geniusBoosterCost: "replace_me",
//        nativeTokenUltimateCost: "replace_me",
//        nativeTokenBoosterCost: "replace_me",
//        stableCoinAddress: "replace_me",
//        stableCoinUltimateCost: "replace_me",
//        stableCoinBoosterCost: "replace_me",
//        stabilityPublicKey: "replace_me",
//    },
//    fuji: {
//        publicKey: "replace_me",
//        genftPublicKey: "replace_me",
//        geniusPublicKey: "replace_me",
//        geniusUltimateCost: "replace_me",
//        geniusBoosterCost: "replace_me",
//        nativeTokenUltimateCost: "replace_me",
//        nativeTokenBoosterCost: "replace_me",
//        stableCoinAddress: "replace_me",
//        stableCoinUltimateCost: "replace_me",
//        stableCoinBoosterCost: "replace_me",
//        stabilityPublicKey: "replace_me",
//    },

    eth: {
        // this is NOT the Edition Contract Address, but instead it is the
        // public address of the account that is deploying Edition001.
        publicKey: "0x049b4b5fA9fA9f985C97543f30559cE79Dd35141",
        genftPublicKey: "0x4444444444329C1eC1E8e5aC8903d183F91f3A3f",
        geniusPublicKey: "0x444444444444C1a66F394025Ac839A535246FCc8",
        geniusUltimateCost: "88800000000000",
        geniusBoosterCost: "22220000000000",
        nativeTokenUltimateCost: "13947351887918600",
        nativeTokenBoosterCost: "3489979267449900",
        // MakerDao's DAI
        stableCoinAddress: "0x6B175474E89094C44Da98b954EedeAC495271d0F",
        stableCoinUltimateCost: "17760000000000000000",
        stableCoinBoosterCost: "4444000000000000000",
        stabilityPublicKey: "0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444",
    },

    bsc: {
        // this is NOT the Edition Contract Address, but instead it is the
        // public address of the account that is deploying Edition001.
        publicKey: "0x049b4b5fA9fA9f985C97543f30559cE79Dd35141",
        genftPublicKey: "0x4444444444329C1eC1E8e5aC8903d183F91f3A3f",
        geniusPublicKey: "0x444444444444C1a66F394025Ac839A535246FCc8",
        geniusUltimateCost: "88800000000000",
        geniusBoosterCost: "22220000000000",
        nativeTokenUltimateCost: "67659720370299800",
        nativeTokenBoosterCost: "16930168768334000",
        stableCoinAddress: "0xe9e7CEA3DedcA5984780Bafc599bD69ADd087D56",
        stableCoinUltimateCost: "17760000000000000000",
        stableCoinBoosterCost: "4444000000000000000",
        stabilityPublicKey: "0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444",
    },

    polygon: {
        // this is NOT the Edition Contract Address, but instead it is the
        // public address of the account that is deploying Edition001.
        publicKey: "0x049b4b5fA9fA9f985C97543f30559cE79Dd35141",
        genftPublicKey: "0x4444444444329C1eC1E8e5aC8903d183F91f3A3f",
        geniusPublicKey: "0x444444444444C1a66F394025Ac839A535246FCc8",
        geniusUltimateCost: "88800000000000",
        geniusBoosterCost: "22220000000000",
        nativeTokenUltimateCost: "20070495354742600000",
        nativeTokenBoosterCost: "5022144220522310000",
        // MakerDao's DAI
        stableCoinAddress: "0x8f3cf7ad23cd3cadbd9735aff958023239c6a063",
        stableCoinUltimateCost: "17760000000000000000",
        stableCoinBoosterCost: "4444000000000000000",
        stabilityPublicKey: "0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444",
    },

    avax: {
        // this is NOT the Edition Contract Address, but instead it is the
        // public address of the account that is deploying Edition001.
        publicKey: "0x049b4b5fA9fA9f985C97543f30559cE79Dd35141",
        genftPublicKey: "0x4444444444329C1eC1E8e5aC8903d183F91f3A3f",
        geniusPublicKey: "0x444444444444C1a66F394025Ac839A535246FCc8",
        geniusUltimateCost: "88800000000000",
        geniusBoosterCost: "22220000000000",
        nativeTokenUltimateCost: "1346474601971190000",
        nativeTokenBoosterCost: "336921910538287000",
        stableCoinAddress: "0xA7D7079b0FEaD91F3e65f86E8915Cb59c1a4C664",
        stableCoinUltimateCost: "17760000",
        stableCoinBoosterCost: "4444000",
        stabilityPublicKey: "0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444",
    },
}

module.exports = {
    edition
}
