const { expect } = require('chai');
const { ethers } = require('hardhat');
//const { PackedNewGeniusMiner, MinerFlags  } = require('../../utils/structures.js');
//const { GeniusCalculator, getSharesFlags, constructShareFlags } = require('../../utils/index');
//const { NULL_ADDRESS } = require('../../utils/constants');
//const { deploy, deployAll } = require("../../utils/deployment")

describe('Royalty Receiver Gas Tests', function () {
//    let calculator, genius, miners, dai, vault;
    let royaltyReceiver;
    let owner, addr1, addr2, addrs;
//    const geniusCalculator = new GeniusCalculator();

    before(async function () {
//        const myContracts = await deployAll(false);
//        genius = myContracts.v2.geniusContractV2;
//        miners = myContracts.v2.minersContractV2;
//        dai = myContracts.v2.daiContract;
//        vault = myContracts.v2.vaultContractV2;

        const arbAdd = '0x2791bca1f2de4661ed88a30c99a7a9449aa84174';

        // We get the contract to deploy
        const RoyaltyReceiver = await ethers.getContractFactory("RoyaltyReceiver");
        royaltyReceiver = await RoyaltyReceiver.deploy(arbAdd, arbAdd, arbAdd, arbAdd, arbAdd, arbAdd); // Add constructor arguments if there are any

        await royaltyReceiver.deployed();

        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        // take a snapshot
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
     });

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe('All Functions', function () {
        it("setBurnCosts function", async function () {
            await royaltyReceiver.setBurnCosts(1,2);
            expect(0, "no test needed").to.equal(0);
        });

        it("setBurnCosts function", async function () {
            await royaltyReceiver.setBurnCosts(1,2);
            expect(0, "no test needed").to.equal(0);
        });

        it("setBurnCosts function", async function () {
            await royaltyReceiver.setBurnCosts(1,2);
            expect(0, "no test needed").to.equal(0);
        });

        it("setBurnCosts function", async function () {
            await royaltyReceiver.setBurnCosts(1,2);
            expect(0, "no test needed").to.equal(0);
        });


    });
});
