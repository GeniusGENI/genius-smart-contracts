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

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

// get a random key from our address: amount pairs
const randomAddress = (obj) => {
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
  }),
  it("Should not be able to claim faulty data", async () => {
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

    const {address, amount} = randomAddress(data)

    // I just changed one digit in each field.
    // Ideally we generate a new wallet and random number for this for each test run.
    const badLeaf = JSON.stringify({"0xbb93693e677724b1047f82006286ff7279859ef6":1543592853877160})

    const badProof = merkleTree.getHexProof(keccak256(badLeaf))

    expect(await genius.canClaim(address, badLeaf, badProof)).to.equal(false)
  })
  it('Should distribute correctly after the 720 day mark', async () => {
    // 100 tokens go to the caller
    // the rest go to the claimant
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

    await network.provider.send("evm_increaseTime", [62294400]);
    await network.provider.send("evm_mine");

    expect(await genius.canClaim(address, leaf, proof)).to.equal(true)

    await genius.setLaunchDay(1655962167)

    await genius.claimGenius(address, amount, leaf, proof)

    const claimantAmount = formatGenius(amount) - 100
    expect((formatGenius(await genius.balanceOf(address))).toString()).to.equal(claimantAmount.toString())  
    // here OA is the deployer which is currently connected to the contract: oa = msg.sender
    expect((formatGenius(await genius.balanceOf(oa.address))).toString()).to.equal((100).toString())  
  })
})