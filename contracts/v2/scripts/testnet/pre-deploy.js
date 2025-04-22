const {ethers} = require("hardhat");
const fs = require("fs");

const {keccak256, RLP, getAddress, hexlify} = require("ethers/lib/utils");

function predictContractAddress(deployerAddress, deployerNonce) {
  const rlpEncoded = RLP.encode([deployerAddress, hexlify(deployerNonce)]);
  const contractAddressLong = keccak256(rlpEncoded);
  return getAddress('0x' + contractAddressLong.slice(-40));
}


const CREATE_NEW = false;

async function main() {
  // Custom RPC
  const RPC_URL = `https://sepolia.infura.io/v3/${process.env.INFURA_API_KEY}`; // <-- Change this to your desired RPC
  const provider = new ethers.providers.JsonRpcProvider(RPC_URL);
  let address, privateKey, mnemonic, publicKey;

  if (CREATE_NEW) {
    ///////////////////////////////////////////////////////////////////////////////////////////////////////////////
    // Generate a new wallet
    const deployer = ethers.Wallet.createRandom();
    const {address: deployerAddress, privateKey: deployerPriv, mnemonic: deployerMnemonic, publicKey: deployerPub} = deployer;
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
    const funder = new ethers.Wallet('REPLACE_ME', provider);
    const balance = await funder.getBalance();

    // Estimate gas
    const gasPrice = await provider.getGasPrice();
    const gasLimit = 21000; // ETH transfer
    const gasCost = gasPrice.mul(gasLimit);

    const amount = balance.sub(gasCost);

    if (amount.lte(0)) {
      throw new Error("Not enough balance to cover gas.");
    }
    const tx = await funder.sendTransaction({
      to: address,
      value: amount,
      gasLimit,
      gasPrice,
    });

    console.log(`Funding tx sent: ${tx.hash}`);
    await tx.wait();
    console.log(`Wallet funded with ${ethers.utils.formatEther(amount)} ETH`);

    address = deployerAddress;
    privateKey = deployerPriv;
    mnemonic = deployerMnemonic;
    publicKey = deployerPub;


  } else {
    // fs read wallet.json and assign
    const walletData = JSON.parse(fs.readFileSync("wallet.json", "utf8"));
    address = walletData.address;
    privateKey = walletData.privateKey;
    mnemonic = walletData.mnemonic;
    publicKey = walletData.publicKey;
  }



  ///////////////////////////////////////////////////////////////////////////////////////////////////////////////
  let currentNonce = await ethers.provider.getTransactionCount(address);

  console.log("Predicted deployment addresses:", address, currentNonce);

  const V2 = [
    'GENIUS_CONTRACT_AUCTIONS',
    'GENIUS_CONTRACT_CALENDAR',
    'GENIUS_CONTRACT_COLLATERAL_AUCTIONS',
    'GENIUS_CONTRACT_GIFT_TOKEN',
    'GENIUS_CONTRACT_MINERS',
    'GENIUS_CONTRACT_NFT_CONTROLLER',
    'GENIUS_CONTRACT_NFT_EDITION',
    'GENIUS_CONTRACT_NFT_ROYALTIES',
    'GENIUS_CONTRACT_REWARDS',
    'GENIUS_CONTRACT_TOKEN',
    'GENIUS_CONTRACT_TRUST',
    'GENIUS_CONTRACT_VAULT',
    'GENIUS_CONTRACT_PREMIUM',
  ];



  for (const config of V2) {
    const predictedAddress = predictContractAddress(address, currentNonce);
    // fs write to the deploy-config.js file
    // const deployConfig = `module.exports.${config} = "${predictedAddress}";\n`;
    // fs.appendFileSync("deploy-config.js", deployConfig);
    console.log(`${config}: ${predictedAddress}`);
    currentNonce++; // increment for next contract
  }

}

main().catch((error) => {
  console.error(error);
  process.exit(1);
});
