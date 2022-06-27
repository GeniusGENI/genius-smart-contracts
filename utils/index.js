const { MerkleTree } = require("merkletreejs");
const data = require("../data/genius-account-claims.json");
const mockData = require("../data/mock-data.json");
const keccak256 = require("keccak256");
const { ethers } = require("hardhat");

const getMerkleData = (data) => {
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
  return root;
};

console.log(`Hex Root: ${getMerkleData(mockData)}`);
