const { ethers } = require('hardhat');
const { expect } = require('chai');
const { shouldBehaveLikeERC20 } = require('./ERC20.behavior');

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

                it("ERC is 1618", async function () {
                    let myVal = await this.token.erc();
                    expect(myVal).to.be.equal(1618);
                });

            }); // end basic values

            describe("Functions exist but are restricted", function () {
                it("mintMining", async function () {
                    await expect(this.token.mintMining(this.smallAmount)).to.be.revertedWith("ERC1618MustUseMiningAccount");
                });

                it("burnMining", async function () {
                    await expect(this.token.burnMining(this.smallAmount)).to.be.revertedWith("ERC1618MustUseMiningAccount");
                });

                it("NOT_A_FUNCTION", async function () {
                    await expect(this.token.NOT_A_FUNCTION()).to.be.revertedWith("ERC1618MustUseMiningAccount");
                });

                it("NOT_A_FUNCTION", async function () {
                    await expect(this.token.NOT_A_FUNCTION()).to.be.revertedWith("ERC1618MustUseMiningAccount");
                });

            }); // end basic values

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
        }); // end 'Functionality separate from ERC20'
    }); // end 'ERC1618 Compliance'
} // end 'shouldBehaveLikeERC1618'

module.exports = {
  shouldBehaveLikeERC1618
  };
