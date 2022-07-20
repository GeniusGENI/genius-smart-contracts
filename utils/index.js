const { MerkleTree } = require("merkletreejs");
const keccak256 = require("keccak256");
const { ethers } = require("hardhat");

const genMTree = (data) => {
  result = Object.keys(data).map(
    (key) =>
      ethers.utils
        .solidityKeccak256(["address", "uint256"], [key, data[key].toString()])
        .substr(2),
    "hex"
  );

  tree = new MerkleTree(result, keccak256, { sortPairs: true });

  const root = tree.getHexRoot();
  // verify
  result.forEach((leaf, index) => {
    const proof = tree.getHexProof(leaf);
    if (!tree.verify(proof, leaf, root)) console.log(leaf);
  });

  return [root, tree];
};

function precision(a) {
  var e = 1;
  while (Math.round(a * e) / e !== a) e *= 10;
  return Math.log(e) / Math.LN10;
}

const phi = () => {
  const phis = [
    // PHI
    1.6180339887498948482045868343656381177203091798058,
    // PHI^-1 = 0.61803398874989484820458683436563811772030917980576
    0.61803398874989484820458683436563811772030917980576,
    // PHI^-2 = 0.38196601125010515179541316563436188227969082019424
    0.38196601125010515179541316563436188227969082019424,
    // PHI^-3 = 0.23606797749978969640917366873127623544061835961153
    0.23606797749978969640917366873127623544061835961153,
    // PHI^-3.5 = 0.18558516575586807029616916594610619486184991016702
    0.18558516575586807029616916594610619486184991016702,
    // PHI^-4 = 0.14589803375031545538623949690308564683907246058271
    0.14589803375031545538623949690308564683907246058271,
    // PHI^-5 = 0.090169943749474241022934171828190588601545899028814
    0.090169943749474241022934171828190588601545899028814,
    // PHI^2 = 2.6180339887498948482045868343656381177203091798058
    2.6180339887498948482045868343656381177203091798058,
    // (PHI^-2)^(PHI^2) = 0.080487142517897946254532029503920678775067116764515
    0.080487142517897946254532029503920678775067116764515,
    // PHI^PHI = 2.1784575679375991473725457028712458518070433016933
    2.1784575679375991473725457028712458518070433016933,
    // PHI*(10^-1) = 0.16180339887498948482045868343656381177203091798058
    0.16180339887498948482045868343656381177203091798058,
    // PHI*(10^8) = 161803398.87498948482045868343656381177203091798058
    161803398.87498948482045868343656381177203091798058,
    // 11525 / 99999 / 1000 = 0.00011525115251152511525115251152511525115251152511525
    0.00011525115251152511525115251152511525115251152511525,
  ];

  let data = [];
  phis.forEach((el) => {
    data.push(ethers.utils.parseUnits(el.toString(), 21));
  });

  data.push(ethers.utils.parseUnits((1).toString(), 21));

  return data;
};

const format = (amount, dec) => {
  return Number(Number(ethers.utils.formatUnits(amount, dec)).toFixed(6));
};

const parse = (amount, dec) => {
  return ethers.utils.parseUnits(amount, dec);
};

// get a random key from our address: amount pairs
const randomAddress = (obj) => {
  var keys = Object.keys(obj);
  const r = (keys.length * Math.random()) << 0;
  const key = keys[(keys.length * Math.random()) << 0];
  const amount = obj[key].toString();
  const leaf = Buffer.from(
    ethers.utils
      .solidityKeccak256(["address", "uint256"], [key, amount])
      .substr(2),
    "hex"
  );
  return { leaf, address: String(key), amount };
};

module.exports = {
  format,
  parse,
  randomAddress,
  genMTree,
};
