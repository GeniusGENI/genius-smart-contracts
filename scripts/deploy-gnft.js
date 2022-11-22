const hre = require("hardhat");
const {
  deployEdition
} = require("./contract-deploy");
const { getFirstSigner, saveContract, deployContract, getContract} = require('./helpers/contracts-helpers');
const {eContractid} = require('./helpers/type');

async function main() {
  const {legacyContractBsc, oaGrantor, publicKeyTestnet, oaBeneficiary} = process.env;
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
    minersPrivKey, penaltyPrivKey, gnftPrivKey] = await hre.ethers.getSigners();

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
    ]
  );
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
