const { expect } = require("chai");
const { ethers } = require("hardhat");
const { MinerFlags } = require("../../utils/structures")
const {deployAllContracts} = require('../../utils/deployment');

describe("Settlement",  () => {

  let snapshotId;

  before(async () => {
    const { contracts, Dai } = await deployAllContracts({verbose: true});

    minersV2 = contracts.MinersV2.contract;
    geniusV2 = contracts.GeniusV2.contract;
    collateralAuctions = contracts.CollateralAuctions.contract;
    vaultV2 = contracts.VaultV2.contract;

    for (let i = 0; i < 100; i ++) {
        await Dai.requestTokens();
    }

    await Dai.approve(vaultV2.address, ethers.utils.parseEther("10000"));

    let policyFlag = 1 << 15;    

    let minerParams = {
        token: Dai.address,
        amount: ethers.utils.parseEther("100"),
        beneficiary: ethers.constants.AddressZero,
        flags: policyFlag,
        promiseDays: 100,
        unused1: 0,
        coAccess: ethers.constants.AddressZero
    };


    console.log("policyFlag: ", policyFlag);

    let comments = ethers.utils.formatBytes32String("hello");

    await vaultV2.issueGeniusCredit(minerParams, comments);
    
    //this should be the last line to save blockchain state after set up
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  afterEach(async () => {
    await ethers.provider.send('evm_revert', [snapshotId]);
  });

  it("should do stuff", async () => {
    expect(true);
  });

});
