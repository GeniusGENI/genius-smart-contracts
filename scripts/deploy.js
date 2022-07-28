const hre = require("hardhat");

async function main() {
  // Hardhat always runs the compile task when running scripts with its command
  // line interface.
  //
  // If this script is run directly using `node` you may want to call compile
  // manually to make sure everything is compiled
  // await hre.run('compile');

  // We get the contract to deploy
  const Genius = await hre.ethers.getContractFactory("Genius");
  const genius = await Genius.deploy('0xEA5A52f732BE2eCD218224f896431660FBa8512D', '0xEA5A52f732BE2eCD218224f896431660FBa8512D', '0x4410E268322fa910E8037B51fBE357A76C5083AA');

  await genius.deployed();

  console.log("Genius deployed to:", genius.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });