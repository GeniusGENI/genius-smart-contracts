const { getFirstSigner, saveContract, deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');

async function main() {

  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
    minersPrivKey, penaltyPrivKey, gnftPrivKey, editionPrivKey] = await hre.ethers.getSigners();

  const Genius = await getContract(eContractid.Genius);
  const Gnft = await getContract(eContractid.Gnft);
  const StabilityPool = await getContract(eContractid.StabilityPool);

  const Edition = await deployContract(
    "Edition001",
    [
      Genius.address,
      Gnft.address,
      StabilityPool.address,
      "ipfs://CID"
    ],
    editionPrivKey
  );
  const signer = await hre.ethers.getSigner(await Genius.oaGrantor());
  console.log("Gnft.address: ", Gnft.address);
  console.log("Genius.oaGrantor: ", await Genius.oaGrantor());
  await Gnft.connect(signer).newEdition(Edition.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
