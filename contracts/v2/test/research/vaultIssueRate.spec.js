
const { expect, assert } = require("chai");
const { deployAllContracts } = require("../../utils/deployment");
const { addDays } = require("../../../v1/scripts/helpers/misc-utils");
const { ethers } = require("hardhat");

describe("Vault Issue Rate Research", function () {
  let contracts = {};
  let vaultV2, dai, minerOwner, snapshotId;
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
  const PHI_NPOW_6 = ethers.BigNumber.from("55728090000841214363305325");
  const PREMIUM_PRECISION = ethers.BigNumber.from("1000000");
  const MINER_MAX_GENIUS = ethers.BigNumber.from("4444000000000000000");
  const GENIUS_PRECISION = ethers.BigNumber.from("1000000000");

  function calculateWeight(perc) {
    const x1 = BigInt(Math.floor(Number(perc) / 5)) * 5n;
    const x2 = x1 + 5n;
    let y1, y2;

    switch (Number(x1)) {
        case 0:  y1 = 158n;    y2 = 911n;    break;
        case 5:  y1 = 911n;    y2 = 5220n;   break;
        case 10: y1 = 5220n;   y2 = 29312n;  break;
        case 15: y1 = 29312n;  y2 = 148047n; break;
        case 20: y1 = 148047n; y2 = 500000n; break;
        case 25: y1 = 500000n; y2 = 851952n; break;
        case 30: y1 = 851952n; y2 = 970687n; break;
        case 35: y1 = 970687n; y2 = 994779n; break;
        case 40: y1 = 994779n; y2 = 999088n; break;
        case 45: y1 = 999088n; y2 = 1000000n;break;
        case 50: y1 = 1000000n;y2 = 1358357n;break;
        case 55: y1 = 1358357n;y2 = 1635148n;break;
        case 60: y1 = 1635148n;y2 = 1809301n;break;
        case 65: y1 = 1809301n;y2 = 1905148n;break;
        case 70: y1 = 1905148n;y2 = 1954045n;break;
        case 75: y1 = 1954045n;y2 = 1978026n;break;
        case 80: y1 = 1978026n;y2 = 1989559n;break;
        case 85: y1 = 1989559n;y2 = 1995054n;break;
        case 90: y1 = 1995054n;y2 = 1997660n;break;
        default: y1 = 1997660n;y2 = 1998894n;
    }

    const weight = y1 + ((y2 - y1) * (perc - x1)) / (x2 - x1);
    return weight;
  }

  before(async () => {
    const deployments = await deployAllContracts({ verbose: true });
    contracts = deployments.contracts;
    dai = deployments.Dai;
    vaultV2 = contracts.VaultV2.contract;
    [minerOwner] = await ethers.getSigners();
  });

  beforeEach(async () => {
    snapshotId = await ethers.provider.send("evm_snapshot");
  });

  afterEach(async () => {
    await ethers.provider.send("evm_revert", [snapshotId]);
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
    
        // Allow +-1 tolerance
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
  
      console.log(`Initial Rate:  ${initialRate}`);
      console.log(`Expected Rate: ${expectedRate} (≈${(Number(expectedRate) / Number(initialRate) * 100).toFixed(1)}%)`);
      console.log(`Actual Rate:   ${actualRate} (≈${(Number(actualRate) / Number(initialRate) * 100).toFixed(1)}%)`);
  
      const difference = actualRate > expectedRate 
        ? actualRate - expectedRate 
        : expectedRate - actualRate;
      expect(difference <= 1n).to.be.true;
    });
  });

  describe("Increase in issueRate after creating a Collateral Miner", function () {
    let initialRate;
    let minerKey;
    const daiAmount = ethers.BigNumber.from("1000000000000000000000");
  
    before(async () => {
      await dai.approve(vaultV2.address, daiAmount);
    });
  
    it("Should increase issueRate by ~5% of the miner's weight", async () => {
      const requestTokens = await dai.connect(minerOwner).requestTokens();
      await requestTokens.wait();

      initialRate = BigInt(await vaultV2.issueRate(dai.address));
      const flags = 0x8000;
      const creditAccountingBefore = await vaultV2.creditAccounting(dai.address);
      const totalIssuedBefore = BigInt(creditAccountingBefore.issued);

      const params = {
        token: dai.address,
        amount: daiAmount,
        beneficiary: ethers.constants.AddressZero,
        flags: flags,
        promiseDays: 30,
        unused1: 0,
        coAccess: ethers.constants.AddressZero,
      };

      const tx = await vaultV2.connect(minerOwner).issueGeniusCredit(params, ethers.constants.HashZero);
      await tx.wait();
      console.log("Working");

      const newIssuedCredit = (BigInt(daiAmount) * BigInt(GENIUS_PRECISION)) / initialRate;
      const percentile = (newIssuedCredit * BigInt(100n)) / BigInt(MINER_MAX_GENIUS);

      const weight = calculateWeight(percentile);

      const numerator = initialRate * (
        BigInt(PHI_NPOW_6) * BigInt(weight) + 
        BigInt(PREMIUM_PRECISION) * BigInt(PHI_PRECISION)
      );
      const denominator = BigInt(PREMIUM_PRECISION) * BigInt(PHI_PRECISION);

      const expectedRate = numerator / denominator;
      const newRate = BigInt(await vaultV2.issueRate(dai.address));
  
      console.log(`Initial Rate: ${initialRate}`);
      console.log(`New Rate:     ${newRate}`);
      console.log(`Expected:     ${expectedRate}`);
      
      assert.equal(newRate.toString(), expectedRate.toString());
    });
  });
});
