const hre = require('hardhat');
const readline = require('readline');
const main = async () => {

  const [
    _,
    GENIUS_CONTRACT_AUCTIONS,
    GENIUS_CONTRACT_CALENDAR,
    GENIUS_CONTRACT_COLLATERAL_AUCTIONS,
    GENIUS_CONTRACT_COLLATERAL_VAULT,
    GENIUS_CONTRACT_GIFT_TOKEN,
    GENIUS_CONTRACT_VAULT,
    GENIUS_CONTRACT_MINERS,
    GENIUS_CONTRACT_NFT_CONTROLLER,
    GENIUS_CONTRACT_NFT_EDITION,
    GENIUS_CONTRACT_NFT_ROYALTIES,
    GENIUS_CONTRACT_PREMIUM,
    GENIUS_CONTRACT_REWARDS,
    GENIUS_CONTRACT_TOKEN
  ] = await hre.ethers.getSigners();

  try {
    const keysToMigrate = [
      {signer: GENIUS_CONTRACT_AUCTIONS, name: 'auctions'},
      {signer: GENIUS_CONTRACT_CALENDAR, name: 'calendar'},
      {signer: GENIUS_CONTRACT_COLLATERAL_AUCTIONS, name: 'collateralAuctions'},
      {signer: GENIUS_CONTRACT_COLLATERAL_VAULT, name: 'collateralVault'},
      {signer: GENIUS_CONTRACT_GIFT_TOKEN, name: 'giftToken'},
      {signer: GENIUS_CONTRACT_VAULT, name: 'vault'},
      {signer: GENIUS_CONTRACT_MINERS, name: 'miners'},
      {signer: GENIUS_CONTRACT_NFT_CONTROLLER, name: 'nftController'},
      {signer: GENIUS_CONTRACT_NFT_EDITION, name: 'nftEdition'},
      {signer: GENIUS_CONTRACT_NFT_ROYALTIES, name: 'nftRoyalties'},
      {signer: GENIUS_CONTRACT_PREMIUM, name: 'premium'},
      {signer: GENIUS_CONTRACT_REWARDS, name: 'rewards'},
      {signer: GENIUS_CONTRACT_TOKEN, name: 'token'},
    ];

    const newKeys = {
      auctions: 'REPLACE_ME',
      calendar: 'REPLACE_ME',
      collateralAuctions:'REPLACE_ME',
      collateralVault: 'REPLACE_ME',
      giftToken: 'REPLACE_ME',
      vault: 'REPLACE_ME',
      miners: 'REPLACE_ME',
      nftController: 'REPLACE_ME',
      nftEdition: 'REPLACE_ME',
      nftRoyalties: 'REPLACE_ME',
      premium: 'REPLACE_ME',
      rewards: 'REPLACE_ME',
      token: 'REPLACE_ME',
    }

    for(const key of keysToMigrate) {
      const balance = await key.signer.getBalance();

      const txToEstimate = {
        to: newKeys[key.name],
        value: balance
      };

      const estimatedGas = await key.signer.estimateGas(txToEstimate);
      const gasPrice = await key.signer.getGasPrice();
      const totalGasCost = estimatedGas.mul(gasPrice);

      if (balance.lt(totalGasCost)) {
        console.log(`Not enough ETH to migrate ${key.name}`);
        return;
      }

      await new Promise((resolve) => {
        const rl = readline.createInterface({
          input: process.stdin,
          output: process.stdout
        });
        rl.question(`Send funds to ${newKeys[key.name]}? (yes or no)`, (answer) => {

          if (answer !== 'yes') {
            console.log('Aborting balance migration');
            process.exit(0);
            return;
          }

          rl.close();
          resolve();
        });
      });

      const tx = {
        to: newKeys[key.name],
        value: balance.sub(totalGasCost),
      };

      const receipt = await key.signer.sendTransaction(tx);
      await receipt.wait();

      console.log(`Migrated ${hre.ethers.utils.formatEther(balance.sub(totalGasCost))} ETH to ${newKeys[key.name]}`);
    }

  } catch (err) {
    console.log(err);
  }
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
