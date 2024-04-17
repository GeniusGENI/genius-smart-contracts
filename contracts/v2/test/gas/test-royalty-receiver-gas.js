const { expect } = require('chai');
const { ethers } = require('hardhat');
//const { PackedNewGeniusMiner, MinerFlags  } = require('../../utils/structures.js');
//const { GeniusCalculator, getSharesFlags, constructShareFlags } = require('../../utils/index');
//const { NULL_ADDRESS } = require('../../utils/constants');
//const { deploy, deployAll } = require("../../utils/deployment")

describe('Royalty Receiver Gas Tests', function () {
//    let calculator, genius, miners, dai, vault;
    let royaltyReceiver, fakePhi;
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
        royaltyReceiver = await RoyaltyReceiver.deploy(arbAdd, arbAdd, arbAdd, arbAdd, arbAdd, arbAdd);

        // We get the contract to deploy
        const FakePhi = await ethers.getContractFactory("FakePhi");
        fakePhi = await FakePhi.deploy();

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

        it("lockContract function", async function () {
            await royaltyReceiver.lockContract();
            expect(0, "no test needed").to.equal(0);
        });

        it("upgrade function", async function () {
            const a = fakePhi.address;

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

            console.log({ecosystemContracts})

            await royaltyReceiver.upgrade(ecosystemContracts);
            expect(0, "no test needed").to.equal(0);
        });

        it("subscribe function", async function () {
//    function subscribe(
//        address edition,
//        uint256[] calldata genftIds,
//        uint256[] calldata amounts
//    ) external editionIsCurrent(edition) {
            await royaltyReceiver.subscribe();
            expect(1, "to implement").to.equal(0);
        });

        it("balanceOf function", async function () {
            this.skip();
            await royaltyReceiver.balanceOf(0);
            expect(0, "simple view function -- ignore").to.equal(0);
        });

        it("endMiner function", async function () {
//    function endMiner(
//        address[] calldata targetTokens,
//        address edition,
//        uint256[] calldata genftIds,
//        uint256[] calldata amounts
//    ) external editionIsCurrent(edition) nonReentrant {
            await royaltyReceiver.endMiner(0);
            expect(1, "to implement").to.equal(0);
        });


        it("deployToken function", async function () {
//    function deployToken(
//        address token,
//        address edition,
//        uint256 genft,
//        bool force
//    ) external editionIsCurrent(edition) nonReentrant {

            await royaltyReceiver.deployToken(0);
            expect(1, "to implement").to.equal(0);
        });

        it("unlockCvRefund function", async function () {
//    function unlockCvRefund() external {
            await royaltyReceiver.unlockCvRefund();
            expect(1, "to implement").to.equal(0);
        });

        it("endMiner function", async function () {
            await royaltyReceiver.endMiner(0);
            expect(1, "to implement").to.equal(0);
        });


    });
});
