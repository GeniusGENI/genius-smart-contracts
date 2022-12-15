const hre = require("hardhat");
const { ethers } = require("hardhat");

const { deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');
const { edition001 } = require('../config/edition001.conf');

async function main() {
  const config = edition001[hre.network.name];
  const Genius = await getContract(eContractid.Genius, config.geniusPublicKey);
  const Genft = await getContract(eContractid.Genft, config.genftPublicKey);
  const StabilityPool = await getContract(eContractid.StabilityPool, config.stabilityPublicKey);
  // creating a siner from private key
  const signer = new hre.ethers.Wallet(config.privateKey, hre.network.provider);
  // deploy edition contract
  const Edition = await deployContract(
    "Edition001",
    [
      Genius.address,
      Genft.address,
      StabilityPool.address,
      edition001.baseURI
    ],
    signer
  );

  await Edition.deployed();

  // Call newEdition under oaGranter permission
  // Make sure that oaGrantor account is configured in accounts in hardhat config.
  const oaGrantor = await hre.ethers.getSigner(await Genius.oaGrantor());
  await (
    await Genft.connect(oaGrantor).newEdition(Edition.address)
  ).await(1);

  // Call for the Native Token, Stable Coin, and Genius token.
  await (
    await Edition.connect(signer).defineUserMints(
          ethers.constants.AddressZero,
          ethers.utils.parseEther(config.nativeTokenUltimateCost),
          ethers.utils.parseEther(config.nativeTokenBoosterCost)
      )
  ).wait(1);

  await (
    await Edition.connect(signer).defineUserMints(
          config.stableCoinAddress,
          ethers.utils.parseEther(config.stableCoinUltimateCost),
          ethers.utils.parseEther(config.stableCoinBoosterCost)
      )
  ).wait(1);

  await (
    await Edition.connect(signer).defineUserMints(
          ethers.constants.AddressZero,
          ethers.utils.parseEther(config.geniusUltimateCost),
          ethers.utils.parseEther(config.geniusCoinBoosterCost)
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
