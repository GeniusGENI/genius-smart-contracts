// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { WBSFunctions } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

DEVELOPMENT_MODE = true


describe("Calendar Contract", function () {
    let wMock, penContract;
    let owner, addr1, addr2, addrs;
    let snapshotId;

    const nullAddress = '0x0000000000000000000000000000000000000000';

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        // deploy all contracts

        // penalty contract
        const myContracts = await deployAll(false);
        penContract = myContracts.v1.penaltyContractV1;

        wMock = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/WeightedBySharesMock.sol:WeightedBySharesMock', {signer: owner});
        wMock = await wMock.deploy();
        await wMock.deployed();

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
        it("test 1", async function () {
            this.skip();
            await expect(0, "unimplemented").to.be.equal(1)
//            await expect(calendar.geniusDaySummaryStore(0)).not.to.be.reverted;
        });
    }); // end "Basic Tests"

    describe("Weight function", function () {
        for (let i = 0; i <= 100; i++) {
            it("Offchain calculations match", async function () {
                const expectedWeight = WBSFunctions.weight(i);
                const weight = await wMock.weight(i);

                await expect(weight, "weight mismatch").to.be.equal(expectedWeight)
            });
        }
    }); // end "Weight function"

    describe("WeightASM function", function () {
        for (let i = 0; i <= 100; i++) {
            it("Offchain calculations match", async function () {
                const expectedWeight = WBSFunctions.weight(i);
                const weight = await wMock.weightASM(i);

                await expect(weight, "weight mismatch").to.be.equal(expectedWeight)
            });
        }
    }); // end "Weight function"


    describe("Oom function", function () {
        for (let i = 0; i <= 24; i++) {
            for (let j = -1; j <= 1; j++) {
                // skip the only negative
                if (i==0 && j==-1) {
                  continue
                }
                const x = ethers.BigNumber.from("10").pow(i).add(j);
                it(`Offchain calculations match for 10^${i} + ${j}: ${x}`, async function () {
                    const expectedOom = j < 0 ? i-1 : i; // For BigNumber, we directly use 'i' as the expected OOM
                    const oom = await wMock.findOom(x);

                    expect(oom).to.equal(expectedOom);
                });
            }
        }
    }); // end "Oom function"

    describe("SharesPopulation", function () {
        for (let i = 0; i <= 24; i++) {
            it(`should inc/decrement population correctly for 10**${i}`, async function () {

                //////////////////////
                // Initial Setup

                const shares = ethers.BigNumber.from(10).pow(i);
                let index;
                const subIndex = i.toString().padStart(2, '0');

                if (i < 3){
                  index = "00";
                }
                else if (i < 6){
                  index = "03";
                }
                else if (i < 10){
                  index = "06";
                }
                else if (i < 15){
                  index = "10";
                }
                else {
                  index = "15";
                }


                //////////////////////
                // Increase population

                // increase population
                await wMock.incMinerPopulation(shares);

                // Access the correct field in the data structure
                let population = await wMock.sharesPopulation();
                let field = population[`_${index}`];
                let value = field[`_${subIndex}`];

                // expect correct increase in population structure
                expect(value, "sharesPopulation mismatch on inc").to.equal(1);

                // get total population
                let totalPopulation = await wMock.totalPopulation();

                // expect population to be 1 (tests are separate)
                expect(totalPopulation, "totalPopulation mismatch on inc").to.equal(1);


                //////////////////////
                // Decrease population

                // now decrease
                await wMock.decMinerPopulation(shares);

                // Access the correct field in the data structure
                population = await wMock.sharesPopulation();
                field = population[`_${index}`];
                value = field[`_${subIndex}`];


                // expect correct decrease in population structure
                expect(value, "sharesPopulation mismatch on dec").to.equal(0);

                // get total population
                totalPopulation = await wMock.totalPopulation();

                // expect population to be 1 (tests are separate)
                expect(totalPopulation, "totalPopulation mismatch on dec").to.equal(0);


            });
        } // end for loop

        it("should revert for 10**25", async function () {
            const shares = ethers.BigNumber.from(10).pow(25);
            await expect(wMock.incMinerPopulation(shares)).to.be.reverted;
        });
    });


    describe("percentile function", function () {
        it("population of zero returns 0", async function () {
            const population = 0;
            const shares = await wMock.percentile(population);
            await expect(shares).to.be.equal(0)
        });

        // TODO -- same results when shares = 1 or shares = 10
        // make sure we clarify expectations
        describe("percentile correct", function () {
            let mySnapshot = null;
            // 2nd snapshot did not work, so brute forcing each time
            beforeEach(async function () {
                // create a population with one in each slot
                    for (let i = 0; i <= 24; i++) {
                        // increase population
                        const shares = ethers.BigNumber.from(10).pow(i);
                        await wMock.incMinerPopulation(shares);
                    }
            });

            for (let i = 0; i <= 24; i++) {
                const shares = ethers.BigNumber.from(10).pow(i);
                it(`order ${i} should be ${i}/25th percentile`, async function () {
                    const percentile = await wMock.percentile(shares);

                    await expect(percentile).to.be.equal(100*i/25);
                });
            }
        }); // end "percentile correct"
    }); // end "percentile function"


    // TO run this, you need to comment out the gate in penalty.incMinerPopulation
    describe("percentile function from Penalty contract", function () {
        it("population of zero returns 0", async function () {
            const population = 0;
            const shares = await penContract.getPercentile(population);
            await expect(shares).to.be.equal(0)
        });

        describe("percentile correct", function () {
            let mySnapshot = null;
            // 2nd snapshot did not work, so brute forcing each time
            beforeEach(async function () {
                // create a population with one in each slot
                    for (let i = 0; i <= 24; i++) {
                        // increase population
                        const shares = ethers.BigNumber.from(10).pow(i);
                        await penContract.incMinerPopulation(shares);
                    }
            });

            for (let i = 0; i <= 24; i++) {
                const shares = ethers.BigNumber.from(10).pow(i);
                it(`order ${i} should be ${i}/25th percentile`, async function () {
//                    const percentile = await penContract.percentile(shares);
                    const percentile = await penContract.getPercentile(shares);
                    await expect(percentile).to.be.equal(100*i/25);
                });
            }
        }); // end "percentile correct"
    }); // end "percentile function"



}); // // end "Calendar Contract"



