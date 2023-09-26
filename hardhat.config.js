require("@nomiclabs/hardhat-waffle");
require("hardhat-prettier");
require("hardhat-contract-sizer");
require("hardhat-gas-reporter");
require('dotenv').config();
const {
  tbsc,
  tpls,
  goerli,
  mumbai,
  fuji,
  privateKeyTestnet,
  geniusPrivKey,
  calendarPrivKey,
  auctionPrivKey,
  stabilityPrivKey,
  minersPrivKey,
  penaltyPrivKey,
  hexodusPrivKey,
  genftPrivKey,
  ////////////////////////////////////////////////
  eth,
  bsc,
  polygon,
  avax,
  geniusPrivKeyMainnet,
  calendarPrivKeyMainnet,
  auctionPrivKeyMainnet,
  stabilityPrivKeyMainnet,
  minersPrivKeyMainnet,
  penaltyPrivKeyMainnet,
  hexodusPrivKeyMainnet,
  genftPrivKeyMainnet,
  edition001PrivKeyMainnet,
  oaGrantorPrivKeyMainnet
} = process.env;

// You need to export an object to set up your config
// Go to https://hardhat.org/config/ to learn more

/**
 * @type import('hardhat/config').HardhatUserConfig
 */
/**
 * @type import('hardhat/config').HardhatUserConfig
 */
module.exports = {
  paths: {
    root: "./v2"
  },
  solidity: {
    compilers: [
      {
        version: "0.8.4",
        settings: {
          optimizer: {
            enabled: true,
            runs: 200,
          },
        },
      },
      {
        version: "0.5.13",
        settings: {
          optimizer: {
            enabled: true,
            runs: 200,
          },
        },
      }
    ]
  },
  networks: {
    hardhat: {
      blockGasLimit: 352450000,
      allowUnlimitedContractSize: true
    },
//    tbsc: {
//      url: tbsc,
//      accounts: [privateKeyTestnet, geniusPrivKey, calendarPrivKey,
//        auctionPrivKey, stabilityPrivKey, minersPrivKey, penaltyPrivKey, hexodusPrivKey],
//      gasPrice: 20000000000,
//      gas: 6000000,
//    },

//    tpls: {
//      url: tpls,
//      accounts: [geniusPrivKey, calendarPrivKey,
//        auctionPrivKey, stabilityPrivKey, minersPrivKey, penaltyPrivKey,
//        hexodusPrivKey, genftPrivKey],
//      gasPrice: 20000000000,
//      gas: 6000000,
//    },

//    goerli: {
//      url: goerli,
//      accounts: [privateKeyTestnet, geniusPrivKey, calendarPrivKey,
//        auctionPrivKey, stabilityPrivKey, minersPrivKey, penaltyPrivKey],
//      gasPrice: 20000000000,
//      gas: 6000000,
//    },
//    mumbai: {
//      url: mumbai,
//      accounts: [privateKeyTestnet, geniusPrivKey, calendarPrivKey,
//        auctionPrivKey, stabilityPrivKey, minersPrivKey, penaltyPrivKey],
//      gasPrice: 20000000000,
//      gas: 6000000,
//    },
//    fuji: {
//      url: fuji,
//      accounts: [privateKeyTestnet, geniusPrivKey, calendarPrivKey,
//        auctionPrivKey, stabilityPrivKey, minersPrivKey, penaltyPrivKey],
//    },
    // MAINNET ///////////////////
//    eth: {
//      url: eth,
//      accounts: [
//        geniusPrivKeyMainnet,
//        calendarPrivKeyMainnet,
//        auctionPrivKeyMainnet,
//        stabilityPrivKeyMainnet,
//        minersPrivKeyMainnet,
//        penaltyPrivKeyMainnet,
//        hexodusPrivKeyMainnet,
//        genftPrivKeyMainnet,
//        edition001PrivKeyMainnet,
//        oaGrantorPrivKeyMainnet
//      ],
//    },
//    bsc: {
//      url: bsc,
//      accounts: [
//        geniusPrivKeyMainnet,
//        calendarPrivKeyMainnet,
//        auctionPrivKeyMainnet,
//        stabilityPrivKeyMainnet,
//        minersPrivKeyMainnet,
//        penaltyPrivKeyMainnet,
//        hexodusPrivKeyMainnet,
//        genftPrivKeyMainnet,
//        edition001PrivKeyMainnet,
//        oaGrantorPrivKeyMainnet
//      ],
//    },
//    polygon: {
//      url: polygon,
//      accounts: [
//        geniusPrivKeyMainnet,
//        calendarPrivKeyMainnet,
//        auctionPrivKeyMainnet,
//        stabilityPrivKeyMainnet,
//        minersPrivKeyMainnet,
//        penaltyPrivKeyMainnet,
//        hexodusPrivKeyMainnet,
//        genftPrivKeyMainnet,
//        edition001PrivKeyMainnet,
//        oaGrantorPrivKeyMainnet
//      ],
//    },
//    avax: {
//      url: avax,
//      accounts: [
//        geniusPrivKeyMainnet,
//        calendarPrivKeyMainnet,
//        auctionPrivKeyMainnet,
//        stabilityPrivKeyMainnet,
//        minersPrivKeyMainnet,
//        penaltyPrivKeyMainnet,
//        hexodusPrivKeyMainnet,
//        genftPrivKeyMainnet,
//        edition001PrivKeyMainnet,
//        oaGrantorPrivKeyMainnet
//      ],
//    }
  },

//set up monorepo setup?
  paths: {
    sources: "./v2/contracts",
    tests: "./v2/test",
    cache: "./cache",
    artifacts: "./artifacts"
  },
  contractSizer: {
    alphaSort: true,
    disambiguatePaths: false,
    runOnCompile: true,
    strict: true,
  },

};
