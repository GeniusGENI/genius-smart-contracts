const { expect } = require("chai");
const { ethers } = require("hardhat");
const { MerkleTree } = require("merkletreejs");
const data = require("../../data/genius-account-claims.json");
const mockData = require("../../data/mock-data.json");
const keccak256 = require("keccak256");

const { format, parse, randomAddress, genMTree } = require("../../utils");

describe("Bit-Packed Event Tests", async () => {
  let genius;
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
  it("Claim: pack & unpack, compare", async () => {
    const addr = "0xd5439F21fd46f2eA74563443626f0246E268983f";
    const amount = 100;

    const c = await genius.packClaim(addr, amount);
    console.log("Packed=%s", c);
    const [rAddr, rAmount] = await genius.revertClaim(c);
    console.log("Unpacked: address=%s, amount=%s", rAddr,rAmount);
    expect(rAddr).to.equal(addr);
    expect(rAmount).to.equal(amount);
    
  })
  it("ClaimPost720: pack & unpack, compare", async () => {
    const addr1 = "0xd5439F21fd46f2eA74563443626f0246E268983f";
    const addr2 = "0xc069A80c69f6C1A991498cA74c3c9072c4659e8b";
    const amount = 1000;

    const [pv1, pv2] = await genius.packClaimPost720(addr1, addr2, amount);
    console.log("Packed: [%s, %s]", pv1, pv2);
    const [rAddr1, rAddr2, rAmount] = await genius.revertClaimPost720(pv1, pv2);
    console.log("Unpacked: [%s, %s, %s]", rAddr1,rAddr2, rAmount);
    expect(rAddr1).to.equal(addr1);
    expect(rAddr2).to.equal(addr2);
    expect(rAmount).to.equal(amount);
    
  })
});
