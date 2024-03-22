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
const {beginCollateral, estimateGasCost, getBestCollaterals, VaultHelper} = require('../../utils');
const { NULL_ADDRESS } = require('../../utils/constants');
const { ethers } = require("hardhat");
const { deploy, deployAll } = require("../../utils/deployment");

async function main() {
    const [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

    // Deploy all contracts
    const myContracts = await deployAll(false);
    const genius = myContracts.v2.geniusContractV2;
    const vault = myContracts.v2.vaultContractV2;
    const dai = myContracts.v2.daiContract;

    const targetTokenAddress = NULL_ADDRESS;  // genius.address; //  NULL_ADDRESS;
    // get genius
//    await genius.connect(addr1).mintFree()

    const vaultHelper = new VaultHelper(vault, dai.address);

    const pid = await vaultHelper.getPriceInDai(targetTokenAddress);
    const de = await vaultHelper.getDollarEquiv(targetTokenAddress);


    console.log("pid");
    console.log(pid);
    console.log("de");
    console.log(de);

    const { rate, geniusCredit } = await vaultHelper.getRateAndGeniusCredit(targetTokenAddress);
    console.log(`Rate: ${rate}, GeniusCredit: ${geniusCredit}`);
}


main()
    .then(() => process.exit(0))
    .catch(error => {
        console.error(error);
        process.exit(1);
    });
