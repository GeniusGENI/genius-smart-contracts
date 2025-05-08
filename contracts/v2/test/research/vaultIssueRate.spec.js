
const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");
const { PHI_PRECISION, PHI_NPOW_6 } = require("../../utils/constants");

describe("Vault Issue Rate Research", function () {
  let contracts = {};
  let dai;
  let vaultV2;
  let PHI_PRECISION = 10n ** 27n;
  let PHI_NPOW_6 = 55728090000841214363305325n;

  before(async () => {
    const deployments = await deployAllContracts({ verbose: true });
    contracts = deployments.contracts;
    dai = deployments.Dai;
    vaultV2 = contracts.VaultV2.contract;
  });

  describe("The initial issueRate must be the same as set in the deployments `1400000000000000`", function () {
    it("Should return the initial issueRate as '1400000000000000'", async () => {
      const daiIssueRate = await vaultV2.issueRate(dai.address);
      assert.equal(BigInt(daiIssueRate), BigInt(1400000000000000));
    });
  });

  describe("The issueRate decreases by PHI_NPOW_6 after first 15 hours", function () {
    it("Should return the new rate as 'old rate x (1 - (PHI_NPOW_6 / PHI_PRECISION))", async () => {
      const daiIssueRateBefore = await vaultV2.issueRate(dai.address);
      const initialRate = BigInt(daiIssueRateBefore);

      await hre.ethers.provider.send('evm_increaseTime', [15 * 60 * 60]);
      await hre.ethers.provider.send('evm_mine', []);

      const daiIssueRateAfter = await vaultV2.issueRate(dai.address);
      const actualRate = BigInt(daiIssueRateAfter);
  
      const expectedRate = (initialRate * (PHI_PRECISION - PHI_NPOW_6)) / PHI_PRECISION; // approx. 5.57% decrement
  
      expect(actualRate).to.equal(expectedRate);
    });
  });

  describe("issueRate should decrease by PHI_NPOW_6 per 15 hours of no collateral miner activity", function () {
    it("Should decrease by PHI_NPOW_6 (~5.57%) every 15 hours", async () => {
      const HOURS_PER_INTERVAL = 15;
      let currentRate = BigInt(await vaultV2.issueRate(dai.address));

      for (let interval = 1; interval <= 3; interval++) {
        // Fast-forward 15 hours
        await hre.ethers.provider.send('evm_increaseTime', [HOURS_PER_INTERVAL * 60 * 60]);
        await hre.ethers.provider.send('evm_mine', []);
  
        // Get new rate
        const newRate = BigInt(await vaultV2.issueRate(dai.address));
  
        const expectedRate = (currentRate * (PHI_PRECISION - PHI_NPOW_6)) / PHI_PRECISION;
  
        // Verify:
        // 1. New rate is ~5.57% less than previous rate
        // 2. Allow tolerance for rounding errors (e.g., 1 wei)
        expect(newRate).to.satisfy(
          (actual) => actual === expectedRate || actual === expectedRate - 1n,
          `Rate after interval ${interval} did not match expected decay`
        );    
  
        // Update current rate for next interval
        currentRate = newRate;
      }
    });
  });
});
