/*******************************************************************************
 *
 * Instructions
 *
 * npx hardhat run contracts/v2/test/examples/gas-example.spec.js
 *
 *
 *
 ******************************************************************************/

const hre = require('hardhat');
const {beginCollateral, estimateGasCost} = require('../../utils');
const { ethers } = require("hardhat");
const { deploy, deployAll } = require("../../utils/deployment");

async function main() {
    const [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

    // Deploy all contracts
    const myContracts = await deployAll(false);
    const genius = myContracts.v2.geniusContractV2;
    const dai = myContracts.v2.daiContract;

    // get genius
    await genius.connect(addr1).mintFree()

    // Parameters
    const provider = ethers.provider;
    /// Enter details to test
    const contract = dai;
    const functionName = 'mint';
    const myArgs = [];
    const myVal = (await addr1.getBalance()).div(2);

    // get balance
    const ethBal = await addr1.getBalance();
    console.log(`Eth Bal: ${ethBal} WEI`);

    const parameters = {
        to: "", /* recipient address -- if no function name */
        value: myVal, /* amount of ETH to send */
        args: myArgs, // Arguments
    };

    // estimate gas
    const gasInfo = await estimateGasCost(provider, contract, addr1, functionName, parameters);
    console.log(`Gas cost: ${gasInfo.totalCost} WEI`);

    // calculate max transferable from difference
    const maxTransferable = ethBal.sub(gasInfo.totalCost);
    console.log(`maxTransferable: ${maxTransferable} WEI`);

    // execute function
    await contract.connect(addr1)[functionName](...parameters.args, {
        value: maxTransferable,
        gasPrice: gasInfo.gasPrice,
        gasLimit: gasInfo.gasLimit
    });

    // get new balance -- should be near zero
    const ethBalNew = await addr1.getBalance();
    console.log(`Eth Bal: ${ethBalNew} WEI`);
}

main()
    .then(() => process.exit(0))
    .catch(error => {
        console.error(error);
        process.exit(1);
    });
