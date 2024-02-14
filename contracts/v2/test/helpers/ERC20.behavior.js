const { ethers } = require('hardhat');
const { expect } = require('chai');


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
function shouldBehaveLikeERC20() {
  let smallAmount;
  beforeEach(async function () {
    [this.owner, this.recipient, this.other] = this.accounts;
    this.smallAmount = (await this.token.balanceOf(this.owner.address)).div(1000);
  });
//[owner, holder, recipient, other]
    describe("ERC20 Compliance", function () {
        describe("ERC20 Standard Properties", function () {
            it("has a name function", async function () {
                let name = await this.token.name();
                let isValid = typeof name === 'string' && name.length > 0;

                expect(isValid).to.be.true;
            });


            it("has a symbol", async function () {
                let symbol = await this.token.symbol();
                let isValid = typeof symbol === 'string' && symbol.length > 0;

                expect(isValid).to.be.true;
            });

            it("has decimals above 0", async function () {
                let decimals = await this.token.decimals();
                // force as big number
                decimals = ethers.BigNumber.from(decimals);
                let isNonNegInteger = decimals.gte(0);

                expect(isNonNegInteger).to.be.true;
            });
          });

        describe("totalSupply", function () {
            it("returns the initial supply", async function () {
                let totalSupply = await this.token.totalSupply();
                totalSupply = ethers.BigNumber.from(totalSupply);
                let isPositive = totalSupply.gt(0);

                expect(isPositive).to.be.true;
            });
        });

        describe("balanceOf", function () {
            it("returns zero for accounts with no tokens", async function () {
                const account = this.other; // Assuming this is an account with no tokens
                expect(await this.token.balanceOf(account.address)).to.equal(0);
            });

            // todo -- this has issues for ERC1618 when there is mining supply
            it("returns the correct balance for the token owner", async function () {
                const ownerBalance = await this.token.balanceOf(this.owner.address);
                expect(ownerBalance).to.equal(await this.token.totalSupply());
            });
        });

        describe("transfer", function () {
            it("can transfer tokens between accounts", async function () {
                const amount = this.smallAmount; // Transfer 100 tokens
                await this.token.transfer(this.recipient.address, amount);
                const recipientBalance = await this.token.balanceOf(this.recipient.address);

                expect(recipientBalance).to.equal(amount);
            });

            it("emits a Transfer event on successful transfers", async function () {
                const amount = this.smallAmount; // Transfer 100 tokens
                await expect(this.token.transfer(this.recipient.address, amount))
                    .to.emit(this.token, "Transfer")
                    .withArgs(this.owner.address, this.recipient.address, amount);
            });

            it("cannot transfer more tokens than the sender's balance", async function () {
                const senderBalance = await this.token.balanceOf(this.owner.address);
                const amount = senderBalance.add(1); // Attempt to transfer more than the balance
                await expect(this.token.transfer(this.recipient.address, amount))
                    .to.be.reverted; // Adjust the error message based on your contract
            });
          });

        describe("approve", function () {
            it("allows a spender to withdraw tokens up to the approved amount", async function () {
                const amount = this.smallAmount; // Approve 500 tokens
                await this.token.approve(this.recipient.address, amount, { from: this.owner.address });
                const allowance = await this.token.allowance(this.owner.address, this.recipient.address);
                expect(allowance).to.equal(amount);
            });

            it("emits an Approval event on successful approval", async function () {
                const amount = this.smallAmount; // Approve 500 tokens
                await expect(this.token.approve(this.recipient.address, amount, { from: this.owner.address }))
                    .to.emit(this.token, "Approval")
                    .withArgs(this.owner.address, this.recipient.address, amount);
            });
        });

        describe("transferFrom", function () {
            it("can transfer tokens on behalf of the owner when approved", async function () {
                const amount = ethers.utils.parseUnits("300", 18); // Transfer 300 tokens
                await this.token.approve(this.recipient.address, amount, { from: this.owner.address });
                await this.token.connect(this.recipient).transferFrom(this.owner.address, this.recipient.address, amount);

                const recipientBalance = await this.token.balanceOf(this.recipient.address);
                expect(recipientBalance).to.equal(amount);
            });

            it("cannot transfer more than the approved amount", async function () {
                const approveAmount = this.smallAmount;
                const transferAmount = approveAmount.add(1); // Attempt to transfer more than approved
                await this.token.approve(this.recipient.address, approveAmount, { from: this.owner.address });

                await expect(this.token.connect(this.recipient).transferFrom(this.owner.address, this.recipient.address,
                 transferAmount))
                    .to.be.reverted;
            });
        });

        describe("allowance", function () {
            it("returns the correct allowance", async function () {
                const amount = this.smallAmount; // Set an allowance of 250 tokens
                await this.token.connect(this.owner).approve(this.recipient.address, amount);
                const allowance = await this.token.allowance(this.owner.address, this.recipient.address);
                expect(allowance).to.equal(amount);
            });
        });

        describe("Edge Cases", function () {
            it("allows over-approving tokens beyond the owner's balance", async function () {
                const ownerBalance = await this.token.balanceOf(this.owner.address);
                const overApproveAmount = ownerBalance.add(1);
                await expect(this.token.approve(this.recipient.address, overApproveAmount))
                    .to.emit(this.token, "Approval")
                    .withArgs(this.owner.address, this.recipient.address, overApproveAmount);
            });

            it("prevents transfers to the zero address", async function () {
                await expect(this.token.transfer(ethers.constants.AddressZero, this.smallAmount))
                    .to.be.reverted;
            });

            it("prevents approvals to the zero address", async function () {
                await expect(this.token.approve(ethers.constants.AddressZero, this.smallAmount))
                    .to.be.reverted;
            });

        });
    });

}

module.exports = {
  shouldBehaveLikeERC20
  };
