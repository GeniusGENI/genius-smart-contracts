require('dotenv').config();



const settings = {
    eth: {
//        rpcUrl: `https://ethereum-rpc.publicnode.com`, // 50000 block size
//        rpcUrl: `https://rpc.ankr.com/eth`,
        rpcUrl: `https://mainnet.gateway.tenderly.co/${process.env.TENDERLY_KEY}`,
        startBlock: 17903489,
        chunkSize: 50000
    },
    polygon: {
        rpcUrl: "https://polygon-rpc.com",
        startBlock: 46237664,
        chunkSize: 3000
    }
};

//
//const settings = {
//    eth: {
////        rpcUrl: `https://ethereum-rpc.publicnode.com`, // 50000 block size
////        rpcUrl: `https://rpc.ankr.com/eth`,
//        rpcUrl: `https://mainnet.gateway.tenderly.co/${process.env.TENDERLY_KEY}`,
//        startBlock: 17903489,
//        chunkSize: 3000
//    },
//    polygon: {
//        rpcUrl: "https://polygon-rpc.com",
//        startBlock: 46237664,
//        chunkSize: 3000
//    },
//    binanceSmartChain: {
//        rpcUrl: "https://rpc.ankr.com/bsc",
//        startBlock: 30806128,
//        chunkSize: 3000
//    },
//    pulseChain: {
//        rpcUrl: "https://rpc.pulsechain.com",
//        startBlock: 18034567,
//        chunkSize: 50000
//    },
//    avalancheCChain: {
//        rpcUrl: "https://avalanche.drpc.org",
//        startBlock: 33849706,
//        chunkSize: 2048
//    }
//};


module.exports = settings;
