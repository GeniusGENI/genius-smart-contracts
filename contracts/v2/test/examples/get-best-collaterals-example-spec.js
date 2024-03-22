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
    const [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

    // Deploy all contracts
    const myContracts = await deployAll(false);
    const genius = myContracts.v2.geniusContractV2;
    const vault = myContracts.v2.vaultContractV2;
    const miners = myContracts.v2.minersContractV2;
    const dai = myContracts.v2.daiContract;


    ////////////////////// ENTER target contract here
    const targetToken = genius;

    const targetTokenAddress = targetToken.address;
    const vaultHelper = new VaultHelper(vault, dai.address);
    const geniusCalculator = new GeniusCalculator();

    const daiBal = await dai.balanceOf(owner.address);
    await dai.transfer(addr1.address, daiBal.div(4));
    await dai.transfer(addr2.address, daiBal.div(4));

    amountForMiner = ethers.BigNumber.from("1000000000000"); // daiBal.div(100000000000000); // daiBal.div(1000);


    const packedNewGeniusMiner = new PackedNewGeniusMiner(
        dai.address, // token address
        amountForMiner,            // amount (uint96)
        addr1.address,  // beneficiary address
        49152,                // flags (uint16) auctions: 32768; cAuctions: 49152
        4444,              // promiseDays (uint16)
        0,                // unused1 (uint64)
        NULL_ADDRESS,     // coAccess address
        0                 // unused2 (uint96)
    );
//    const packedMintNft = new PackedMintNft(123456, 1, 789012, 34567, 0);

    const pid = await vaultHelper.getPriceInDai(targetTokenAddress);
    const de = await vaultHelper.getDollarEquiv(targetTokenAddress);

    const pidDecimal = vaultHelper.parse(pid.rateInDollar, pid.decimals)
    console.log(`pidDecimal: $${pidDecimal}`);
//    console.log(pidDecimal);
//    console.log("pid");
//    console.log(pid);
//    console.log("de");
//    console.log(de);

    const { rate, geniusCredit, decimals } = await vaultHelper.getRateAndGeniusCredit(targetTokenAddress);
    console.log(`Rate: ${rate}, GeniusCredit: ${geniusCredit}, Decimals: ${decimals}`);
    const rateAsDecimal = vaultHelper.parse(rate, decimals)
    const creditAsDecimal = vaultHelper.parse(geniusCredit, decimals)

    console.log({rateAsDecimal});
    console.log({creditAsDecimal});

    // get shareRate from contract
    const shareRate = await miners.shareRate();

    // calculate expectedShares off chain
    const expectedShares = geniusCalculator.calculateRewardShares(geniusCredit, packedNewGeniusMiner.promiseDays, shareRate)
    console.log({expectedShares})

    // adjust miner values
    packedNewGeniusMiner.amount = de.dollarEquiv;
    packedNewGeniusMiner.token = targetTokenAddress;

    // create collateral miner
    await targetToken.connect(addr1).approve(vault.address, packedNewGeniusMiner.amount)

    // create transaction
    const tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

    // get receipt
    const rec = await tx.wait();

    // get event, shares
    const event = rec.events.find(event => event.event === "MinerNew");
//    console.log(event)
    const { shares} = event.args;

    // display expected shares vs actual
    console.log("expected shares:  ", geniusCredit);
    console.log("actual shares:  ", shares);

}


main()
    .then(() => process.exit(0))
    .catch(error => {
        console.error(error);
        process.exit(1);
    });
