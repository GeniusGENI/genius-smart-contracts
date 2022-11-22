const hre = require("hardhat");
const {
  deployEdition
} = require("./contract-deploy");
const helper = require('./helpers/contracts-helpers');
const {eContractid, eDbId} = require('./helpers/type');

async function main() {
  const {legacyContractBsc, oaGrantor, publicKeyTestnet, oaBeneficiary} = process.env;
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
    minersPrivKey, penaltyPrivKey, gnftPrivKey] = await hre.ethers.getSigners();
  
  console.log(eContractid.AuctionHouse);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
