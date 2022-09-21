require("@nomiclabs/hardhat-waffle");
require("hardhat-prettier");
require("hardhat-contract-sizer");
require("hardhat-gas-reporter");
require('dotenv').config();
const privKey = process.env.privatekey;
const ropsten = process.env.ropsten;
const tbsc = process.env.tbsc;
const tpls = process.env.tpls;
const goerli = process.env.goerli;

// You need to export an object to set up your config
// Go to https://hardhat.org/config/ to learn more

/**
 * @type import('hardhat/config').HardhatUserConfig
 */
/**
 * @type import('hardhat/config').HardhatUserConfig
 */
module.exports = {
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
      // forking: {
      //   url: process.env.jsonRpcUrl
      // },
    },
    ropsten: {
      url: ropsten,
      accounts: [privKey],
      gasPrice: 20000000000,
      gas: 6000000,
    },
    tbsc: {
      url:  tbsc,
      accounts: [privKey],
      gasPrice: 20000000000,
      gas: 6000000,
    },
    tpls: {
      url: tpls,
      accounts: [privKey],
      gasPrice: 20000000000,
      gas: 6000000,
    },
    goerli: {
      url: goerli,
      accounts : [privKey],
      gasPrice: 20000000000,
      gas: 6000000,
    },
  },

};
