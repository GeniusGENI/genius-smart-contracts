const { getFirstSigner, saveContract, deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');
const hre = require("hardhat");

async function main() {

  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
    minersPrivKey, penaltyPrivKey, gnftPrivKey, editionPrivKey] = await hre.ethers.getSigners();
    
  const Genius = await getContract(eContractid.Genius);
  const AuctionHouse = await getContract(eContractid.AuctionHouse);
  const Calendar = await getContract(eContractid.Calendar);
  const Miners = await getContract(eContractid.Miners);
  const StabilityPool = await getContract(eContractid.StabilityPool);
  const Penalty = await getContract(eContractid.Penalty);

  const Gnft = await deployContract(
    eContractid.Gnft,
    [
      Genius.address,
      AuctionHouse.address,
      Calendar.address,
      Miners.address,
      StabilityPool.address,
      Penalty.address
    ],
    gnftPrivKey
  );
  //const wallet = hre.ethers.Wallet(privateKey);
  console.log("Genius.oaGrantor: ", await Genius.oaGrantor());
  const signer = await hre.ethers.getSigner(await Genius.oaGrantor());
  await Genius.connect(signer).setGnftContract(Gnft.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
