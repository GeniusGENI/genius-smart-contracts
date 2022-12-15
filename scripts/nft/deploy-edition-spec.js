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
const { ethers } = require("hardhat");

const { deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');

// Replace edition001.conf, if you want to deploy new edition (e.g Edition002)
// and nothing else to do
const { edition } = require('../config/edition001.conf');

async function main() {
  const config = edition[hre.network.name];
  if (edition.name == undefined || config == undefined || config == null) {
    console.error("the network is not configured for Edition, please check edition.config.js...");
  }

  const Genius = await getContract(eContractid.Genius, config.geniusPublicKey);
  const Genft = await getContract(eContractid.Genft, config.genftPublicKey);
  const StabilityPool = await getContract(eContractid.StabilityPool, config.stabilityPublicKey);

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
  
  if (!Edition || Edition.address == undefined || trim(Edition.address) == "") {
    console.log(`Deploying ${edition.name} ...`);

    // creating a signer from private key
    const signer = new hre.ethers.Wallet(config.privateKey, ethers.getDefaultProvider());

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
  }

  // Call newEdition under oaGranter permission
  // Make sure that oaGrantor account is configured in accounts in hardhat config.
  // Waiting until the txn has 1 confirmation
  const oaGrantor = await hre.ethers.getSigner(await Genius.oaGrantor());
  await (
    await Genft.connect(oaGrantor).newEdition(Edition.address)
  ).await(1);

  // Call for the Native Token, Stable Coin, and Genius token.
  // Waiting until the txn has 1 confirmation
  await (
    await Edition.connect(signer).defineUserMints(
          ethers.constants.AddressZero,
          config.nativeTokenUltimateCost,
          config.nativeTokenBoosterCost
      )
  ).wait(1);

  // Waiting until the txn has 1 confirmation
  await (
    await Edition.connect(signer).defineUserMints(
          config.stableCoinAddress,
          config.stableCoinUltimateCost,
          config.stableCoinBoosterCost
      )
  ).wait(1);

  // Waiting until the txn has 1 confirmation
  await (
    await Edition.connect(signer).defineUserMints(
          ethers.constants.AddressZero,
          config.geniusUltimateCost,
          config.geniusBoosterCost
      )
  ).wait(1);

}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
