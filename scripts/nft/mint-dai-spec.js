const { getFirstSigner, saveContract, deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');

async function main() {
  const [deployer] = await hre.ethers.getSigners();
  const Dai = await getContract("Dai");
  console.log("Dai deployed to:", Dai.address);
  // const signer = await hre.ethers.getSigner(await Genius.oaGrantor());
  // await Genft.connect(signer).newEdition(Edition.address);
  await Dai.mint(deployer.address, "100000000000000000000000");
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
