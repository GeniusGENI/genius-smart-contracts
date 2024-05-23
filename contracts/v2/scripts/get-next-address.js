const hre = require("hardhat");

const main = async () => {

  const [
    GENIUS_CONTRACT_AUCTIONS,
    GENIUS_CONTRACT_CALENDAR,
    GENIUS_CONTRACT_COLLATERAL_AUCTIONS,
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

  const network = await hre.network.name;
  console.log('network:', network);

  const contracts = {
    GENIUS_CONTRACT_AUCTIONS: GENIUS_CONTRACT_AUCTIONS,
    GENIUS_CONTRACT_CALENDAR: GENIUS_CONTRACT_CALENDAR,
    GENIUS_CONTRACT_GIFT_TOKEN: GENIUS_CONTRACT_GIFT_TOKEN,
    GENIUS_CONTRACT_VAULT: GENIUS_CONTRACT_VAULT,
    GENIUS_CONTRACT_COLLATERAL_AUCTIONS: GENIUS_CONTRACT_COLLATERAL_AUCTIONS,
    GENIUS_CONTRACT_MINERS: GENIUS_CONTRACT_MINERS,
    GENIUS_CONTRACT_NFT_CONTROLLER: GENIUS_CONTRACT_NFT_CONTROLLER,
    GENIUS_CONTRACT_NFT_EDITION: GENIUS_CONTRACT_NFT_EDITION,
    GENIUS_CONTRACT_NFT_ROYALTIES: GENIUS_CONTRACT_NFT_ROYALTIES,
    GENIUS_CONTRACT_PREMIUM: GENIUS_CONTRACT_PREMIUM,
    GENIUS_CONTRACT_REWARDS: GENIUS_CONTRACT_REWARDS,
    GENIUS_CONTRACT_TOKEN: GENIUS_CONTRACT_TOKEN
  }

  for (const key of Object.keys(contracts)) {

    const contract = contracts[key];
    const nonce = await contract.getTransactionCount();
    const newAddress = hre.ethers.utils.getContractAddress({from: contract.address, nonce});
    console.log(`${key} address: ${newAddress}`);
  }

}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
