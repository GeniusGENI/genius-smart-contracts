const { expect } = require("chai");
const { ethers } = require("hardhat");
const {deployAllContracts} = require('../../utils/deployment');
const {waitForTx} = require('../../../v1/scripts/helpers/misc-utils');

describe("Genft",  () => {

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

  it("should mint and burn", async () => {
    const {Editions, GenftV2, MinersV2} = contracts;
    const [alice] = await ethers.getSigners();
    const tx = await Editions.contract.connect(alice).freeMint(alice.address, 1, 1);
    await waitForTx(tx);
    expect(await Editions.contract.balanceOf(alice.address, 1)).to.equal(1);
    const burnTx = await GenftV2.contract.burnGenft(alice.address, 1);
    await waitForTx(burnTx);
    expect(await Editions.contract.balanceOf(alice.address, 1)).to.equal(0);

  });

});
