const {ethers} = require("hardhat");
const path = require('path');
const fs = require('fs');
const CONFIG_PATH = path.resolve(__dirname, '../config/deploy-config.js');
const config = require(CONFIG_PATH);
const {getAddress, getContractAddress} = require("ethers/lib/utils");

// creates a new key and transfer funds from old else use existing key (key stored in wallet.json
const CREATE_NEW = true;

async function main() {
  // Custom RPC
  const RPC_URL = `https://sepolia.infura.io/v3/${process.env.INFURA_API_KEY}`; // <-- Change this to your desired RPC
  const provider = new ethers.providers.JsonRpcProvider(RPC_URL);
  let address;

  if (CREATE_NEW) {
    // GENERATE WALLET AND FUND /////////////////////////////////////////////////////////////////////////////////////////////////////////////
    // Generate a new wallet

    const previousWallet = JSON.parse(fs.readFileSync("wallet.json", "utf8"));
    fs.writeFileSync("old-wallet.json", JSON.stringify(previousWallet, null, 2));

    const deployer = ethers.Wallet.createRandom();
    const {
      address: deployerAddress,
      privateKey: deployerPriv,
      mnemonic: deployerMnemonic,
      publicKey: deployerPub
    } = deployer;
    console.log("Generated new wallet address:", deployerAddress);
    console.log("Private key:", deployerPriv);
    console.log("Mnemonic:", deployerMnemonic.phrase);
    console.log("Public key:", deployerPub);

    // Save wallet to file
    const walletData = {
      address: deployerAddress,
      privateKey: deployerPriv,
      mnemonic: deployerMnemonic,
      publicKey: deployerPub
    };
    fs.writeFileSync("wallet.json", JSON.stringify(walletData, null, 2));
    console.log("Wallet data saved to wallet.json");

    ///////////////////////////////////////////////////////////////////////////////////////////////////////////////
    // Load funder wallet using custom provider
    address = walletData.address;
    const funder = new ethers.Wallet(previousWallet.privateKey, provider);
    const balance = await funder.getBalance();

    // Estimate gas
    const gasPrice = ethers.utils.parseUnits('10', 'gwei');
    const gasLimit = 21000;
    const gasCost = gasPrice.mul(gasLimit);
    const amount = balance.sub(gasCost);

    if (amount.lte(0)) {
      throw new Error("Not enough balance to cover gas.");
    }
    const tx = await funder.sendTransaction({
      to: deployerAddress,
      value: amount,
      gasLimit,
      maxFeePerGas: ethers.utils.parseUnits('50', 'gwei'),
      maxPriorityFeePerGas: ethers.utils.parseUnits('3', 'gwei')
    });

    console.log(`Funding tx sent: ${tx.hash}`);
    await tx.wait();
    console.log(`Wallet funded with ${ethers.utils.formatEther(amount)} ETH`);

    address = deployerAddress;


  } else {
    // fs read wallet.json and assign
    const walletData = JSON.parse(fs.readFileSync("wallet.json", "utf8"));
    address = walletData.address;
  }

  // PREDICT ADDRESSES AND WRITE TO DEPLOY CONFIG /////////////////////////////////////////////////////////////////////////////////////////////////////////////
  let currentNonce = await provider.getTransactionCount(address);
  const V2 = [
    'GENIUS_CONTRACT_TOKEN',
    'GENIUS_CONTRACT_CALENDAR',
    'GENIUS_CONTRACT_AUCTIONS',
    'GENIUS_CONTRACT_VAULT',
    'GENIUS_CONTRACT_GIFT_TOKEN',
    'GENIUS_CONTRACT_MINERS',
    'GENIUS_CONTRACT_NFT_CONTROLLER',
    'GENIUS_CONTRACT_TRUST',
    'GENIUS_CONTRACT_REWARDS',
    'GENIUS_CONTRACT_NFT_ROYALTIES',
    'GENIUS_CONTRACT_COLLATERAL_AUCTIONS',
    'GENIUS_CONTRACT_NFT_EDITION',
    'GENIUS_CONTRACT_PREMIUM',
  ];


  for (const configKey of V2) {
    const predictedAddress = getContractAddress({
      from: getAddress(address),
      nonce: currentNonce
    });

    console.log(`${configKey}: ${predictedAddress}`);
    config.sepolia[configKey] = predictedAddress;
    currentNonce++;
  }

  const updatedConfigString = `const config = ${JSON.stringify(config, null, 2)};\n\nmodule.exports = config;\n`;
  fs.writeFileSync(CONFIG_PATH, updatedConfigString);
  console.log("Updated deploy-config.js with predicted addresses.");
  ///////////////////////////////////////////////////////////////////////////////////////////////////////////////
}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
