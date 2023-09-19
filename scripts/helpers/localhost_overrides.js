const fs = require('fs');
const utils = require("../../utils/index");
const claimList = require("../../data/genius-account-claims.json");

const replaceAccountClaimsWithHardhatAccounts = async () => {
  const claimsJson = fs.readFileSync("./data/genius-account-claims.json", "utf-8");
  claimsJson.replace("0xb72070f64aa23bce06231a47973a24bfa96b39ec", "0xdf3e18d64bc6a983f673ab319ccae4f1a57c7097");
  claimsJson.replace("0xc6f6d39abba940bb1d86cb3d448aa470670c0975", "0xf39fd6e51aad88f6f4ce6ab8827279cfffb92266");
  fs.writeFileSync("./data/genius-account-claims.json",claimsJson);
}

const generateNewMerkleRoot = async () => {
  const {writeFileSync} = require('fs');
  const [root] = utils.genMTree(claimList);
  const configJSON = fs.readFileSync("./config.json", "utf-8");
  const config = JSON.parse(configJSON);
  const rootToReplace = config.dataMerkleRoot;
  fs.writeFileSync("./config.json", configJSON.replace(rootToReplace, root));
  const utilitiesSol = fs.readFileSync("./contracts/Utilities.sol", "utf-8");
  writeFileSync("./contracts/Utilities.sol", utilitiesSol.replace(rootToReplace, root));
  console.log('merkle root set');
}

const overrideLocal = async () => {
  await replaceAccountClaimsWithHardhatAccounts();
  await generateNewMerkleRoot();
}

module.exports = {
  overrideLocal
}
