const { getFirstSigner, saveContract, deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');
const hre = require("hardhat");

async function main() {
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
      minersPrivKey, penaltyPrivKey, hexodusPrivateKey, genftPrivKey, editionPrivKey] = await hre.ethers.getSigners();

  const contracts = {
    Genius: "0x1448cf0e964460CA18a2E2d8D56eb1eD5Aae085f",
    Calendar: "0xBD98D40DEF0D6BC462E62af8e775A74A984A2cD6",
    Auction: "0x2293097265D9E92ECC761b61a294dDAB149C3E43",
    Stability:  "0x9b122945152Db5EdF42A09b3eabf93C9b9b17490",
    Penalty:  "0x135F2eeA67eC8e418ca57fB45E0320b65d2A8D21",
    Miners:  "0x020983C9eFd12863B74618E25d978A25D1121afe",
    Hexodus:  "0x2B4ED9B6e0d1A0F11DaC4bc5a570010b551F5d8D"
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
  
  await (await Genius.setGnftContract(Genft.address)).wait(1);
  // const wallet = hre.ethers.Wallet(privateKey);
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
