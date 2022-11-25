const { getFirstSigner, saveContract, deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');
const hre = require("hardhat");

async function main() {
  const {legacyContractGoerli, oaGrantor, publicKeyTestnet, oaBeneficiary} = process.env;
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
    minersPrivKey, penaltyPrivKey, gnftPrivKey, editionPrivKey] = await hre.ethers.getSigners();

    // if (hre.network.name.includes("main")) {
    //     console.log(hre.network.name);
    // }
    const Genius = await deployContract(eContractid.Genius, [publicKeyTestnet, oaBeneficiary], geniusPrivKey);
    const StabilityPool = await deployContract(eContractid.Genius, [Genius.address, oaBeneficiary, publicKeyTestnet], geniusPrivKey);
    const AuctionHouse = await deployContract(eContractid.AuctionHouse, [Genius.address], auctionPrivKey);
    const Calendar = await deployContract(eContractid.Calendar, [Genius.address, AuctionHouse.address], calendarPrivKey);
    const Penalty = await deployContract(eContractid.Penalty, [Genius.address, Calendar.address, AuctionHouse.address], penaltyPrivKey);
    const Miners = await deployContract(eContractid.Penalty, [Genius.address, Penalty.address, Calendar.address,
        StabilityPool.address, AuctionHouse.address, legacyContractGoerli], minersPrivKey);


    await Genius.setStabilityPoolAddress(StabilityPool.address);
    await Genius.setAuctionContract(AuctionHouse.address);
    await Genius.setCalendarContract(Calendar.address);
    await Genius.setPenaltyContract(Penalty.address);
    await Genius.setMinersContract(Miners.address);
    await Genius.setHexodusContract(Hexodus.address);
    await AuctionHouse.setStabilityContract(StabilityPool.address);
    await Genius.changeOaGrantor(oaGrantor);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
