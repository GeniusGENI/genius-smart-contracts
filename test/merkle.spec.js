const { expect } = require("chai");
const { ethers } = require("hardhat");
const { MerkleTree } = require('merkletreejs')
const data = require ('../data/genius-account-claims.json')
const keccak256 = require('keccak256')

const deployContract = async (contract, params) => {
  let c = await ethers.getContractFactory(contract);
  if (params) c = await c.deploy(...params);
  else c = await c.deploy();
  return await c.deployed();
};

const deployContracts = async (oa, root) => {
  const genius = await deployContract("Genius", [oa, oa, root]);
  return { genius };
};

// get a random key from our address: amount pairs
var randomAddress = function (obj) {
  var keys = Object.keys(obj);
  const key = keys[ keys.length * Math.random() << 0]
  const leaf = JSON.stringify({[key]: obj[key]})
  const amount = obj[key]
  return {leaf, address: key, amount}
};

// sanity check for the data we've been given for geni
describe("GeniusAccountClaimsTests", async () => {
  it("Should verify ability to claim on chain, and then claim", async () => {
    // first, generate the tree, root, and leaves.
    let result = Object.keys(data)
    .map(key => (JSON.stringify({[key]: data[key]})));
    
    const merkleTree = new MerkleTree(
      result,
      keccak256,
      { hashLeaves: true, sortPairs: true }
    )
    const root = merkleTree.getHexRoot()
    // pass the root into the contract
    const [oa] = await ethers.getSigners();
    const { genius } = await deployContracts(oa.address, root)

    const {leaf, address, amount} = randomAddress(data)

    const proof = merkleTree.getHexProof(keccak256(leaf))

    expect(await genius.canClaim(address, leaf, proof)).to.equal(true)

    await genius.setLaunchDay(1655962167)

    await genius.claimGenius(address, amount, leaf, proof)

    expect((await genius.balanceOf(address)).toString()).to.equal(amount.toString())    
  })
})