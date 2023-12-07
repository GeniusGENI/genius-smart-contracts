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



module.exports = {
  getMinerParams
};
