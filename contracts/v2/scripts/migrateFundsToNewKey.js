require('dotenv').config({ path: '.env.testnet' });
const { ethers } = require("hardhat");
const { generateKeys, contractNames } = require("./generateKey");

async function migrateFundsToNewKey(oldMnemonic) {
  // Create provider from RPC URL
  const provider = new ethers.providers.JsonRpcProvider(process.env.RPC_URL);
  
  // Generate new keys
  const { mnemonic: newMnemonic, wallets: newWallets } = generateKeys();
  
  // Create old wallets from the provided mnemonic
  const oldWallets = contractNames.map((name, i) => {
    const path = `m/44'/60'/0'/0/${i}`;
    const wallet = ethers.Wallet.fromMnemonic(oldMnemonic, path);
    return {
      name,
      signer: wallet
    };
  });
  
  // For each wallet pair, transfer funds
  for (let i = 0; i < oldWallets.length; i++) {
    const oldWallet = oldWallets[i];
    const newWallet = newWallets[i];
    
    // Connect the old wallet to the provider
    const oldSigner = oldWallet.signer.connect(provider);
    
    // Get the balance
    const balance = await oldSigner.getBalance();
    
    if (balance.gt(0)) {
      console.log(`\nMigrating funds from ${oldWallet.name}:`);
      console.log(`Old address: ${oldWallet.signer.address}`);
      console.log(`New address: ${newWallet.signer.address}`);
      console.log(`Amount: ${ethers.utils.formatEther(balance)} ETH`);
      
      // Get current gas price
      const gasPrice = await provider.getGasPrice();
      
      // Calculate amount to send (balance - gas cost for standard transfer)
      const amountToSend = balance.sub(gasPrice.mul(21000));
      
      if (amountToSend.gt(0)) {
        // Send the transaction
        const tx = await oldSigner.sendTransaction({
          to: newWallet.signer.address,
          value: amountToSend
        });
        
        console.log(`Transaction hash: ${tx.hash}`);
        await tx.wait();
        console.log("Transfer complete!");
      } else {
        console.log("Insufficient balance to cover gas costs");
      }
    } else {
      console.log(`\nNo funds to migrate for ${oldWallet.name}`);
    }
  }

  return {
    newMnemonic,
    newWallets
  };
}

module.exports = {
  migrateFundsToNewKey
}; 