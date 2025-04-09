const { expect } = require("chai");
const { ethers } = require("hardhat");
const {deployAllContracts} = require('../utils/deployment');

describe("Template",  () => {

  let contracts = {};
  let snapshotId;

  before(async () => {
    contracts = await deployAllContracts({verbose: true});
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  afterEach(async () => {
    await ethers.provider.send('evm_revert', [snapshotId]);
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  it("should do stuff", async () => {
    expect(true);
  });

});
