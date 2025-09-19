const { ethers } = require("hardhat");

// Contract names in order
const contractNames = [
  "GENIUS_CONTRACT_AUCTIONS",
  "GENIUS_CONTRACT_CALENDAR",
  "GENIUS_CONTRACT_COLLATERAL_AUCTIONS",
  "GENIUS_CONTRACT_GIFT_TOKEN",
  "GENIUS_CONTRACT_VAULT",
  "GENIUS_CONTRACT_MINERS",
  "GENIUS_CONTRACT_NFT_CONTROLLER",
  "GENIUS_CONTRACT_NFT_EDITION",
  "GENIUS_CONTRACT_NFT_ROYALTIES",
  "GENIUS_CONTRACT_PREMIUM",
  "GENIUS_CONTRACT_REWARDS",
  "GENIUS_CONTRACT_TOKEN",
  "GENIUS_TRUST_MANAGER"
];

function generateWallets() {
  // Generate a random mnemonic
  const wallet = ethers.Wallet.createRandom();
  const mnemonic = wallet.mnemonic.phrase;

  console.log("Master Seed Phrase:");
  console.log(mnemonic);
  console.log("\n");

  // Generate and log addresses
  console.log("Generated Addresses:");
  const wallets = contractNames.map((name, i) => {
    const path = `m/44'/60'/0'/0/${i}`;
    const wallet = ethers.Wallet.fromMnemonic(mnemonic, path);
    return {
      name,
      signer: wallet
    };
  });

  return {
    mnemonic,
    wallets
  };
}

module.exports = {
  generateWallets,
  contractNames
};
