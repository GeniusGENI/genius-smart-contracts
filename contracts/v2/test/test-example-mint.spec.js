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
      editionContractV2 = myContracts.v2.editionContractV2;

      // snapshot of evm to save time. Do all intial setup before here
      snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe('Edition', async () => {
        it.only('Should mint an nft to alice', async () => {
            const alice =  addrs[0];
            const tx = await editionContractV2.freeMint(alice.address, 1, 1);
            const rec = await tx.wait();
            const myEvent = rec.events.find(event => event.event === "TransferSingle");

            const nftId = myEvent.args.id;
            expect(nftId).to.equal(1); // assuming id is nft id

            const tokens = await editionContractV2.tokensByAccount(alice.address);
            expect(tokens.length).to.equal(1);
        });
    }); // end "Edition"

})
