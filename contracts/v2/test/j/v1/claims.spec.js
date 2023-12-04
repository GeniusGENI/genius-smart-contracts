const { expect } = require("chai");
const { ethers } = require("hardhat");
const { MerkleTree } = require("merkletreejs");
const data = require("../../../data/genius-account-claims.json");
const mockData = require("../../../data/mock-data.json");
const keccak256 = require("keccak256");

const { format, parse, randomAddress, genMTree } = require("../../../utils");

describe("Claims tests", async () => {
  let genius;
  let tree;
  let root;
  let mockRoot;
  let mockTree;

  beforeEach(async function () {
    [deployer, ...addrs] = await ethers.getSigners();
    [root, tree] = genMTree(data);
    [mockRoot, mockTree] = genMTree(mockData);

    genius = await ethers.getContractFactory("Genius");

    genius = await genius.deploy(
      deployer.address,
      deployer.address,
      deployer.address
    );
  }),
    it("Tests all accounts for ability to claim", async () => {
      for await (const key of Object.keys(data)) {
        let amount = data[key].toString();

        const leaf = Buffer.from(
          ethers.utils
            .solidityKeccak256(["address", "uint256"], [key, amount])
            .substr(2),
          "hex"
        );
        const proof = tree.getHexProof(leaf);

        expect(await genius.canClaim(key, amount, proof)).to.equal(true);

        await genius.claimGenius(key, amount, proof);

        expect((await genius.balanceOf(key)).toString()).to.equal(
          amount.toString()
        );
      }
    }),
    it("Should verify ability to claim on chain, and then claim", async () => {
      const { leaf, address, amount } = randomAddress(data);
      const proof = tree.getHexProof(leaf);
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
  it("Should distribute 100 GENI to sender after the 180 day mark, and the rest to the claimant", async () => {
    // 100 tokens go to the caller
    // the rest go to the claimant
    // first, generate the tree, root, and leaves.

    const { leaf, address, amount } = randomAddress(data);

    const proof = tree.getHexProof(leaf);

    await network.provider.send("evm_increaseTime", [62294400]);
    await network.provider.send("evm_mine");

    expect(await genius.canClaim(address, amount, proof)).to.equal(true);

    await genius.claimGenius(address, amount, proof);

    const claimantAmount = format(amount, 9) - 100;
    expect(format(await genius.balanceOf(address), 9)).to.equal(claimantAmount);
    // here deployer is the deployer which is currently connected to the contract: deployer = msg.sender
    expect(format(await genius.balanceOf(deployer.address), 9)).to.equal(100.0);
  });
  it("Should distribute all GENI to claimant before the 180 day mark, as the claimant calls the function", async () => {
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

    // add temp setRoot function
    await genius.switchRoot();

    expect(await genius.canClaim(address, amount, proof)).to.equal(true);

    await genius.claimGenius(address, amount, proof);

    expect((await genius.balanceOf(address)).toString()).to.equal(
      amount.toString()
    );
  });
});
