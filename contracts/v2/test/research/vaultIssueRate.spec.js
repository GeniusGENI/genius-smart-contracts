
const { expect, assert } = require("chai");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");

describe("Vault Issue Rate Research", function () {
  let contracts = {};
  let dai;
  let vaultV2;
  const PHI_PRECISION = 10n ** 27n;
  const PHI_DECAY_DAY = [
    10000000000000000000n,
    9442719099991587856n,
    8916494400134594298n,
    8419595197711896931n,
    7950387238763157861n,
    7507327343179825131n,
    7088958329333323678n,
    6693904221544023242n,
    6320865724628806968n,
    5968615950643460394n,
    5635996383765545189n,
    5321913070046643267n,
    5025333019502430757n,
    4745280808707400158n,
    4480835372720489580n,
    4231126975790569249n,
    3995334350878725300n,
    3772681998589503185n,
    3562437636627553844n,
    3363909791391189453n
  ];
  const PHI_DECAY_SCALE_UP = 10n ** 8n;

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
  
      const decayFactor = PHI_DECAY_DAY[1] * PHI_DECAY_SCALE_UP;
      const expectedRate = (initialRate * decayFactor) / BigInt(PHI_PRECISION);
  
      expect(actualRate).to.equal(expectedRate);
    });
  });

  describe("issueRate should decrease by PHI_NPOW_6 per 15 hours of no collateral miner activity", function () {
    it("Should decrease by PHI_NPOW_6 (~5.57%) every 15 hours adjusting for tolerance", async () => {
      const HOURS_PER_INTERVAL = 15;
      let initialRate = BigInt(await vaultV2.issueRate(dai.address));
    
      for (let i = 1; i <= 4; i++) {
        await hre.ethers.provider.send("evm_increaseTime", [HOURS_PER_INTERVAL * 60 * 60]);
        await hre.ethers.provider.send("evm_mine", []);
    
        const actualRate = BigInt(await vaultV2.issueRate(dai.address));
        
        const decayFactor = PHI_DECAY_DAY[1] * PHI_DECAY_SCALE_UP;
        const expectedRate = (initialRate * decayFactor) / BigInt(PHI_PRECISION);
    
        console.log(`Iteration ${i}:`);
        console.log(`  Expected: ${expectedRate}`);
        console.log(`  Actual:   ${actualRate}`);
    
        const difference = actualRate > expectedRate 
          ? actualRate - expectedRate 
          : expectedRate - actualRate;
        
        console.log(`  Difference: ${difference}\n`);
    
        // Allow 1 tolerance
        expect(difference <= 1n).to.be.true;
    
        initialRate = actualRate;
      }
    });
  });

  describe("issueRate after 10 days (16 periods)", function () {
    it("Should decrease to ~40% of the original rate", async function () {
      const initialRate = BigInt(await vaultV2.issueRate(dai.address));
      
      const periods = 16;
      
      await addDays(10);
  
      const actualRate = BigInt(await vaultV2.issueRate(dai.address));
  
      const decayFactor = PHI_DECAY_DAY[periods] * PHI_DECAY_SCALE_UP;
      const expectedRate = (initialRate * decayFactor) / BigInt(PHI_PRECISION);
  
      // Log results
      console.log(`Initial Rate:  ${initialRate}`);
      console.log(`Expected Rate: ${expectedRate} (≈${(Number(expectedRate) / Number(initialRate) * 100).toFixed(1)}%)`);
      console.log(`Actual Rate:   ${actualRate} (≈${(Number(actualRate) / Number(initialRate) * 100).toFixed(1)}%)`);
  
      // Allow ±1 unit tolerance for integer truncation
      const difference = actualRate > expectedRate 
        ? actualRate - expectedRate 
        : expectedRate - actualRate;
      expect(difference <= 1n).to.be.true;
    });
  });
});
