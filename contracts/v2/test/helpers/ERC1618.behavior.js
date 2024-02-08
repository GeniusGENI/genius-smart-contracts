const { ethers } = require('hardhat');
const { expect } = require('chai');
const { shouldBehaveLikeERC20 } = require('./ERC20.behavior');
const { ERC1618Supply } = require('../../utils/structures.js');

/**
 * This function tests the compliance of a contract with the ERC20 standard.
 * It expects the following preconditions to be met for the tests to execute properly:
 *
 * 1. State Expectations:
 *    - The state (referred to by "this" within the function) is expected to have an 'accounts' array and a 'token' object.
 *    - The 'accounts' array should contain at least one account, with the first account being considered the token owner for the purpose of these tests.
 *    - The 'token' object should be an instance of the ERC20 token contract being tested.
 *
 * 2. Ownership and Token Balance:
 *    - The first account in the 'accounts' array (owner) is expected to own a substantial amount of tokens, specifically more than 100 tokens.
 *      This ensures that there are enough tokens available for transfer, approval, and allowance tests.
 *
 * Ensuring these conditions are met before running the tests will help in evaluating the ERC20 compliance of the contract effectively.
 */
function shouldBehaveLikeERC1618(initialSupply, opts = {}) {
  let smallAmount;
  beforeEach(async function () {
    [this.owner, this.recipient, this.other] = this.accounts;
    this.smallAmount = (await this.token.balanceOf(this.owner.address)).div(100);
  });

    describe("ERC1618 Compliance", function () {

        // ERC20 compatible
        shouldBehaveLikeERC20(initialSupply);

        describe("Functionality separate from ERC20", function () {
            const arbTokenAddress = '0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48';

            describe("Basic values", function () {
                describe("The Three special accounts exist as public variables", function () {
                    it("ERC1618_EXILED_ACCOUNT is a valid address", async function () {
                        let myVal = await this.token.ERC1618_EXILED_ACCOUNT();
                        expect(ethers.utils.isAddress(myVal)).to.be.true;
                    });

                    it("MINING_ACCOUNT  is a valid address", async function () {
                        let myVal = await this.token.MINING_ACCOUNT();
                        expect(ethers.utils.isAddress(myVal)).to.be.true;
                    });

                    it("NULL_ACCOUNT  is a valid address", async function () {
                        let myVal = await this.token.NULL_ACCOUNT();
                        expect(ethers.utils.isAddress(myVal)).to.be.true;
                    });
                });
                describe("View functions", function () {
                    describe("No parameter", function () {
                        // Covered by ERC20 tests:
                        //      totalSupply
                        //      balanceOf
                        //      allowance

                        it("ERC is 1618", async function () {
                            let myVal = await this.token.erc();
                            expect(myVal).to.be.equal(1618);
                        });

                        it("maxMining is positive number", async function () {
                            let myVal = await this.token.maxMining();
                            myVal = ethers.BigNumber.from(myVal); // force as big number
                            let isPositive = myVal.gt(0);
                            expect(isPositive).to.be.true;
                        });

                        it("maxSupply produces valid number", async function () {
                            let myVal = await this.token.maxSupply();
                            myVal = ethers.BigNumber.from(myVal); // force as big number
                            let isPositive = myVal.gt(0);
                            expect(isPositive).to.be.true;
                        });

                        describe("Supply", function () {
                            it("supply produces valid number", async function () {
                                let mySupply = new ERC1618Supply(...(await this.token.supply()));
                                let isNonNegative;

                                isNonNegative = mySupply.genius.gte(0);
                                expect(isNonNegative).to.be.true;

                                isNonNegative = mySupply.mining.gte(0);
                                expect(isNonNegative).to.be.true;

                                isNonNegative = mySupply.exiled.gte(0);
                                expect(isNonNegative).to.be.true;
                            });
                        });

                        it("virtualSupply produces valid number", async function () {
                            let myVal = await this.token.virtualSupply();
                            myVal = ethers.BigNumber.from(myVal); // force as big number
                            let isNoneNegative = myVal.gte(0);
                            expect(isNoneNegative).to.be.true;
                        });

                        it("circulatingSupply produces valid number", async function () {
                            let myVal = await this.token.circulatingSupply();
                            myVal = ethers.BigNumber.from(myVal); // force as big number
                            let isNoneNegative = myVal.gte(0);
                            expect(isNoneNegative).to.be.true;
                        });

                        it("miningSupply produces valid number", async function () {
                            let myVal = await this.token.miningSupply();
                            myVal = ethers.BigNumber.from(myVal); // force as big number
                            let isNoneNegative = myVal.gte(0);
                            expect(isNoneNegative).to.be.true;
                        });

                        it("exiledSupply produces valid number", async function () {
                            let myVal = await this.token.exiledSupply();
                            myVal = ethers.BigNumber.from(myVal); // force as big number
                            let isNoneNegative = myVal.gte(0);
                            expect(isNoneNegative).to.be.true;
                        });

                        it("entireSupply produces valid number", async function () {
                            let myVal = await this.token.entireSupply();
                            myVal = ethers.BigNumber.from(myVal); // force as big number
                            let isPositive = myVal.gte(0);
                            expect(isPositive).to.be.true;
                        });
                    }); // end no parameter

                    describe("Token as parameter", function () {
                        it("fdmc produces valid number", async function () {
                            let myVal = await this.token.fdmc(arbTokenAddress);
                            // force as big number
                            myVal = ethers.BigNumber.from(myVal);
                            let isNonNegInteger = myVal.gte(0);

                            expect(isNonNegInteger).to.be.true;
                        });

                        it("marketcap produces valid number", async function () {
                            let myVal = await this.token.marketcap(arbTokenAddress);
                            // force as big number
                            myVal = ethers.BigNumber.from(myVal);
                            let isNonNegInteger = myVal.gte(0);

                            expect(isNonNegInteger).to.be.true;
                        });

                        it("price produces valid number", async function () {
                            let myVal = await this.token.price(arbTokenAddress);
                            // force as big number
                            myVal = ethers.BigNumber.from(myVal);
                            let isNonNegInteger = myVal.gte(0);

                            expect(isNonNegInteger).to.be.true;
                        });

                        it("tvl produces valid number", async function () {
                            let myVal = await this.token.tvl(arbTokenAddress);
                            // force as big number
                            myVal = ethers.BigNumber.from(myVal);
                            let isNonNegInteger = myVal.gte(0);

                            expect(isNonNegInteger).to.be.true;
                        });
                    }); /// end Token as a parameter Functions
                }); // end view functions
            }); // end basic values
            describe("Utility functions", function () {
                        // Covered by ERC20 tests:
                        //      transfer
                        //      approve
                        //      transferFrom
                describe("Permissioned and inaccessible to wallets", function () {
                    it("mintMining", async function () {
                        await expect(this.token.mintMining(this.smallAmount)).to.be.revertedWith("ERC1618MustUseMiningAccount");
                    });

                    it("burnMining", async function () {
                        await expect(this.token.burnMining(this.smallAmount)).to.be.revertedWith("ERC1618MustUseMiningAccount");
                    });
                }); // end  Permissioned and inaccessible to wallets

                describe("TO_BE_CATEGORIZED", function () {
                    //    function transferAll(address to) external returns(bool);
                    //    function batchTx(BatchTx[] calldata txs) external returns(bool);
                    //    function transferAllFrom(address from, address to) external returns(bool);
                    it("burnMining", async function () {
                        expect(0, "test not yet implemented").to.equal(1);
                    });
                }); // end  TO_BE_CATEGORIZED
            }); // end Utility functions
        }); // end 'Functionality separate from ERC20'
    }); // end 'ERC1618 Compliance'
} // end 'shouldBehaveLikeERC1618'

module.exports = {
  shouldBehaveLikeERC1618
  };







//
//TEST MUST COVER:
//
//No Parameter:
//
//erc
//name
//symbol
//decimals
//maxMining
//supply
//virtualSupply
//totalSupply
//circulatingSupply
//miningSupply
//exiledSupply
//maxSupply
//entireSupply
//
//
//Take token as parameter:
//
//price
//marketcap
//fdmc
//tvl
//
//
//Take token as parameter:
//
//balanceOf
//
//
//Misc:
//
//    function transfer(address to, uint256 value) external returns(bool);
//    function transferAll(address to) external returns(bool);
//    function batchTx(BatchTx[] calldata txs) external returns(bool);
//    function mintMining(uint256 value) external;
//    function burnMining(uint256 value) external;
//    function allowance(address owner, address spender) external view returns(uint256);
//    function approve(address spender, uint256 value) external returns(bool);
//    function transferFrom(address from, address to, uint256 value)
//    function transferAllFrom(address from, address to) external returns(bool);
//
//
//
//
//
//
//




