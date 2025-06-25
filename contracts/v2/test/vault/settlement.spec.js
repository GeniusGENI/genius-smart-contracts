const { expect } = require("chai");
const { ethers } = require("hardhat");
const { MinerFlags } = require("../../utils/structures")
const {deployAllContracts} = require('../../utils/deployment');

describe("Settlement",  () => {

  let snapshotId;

  before(async () => {
    ({ contracts, Dai } = await deployAllContracts({verbose: true}));
    const signers = await ethers.getSigners();

    dai = Dai;
    minerOwner = signers[0];
    clearingAgent = signers[1];
    
    minersV2 = contracts.MinersV2.contract;
    geniusV2 = contracts.GeniusV2.contract;
    collateralAuctions = contracts.CollateralAuctions.contract;
    vaultV2 = contracts.VaultV2.contract;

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

    await vaultV2.connect(minerOwner).issueGeniusCredit(minerParams, comments);

    await geniusV2.connect(clearingAgent).mintFree();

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

  it("Should scale the redeem rate by weight", async () => {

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

    // Settlement setup

    const caBefore = await vaultV2.creditAccounting(dai.address);
    const availableUnsettled = caBefore.issued.sub(caBefore.settled);
    
    // Use the minimum of requested amount and available unsettled
    const requestedGenius = ethers.utils.parseEther("100");
    const effectiveGenius = availableUnsettled.gt(requestedGenius)
        ? requestedGenius
        : availableUnsettled;
    const premiumDays = 30;
    const GENIUS_PRECISION = ethers.BigNumber.from(10).pow(9);
    const PHI_PRECISION = ethers.BigNumber.from(10).pow(27);
    const PHI_POW_1_275 = ethers.BigNumber.from("1846967448267348537935309369");
    const PHI_POW_1_275_DIV_100 = PHI_POW_1_275.div(100);
  
    await geniusV2.connect(clearingAgent).mintFree();
    await geniusV2.connect(clearingAgent).approve(vaultV2.address, effectiveGenius);
  
    const vaultDaiBalanceBefore = await dai.balanceOf(vaultV2.address);
    const userDaiBalanceBefore = await dai.balanceOf(clearingAgent.address);
    const ca = await vaultV2.creditAccounting(dai.address);
  
    const calculatePremium = (days) => {
      if (days < 361) {
        return PHI_POW_1_275_DIV_100;
      }
      const minDays = Math.min(4900, days);
      return PHI_POW_1_275.mul(minDays).div(36000);
    };

    console.log("Redeem Premium: ",calculatePremium(premiumDays));
    const redeemRate = await vaultV2._redeemRate(ca, dai.address);
    const weight = await vaultV2._weight(effectiveGenius);
    const premiumRate = calculatePremium(premiumDays);
  
    const unlocked = effectiveGenius.mul(redeemRate).div(GENIUS_PRECISION);
    const premium = premiumRate.mul(weight).div(PHI_PRECISION);
    const fullPremium = unlocked.mul(premium).div(PHI_PRECISION);
  
    // CORRECTED: Directly calculate expected user received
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
