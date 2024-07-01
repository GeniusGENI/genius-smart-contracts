const hre = require("hardhat"); 

async function main() {

# oaGrantor, which did not seem to have a purpose,  has been moved to GRANTOR_ADDRESS
  const {legacyContractGoerli, GRANTOR_ADDRESS, publicKeyTestnet, oaBeneficiary} = process.env;

  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, vaultPrivKey, minersPrivKey, gnftPrivKey, giftPrivKey] = await hre.ethers.getSigners();

  let GeniusLib = await hre.ethers.getContractFactory("LibGenius");
  GeniusLib = await GeniusLib.deploy();

  let AuctionHouse = await hre.ethers.getContractFactory("contracts/v2/contracts/Auctions.sol:Auctions", {
    signer: auctionPrivKey,
  });
  AuctionHouse = await AuctionHouse.deploy();

  let Migration = await hre.ethers.getContractFactory("Migration"); 
  Migration = await Migration.deploy();

  let Genius = await hre.ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius", {
    signer: geniusPrivKey, 
  });
  Genius = await Genius.deploy(publicKeyTestnet, oaBeneficiary);

  let Vault = await hre.ethers.getContractFactory("contracts/v2/contracts/Vault.sol:Vault", {
    signer: vaultPrivKey,
  });
  Vault = await Vault.deploy();

  let Calendar = await hre.ethers.getContractFactory("contracts/v2/contracts/Calendar.sol:Calendar", {
    signer: calendarPrivKey,
  });
  Calendar = await Calendar.deploy();

  let Gift = await hre.ethers.getContractFactory("contracts/v2/contracts/Gift.sol:Gift", {
    signer: giftPrivKey
  });
  Gift = await Gift.deploy();

  let Miners = await hre.ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners", {
    signer: minersPrivKey,
  });
  Miners = await Miners.deploy(); 

  let GenftV2 = await hre.ethers.getContractFactory("contracts/v2/contracts/nft/Controller.sol:NftController", {
    signer: gnftPrivKey,
  });
  GenftV2 = await GenftV2.deploy();

  console.log('--------------------------------------------');
  console.log('V2 Contracts');
  console.log('--------------------------------------------');
  console.log("GeniusLib deployed to:", GeniusLib.address);
  console.log("Migration deployed to:", Migration.address);  
  console.log("Genius deployed to:", Genius.address);
  console.log("Calendar deployed to:", Calendar.address);
  console.log("Auction House deployed to:", AuctionHouse.address);
  console.log("Vault deployed to: ", Vault.address); 
  console.log("Miners deployed to: ", Miners.address);
  console.log("GNFT deployed to: ", Gnft.address);
  console.log('--------------------------------------------');
}

main()
.then(() => process.exit(0))
.catch(error => {
  console.error(error);
  process.exit(1);
});
