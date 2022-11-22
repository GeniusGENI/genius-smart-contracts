const hre = require("hardhat");
const { getDb, waitForTx } = require("./misc-utils");

export const getFirstSigner = async () => (await getEthersSigners())[0];

export const getEthersSigners = async () => {
  const ethersSigners = await Promise.all(await hre.ethers.getSigners());
  return ethersSigners;
};

export const registerContractInJsonDb = async (contractId, contractInstance) => {
  const currentNetwork = hre.network.name;
  const FORK = process.env.FORK;
  //if (FORK || (currentNetwork !== 'hardhat' && !currentNetwork.includes('coverage'))) {
  console.log(`\n\n*** ${contractId} ***\n`);
  console.log(`Network: ${currentNetwork}`);
  console.log(`contract address: ${contractInstance.address}`);
  if (contractInstance.deployTransaction != undefined) {
    console.log(`tx: ${contractInstance.deployTransaction.hash}`);
    console.log(`deployer address: ${contractInstance.deployTransaction.from}`);
    console.log(`gas price: ${contractInstance.deployTransaction.gasPrice}`);
    console.log(`gas used: ${contractInstance.deployTransaction.gasLimit}`);
  }
  console.log(`\n******`);
  console.log();
  //}

  await getDb()
    .set(`${currentNetwork}.${contractId}`, {
      address: contractInstance.address,
      deployer: contractInstance.deployTransaction != undefined ? contractInstance.deployTransaction.from : "Factory contract",
    })
    .write();
};

export const insertContractAddressInDb = async (id, address) =>
  await getDb()
    .set(`${hre.network.name}.${id}`, {
      address,
    })
    .write();

export const saveContract = async (
  instance,
  id,
  confirms = 1
) => {

  if (instance.deployTransaction != undefined) {
    await waitForTx(instance.deployTransaction, confirms);
  }
  await registerContractInJsonDb(id, instance);
  return instance;
};

export const deployContract = async (contractName, args) => {
  const contract = (await (await hre.ethers.getContractFactory(contractName))
    .connect(await getFirstSigner())
    .deploy(...args));
  await waitForTx(contract.deployTransaction);
  await registerContractInJsonDb(contractName, contract);
  return contract;
};

export const getContract = async (contractName, address) => 
    (await hre.ethers.getContractAt(contractName, address));

export const verifyContract = async (
  instance,
  args
) => {
  try {
    await hre.run("verify:verify", {
      address: instance.address,
      constructorArguments: args
    });
  } catch (e) {
    if (typeof e === "string") {
      console.log("Error String: ", e.toUpperCase());
    } else if (e instanceof Error) {
      console.log("Error.message: ", e.message);
    }
    console.log(`\n******`);
    console.log();
  }
  return instance;
};

export default {
  getFirstSigner,
  registerContractInJsonDb,
}