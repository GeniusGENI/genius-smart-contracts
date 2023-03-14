/**
 * @title deployment script to deploy and set up edition contract
 * @description  No need to edit/modify this script, unless extra transactions need to be automated.
 * for new edition (e.g: Edition002), replace edition001.conf to edition002.conf
 * @author dai
 * @notice how to use
 * full command: npx hardhat run scripts/nft/deploy-edition-spec.js --network eth
 * short command: yarn deploy-edition-<network name>
 * e.g: yarn deploy-edition-eth
 *
 */
const hre = require("hardhat");
const { ethers } = require("ethers");

const { deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');
const {parse, beginCollateral} = require('../../utils');
// Replace edition001.conf, if you want to deploy new edition (e.g Edition002)
// and nothing else to do
const { edition } = require('../config/edition001.conf');

const logger = (colName, colAddress, ultimateCost, boosterCost) => {
  console.log(`=> Define ${colName} for user minting`);
  console.log(`   Collateral token address: ${colAddress}`);
  console.log(`   Ultimate Cost:            ${ultimateCost}`);
  console.log(`   Booster Cost:             ${boosterCost}`);
}

async function main() {
  const config = edition[hre.network.name];
  if (edition.name == undefined || config == undefined || config == null) {
    console.error("the network is not configured for Edition, please check edition.config.js...");
  }

  const Genius = await getContract(eContractid.Genius, config.geniusPublicKey);
  const Genft = await getContract(eContractid.Genft, config.genftPublicKey);
  const StabilityPool = await getContract(eContractid.StabilityPool, config.stabilityPublicKey);
  const Dai = await getContract("Dai");

  // Loading edition.name contract connected to the edition.name address in db.
  // NOTE: if you want to change the address, simply modify relevant address in data/contracts-genius.json
  // It will be loaded from db, as the second parameter is not speficied
  // You don't need to edit/modify this script, unless extra transactions need to be automated
  let Edition;
  try {
    Edition = await getContract(edition.name);
  } catch (e) {
    console.log(`The contract "${edition.name}" is not deployed yet`);
  }
  
  if (!Edition || Edition.address == undefined || Edition.address.trim() == "") {
    console.log(`Deploying ${edition.name} ...`);

    // getting a signer from public key (account address)
    const signer = await hre.ethers.getSigner(config.publicKey);
    // deploy edition.name contract
    // NOTE(important): the contract address is automatically saved into data/contracts-genius.json
    await deployContract(
      edition.name,
      [
        Genius.address,
        Genft.address,
        StabilityPool.address,
        edition.baseURI
      ],
      signer
    );

    // Reloading edition contract
    Edition = await getContract(edition.name);
  }

  // Call newEdition under oaGranter permission
  // Make sure that oaGrantor account is configured in accounts in hardhat config.
  // Waiting until the txn has 1 confirmation
  const oaGrantor = await hre.ethers.getSigner(await Genius.oaGrantor());
  console.log(`oaGrantor account address: ${oaGrantor.address}`);


  await beginCollateral(StabilityPool, [
    {
      address: Dai.address,
      rate: 1400000000000000
    },
    {
      address: "0xb4fbf271143f4fbf7b91a5ded31805e42b2208d6",
      rate: 638103919800000
    },
    {
      address: Genius.address,
      rate: 1_000_000_000
    },
    {
      address: ethers.constants.AddressZero,
      rate: 1000000000
    },
  ]);

  // Call for the Native Token, Stable Coin, and Genius token.
  // Waiting until the txn has 1 confirmation
  logger("Native Token", ethers.constants.AddressZero, config.nativeTokenUltimateCost, config.nativeTokenBoosterCost);
  // await (
    await Edition.connect(oaGrantor).defineUserMints(
          ethers.constants.AddressZero,
          config.nativeTokenUltimateCost,
          config.nativeTokenBoosterCost
      )
  // ).wait(1);

  // Waiting until the txn has 1 confirmation
  logger("Stable Coin", config.stableCoinAddress, config.stableCoinUltimateCost, config.stableCoinBoosterCost);
  // await (
    await Edition.connect(oaGrantor).defineUserMints(
          config.stableCoinAddress,
          config.stableCoinUltimateCost,
          config.stableCoinBoosterCost
      )
  // ).wait(1);

  // Waiting until the txn has 1 confirmation
  logger("Genius Token", config.geniusPublicKey, config.geniusUltimateCost, config.geniusBoosterCost);
  // await (
    await Edition.connect(oaGrantor).defineUserMints(
          config.geniusPublicKey,
          config.geniusUltimateCost,
          config.geniusBoosterCost
      )
  // ).wait(1);

}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
