const { ethers } = require("hardhat");
/**
 * @dev Combination of State and Share flags.  Flags can be:
 *
 * bits[7:0] --> Genius Miner State Flags
 *       0: ERA Mining
 *       1: Exodused Miner
 *       2: Allow Reserved Data Access
 *       3: LEM Reward Claimed
 *       4: Non-Transferable Miner
 *       5: Registered User Access Granted
 *       6: Auction In Progress
 *       7: Guaranteed to Commit
 *
 * bits[15:8] --> Genius Miner Share Flags
 *       8: Reserved -- will be used for Mint NFT flag :)
 *       9: Reserved for the share amount (can be used with parameters!)
 *      10: Reserved for the share amount (can be used with parameters!)
 *      11: Beneficiary for Rewards is another account
 *      12: Co-Access Granted to another account
 *      13: Released Shares
 *      14: (Genius) Credit Mining
 *      15: Policy -- 0 = basic, 1 = advanced
 */
function getNewMinerFlags(setBits) {

  let flags = new DataView(new ArrayBuffer(2));

  setBits.forEach(bit => {
    flags.setUint16(0, flags.getUint16(0) | (1 << bit)); 
  });

  return flags.getUint16(0);

}

function packNewGeniusMiner(
  genius, 
  promiseDays, 
  flags,
  coAccess,
  beneficiary,
  legacyAmount,
  token,
  collateralAmount
) {
  return ethers.utils.solidityPack(
    ["uint64", "uint16", "uint16", "address", "address", "uint96", "address", "uint96"], 
    [genius, promiseDays, flags, coAccess, beneficiary, legacyAmount, token, collateralAmount]
  );

}

module.exports = {
  getNewMinerFlags,
  packNewGeniusMiner
};
