const { expect } = require("chai");
const { ethers } = require("hardhat");
const { MerkleTree } = require("merkletreejs");
const data = require("../data/genius-account-claims.json");
const mockData = require("../data/mock-data.json");
const keccak256 = require("keccak256");

const deployContract = async (contract, params) => {
  let c = await ethers.getContractFactory(contract);
  if (params) c = await c.deploy(...params);
  else c = await c.deploy();
  return await c.deployed();
};

const deployContracts = async (deployer) => {
  const genius = await deployContract("Genius", [deployer, deployer, deployer]);
  const geniusMock = await deployContract("GeniusMock", [
    deployer,
    deployer,
    deployer,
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
describe("GeniusAccountClaimsTests", async () => {
  let result;
  let mockResult;
  let tree;
  let mockTree;
  let deployer;
  let genius;
  let geniusMock;

  beforeEach(async function () {
    [deployer] = await ethers.getSigners();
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

    ({ genius, geniusMock } = await deployContracts(deployer.address));
  });

  // it("Testing genius days", async () => {
  //   // let days = await genius._summarizeGeniusDay();
  //   // console.log("days: ", days);
  //
  //   let currentGeniusDay = await genius.currentDay();
  //   console.log("currentGeniusDay: ", currentGeniusDay)
  // })
  it("Test div phi", async () => {
    let phi = await genius.returnPhi();
    console.log("phi :", phi);
  });


});
