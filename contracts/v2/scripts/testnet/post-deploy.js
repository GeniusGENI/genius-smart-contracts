const { ethers } = require("hardhat");
const fs = require('fs');
const deployConfig = require("../config/deploy-config");

async function main() {
  const walletJson = JSON.parse(fs.readFileSync('./wallet.json', 'utf-8'));
  const RPC_URL = `https://sepolia.infura.io/v3/fad4ab188cfb4e63b29a84da0c86a69f`;
  const provider = new ethers.providers.JsonRpcProvider(RPC_URL);
  const signer = new ethers.Wallet(walletJson.privateKey, provider);

  // Load contract factories
  const GeniusFactory = await ethers.getContractFactory("Genius", signer);
  const VaultFactory = await ethers.getContractFactory("Vault", signer);
  const GenftFactory = await ethers.getContractFactory("NftController", signer);
  const MinersFactory = await ethers.getContractFactory("Miners", signer);

  // Connect deployed instances
  const {GENIUS_CONTRACT_VAULT, GENIUS_CONTRACT_NFT_CONTROLLER, GENIUS_CONTRACT_NFT_EDITION, GENIUS_CONTRACT_TOKEN, DAI_TOKEN} = deployConfig.sepolia;
  const geniusContract = GeniusFactory.attach(GENIUS_CONTRACT_TOKEN);
  const vaultContract = VaultFactory.attach(GENIUS_CONTRACT_VAULT);
  const genftContract = GenftFactory.attach(GENIUS_CONTRACT_NFT_CONTROLLER);
  const minersContract = MinersFactory.attach(GENIUS_CONTRACT_VAULT);

  let tx = await geniusContract.mintFree();
  tx.wait();

  tx = await minersContract.newGeniusMiner({
      genius: 1000n,
      promiseDays: 4444,
      flags: 0,
      coAccess: ethers.constants.AddressZero,
      beneficiary: ethers.constants.AddressZero,
      legacyAmount: 0n,
      token: GENIUS_CONTRACT_TOKEN,
      collateralAmount: 0n,
    },
    signer.address,
  );
  tx.wait();

  console.log("Running Vault.beginCreditIssuance...");
  tx = await vaultContract.beginCreditIssuance(DAI_TOKEN, ethers.BigNumber.from("1400000000000000"));
  await tx.wait();

  console.log("Running GenftV2.newEdition...");
  tx = await genftContract.newEdition(GENIUS_CONTRACT_NFT_EDITION, 0);
  await tx.wait();

  console.log("Post-deployment setup complete.");
}

main().catch(err => {
  console.error(err);
  process.exit(1);
});
