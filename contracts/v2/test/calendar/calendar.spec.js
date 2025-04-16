const { expect } = require("chai");
const { ethers } = require("hardhat");
const {deployAllContracts} = require('../../utils/deployment');
const {waitForTx, addDays} = require('../../../v1/scripts/helpers/misc-utils');

describe("Calendar",  () => {

  let contracts = {};
  let snapshotId;

  before(async () => {
    contracts = await deployAllContracts({verbose: false});
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  afterEach(async () => {
    await ethers.provider.send('evm_revert', [snapshotId]);
    snapshotId = await ethers.provider.send('evm_snapshot', []);
  });

  describe("Summarize", () => {
    it("should mint a genft and call the summarize ability", async () => {
      const {Editions, CalendarV2, GenftV2, MinersV2, GeniusV2} = contracts;
      const [alice] = await ethers.getSigners();
      await GeniusV2.contract.connect(alice).mintFree();

      const params = {
        token: GeniusV2.address,  // Using GENI token
        amount: 1000 * 10**9,  // 1000 GENI (9 decimal places)
        beneficiary: ethers.constants.AddressZero,  // No beneficiary
        flags: 0,  // No special flags
        promiseDays: 100,  // Number of days promised
        unused1: 0,  // Required by struct but unused
        coAccess: ethers.constants.AddressZero  // No co-access
      };

      const meta = {
        owner: alice.address,
        credit: 0  // No credit since using GENI directly
      };

      let tx = await MinersV2.contract.connect(alice).newGeniusMiner(
        params,
        meta,
        ethers.constants.HashZero  // No comment
      );
      await tx.wait();
      tx = await Editions.contract.connect(alice).freeMint(alice.address, 1, 1);
      await waitForTx(tx);
      expect(await Editions.contract.balanceOf(alice.address, 1)).to.equal(1);
      await addDays(1);
      tx = await GenftV2.contract.connect(alice).abilitySummarizeDay(1n);
      await waitForTx(tx);
      await addDays(1);
      const forDay = await CalendarV2.contract.forDayAccumulator([1]);
      console.log(forDay);
    });
  });

});
