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
const {beginCollateral, estimateGasCost, getBestCollaterals, VaultHelper, GeniusCalculator} = require('../../utils');
const { PackedNewGeniusMiner, MinerCollateralAuctionStorage,
        PackedMintNft } = require('../../utils/structures.js');
const { NULL_ADDRESS } = require('../../utils/constants');
const { ethers } = require("hardhat");
const { deploy, deployAll } = require("../../utils/deployment");

async function main() {
    /////////////////////////////////////////////////////////////
    // setup

   const [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

    // Deploy all contracts
    const myContracts = await deployAll(false);
    const genius = myContracts.v2.geniusContractV2;
    const vault = myContracts.v2.vaultContractV2;
    const miners = myContracts.v2.minersContractV2;
    const dai = myContracts.v2.daiContract;

    // create instances of our helper classes
    const vaultHelper = new VaultHelper(vault, dai.address);
    const geniusCalculator = new GeniusCalculator();

    // transfer dai to addr1
    const daiBal = await dai.balanceOf(owner.address);
    await dai.transfer(addr1.address, daiBal.div(4));


    /////////////////////////////////////////////////////////////
    // enter data here

    const promiseDays = 4444;
    const targetToken = dai;

    // Steps will need to be slightly different for native coin -- no need to approve, just send the ETH
    // use NULL_ADDRESS for native coin
    const targetTokenAddress = targetToken.address;


    /////////////////////////////////////////////////////////////
    // calculate expectedShares

    const shareRate = await miners.shareRate();
    const expectedShares = await vaultHelper.getExpectedShares(targetTokenAddress, promiseDays, shareRate);
    const collateralDetailsArray = await vaultHelper.getCollateralDetails([targetTokenAddress, genius.address,
                                                                          NULL_ADDRESS], promiseDays, shareRate);

    console.log({expectedShares})
    console.log(collateralDetailsArray)


    /////////////////////////////////////////////////////////////
    // create a collateral mining and confirm they are both equal

    amountForMiner = ethers.BigNumber.from("1000000000000");
    const packedNewGeniusMiner = new PackedNewGeniusMiner(
        dai.address, // token address
        amountForMiner,            // amount (uint96)
        addr1.address,  // beneficiary address
        49152,                // flags (uint16) auctions: 32768; cAuctions: 49152
        promiseDays,              // promiseDays (uint16)
        0,                // unused1 (uint64)
        NULL_ADDRESS,     // coAccess address
        0                 // unused2 (uint96)
    );

    // adjust miner values
    const {dollarEquiv} = await vaultHelper.getDollarEquiv(targetTokenAddress);
    packedNewGeniusMiner.amount = dollarEquiv;
    packedNewGeniusMiner.token = targetTokenAddress;

    // create collateral miner
    await targetToken.connect(addr1).approve(vault.address, packedNewGeniusMiner.amount)

    // create transaction and get data from event
    const tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);
    const rec = await tx.wait();
    const event = rec.events.find(event => event.event === "MinerNew");
    const { shares} = event.args;

    // display expected shares vs actual
    console.log("actual shares:  ", shares);
    console.log("expectedShares:  ", expectedShares);

    // todo :
    //// 2 - create batch function that receives array of addresses
}


main()
    .then(() => process.exit(0))
    .catch(error => {
        console.error(error);
        process.exit(1);
    });



// get price information -- not sure it is accurate
//    const pid = await vaultHelper.getPriceInDai(targetTokenAddress);
//    const de = await vaultHelper.getDollarEquiv(targetTokenAddress);
//
//    const pidDecimal = vaultHelper.parse(pid.rateInDollar, pid.decimals)
//    console.log(`pidDecimal: $${pidDecimal}`);
//
//    const { rate, geniusCredit, decimals } = await vaultHelper.getRateAndGeniusCredit(targetTokenAddress);
//    console.log(`Rate: ${rate}, GeniusCredit: ${geniusCredit}, Decimals: ${decimals}`);
//    const rateAsDecimal = vaultHelper.parse(rate, decimals)
//    const creditAsDecimal = vaultHelper.parse(geniusCredit, decimals)
