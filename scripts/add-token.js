require('@nomiclabs/hardhat-ethers');
const {ethers} = require('hardhat');
const ERC20ABI = require('../data/erc20-abi.json');
const hre = require('hardhat');
// dai
const tokenWhaleAddress = '0x075e72a5eDf65F0A5f44699c7654C1a76941Ddc8';
const tokenContractAddress = '0x6B175474E89094C44Da98b954EedeAC495271d0F';
const accountToFund = '0xdF3e18d64BC6A983f673Ab319CCaE4f1a57C7097';

async function main() {
  const provider = new ethers.providers.getDefaultProvider('http://127.0.0.1:8545/');
  await hre.network.provider.request({
    method: "hardhat_impersonateAccount",
    params: [tokenWhaleAddress],
  });
  const signer = await ethers.getImpersonatedSigner(tokenWhaleAddress);
  const contract = new ethers.Contract(tokenContractAddress, ERC20ABI, provider);
  const balance = await contract.balanceOf(tokenWhaleAddress);
  await contract.connect(signer).transfer(accountToFund, balance);
  const fundingAccountBalance = await contract.balanceOf(accountToFund);
  const tokenName = await contract.name();
  console.log(`${accountToFund} balance ${ethers.utils.formatUnits(fundingAccountBalance, 18)} ${tokenName}`);
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
