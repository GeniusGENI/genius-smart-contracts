const hre = require("hardhat");
const {getContract} = require('./helpers/contracts-helpers')

async function main() {
  const [
    auctionPrivKeyMainnet,
  ] = await hre.ethers.getSigners();
  // const Genius = await getContract("Genius", "0x444444444444C1a66F394025Ac839A535246FCc8");
  const AuctionHouse = await getContract("GeniusAuctionHouse", "0x4444445594EE5DeF125A9a30C9962dB911f24444");

  // let tx = await Genius.setHexodusContract("0x3692DAb89BC1F77c9FD4D42F6a69E858f5da5555", {gasLimit: 2000000});
  // await tx.wait();
  // console.log('setHexodusContract');
  // tx = await Genius.setGnftContract("0x4444444444329C1eC1E8e5aC8903d183F91f3A3f", {gasLimit: 2000000});
  // await tx.wait();
  // console.log('setGENFTContract');
  let tx = await AuctionHouse.connect(auctionPrivKeyMainnet).setStabilityContract("0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444", {gasLimit: 2000000});
  await tx.wait();
  console.log('setStabilityContract');

  // console.log("Genius deployed to:", "0x444444444444C1a66F394025Ac839A535246FCc8");
  // console.log("Calendar deployed to:", "0x44444489FA9588870d4e06003B516d54A2af4444");
  // console.log("Auction House deployed to:", "0x4444445594EE5DeF125A9a30C9962dB911f24444");
  // console.log("Stability Pool deployed to: ", "0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444");
  // console.log("Penalty Counter deployed to: ", "0x44444444444FBb03DDee0cce1B8191d0A64BC5Ee");
  // console.log("Miners deployed to: ", "0x4444444ffA9bD8AF854Ea4E353756b06472F4444");
  // console.log("Hexodus deployed to: ", "0x3692DAb89BC1F77c9FD4D42F6a69E858f5da5555");
  // console.log("Genft deployed to: ", "0x4444444444329C1eC1E8e5aC8903d183F91f3A3f");
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
