const hre = require("hardhat");
const fs = require('fs');
const {ethers} = require('hardhat');

/*
 * This script deploys the current V2 contracts to Sepolia
 */

async function main() {
  let contracts = {};
  const walletJson = JSON.parse(fs.readFileSync('./wallet.json', 'utf-8'));
  const RPC_URL = `https://sepolia.infura.io/v3/fad4ab188cfb4e63b29a84da0c86a69f`;
  const provider = new ethers.providers.JsonRpcProvider(RPC_URL);
  const SEPOLIA_SIGNER = new ethers.Wallet(walletJson.privateKey, provider);

  const V2_CONFIG = [
    {
      name: 'GeniusV2',
      path: 'contracts/v2/contracts/Genius.sol:Genius',
      params: [SEPOLIA_SIGNER.address, SEPOLIA_SIGNER.address]
    },
    {
      name: 'CalendarV2',
      path: 'contracts/v2/contracts/Calendar.sol:Calendar'
    },
    {
      name: 'AuctionHouseV2',
      path: 'contracts/v2/contracts/Auctions.sol:Auctions'
    },
    {
      name: 'VaultV2',
      path: 'contracts/v2/contracts/Vault.sol:Vault',
      params: [4577119893]
    },
    {
      name: 'Gift',
      path: 'contracts/v2/contracts/Gift.sol:Gift'
    },
    {
      name: 'MinersV2',
      path: 'contracts/v2/contracts/Miners.sol:Miners'
    },
    {
      name: 'GenftV2',
      path: 'contracts/v2/contracts/nft/Controller.sol:NftController',
    },
    {
      name: 'TrustManager',
      path: 'contracts/v2/contracts/TrustManager.sol:TrustManager',
    },
    {
      name: 'Rewards',
      path: 'contracts/v2/contracts/Rewards.sol:Rewards',
    },
    {
      name: 'RoyaltyReceiver',
      path: 'contracts/v2/contracts/nft/RoyaltyReceiver.sol:RoyaltyReceiver',
    },
    {
      name: 'CollateralAuctions',
      path: 'contracts/v2/contracts/CollateralAuctions.sol:CollateralAuctions',
    },
    {
      name: 'Editions',
      path: 'contracts/v2/contracts/nft/Edition001-2023q3.sol:Edition001V2',
    },
  ];

  for (const config of V2_CONFIG) {
    console.log('Deploying: ', config.name);
    let contract = await ethers.getContractFactory(config.path, {signer: SEPOLIA_SIGNER});
    let params = config.params || [];
    if (config.name === 'Editions') {
      const requiredContracts = {};
      Object.values(contracts).forEach(c => {
        if (['GeniusV2', 'GenftV2', 'MinersV2', 'RoyaltyReceiver'].includes(c.name)) {
          requiredContracts[c.name] = c.address;
        }
      });
      const {GeniusV2, GenftV2, MinersV2, RoyaltyReceiver} = requiredContracts;
      params = [
        GeniusV2, GenftV2, GenftV2, MinersV2, RoyaltyReceiver, 'replace me'];
    }

    contract = await contract.deploy(...params, {
      gasLimit: 7000000,
      maxFeePerGas: ethers.utils.parseUnits('80', 'gwei'),
      maxPriorityFeePerGas: ethers.utils.parseUnits('3', 'gwei')
    });
    await contract.deployed();
    console.log(`${config.name} deployed to: ${contract.address}`);

    contracts[config.name] = {
      id: config.id,
      name: config.name,
      address: contract.address,
      signer: SEPOLIA_SIGNER,
      contract: contract
    };
  }

  const GenftV2Contract = contracts.GenftV2.contract;
  const EditionContract = contracts.Editions.contract;

  const tx = await GenftV2Contract.connect(SEPOLIA_SIGNER).newEdition(EditionContract.address, 0);
  await tx.wait();

  for (const config of V2_CONFIG) {
    console.log(`[V2] ${config.name} deployed to: `, contracts[config.name].address);
  }
  console.log('Deploy Complete');

}

main()
  .then(() => process.exit(0))
  .catch(error => {
    console.error(error);
    process.exit(1);
  });
