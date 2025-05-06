const { ethers } = require("hardhat");
const fs = require('fs');
const deployConfig = require("../config/deploy-config");
async function main() {
  const walletJson = JSON.parse(fs.readFileSync('./wallet.json', 'utf-8'));
  const RPC_URL = `https://sepolia.infura.io/v3/fad4ab188cfb4e63b29a84da0c86a69f`;
  const provider = new ethers.providers.JsonRpcProvider(RPC_URL);
  const signer = new ethers.Wallet(walletJson.privateKey, provider);

  // Load contract factories
  const VaultFactory = await ethers.getContractFactory("Vault", signer);
  const GenftFactory = await ethers.getContractFactory("NftController", signer);
  const EditionsFactory = await ethers.getContractFactory("Edition001V2", signer);

  // Connect deployed instances
  const {GENIUS_CONTRACT_VAULT, GENIUS_CONTRACT_NFT_CONTROLLER, GENIUS_CONTRACT_NFT_EDITION} = deployConfig.sepolia;
  const vault = VaultFactory.attach(GENIUS_CONTRACT_VAULT);
  const genft = GenftFactory.attach(GENIUS_CONTRACT_NFT_CONTROLLER);
  const edition = EditionsFactory.attach(GENIUS_CONTRACT_NFT_EDITION);

  console.log("Running Vault.beginCreditIssuance...");
  let tx = await vault.beginCreditIssuance('0x1F4a89f925aaab58c504dfAB85a03FB57cBA394E', ethers.BigNumber.from("1400000000000000"));
  await tx.wait();

  console.log("Running GenftV2.newEdition...");
  tx = await genft.newEdition(GENIUS_CONTRACT_NFT_EDITION, 0);
  await tx.wait();

  console.log("Post-deployment setup complete.");
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
