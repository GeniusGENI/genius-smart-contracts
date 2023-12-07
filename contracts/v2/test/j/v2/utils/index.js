const { ethers } = require("ethers");

const getMinerParams = ({
  token,
  amount = ethers.BigNumber.from(10), 
  beneficiary = ethers.constants.AddressZero,
  flags = ethers.BigNumber.from(0),
  promiseDays = 365,
  coAccess = ethers.constants.AddressZero  
} = {}) => ({
  token,
  amount, 
  beneficiary,
  flags,
  promiseDays,
  unused1: ethers.BigNumber.from(0),
  coAccess,
  unused2: ethers.BigNumber.from(0)
});

function getShareBit(share, bitNumber) {

  const bn = ethers.BigNumber.from(share); // Handle ethers BigNumber
  const value = BigInt(bn.toString()); // Explicitly convert 

  if (bitNumber < 82 || bitNumber > 87) {
    throw new Error("Invalid bit");
  }

  const mask = 1n << BigInt(bitNumber);  
  const bitSet = (value & mask) !== 0n;
  return bitSet;
}

module.exports = {
  getMinerParams,
  getShareBit
};
