const { getFirstSigner, saveContract, deployContract, getContract} = require('../helpers/contracts-helpers');
const {eContractid} = require('../helpers/type');

function dateToTimeStamp(myDate = null) {
  if (myDate == null)
    return Math.floor(Date.now() / 1000);
  // i.e. myDate = "02/26/2012 06:45:12";
  const [dateComponents, timeComponents] = myDate.split(' ');
  console.log(dateComponents); // "02/26/2012"
  console.log(timeComponents); // "06:45:12"
  
  const [month, day, year] = dateComponents.split('/');
  const [hours, minutes, seconds] = timeComponents.split(':');
  
  const date = new Date(+year, month - 1, +day, +hours, +minutes, +seconds);
  return Math.floor(date.getTime() / 1000);
}

async function main() {
  const [geniusPrivKey, calendarPrivKey, auctionPrivKey, stabilityPrivKey,
    minersPrivKey, penaltyPrivKey, hexodusPrivateKey, genftPrivateKey, editionPrivKey] = await hre.ethers.getSigners();
  const Genius = await getContract(eContractid.Genius);
  const Genft = await getContract(eContractid.Genft);
  const StabilityPool = await getContract(eContractid.StabilityPool);
  const baseURI = "ipfs://QmWC8LdFkE5dJQDjfu92EXKNt1Fy5k4dT9pXtTAdokVMC3";

  // const launchTime = dateToTimeStamp("12/08/2022 00:00:00");
  const Edition = await deployContract(
    "Edition001",
    [
      Genius.address,
      Genft.address,
      StabilityPool.address,
      baseURI
    ],
    editionPrivKey
  );
  // const signer = await hre.ethers.getSigner(await Genius.oaGrantor());
  // await Genft.connect(signer).newEdition(Edition.address);
}

// We recommend this pattern to be able to use async/await everywhere
// and properly handle errors.
main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });
