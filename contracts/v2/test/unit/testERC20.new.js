const { ethers } = require('hardhat');
const { expect } = require('chai');
const { loadFixture } = require('@nomicfoundation/hardhat-network-helpers');
const { PANIC_CODES } = require('@nomicfoundation/hardhat-chai-matchers/panic');
//require("@nomicfoundation/hardhat-chai-matchers");

const {
  shouldBehaveLikeERC20
} = require('../helpers/ERC20.behavior');


ATTACH_TO_LOCAL = false;

//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }, { Token: 'contracts/v2/contracts/ERC1618/ERC1618.sol:ERC1618', forcedApproval: true }];
//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }, { Token: 'contracts/v2/contracts/AssemblyERC20/AssemblyERC20.sol:AssemblyERC20' }];
//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }];
const TOKENS = [{ Token: 'contracts/v2/contracts/mocks/ERC1618Mock.sol:ERC1618Mock' }];

const name = 'MyMock';
const symbol = 'MTKN';
const decimals = 9;
const initialSupply = BigInt(ethers.utils.parseUnits("1", 24));


describe("ERC20: MyToken", function () {
  let smallAmount;
  for (const { Token, forcedApproval } of TOKENS) {
    describe(Token, function () {
      const fixture = async () => {
        const accounts = await ethers.getSigners();
//        let [owner, recipient, other] = accounts;

        let token;

        if (ATTACH_TO_LOCAL){
            token = await attachContractByName(Token);
        }
        else{
            token = await ethers.deployContract(Token, [name, symbol]);
        }

//        return { owner, accounts, recipient, other, token, smallAmount };
        return { accounts, token };
      };

      beforeEach(async function () {
        Object.assign(this, await loadFixture(fixture));
      });

      shouldBehaveLikeERC20(initialSupply);

//      describe("ERC20 Standard Properties", function () {
//        it("has a name function", async function () {
//            let name = await this.token.name();
//            let isValid = typeof name === 'string' && name.length > 0;
//        });
//
//        it("has a symbol", async function () {
//            let symbol = await this.token.symbol();
//            let isValid = typeof symbol === 'string' && symbol.length > 0;
//        });
//
//        // todo -- it is possible that this fails with high decimals values,
//        it("has decimals above 0", async function () {
//            let decimals = await this.token.decimals();
//            // force as big number
//            decimals = ethers.BigNumber.from(decimals);
//            let isNonNegInteger = decimals.gte(0);
//
//            expect(isNonNegInteger).to.be.true;
//        });
//      });
//
//    describe("totalSupply", function () {
//        it("returns the initial supply", async function () {
//            let totalSupply = await this.token.totalSupply();
//            totalSupply = ethers.BigNumber.from(totalSupply);
//            let isPositive = totalSupply.gt(0);
//
//            expect(isPositive).to.be.true;
//        });
//    });
//
//    describe("balanceOf", function () {
//        it("returns zero for accounts with no tokens", async function () {
//            const account = this.other; // Assuming this is an account with no tokens
//            expect(await this.token.balanceOf(account.address)).to.equal(0);
//        });
//
//        it("returns the correct balance for the token owner", async function () {
//            const ownerBalance = await this.token.balanceOf(this.owner.address);
//            expect(ownerBalance).to.equal(await this.token.totalSupply());
//        });
//    });
//
//    describe("transfer", function () {
//        it("can transfer tokens between accounts", async function () {
//            const amount = this.smallAmount; // Transfer 100 tokens
//            await this.token.transfer(this.recipient.address, amount);
//            const recipientBalance = await this.token.balanceOf(this.recipient.address);
//            expect(recipientBalance).to.equal(amount);
//        });
//
//        it("emits a Transfer event on successful transfers", async function () {
//            const amount = this.smallAmount; // Transfer 100 tokens
//            await expect(this.token.transfer(this.recipient.address, amount))
//                .to.emit(this.token, "Transfer")
//                .withArgs(this.owner.address, this.recipient.address, amount);
//        });
//
//        it("cannot transfer more tokens than the sender's balance", async function () {
//            const senderBalance = await this.token.balanceOf(this.owner.address);
//            const amount = senderBalance.add(1); // Attempt to transfer more than the balance
//            await expect(this.token.transfer(this.recipient.address, amount))
//                .to.be.reverted; // Adjust the error message based on your contract
//        });
//      });
//
//    describe("approve", function () {
//        it("allows a spender to withdraw tokens up to the approved amount", async function () {
//            const amount = this.smallAmount; // Approve 500 tokens
//            await this.token.approve(this.recipient.address, amount, { from: this.owner.address });
//            const allowance = await this.token.allowance(this.owner.address, this.recipient.address);
//            expect(allowance).to.equal(amount);
//        });
//
//        it("emits an Approval event on successful approval", async function () {
//            const amount = this.smallAmount; // Approve 500 tokens
//            await expect(this.token.approve(this.recipient.address, amount, { from: this.owner.address }))
//                .to.emit(this.token, "Approval")
//                .withArgs(this.owner.address, this.recipient.address, amount);
//        });
//    });
//
//    describe("transferFrom", function () {
//        it("can transfer tokens on behalf of the owner when approved", async function () {
//            const amount = ethers.utils.parseUnits("300", 18); // Transfer 300 tokens
//            await this.token.approve(this.recipient.address, amount, { from: this.owner.address });
//            await this.token.connect(this.recipient).transferFrom(this.owner.address, this.recipient.address, amount);
//
//            const recipientBalance = await this.token.balanceOf(this.recipient.address);
//            expect(recipientBalance).to.equal(amount);
//        });
//
//        it("cannot transfer more than the approved amount", async function () {
//            const approveAmount = this.smallAmount;
//            const transferAmount = approveAmount.add(1); // Attempt to transfer more than approved
//            await this.token.approve(this.recipient.address, approveAmount, { from: this.owner.address });
//
//            await expect(this.token.connect(this.recipient).transferFrom(this.owner.address, this.recipient.address,
//             transferAmount))
//                .to.be.reverted;
//        });
//    });
//
//    describe("allowance", function () {
//        it("returns the correct allowance", async function () {
//            const amount = this.smallAmount; // Set an allowance of 250 tokens
//            await this.token.connect(this.owner).approve(this.recipient.address, amount);
//            const allowance = await this.token.allowance(this.owner.address, this.recipient.address);
//            expect(allowance).to.equal(amount);
//        });
//    });
//
//    describe("Edge Cases", function () {
//        it("allows over-approving tokens beyond the owner's balance", async function () {
//            const ownerBalance = await this.token.balanceOf(this.owner.address);
//            const overApproveAmount = ownerBalance.add(1);
//            await expect(this.token.approve(this.recipient.address, overApproveAmount))
//                .to.emit(this.token, "Approval")
//                .withArgs(this.owner.address, this.recipient.address, overApproveAmount);
//        });
//
//        it("prevents transfers to the zero address", async function () {
//            await expect(this.token.transfer(ethers.constants.AddressZero, this.smallAmount))
//                .to.be.reverted;
//        });
//
//        it("prevents approvals to the zero address", async function () {
//            await expect(this.token.approve(ethers.constants.AddressZero, this.smallAmount))
//                .to.be.reverted;
//        });
//
//    });


    });
  }
});
