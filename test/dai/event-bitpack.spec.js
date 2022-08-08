const { expect } = require("chai");
const { ethers } = require("hardhat");
const { MerkleTree } = require("merkletreejs");
const data = require("../../data/genius-account-claims.json");
const mockData = require("../../data/mock-data.json");
const keccak256 = require("keccak256");

const { format, parse, randomAddress, genMTree } = require("../../utils");

describe("Bit-Packed Event Tests", async () => {
  let genius;
  const addr = "0xd5439F21fd46f2eA74563443626f0246E268983f";
  const amount = 100;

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
  it("Claim", async () => {
    const c = await genius.packClaimEvent(addr, amount);
    console.log("Packed=%s", c);
    const [rAddr, rAmount] = await genius.revertClaimEvent(c);
    console.log("Unpacked: address=%s, amount=%s", rAddr,rAmount);
    expect(rAddr).to.equal(addr);
    expect(rAmount).to.equal(amount);
    
  })
});
