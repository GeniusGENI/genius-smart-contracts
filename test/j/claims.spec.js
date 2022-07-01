const { expect } = require("chai");
const { ethers } = require("hardhat");
const { MerkleTree } = require("merkletreejs");
const data = require("../../data/genius-account-claims.json");
const mockData = require("../../data/mock-data.json");
const keccak256 = require("keccak256");

const deployContract = async (contract, params) => {
  let c = await ethers.getContractFactory(contract);
  if (params) c = await c.deploy(...params);
  else c = await c.deploy();
  return await c.deployed();
};

const deployContracts = async (deployer, alice) => {
  const genius = await deployContract("Genius", [deployer, deployer, deployer]);
  const latestBlock = await hre.ethers.provider.getBlock("latest");
  const geniusMock = await deployContract("GeniusMock", [
    deployer,
    deployer,
    deployer,
    alice,
    latestBlock.timestamp,
  ]);

  return { genius, geniusMock };
};

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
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

// sanity check for the data we've been given for geni
describe("Claims tests", async () => {
  let result;
  let mockResult;
  let tree;
  let mockTree;
  let deployer;
  let genius;
  let geniusMock;

  beforeEach(async function () {
    [deployer, alice] = await ethers.getSigners();
    // deploy token contract

    result = Object.keys(data).map(
      (key) =>
        ethers.utils
          .solidityKeccak256(
            ["address", "uint256"],
            [key, data[key].toString()]
          )
          .substr(2),
      "hex"
    );

    mockResult = Object.keys(mockData).map(
      (key) =>
        ethers.utils
          .solidityKeccak256(
            ["address", "uint256"],
            [key, mockData[key].toString()]
          )
          .substr(2),
      "hex"
    );

    tree = new MerkleTree(result, keccak256, { sortPairs: true });

    mockTree = new MerkleTree(mockResult, keccak256, { sortPairs: true });

    ({ genius, geniusMock } = await deployContracts(
      deployer.address,
      alice.address
    ));
  });

  it("Should verify ability to claim on chain, and then claim", async () => {
    const { leaf, address, amount } = randomAddress(data);
    const proof = tree.getHexProof(leaf);
    console.log(address);
    expect(await genius.canClaim(address, amount, proof)).to.equal(true);

    await genius.claimGenius(address, amount, proof);

    expect((await genius.balanceOf(address)).toString()).to.equal(
      amount.toString()
    );
  }),
    it("Cannot claim twice", async () => {
      const { leaf, address, amount } = randomAddress(data);
      const proof = tree.getHexProof(leaf);

      expect(await genius.canClaim(address, amount, proof)).to.equal(true);

      await genius.claimGenius(address, amount, proof);

      expect((await genius.balanceOf(address)).toString()).to.equal(
        amount.toString()
      );

      expect(await genius.canClaim(address, amount, proof)).to.equal(false);
    }),
    it("Should not be able to claim faulty data", async () => {
      const { address, amount } = randomAddress(data);

      // I just changed one digit in each field.
      // Ideally we generate a new wallet and random number for this for each test run.
      const badLeaf = JSON.stringify({
        "0xbb93693e677724b1047f82006286ff7279859ef6": 1543592853877160,
      });

      const badProof = tree.getHexProof(keccak256(badLeaf));

      expect(await genius.canClaim(address, amount, badProof)).to.equal(false);
    });
  it("Should distribute 100 GENI to sender after the 720 day mark, and the rest to the claimant", async () => {
    // 100 tokens go to the caller
    // the rest go to the claimant
    // first, generate the tree, root, and leaves.

    const { leaf, address, amount } = randomAddress(mockData);

    const proof = mockTree.getHexProof(leaf);

    await network.provider.send("evm_increaseTime", [62294400]);
    await network.provider.send("evm_mine");

    expect(await geniusMock.canClaim(address, amount, proof)).to.equal(true);

    await geniusMock.claimGenius(address, amount, proof);

    const claimantAmount = formatGenius(amount) - 100;
    expect(
      formatGenius(await geniusMock.balanceOf(address)).toString()
    ).to.equal(claimantAmount.toString());
    // here deployer is the deployer which is currently connected to the contract: deployer = msg.sender
    expect(
      formatGenius(await geniusMock.balanceOf(deployer.address)).toString()
    ).to.equal((100).toString());
  }),
    it("Should distribute all GENI to claimant after the 720 day mark, as the claimant calls the function", async () => {
      // we will need to mock the data with a hardhat node keypair here,
      // as we can't use the public keys in the claims data to generate a signer.
      // const {leaf, address, amount} = randomAddress(data)
      const address = Object.keys(mockData)[Object.keys(mockData).length - 1];
      const amount = mockData[address].toString();
      const leaf = Buffer.from(
        ethers.utils
          .solidityKeccak256(["address", "uint256"], [address, amount])
          .substr(2),
        "hex"
      );
      const proof = mockTree.getHexProof(leaf);

      await network.provider.send("evm_increaseTime", [62294400]);
      await network.provider.send("evm_mine");

      expect(await geniusMock.canClaim(address, amount, proof)).to.equal(true);

      await geniusMock.claimGenius(address, amount, proof);

      expect((await geniusMock.balanceOf(address)).toString()).to.equal(
        amount.toString()
      );
    });
});
