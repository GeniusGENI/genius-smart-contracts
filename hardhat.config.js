require("@nomiclabs/hardhat-waffle");
require("hardhat-prettier");
require("hardhat-contract-sizer");
require("hardhat-gas-reporter");
require('dotenv').config();
require('solidity-coverage');
const { task } = require("hardhat/config");

// Define the task
task("increment-days", "Increments the days")
  .addOptionalParam("days", "The number of days to increment", 1, types.int)
  .setAction(async (taskArgs, hre) => {
    const { days } = taskArgs;
    await hre.network.provider.send("evm_increaseTime", [days * 86400]);
    await hre.network.provider.send("evm_mine");
    console.log(`------------------ incremented ${days} day(s) ------------------`);
  });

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
        version: "0.8.23",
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
    localhost: {
      url: "http://127.0.0.1:8545", // Or whichever port your local network is on
      // You can also specify accounts here if needed
    }
  },
  contractSizer: {
    only: ['^contracts\\/v2\\/.+\\.sol:[^\\/]+$']
  }
};

