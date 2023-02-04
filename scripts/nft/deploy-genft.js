const { getFirstSigner, saveContract, deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');
const hre = require("hardhat");

async function main() {
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
      minersPrivKey, penaltyPrivKey, hexodusPrivateKey, genftPrivKey, editionPrivKey] = await hre.ethers.getSigners();

  const contracts = {
    Genius: "0x112ec839ab7e237639Efe75DdB123c069c41f973",
    Calendar: "0x377216E226aebec2B42e4E642995531CaEFd4eB4",
    Auction: "0x8656996710CF52fBaCB8CacE1b670fea52Da695E",
    Stability:  "0x0189AfD6b184858A8B8ED6c9fCD87019097d316b",
    Penalty:  "0xAd06894B82D1b12F4e391Bc001dE07ccDB9CeDAC",
    Miners:  "0x63e7aF5Effb6F009aCDAca986f183f77DbFF8ba8",
    Hexodus:  "0xeAc9015c1fd48e1123B91EbCBF86c8aA02eD61eD"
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
