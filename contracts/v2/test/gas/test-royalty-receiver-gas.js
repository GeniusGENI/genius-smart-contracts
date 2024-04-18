const { expect } = require('chai');
const { ethers } = require('hardhat');
//const { PackedNewGeniusMiner, MinerFlags  } = require('../../utils/structures.js');
//const { GeniusCalculator, getSharesFlags, constructShareFlags } = require('../../utils/index');
//const { NULL_ADDRESS } = require('../../utils/constants');
//const { deploy, deployAll } = require("../../utils/deployment")

const NULL_ADDRESS = "0x0000000000000000000000000000000000000000";


describe('Royalty Receiver Gas Tests', function () {
//    let calculator, genius, miners, dai, vault;
    let FakePhi;
    let royaltyReceiver, fakePhi;
    let owner, addr1, addr2, addrs;
//    const geniusCalculator = new GeniusCalculator();

    before(async function () {
//        const myContracts = await deployAll(false);
//        genius = myContracts.v2.geniusContractV2;
//        miners = myContracts.v2.minersContractV2;
//        dai = myContracts.v2.daiContract;
//        vault = myContracts.v2.vaultContractV2;

        // We get the contract to deploy
        FakePhi = await ethers.getContractFactory("FakePhi");
        fakePhi = await FakePhi.deploy();

        // Deploy the FakePhi contract multiple times
        const fakePhiArray = [];
        for (let i = 0; i < 6; i++) {
            const myPhi = await FakePhi.deploy();
            await myPhi.deployed();
            fakePhiArray.push(myPhi.address);
//            console.log(`FakePhi Contract ${i+1} deployed to: ${fakePhi.address}`);

//            if (i==2){
//
//            }

        }

        // Use the deployed FakePhi addresses to deploy the RoyaltyReceiver contract
        const RoyaltyReceiver = await ethers.getContractFactory("RoyaltyReceiver");
        royaltyReceiver = await RoyaltyReceiver.deploy(...fakePhiArray);
        await royaltyReceiver.deployed();

        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        await fakePhi.connect(addr1).freeMint();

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

        it("lockContract function", async function () {
            await royaltyReceiver.lockContract();
            expect(0, "no test needed").to.equal(0);
        });

        it("upgrade function", async function () {
            // We get the contract to deploy
            fakePhiNew = await FakePhi.deploy();

            const a = fakePhiNew.address;

            // Creating the EcosystemContracts struct
            const ecosystemContracts = {
                calendarAddress: a,
                geniAddress: a,
                genftControllerAddress: a,
                stabilityAddress: a,
                minersAddress: a,
                penaltyAddress: a,
                approvalAddress: a
            };

            await royaltyReceiver.upgrade(ecosystemContracts);
            expect(0, "no test needed").to.equal(0);
        });

        it("subscribe function", async function () {
            await royaltyReceiver.subscribe(fakePhi.address, [1],[100]);
            expect(0, "no test needed").to.equal(0);
        });

        it("balanceOf function", async function () {
            this.skip();
            await royaltyReceiver.balanceOf(0);
            expect(0, "simple view function -- ignore").to.equal(0);
        });

        it("endMiner function", async function () {
            //// Step 1: Destroy
            const amount = 10**6;

            // first subscribe
            const editionAddress = await royaltyReceiver.genftControllerContract();
            await royaltyReceiver.subscribe(editionAddress, [1],[100]);

            // send tokens
            await fakePhi.connect(addr1).transfer(royaltyReceiver.address, amount);

            // must deploy token first
            await royaltyReceiver.deployToken(fakePhi.address, editionAddress, 0, true);


//            const nextMinerToEnd = await royaltyReceiver.nextMinerToEnd();
//            const totalMiners = await royaltyReceiver.totalMiners();
//
//            console.log({nextMinerToEnd});
//            console.log({totalMiners});


            //// Step 2: Destroy

            // end miner
            await royaltyReceiver.endMiner([NULL_ADDRESS], editionAddress, [0,1], [0,1]);

            expect(0, "no test needed").to.equal(0);
        });


        it("deployToken function", async function () {
            //// Step 1: Destroy
            const amount = 10**6;

            // first subscribe
            const editionAddress = await royaltyReceiver.genftControllerContract();
            await royaltyReceiver.subscribe(editionAddress, [1],[100]);

            // send tokens
            await fakePhi.connect(addr1).transfer(royaltyReceiver.address, amount);

            // must deploy token first
            await royaltyReceiver.deployToken(fakePhi.address, editionAddress, 0, true);

            expect(0, "no test needed").to.equal(0);
        });

        it("unlockCvRefund function", async function () {
            await royaltyReceiver.unlockCvRefund();
            expect(0, "no test needed").to.equal(0);
        });
    }); // end "All Functions"
});
