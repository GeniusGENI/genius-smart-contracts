require('dotenv').config({ path: '.env.testnet' });
const { ethers } = require("hardhat");
const fs = require('fs');
const path = require('path');
const { generateWallets } = require("../generateKey");

async function main() {
  // Generate new keys
  const { mnemonic, wallets } = generateWallets();

  // Save mnemonic to file
  const mnemonicPath = path.join(__dirname, 'testnet.mnemonic');
  fs.writeFileSync(mnemonicPath, mnemonic);
  console.log(`Mnemonic saved to ${mnemonicPath}`);

  // Create provider from RPC URL
  const provider = new ethers.providers.JsonRpcProvider(process.env.RPC_URL);

  // Deploy V2 contracts
  const V2_CONFIG = [
    {
      name: 'GeniusV2',
      signer: wallets[11].signer.connect(provider), // GENIUS_CONTRACT_TOKEN
      path: 'contracts/v2/contracts/Genius.sol:Genius',
      params: [ethers.constants.AddressZero, ethers.constants.AddressZero] // Will be updated after deployment
    },
    {
      name: 'CalendarV2',
      signer: wallets[1].signer.connect(provider), // GENIUS_CONTRACT_CALENDAR
      path: 'contracts/v2/contracts/Calendar.sol:Calendar'
    },
    {
      name: 'AuctionHouseV2',
      signer: wallets[0].signer.connect(provider), // GENIUS_CONTRACT_AUCTIONS
      path: 'contracts/v2/contracts/Auctions.sol:Auctions'
    },
    {
      name: 'VaultV2',
      signer: wallets[4].signer.connect(provider), // GENIUS_CONTRACT_VAULT
      path: 'contracts/v2/contracts/Vault.sol:Vault',
      params: [4577119893]
    },
    {
      name: 'Gift',
      signer: wallets[3].signer.connect(provider), // GENIUS_CONTRACT_GIFT_TOKEN
      path: 'contracts/v2/contracts/Gift.sol:Gift'
    },
    {
      name: 'MinersV2',
      signer: wallets[5].signer.connect(provider), // GENIUS_CONTRACT_MINERS
      path: 'contracts/v2/contracts/Miners.sol:Miners'
    },
    {
      name: 'GenftV2',
      signer: wallets[6].signer.connect(provider), // GENIUS_CONTRACT_NFT_CONTROLLER
      path: 'contracts/v2/contracts/nft/Controller.sol:NftController',
    },
    {
      name: 'TrustManager',
      signer: wallets[12].signer.connect(provider), // GENIUS_TRUST_MANAGER
      path: 'contracts/v2/contracts/TrustManager.sol:TrustManager',
    },
    {
      name: 'Rewards',
      signer: wallets[10].signer.connect(provider), // GENIUS_CONTRACT_REWARDS
      path: 'contracts/v2/contracts/Rewards.sol:Rewards',
    },
  ];

  const contracts = {};

  // Deploy each contract
  for (const config of V2_CONFIG) {
    console.log(`\nDeploying ${config.name}...`);
    let contract = await ethers.getContractFactory(config.path, { signer: config.signer });
    const params = config.params || [];
    contract = await contract.deploy(...params);
    await contract.deployed();
    console.log(`${config.name} deployed to: ${contract.address}`);

    contracts[config.name] = {
      id: config.id,
      name: config.name,
      address: contract.address,
      signer: config.signer.address,
      contract: contract
    };
  }
  // Save deployment info
  const deploymentPath = path.join(__dirname, 'deployment.json');
  fs.writeFileSync(deploymentPath, JSON.stringify(contracts, null, 2));
  console.log(`\nDeployment info saved to ${deploymentPath}`);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
