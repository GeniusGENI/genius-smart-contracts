const { getFirstSigner, saveContract, deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');
const hre = require("hardhat");

async function main() {
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
      minersPrivKey, penaltyPrivKey, hexodusPrivateKey, genftPrivKey, editionPrivKey] = await hre.ethers.getSigners();

  const contracts = {
    Genius: "0xD71976509E62De1C1Bc735da41e8eFa03AC2BBfd",
    Calendar: "0x4de8Df58d0c1edc9927DD085c1d67ee5774EF7A4",
    Auction: "0x1F0B3E0eb756ab56719A70bA88211bAcb882152C",
    Stability:  "0x1Db694BD2D31eaadF43A0dDd1554223Ad534b732",
    Penalty:  "0x824250a1144FA3bd320b805D74Eb6125b3FBB0b3",
    Miners:  "0xbC6C1a8F7814773ae439dE726eBcE8506c08cea9",
    Hexodus:  "0x0C655485D6a91f00ac061bC9A82AA920cb230d83"
  };
  const Genius = await getContract(eContractid.Genius, contracts.Genius);
  const AuctionHouse = await getContract(eContractid.AuctionHouse, contracts.Auction);
  const Calendar = await getContract(eContractid.Calendar, contracts.Calendar);
  const Miners = await getContract(eContractid.Miners, contracts.Miners);
  const StabilityPool = await getContract(eContractid.StabilityPool, contracts.Stability);
  const Penalty = await getContract(eContractid.Penalty, contracts.Penalty);

  const Genft = await deployContract(
    eContractid.Genft,
    [
      Genius.address,
      AuctionHouse.address,
      Calendar.address,
      Miners.address,
      StabilityPool.address,
      Penalty.address
    ],
    genftPrivKey
  );
  //const wallet = hre.ethers.Wallet(privateKey);
  // console.log(await Genius.oaGrantor())
  // const signer = await hre.ethers.getSigner(await Genius.oaGrantor());
  // console.log(signer.address);
  // await Genius.connect(signer).setGnftContract(Genft.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
