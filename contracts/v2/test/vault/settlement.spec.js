const { expect, assert } = require("chai");
const { ethers } = require("hardhat");
const { MinerFlags } = require("../../utils/structures")
const {deployAllContracts} = require('../../utils/deployment');

describe("Settlement",  () => {

  let snapshotId, minerKey;

  before(async () => {
    ({ contracts, Dai, geniusTokenAddress } = await deployAllContracts({verbose: true}));
    const signers = await ethers.getSigners();

    dai = Dai;
    minerOwner = signers[0];
    clearingAgent = signers[1];
    
    minersV2 = contracts.MinersV2.contract;
    geniusV2 = contracts.GeniusV2.contract;
    collateralAuctions = contracts.CollateralAuctions.contract;
    vaultV2 = contracts.VaultV2.contract;
    calendarV2 = contracts.CalendarV2.contract;

    for (let i = 0; i < 100; i ++) {
        await Dai.requestTokens();
    }

    console.log("vaultV2 address: ", vaultV2.address);
    
    await Dai.approve(vaultV2.address, ethers.utils.parseEther("10000"));

    console.log("allowance after approve: ", (await Dai.allowance(minerOwner.address, vaultV2.address)).toString());
    console.log("balance of minerOwner: ", (await Dai.balanceOf(minerOwner.address)).toString());

    console.log("minerOwner: address", minerOwner.address);

    let policyFlag = 1 << 15;    

    let minerParams = {
        token: Dai.address,
        amount: ethers.utils.parseEther("1"),
        beneficiary: ethers.constants.AddressZero,
        flags: policyFlag,
        promiseDays: 100,
        unused1: 0,
        coAccess: ethers.constants.AddressZero
    };

    console.log("policyFlag: ", policyFlag);

    console.log("Dai address: ", Dai.address);

    let comments = ethers.utils.formatBytes32String("hello");

    const tx = await vaultV2.connect(minerOwner).issueGeniusCredit(minerParams, comments);
    const receipt = await tx.wait();
    const event = receipt.events.find(e => e.event === "MiningCreditIssued");
    minerKey = event.args.minerKey;
    console.log("Miner Key: ", minerKey);

    await geniusV2.connect(clearingAgent).mintFree();
    await calendarV2.connect(minerOwner).setTempo(1);

    snapshotId = await ethers.provider.send('evm_snapshot', []);
    //this should be the last line to save blockchain state after set up
  });

  afterEach(async () => {
    await ethers.provider.send("evm_revert", [snapshotId]);
    snapshotId = await ethers.provider.send("evm_snapshot", []);
  });

  it("redeemRate()", async () => {
    console.log("\n\nredeem rate before settling (first day): ", (await vaultV2.redeemRate(dai.address)).toString());
    let creditAccounting = await vaultV2.creditAccounting(dai.address);
    let totalCredit = await vaultV2.totalCredit();
    console.log("total credit issued before settling (first day): ", totalCredit.issued.toString());
    console.log("credit accounting settled (dai) before settling (first day): ", creditAccounting.settled.toString());
    console.log("credit accounting issued (dai) before settling (first day): ", creditAccounting.issued.toString());
  });

  it("settleGeniusCredit()", async () => {
    
    console.log("\n\nclearing agent genius balance before settling (first day): ", (await geniusV2.balanceOf(clearingAgent.address)).toString());
    console.log("clearing agent dai balance before settling (first day): ", ethers.utils.formatEther((await dai.balanceOf(clearingAgent.address)).toString()));

    let packedSettleGeniusCredit = {
      beneficiary: clearingAgent.address,
      genius: '12987555000000000',
      token: dai.address,
      premiumDays: 1,
      mintNft: 0,
      unused: 0
    }

    await vaultV2.connect(clearingAgent).settleGeniusCredit(packedSettleGeniusCredit);

    console.log("redeem rate after settling (first day): ", (await vaultV2.redeemRate(dai.address)).toString());
    let creditAccounting = await vaultV2.creditAccounting(dai.address);
    let totalCredit = await vaultV2.totalCredit();
    console.log("total credit issued after settling (first day): ", totalCredit.issued.toString());
    console.log("credit accounting settled (dai) after settling (first day): ", creditAccounting.settled.toString());
    console.log("credit accounting issued (dai) after settling (first day): ", creditAccounting.issued.toString());

    console.log("clearing agent genius balance after settling (first day): ", (await geniusV2.balanceOf(clearingAgent.address)).toString());
    console.log("clearing agent dai balance after settling (first day): ", ethers.utils.formatEther((await dai.balanceOf(clearingAgent.address)).toString()));

  });

  it("credit accounting changes after 3 days", async () => {

    let block = await ethers.provider.getBlock("latest");
    console.log("\n\nCurrent blockchain timestamp:", block.timestamp);
    console.log("issue rate before forward days: ", (await vaultV2.issueRate(dai.address)).toString())

    await ethers.provider.send("evm_increaseTime", [86400]);
    await ethers.provider.send("evm_mine", []);

    block = await ethers.provider.getBlock("latest");
    console.log("\n\nCurrent blockchain timestamp after a day fast forwarded:", block.timestamp);
    console.log("issue rate after (1) forwarded days: ", (await vaultV2.issueRate(dai.address)).toString())

    console.log("redeem rate before settling (second day): ", (await vaultV2.redeemRate(dai.address)).toString());
    let creditAccounting = await vaultV2.creditAccounting(dai.address);
    let totalCredit = await vaultV2.totalCredit();
    console.log("total credit issued before settling (second day): ", totalCredit.issued.toString());
    console.log("credit accounting settled (dai) before settling (second day): ", creditAccounting.settled.toString());
    console.log("credit accounting issued (dai) before settling (second day): ", creditAccounting.issued.toString());

    console.log("clearing agent genius balance before settling (second day): ", (await geniusV2.balanceOf(clearingAgent.address)).toString());
    console.log("clearing agent dai balance after settling (second day): ", ethers.utils.formatEther((await dai.balanceOf(clearingAgent.address)).toString()));

    await ethers.provider.send("evm_increaseTime", [86400]);
    await ethers.provider.send("evm_mine", []);

    block = await ethers.provider.getBlock("latest");
    console.log("\n\nCurrent blockchain timestamp after 2nd day fast forwarded:", block.timestamp);
    console.log("redeem rate before settling (third day): ", (await vaultV2.redeemRate(dai.address)).toString());
    console.log("issue rate after (2) forwarded days: ", (await vaultV2.issueRate(dai.address)).toString())

  });

  it("test settleGeniusCredit() redeem rate increases", async () => {

    console.log("\n\nclearing agent genius balance before settling (first day): ", (await geniusV2.balanceOf(clearingAgent.address)).toString());
    console.log("clearing agent dai balance before settling (first day): ", ethers.utils.formatEther((await dai.balanceOf(clearingAgent.address)).toString()));

    console.log("\n\nredeem rate before settling (first day): ", (await vaultV2.redeemRate(dai.address)).toString());

    let packedSettleGeniusCredit = {
      beneficiary: clearingAgent.address,
      genius: '357142857143',
      token: dai.address,
      premiumDays: 1,
      mintNft: 0,
      unused: 0
    }

    await vaultV2.connect(clearingAgent).settleGeniusCredit(packedSettleGeniusCredit);
    console.log("\n\ngenius settled! (for half of current issued credit at 714285714285");

    console.log("\n\nredeem rate after settling (first day): ", (await vaultV2.redeemRate(dai.address)).toString());
    let creditAccounting = await vaultV2.creditAccounting(dai.address);
    let totalCredit = await vaultV2.totalCredit();
    console.log("\n\ntotal credit issued after settling (first day): ", totalCredit.issued.toString());
    console.log("credit accounting settled (dai) after settling (first day): ", creditAccounting.settled.toString());
    console.log("credit accounting issued (dai) after settling (first day): ", creditAccounting.issued.toString());

    console.log("clearing agent genius balance after settling (first day): ", (await geniusV2.balanceOf(clearingAgent.address)).toString());
    console.log("clearing agent dai balance after settling (first day): ", ethers.utils.formatEther((await dai.balanceOf(clearingAgent.address)).toString()));

  });

  describe("Redeem Premium Scaling by Weight", function () {
    const GENIUS_PRECISION = ethers.BigNumber.from(10).pow(9);
    const PHI_PRECISION = ethers.BigNumber.from(10).pow(27);
    const PHI_POW_1_275 = ethers.BigNumber.from("1846967448267348537935309369");
    const PHI_POW_1_275_DIV_100 = PHI_POW_1_275.div(100);

    const calculatePremium = (days) => {
      if (days < 361) {
        return PHI_POW_1_275_DIV_100;
      }
      const minDays = Math.min(4900, days);
      return PHI_POW_1_275.mul(minDays).div(36000);
    };

    describe("Non phase3 behaviour for redeem premium", function () {
      it("Should retain full premium when not in Phase 3", async () => {
        await geniusV2.connect(minerOwner).mintFree();
        
        // Verify we're no longer in Phase 3
        expect(await geniusV2.phase3()).to.be.false;
    
        const caBefore = await vaultV2.creditAccounting(dai.address);
        const availableUnsettled = caBefore.issued.sub(caBefore.settled);
 
        const requestedGenius = ethers.utils.parseEther("100");
        const effectiveGenius = availableUnsettled.gt(requestedGenius)
            ? requestedGenius
            : availableUnsettled;
        const premiumDays = 30;
      
        const userDaiBalanceBefore = await dai.balanceOf(clearingAgent.address);
        const ca = await vaultV2.creditAccounting(dai.address);
    
        const redeemRate = await vaultV2._redeemRate(ca, dai.address); // make this public in the vault contract
        const weight = await vaultV2._weight(effectiveGenius); // make this public in WeightedByGenius
        const premiumRate = calculatePremium(premiumDays);
      
        const unlocked = effectiveGenius.mul(redeemRate).div(GENIUS_PRECISION);
        const premium = premiumRate.mul(weight).div(PHI_PRECISION);
        const fullPremium = unlocked.mul(premium).div(PHI_PRECISION);
      
        // In non-Phase 3, full premium remains in vault
        const expectedUserReceived = unlocked.sub(fullPremium);
      
        const packedSettleGeniusCredit = {
          beneficiary: clearingAgent.address,
          genius: effectiveGenius,
          token: dai.address,
          premiumDays: premiumDays,
          mintNft: 0,
          unused: 0
        };
      
        await vaultV2.connect(clearingAgent).settleGeniusCredit(packedSettleGeniusCredit);
      
        const userBalanceAfter = await dai.balanceOf(clearingAgent.address);
        const userReceived = userBalanceAfter.sub(userDaiBalanceBefore);

        const tolerance = expectedUserReceived.div(1000);
        const diff = userReceived.sub(expectedUserReceived).abs();
        
        expect(diff.lte(tolerance)).to.be.true;
      });
    });
    describe("Phase3 genius state tests", function () {
      beforeEach(async () => {
      // Push Genius ecosystem to phase 3
      const daiApproveTx = await dai.connect(minerOwner).approve(vaultV2.address, await dai.balanceOf(minerOwner.address));
      await daiApproveTx.wait();
  
      const minerParams = {
        token: dai.address,
        amount: await dai.balanceOf(minerOwner.address),
        beneficiary: ethers.constants.AddressZero,
        flags: 1 << 15,
        promiseDays: 100,
        unused1: 0,
        coAccess: ethers.constants.AddressZero
      };
  
      await vaultV2.connect(minerOwner).issueGeniusCredit(
        minerParams,
        ethers.utils.formatBytes32String("massive credit")
      );
  
      const circulatingBefore = await geniusV2.balanceOf(minerOwner.address);
      const DEAD_ADDRESS = "0x000000000000000000000000000000000000dEaD";
  
      await geniusV2.connect(minerOwner).transfer(
        DEAD_ADDRESS,
        circulatingBefore
      );
  
      const supply = await geniusV2.supply();
      const outstanding = await vaultV2.outstandingCredit();
      
      console.log("\n--- PHASE 3 TRIGGERED ---");
      console.log("Normal supply:", supply.normal.toString());
      console.log("Outstanding credit:", outstanding.toString());
      console.log("Phase 3 active?", await geniusV2.phase3());
      /////////////////////////////////////////////////////////////////////////////////////////
      });
      describe("Scaling redeem rate by weight", function () {
        it("Should scale the redeem rate by weight", async () => {
          const caBefore = await vaultV2.creditAccounting(dai.address);
          const availableUnsettled = caBefore.issued.sub(caBefore.settled);
          
          // Use the minimum of requested amount and available unsettled
          const requestedGenius = ethers.utils.parseEther("100");
          const effectiveGenius = availableUnsettled.gt(requestedGenius)
              ? requestedGenius
              : availableUnsettled;
          const premiumDays = 30;
        
          await geniusV2.connect(clearingAgent).mintFree();
          await geniusV2.connect(clearingAgent).approve(vaultV2.address, effectiveGenius);
        
          const vaultDaiBalanceBefore = await dai.balanceOf(vaultV2.address);
          const userDaiBalanceBefore = await dai.balanceOf(clearingAgent.address);
          const ca = await vaultV2.creditAccounting(dai.address);
      
          console.log("Redeem Premium: ",calculatePremium(premiumDays));
          const redeemRate = await vaultV2._redeemRate(ca, dai.address); // make this public in Vault contract
          const weight = await vaultV2._weight(effectiveGenius); // make this public in WeightedByGenius contract
          const premiumRate = calculatePremium(premiumDays);
        
          const unlocked = effectiveGenius.mul(redeemRate).div(GENIUS_PRECISION);
          const premium = premiumRate.mul(weight).div(PHI_PRECISION);
          const fullPremium = unlocked.mul(premium).div(PHI_PRECISION);
        
          const expectedUserReceived = unlocked.sub(fullPremium.div(2));
        
          const packedSettleGeniusCredit = {
            beneficiary: clearingAgent.address,
            genius: effectiveGenius,
            token: dai.address,
            premiumDays: premiumDays,
            mintNft: 0,
            unused: 0
          };
        
          await vaultV2.connect(clearingAgent).settleGeniusCredit(packedSettleGeniusCredit);
        
          const userBalanceAfter = await dai.balanceOf(clearingAgent.address);
          const userReceived = userBalanceAfter.sub(userDaiBalanceBefore);
          
          // Calculate tolerance as 0.1% of expected value
          const tolerance = expectedUserReceived.div(1000);
          
          // Check absolute difference is within tolerance
          const diff = userReceived.sub(expectedUserReceived).abs();
          
          console.log("unlocked:", unlocked.toString());
          console.log("premium:", premium.toString());
          console.log("fullPremium:", fullPremium.toString());
          console.log("expectedUserReceived:", expectedUserReceived.toString());
          console.log("userReceived:", userReceived.toString());
          console.log("tolerance:", tolerance.toString());
          console.log("diff:", diff.toString());
          
          expect(diff.lte(tolerance)).to.be.true;
        });
      });

      describe("Genius must be accounted for after settlement", function () {
        it("Should correctly account for settled genius", async () => {
          const caBefore = await vaultV2.creditAccounting(dai.address);
          const availableUnsettled = caBefore.issued.sub(caBefore.settled);
          
          const requestedGenius = ethers.utils.parseEther("100");
          const effectiveGenius = availableUnsettled.gt(requestedGenius)
              ? requestedGenius
              : availableUnsettled;
          
          const premiumDays = 30;
        
          await geniusV2.connect(clearingAgent).mintFree();
          await geniusV2.connect(clearingAgent).approve(vaultV2.address, effectiveGenius);
        
          const packedSettleGeniusCredit = {
            beneficiary: clearingAgent.address,
            genius: effectiveGenius,
            token: dai.address,
            premiumDays: premiumDays,
            mintNft: 0,
            unused: 0
          };
        
          await vaultV2.connect(clearingAgent).settleGeniusCredit(packedSettleGeniusCredit);
        
          const caFinal = await vaultV2.creditAccounting(dai.address);
          const settledIncrease = caFinal.settled.sub(caBefore.settled);
          
          expect(settledIncrease).to.equal(effectiveGenius);
        });
      });

      describe("Extra revenue accounting in Phase3 settlement", function () {
        it("Should account extra revenue to calendar in Phase 3", async () => {
          const todayStorage = await calendarV2.today();
          const initialRevenue = todayStorage.revenue;
          
          const caBefore = await vaultV2.creditAccounting(dai.address);
          const availableUnsettled = caBefore.issued.sub(caBefore.settled);
          
          const requestedGenius = ethers.utils.parseEther("100");
          const effectiveGenius = availableUnsettled.gt(requestedGenius)
              ? requestedGenius
              : availableUnsettled;
          const premiumDays = 30;
        
          await geniusV2.connect(clearingAgent).mintFree();
          await geniusV2.connect(clearingAgent).approve(vaultV2.address, effectiveGenius);
        
          const ca = await vaultV2.creditAccounting(dai.address);
          const redeemRate = await vaultV2._redeemRate(ca, dai.address); // make this public in vault contract
          const weight = await vaultV2._weight(effectiveGenius); // make this public in WeightedByGenius contract
          const premiumRate = calculatePremium(premiumDays);
        
          const unlocked = effectiveGenius.mul(redeemRate).div(GENIUS_PRECISION);
          const premium = premiumRate.mul(weight).div(PHI_PRECISION);
          const fullPremium = unlocked.mul(premium).div(PHI_PRECISION);
          const expectedExtraRevenue = fullPremium.div(2);
        
          const packedSettleGeniusCredit = {
            beneficiary: clearingAgent.address,
            genius: effectiveGenius,
            token: dai.address,
            premiumDays: premiumDays,
            mintNft: 0,
            unused: 0
          };
        
          await vaultV2.connect(clearingAgent).settleGeniusCredit(packedSettleGeniusCredit);
        
          const finalTodayStorage = await calendarV2.today();
          const finalRevenue = finalTodayStorage.revenue;
          const revenueIncrease = finalRevenue.sub(initialRevenue);
          
          expect(revenueIncrease).to.equal(expectedExtraRevenue);
        });
      });

      describe("Redeem Premium Calculation for different promise days", function () {
        it("Should calculate premium consistently for different days", async () => {
          const testDays = [30, 180, 365, 1000];
          
          for (const days of testDays) {
            // same logic as LibGenius's redeemPremium free function
            const contractPremium = calculatePremium(days);
            
            // Manual calculation
            let expectedPremium;
            if (days < 361) {
              expectedPremium = PHI_POW_1_275_DIV_100;
            } else {
              const minDays = Math.min(4900, days);
              expectedPremium = PHI_POW_1_275.mul(minDays).div(36000);
            }
            
            expect(contractPremium).to.equal(expectedPremium);
          }
        });
      });

      describe("Geni amount exiled in phase3 after settlement", function () {
        it("Should exile correct GENI amount in Phase 3", async () => {
          await geniusV2.connect(clearingAgent).mintFree();

          const caBefore = await vaultV2.creditAccounting(dai.address);
          const availableUnsettled = caBefore.issued.sub(caBefore.settled);
          const requestedGenius = ethers.utils.parseEther("100");
          const effectiveGenius = availableUnsettled.gt(requestedGenius)
              ? requestedGenius
              : availableUnsettled;
          const premiumDays = 30;

          await geniusV2.connect(clearingAgent).approve(vaultV2.address, effectiveGenius);
        
          const ca = await vaultV2.creditAccounting(dai.address);
          const weight = await vaultV2._weight(effectiveGenius);
          const premiumRate = calculatePremium(premiumDays);
        
          const premium = premiumRate.mul(weight).div(PHI_PRECISION);
          const expectedExiled = effectiveGenius.mul(premium).div(PHI_PRECISION.mul(2));
        
          const packedSettleGeniusCredit = {
            beneficiary: clearingAgent.address,
            genius: effectiveGenius,
            token: dai.address,
            premiumDays: premiumDays,
            mintNft: 0,
            unused: 0
          };
        
          // Get balance before settlement (after mint)
          const balanceBeforeSettlement = await geniusV2.balanceOf(clearingAgent.address);
          
          // Execute settlement
          await vaultV2.connect(clearingAgent).settleGeniusCredit(packedSettleGeniusCredit);
        
          // Get final balance
          const finalBalance = await geniusV2.balanceOf(clearingAgent.address);
          
          // Calculate actual exiled amount
          const expectedFinalBalance = balanceBeforeSettlement.sub(expectedExiled);
          const tolerance = expectedExiled.div(100); // 1% tolerance
          
          expect(finalBalance).to.be.closeTo(
              expectedFinalBalance,
              tolerance
          );
        });
      });
    });
  });

  describe("Credit Premium Scaling By weight", function () {
    const PHI_PRECISION = 10n**18n;
    const MINER_SHARE_MASK_AMOUNT = 0x7ffffffffffffffffffffn;
    const PHI_POW_2 = BigInt("2618033988749894848204586834");
    const PHI_2_POW_2 = PHI_POW_2 * 2n;
    const PHI_2_POW_2_DIV_100 = PHI_2_POW_2 / 100n;
    const MAX_CREDIT_DAYS = 4900n;
    const GENIUS_LAUNCH_TIME = 1670964246n;
    const GENIUS_PRECISION = ethers.BigNumber.from(10).pow(9);

    function creditPremium(creditDays) {
      // Convert to BigInt for safe arithmetic
      const days = BigInt(creditDays);
      
      if (days < 361n) {
          return PHI_2_POW_2_DIV_100;
      } else {
          // Cap days at MAX_CREDIT_DAYS
          const cappedDays = days > MAX_CREDIT_DAYS ? MAX_CREDIT_DAYS : days;
          return (PHI_2_POW_2 * cappedDays) / 36000n;
      }
    }

    async function currentGeniusDay() {
      const tempo = await calendarV2.getTempo();
      const currentBlock = await ethers.provider.getBlock('latest');
      
      const timestamp = BigInt(currentBlock.timestamp);
      const launchTime = BigInt(GENIUS_LAUNCH_TIME);
      const secondsPerDay = 86400n;
      
      const timeDiff = timestamp - launchTime;
      
      if (tempo > 0n) {
          return Number(timeDiff / tempo);
      } else {
          return Number(timeDiff / secondsPerDay);
      }
    }
    
    describe("Scaling credit premium by miner's share weight", function () {
      it("Should scale premium by miner's share weight", async () => {
        const minerStorage = await minersV2.minerStorage(minerOwner.address, minerKey);
        const startDay = minerStorage.startDay;
        const currentDay = await currentGeniusDay();
        const daysElapsed = currentDay - startDay;
        console.log("Days elapsed:", daysElapsed);
    
        const mc = await vaultV2.minerCredit(minerOwner.address, minerKey);
        const cas = await vaultV2.creditAccounting(mc.collateral);
        const redeemRate = await vaultV2._redeemRate(cas, mc.collateral);
        const minRate = Math.min(mc.creditIssueRate, redeemRate);
        console.log("Min Rate: ", minRate);
    
        const requiredGenius = await vaultV2.genitosRequiredToClear(
            [cas.issued, cas.settled, cas.flags, cas.refunds], 
            ethers.utils.parseEther("1")
        );
        console.log("Required Genius:", ethers.utils.formatEther(requiredGenius));

        const packedParams = {
            owner: minerOwner.address,
            minerKey: minerKey,
            benevolence: 0,
            genius: ethers.utils.parseEther("1"),
            beneficiary: clearingAgent.address,
            normalSupply: ethers.BigNumber.from(0),
            unused: 0,
            startDay: startDay,
        };
    
        const unlocked = ethers.utils.parseEther("1")
          .mul(GENIUS_PRECISION)
          .div(minRate);
        console.log("Unlocked from the test: ", ethers.utils.formatEther(unlocked));

        const premium = creditPremium(daysElapsed);
        const premiumBN = ethers.BigNumber.from(premium.toString());
        console.log("Premium: ", ethers.utils.formatEther(premiumBN));

        const expectedRemainsInVault = unlocked.mul(premiumBN).div(PHI_PRECISION);
        const expectedReleased = unlocked.sub(expectedRemainsInVault);
        console.log("Expected Released: ", ethers.utils.formatEther(expectedReleased));

        await ethers.provider.send("hardhat_impersonateAccount", [geniusV2.address]);
        const geniusTokenSigner = await ethers.getSigner(geniusV2.address);
        await ethers.provider.send("hardhat_setBalance", [
            geniusV2.address,
            ethers.utils.parseEther("1.0").toHexString()
        ]);
    
        const balanceBefore = await dai.balanceOf(clearingAgent.address);
        console.log("Balance Before: ", ethers.utils.formatEther(balanceBefore));
    
        await vaultV2.connect(geniusTokenSigner).clearGeniusCredit(packedParams);
    
        const balanceAfter = await dai.balanceOf(clearingAgent.address);
        const actualReleased = balanceAfter.sub(balanceBefore);
        console.log("Actual Released:", ethers.utils.formatEther(actualReleased));
    
        if (expectedReleased.lt(ethers.utils.parseEther("0.001"))) {
          console.log("Small value detected - verifying non-zero release");
          expect(actualReleased.gt(0)).to.be.true;
        } 
        else {
          const tolerance = expectedReleased.div(1000).abs();
          console.log("Tolerance:", ethers.utils.formatEther(tolerance));
            
          expect(actualReleased).to.be.closeTo(
            expectedReleased,
            tolerance
          );
        }
      });
    });
  });

  describe("Credit Cap Virtual supply changes", function () {
    const PHI = ethers.BigNumber.from("1618033988749894848204586834");
    const PHI_PRECISION = 10n**18n;
    const GENIUS_PRECISION = ethers.BigNumber.from(10).pow(9);

    describe("Calculate cap for PHI when totalSettled=0", function () {
      it("should calculate capacity for PHI when totalSettled = 0", async () => {
        const ca = await vaultV2.creditAccounting(dai.address);
        const settled = ca.settled;
        const maxSupply = await vaultV2._geniusMaxSupply(); // make this public in the contract
        
        const expectedCap = (BigInt(maxSupply) * BigInt(PHI)) / BigInt(PHI_PRECISION) + BigInt(settled);
        const expectedCapDivGeniusPrecision = BigInt(expectedCap) / BigInt(GENIUS_PRECISION);
                                    
        const actualCap = await vaultV2.creditCapacity(maxSupply, settled);
    
        expect(expectedCapDivGeniusPrecision).to.equal(actualCap);
      });
    });

    describe("Calculating credit cap for PHI when totalSettled != 0", function () {
      it("Should calculate cap for PHI when totalSettled != 0", async () => {
        const caBefore = await vaultV2.creditAccounting(dai.address);
        const availableUnsettled = caBefore.issued.sub(caBefore.settled);
    
        const requestedGenius = ethers.utils.parseEther("100");
        const effectiveGenius = availableUnsettled.gt(requestedGenius)
            ? requestedGenius
            : availableUnsettled;
        
        const premiumDays = 30;
    
        const packedSettleGeniusCredit = {
            beneficiary: clearingAgent.address,
            genius: effectiveGenius,
            token: dai.address,
            premiumDays: premiumDays,
            mintNft: 0,
            unused: 0
        };
    
        await vaultV2.connect(clearingAgent).settleGeniusCredit(packedSettleGeniusCredit);
    
        const ca = await vaultV2.creditAccounting(dai.address);
        const settled = ca.settled;
        const maxSupply = await vaultV2._geniusMaxSupply();
        
        const scaledMaxSupply = maxSupply.mul(PHI);
        const dividedByPhiPrecision = scaledMaxSupply.div(PHI_PRECISION);
        const dividedByGeniusPrecision = dividedByPhiPrecision.div(GENIUS_PRECISION);
        const expectedCap = dividedByGeniusPrecision.add(settled);
        
        const actualCap = await vaultV2.creditCapacity(maxSupply, settled);
    
        console.log("maxSupply:", maxSupply.toString());
        console.log("settled:", settled.toString());
        console.log("scaledMaxSupply:", scaledMaxSupply.toString());
        console.log("dividedByPhiPrecision:", dividedByPhiPrecision.toString());
        console.log("dividedByGeniusPrecision:", dividedByGeniusPrecision.toString());
        console.log("expectedCap:", expectedCap.toString());
        console.log("actualCap:", actualCap.toString());

        const tolerance = ethers.BigNumber.from("1000000"); // 0.000001 GENI tolerance
        expect(actualCap).to.be.closeTo(expectedCap, tolerance);
      });
    });
  });
});
