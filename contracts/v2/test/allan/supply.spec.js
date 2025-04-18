const { expect } = require("chai");
const { ethers } = require("hardhat");
const { beginCollateral } = require("../../utils");
const { waitForTx } = require('../../../v1/scripts/helpers/misc-utils');

describe("Local Deployment", function () {

  let snapshotId;
  let supplyAccountingTest;
  before(async function () {

    let SupplyAccountingTest = await hre.ethers.getContractFactory("SupplyAccountingTest");
    supplyAccountingTest = await SupplyAccountingTest.deploy();
    await supplyAccountingTest.deployed();

    // Get signers
    signers = await ethers.getSigners();

    // Take a snapshot after deployment
    snapshotId = await ethers.provider.send("evm_snapshot");

  });

  beforeEach(async function () {
    // Revert to the snapshot taken after deployment
    await ethers.provider.send("evm_revert", [snapshotId]);
  });

  it("fill supply accounting data", async function () {

    let supplyAccountingData = {
        normal: 100000000000000,
        mining: 100000000000000,
        exiled: 100000000000000,
    }

    await supplyAccountingTest.saveSupply(supplyAccountingData);

  });

  it("gas estimates for supply()", async function () {

    let supplyAccountingData = {
        normal: 100000000000000,
        mining: 100000000000000,
        exiled: 100000000000000,
    }

    await supplyAccountingTest.saveSupply(supplyAccountingData);

    const gasEstimate = await supplyAccountingTest.estimateGas.supply();

    console.log("Estimated Gas for supply():", gasEstimate.toString());
  });

  it("gas estimates for supplyReturnTuple()", async function () {

    let supplyAccountingData = {
        normal: 100000000000000,
        mining: 100000000000000,
        exiled: 100000000000000,
    }

    await supplyAccountingTest.saveSupply(supplyAccountingData);

    const gasEstimate = await supplyAccountingTest.estimateGas.supplyReturnTuple();

    console.log("Estimated Gas for supplyReturnTuple():", gasEstimate.toString());
  });

  it("gas estimate for saveSupply()", async function () {
    let supplyAccountingData = {
      normal: 100000000000000,
      mining: 100000000000000,
      exiled: 100000000000000,
  }

  const gasEstimate = await supplyAccountingTest.estimateGas.saveSupply(supplyAccountingData);

  console.log("Estimated Gas for saveSupply():", gasEstimate.toString());
  });

  it("gas estimates for saveSupplyTuple()", async function () {

    

    let normal = 100000000000000;
    let mining = 100000000000000;
    let exiled = 100000000000000;

    const gasEstimate = await supplyAccountingTest.estimateGas.saveSupplyTuple(normal, mining, exiled);

    console.log("Estimated Gas for saveSupplyTuple():", gasEstimate.toString());
  });



});
