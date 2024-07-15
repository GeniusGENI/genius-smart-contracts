// Test via: npx hardhat test contracts/v2/test/unit/test-core.spec.js
// or npx hardhat test contracts/v2/test/unit/test-core.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const Big = require('big.js');
const { expect } = require("chai");
const { deploy, deployAll } = require("../../utils/deployment")

const {
    ExtraRevenueDist,
    RewardsDist,
    OwnerCappedDistGenius,
    OwnerRewardsDist
} = require('../../utils/structures.js');

const {
    PHI_NPOW_1,
    PHI_NPOW_2,
    PHI_NPOW_3,
    PHI_NPOW_4,
    PHI_NPOW_5,
    PHI_NPOW_6,
    PHI_NPOW_7,
    PHI_PRECISION,
} = require('../../utils/constants.js');

require('dotenv').config();

describe("Core Contract", function () {
    let Gift, Miners, Genius;
    let genius, dai, vault, calendar, miners, myContracts,
        edition, genftContract;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary;

    before(async function () {
        // get addresses from hre.ethers
        [owner, addr1, addr2, ...addrs] = await hre.ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        dai = myContracts.v2.daiContract;
        miners = myContracts.v2.minersContractV2;
//        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
//        rewards = myContracts.v2.rewardsContractV2;
        vault = myContracts.v2.vaultContractV2;
        edition = myContracts.v2.editionContractV2;
        genftContract  = myContracts.v2.genftContractV2;

        // deploy mock genius
        core = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockCore.sol:MockCore', {signer: owner});
        core = await core.deploy();
        await core.deployed();

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });


/*******************************************************************************
 *                                SITUATIONAL TESTS                            *
 *******************************************************************************/


/*******************************************************************************
 *                                UNIT TESTS                                   *
 *******************************************************************************/

    describe("Basic Tests", function () {

        it("_v2genius is correct", async function () {
            const myAddress = await core.v2geniusMock();
            expect(myAddress).to.be.equal(genius.address);
        });

        it("_v2miners is correct", async function () {
            const myAddress = await core.v2minersMock();
            expect(myAddress).to.be.equal(miners.address);
        });

        it("_v2nftController is correct", async function () {
            const myAddress = await core.v2nftControllerMock();
            expect(myAddress).to.be.equal(genftContract.address);
        });

    }); // end "Basic Tests"

    describe("Modifier Tests", function () {

        describe("DEVELOPMENT_ONLY Modifier", function () {

            // When ready for production
            it("DEVELOPMENT_MODE should be false", async function () {
                // Assuming there is a function to turn off DEVELOPMENT_MODE in the contract for testing
                await expect(core.DEVELOPMENT_ONLYMock())
                    .to.be.revertedWith("MustRemoveDevelopmentMode");
            });
        }); // end "DEVELOPMENT_MODE should be false"

        // can not use this on view/pure functions
        describe("onlyGrantor Modifier", function () {
            it("should revert when called by non-grantor", async function () {
                await expect(core.connect(addr1).onlyGrantorMock())
                    .to.be.revertedWith("EUnauthorized");
            });

            it("should allow call when called by grantor", async function () {
                // no test needed, since it will revert if not grantor
                const result = await core.onlyGrantorMock();
            });
        }); // end "onlyGrantor Modifier"

        // only prohibits index==0
        describe("prohibitFirstIndex Modifier", function () {
            it("should revert when index is 0", async function () {
                await expect(core.prohibitFirstIndexMock(0))
                    .to.be.revertedWith("EFirstIndexProhibited");
            });

            it("should allow call when index is not 0", async function () {
                const result = await core.prohibitFirstIndexMock(1);
                expect(result).to.equal(1);
            });
        }); // end "prohibitFirstIndex Modifier"

    }); // End "Modifier Tests"

    describe("_extraRevenueDist Function", function () {

        const MAX_VAL = ethers.BigNumber.from(2).pow(256).sub(1).div(PHI_NPOW_3);

        const testValues = [
            100, // small amount
            999999999999999, // medium amount
            ethers.utils.parseEther("1000000"), // large amount
            MAX_VAL, // largest viable amount (because we multiply by PH_NPOW_3
            ethers.BigNumber.from(0), // zero test
        ];

        testValues.forEach(amount => {

            it(`correctly distributes the amount ${amount.toString()} according to specified percentages`, async function () {
                const dist = await core.extraRevenueDistMock(amount);
                const distJs = ExtraRevenueDist.fromObject(dist);

                distJs.assertValues();
            });

            it(`sum() matches the original amount ${amount.toString()}`, async function () {
                const dist = await core.extraRevenueDistMock(amount);
                const distJs = ExtraRevenueDist.fromObject(dist);
                expect(distJs.total()).to.equal(amount);
            });

            it(`updateFromTotal matches the distribution object from smart contract for amount ${amount.toString()}`, async function () {
                const dist = await core.extraRevenueDistMock(amount);
                const distJs = new ExtraRevenueDist();
                distJs.updateFromTotal(amount);
                expect(distJs).to.deep.equal(ExtraRevenueDist.fromObject(dist));
            });
        }); // end forEach over testValues

// TODO -- decide if we accept this and make note of it in solidity file
        it(`correctly distributes MAX_VAL+1 according to specified percentages`, async function () {
            const dist = await core.extraRevenueDistMock(MAX_VAL.add(1));
            const distJs = ExtraRevenueDist.fromObject(dist);

            distJs.assertValues();
        });

        it("Structure values sum to 100", async function () {
            const distJs = new ExtraRevenueDist();
            distJs.updateFromTotal(100);

            expect(distJs.total()).to.equal(100);
        });

    }); // end "_extraRevenueDist Function"

    describe("_rewardsDist Function", function () {

        const MAX_VAL = ethers.BigNumber.from(2).pow(256).sub(1).div(PHI_NPOW_3);

        const testValues = [
            ethers.BigNumber.from(100), // small amount
            ethers.BigNumber.from(999999999999999), // medium amount
            ethers.utils.parseEther("1000000"), // large amount
            MAX_VAL, // largest viable amount
            ethers.BigNumber.from(0), // zero test
        ];

        testValues.forEach(amount => {
            it(`correctly distributes the amount ${amount.toString()} according to specified percentages`, async function () {
                const dist = await core.rewardsDistMock(amount);
                const distJs = RewardsDist.fromObject(dist);

                distJs.assertValues();
            });

            it(`sum() matches the original amount {amount}`, async function () {
                const dist = await core.rewardsDistMock(amount);
                const distJs = RewardsDist.fromObject(dist);
                expect(distJs.total()).to.equal(amount);
            });

            it(`updateFromTotal matches the distribution object from smart contract for amount {amount}`, async function () {
                const dist = new RewardsDist(... await core.rewardsDistMock(amount));
                const distJs = new RewardsDist();
                distJs.updateFromTotal(amount);
                expect(distJs).to.deep.equal(dist);
            });
        }); // end forEach over testValues

// TODO -- decide if we accept this and make note of it in solidity file
        it(`correctly distributes MAX_VAL+1 according to specified percentages`, async function () {
            const dist = await core.rewardsDistMock(MAX_VAL.add(1));
            const distJs = RewardsDist.fromObject(dist);

            distJs.assertValues();
        });

        it("Structure values sum to 100", async function () {
            const distJs = new RewardsDist();
            distJs.updateFromTotal(100);

            expect(distJs.total()).to.equal(100);
        });

    }); // end "_rewardsDist Function"

    describe("Rewards structures sum to 100", function () {

        it("RewardsDist", async function () {
            const distJs = new RewardsDist();
            distJs.updateFromTotal(100);

            expect(distJs.total()).to.equal(100);
        });

        it("ExtraRevenueDist", async function () {
            const distJs = new ExtraRevenueDist();
            distJs.updateFromTotal(100);

            expect(distJs.total()).to.equal(100);
        });

        it("OwnerCappedDistGenius", async function () {
            const distJs = new RewardsDist();
            distJs.updateFromTotal(100);

            expect(distJs.total()).to.equal(100);
        });

        it("OwnerRewardsDist", async function () {
            const distJs = new RewardsDist();
            distJs.updateFromTotal(100);

            expect(distJs.total()).to.equal(100);
        });
    }); // end "Rewards structures sum to 100"

// TODO -- notice trailing zeros on PHI_NPOW_7 for suggestion of rounding error
    describe("On-chain PHI_NPOW values match calculations", function () {
        // Set the precision to 50 decimal places
        Big.DP = 500;

        // Define the expected percentage values for PHI negative powers
        const phiValues = [
            { name: "PHI_NPOW_1", expected: PHI_NPOW_1 }, // 61.8%
            { name: "PHI_NPOW_2", expected: PHI_NPOW_2 }, // 38.1%
            { name: "PHI_NPOW_3", expected: PHI_NPOW_3 }, // 23.6%
            { name: "PHI_NPOW_4", expected: PHI_NPOW_4 }, // 14.5%
            { name: "PHI_NPOW_5", expected: PHI_NPOW_5 }, // 9.0%
            { name: "PHI_NPOW_6", expected: PHI_NPOW_6 }, // 5.6%
            { name: "PHI_NPOW_7", expected: PHI_NPOW_7 }, // 3.4%
        ];

        const precision = Big("1000000000000000000000000000"); // 10^27

        // Calculate PHI using Big for high precision
        const sqrt5 = Big(5).sqrt();
        const phi = Big(1).plus(sqrt5).div(2);

        // Calculate negative powers of PHI using Big
        const phiNegativePowers = [
            precision.div(phi),  // PHI^-1
            precision.div(phi).div(phi), // PHI^-2
            precision.div(phi).div(phi).div(phi), // PHI^-3
            precision.div(phi).div(phi).div(phi).div(phi), // PHI^-4
            precision.div(phi).div(phi).div(phi).div(phi).div(phi), // PHI^-5
            precision.div(phi).div(phi).div(phi).div(phi).div(phi).div(phi), // PHI^-6
            precision.div(phi).div(phi).div(phi).div(phi).div(phi).div(phi).div(phi), // PHI^-7
        ];


//        const PHI_NPOW_15 = precision.div(phi).div(phi).div(phi).div(phi).div(phi).div(phi).div(phi)
//             .div(phi).div(phi).div(phi).div(phi).div(phi).div(phi).div(phi); // PHI^-15



//        // Print out the phiNegativePowers
//        phiNegativePowers.forEach((value, index) => {
//            console.log(`PHI^-(${index + 1}): ${value.toFixed(27)}`);
//        });
//        console.log({phiValues});
//        console.log(PHI_NPOW_15.toFixed(27));

        phiValues.forEach((phiValue, index) => {
            it(`${phiValue.name} matches the expected value`, function () {
                const expectedValue = ethers.BigNumber.from(phiValue.expected);
                const calculatedValue = ethers.BigNumber.from(phiNegativePowers[index].round(0, Big.roundDown).toFixed());

                expect(calculatedValue).to.equal(expectedValue, `${phiValue.name} does not match`);
            });
        });

    }); // end "On-chain PHI_NPOW values match calculations"

}); // // end "Core Contract"


/*******************************************************************************
 *                                GRANTOR FUNCTIONS                            *
 *******************************************************************************/

/*******************************************************************************
 *                                CONTRACT GATED FUNCTIONS                     *
 *******************************************************************************/

/*******************************************************************************
 *                                UNGATED FUNCTIONS                            *
 *******************************************************************************/

/*******************************************************************************
 *                                INTERNAL FUNCTIONS                           *
 *******************************************************************************/
//function _extraRevenueDist(uint256 amount)
//function _rewardsDist(uint256 amount) pure returns(RewardsDist memory dist)

