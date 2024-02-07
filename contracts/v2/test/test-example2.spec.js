const hre = require('hardhat');
const {beginCollateral} = require('../utils');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { deploy } = require("../utils/deployment")

describe('example', async () => {
  beforeEach(async () => {
      console.log("deploying contracts...")
      const myContracts = await deploy(true);
      console.log("DEPLOYED")
  });


  describe('Descriptive Name For Test Grouping', async () => {
    it('Unimplemented Test', async () => {
        await expect(1, "test not implemented").to.equal(0);
    });

    it('Implimented Test', async () => {
        await expect(1+1, "sum of one and one should equal two").to.equal(2);
    });
  });



})
