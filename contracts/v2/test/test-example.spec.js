/*******************************************************************************
 *
 * Instructions
 *
 * yarn pretest
 * npx hardhat test contracts/v2/test/j/v2/test/test-example.spec.js
 *
 * or
 *
 * yarn pretest
 * npx hardhat test contracts/v2/test/j/v2/test/test-example.spec.js --grep "$OPTIONAL_GREP"
 *
 ******************************************************************************/


const hre = require('hardhat');
const {beginCollateral} = require('../utils');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { deploy, deployAll } = require("../utils/deployment")

describe('example', async () => {
    let snapshotId, myContracts;
    let owner, addr1, addr2, addrs;
    let genius, editionContractV2;

    before(async () => {
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

      // deploy all contracts
      myContracts = await deployAll(false);
      genius = myContracts.v2.geniusContractV2;

      // snapshot of evm to save time. Do all intial setup before here
      snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe('Descriptive Name For Test Grouping', async () => {
        it('Unimplemented Test', async () => {
            await expect(1, "test not implemented").to.equal(0);
        });

        it('Can mint free', async () => {
            await genius.connect(owner).mintFree();
            const bal = await genius.balanceOf(owner.address);

            await expect(bal, "has balance").to.gt(0);
        });

        it('Implimented Test', async () => {
            await expect(1+1, "sum of one and one should equal two").to.equal(2);
        });
    }); // end "Descriptive Name For Test Grouping"
}); // end "Example"
