const { getFirstSigner, saveContract, deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');

async function main() {
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
    minersPrivKey, penaltyPrivKey, hexodusPrivateKey, genftPrivateKey, editionPrivKey] = await hre.ethers.getSigners();
  const Genius = await getContract(eContractid.Genius);
  const Genft = await getContract(eContractid.Genft);
  const StabilityPool = await getContract(eContractid.StabilityPool);
  const baseURI = "ipfs://QmWC8LdFkE5dJQDjfu92EXKNt1Fy5k4dT9pXtTAdokVMC3";

  // const launchTime = dateToTimeStamp("12/08/2022 00:00:00");
  const Edition = await deployContract(
    "Edition001",
    [
      Genius.address,
      Genft.address,
      StabilityPool.address,
      baseURI
    ],
    editionPrivKey
  );
  // const signer = await hre.ethers.getSigner(await Genius.oaGrantor());
  // await Genft.connect(signer).newEdition(Edition.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
