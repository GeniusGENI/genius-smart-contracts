const { ethers } = require('hardhat');
const { expect } = require('chai');
const { loadFixture } = require('@nomicfoundation/hardhat-network-helpers');
const { PANIC_CODES } = require('@nomicfoundation/hardhat-chai-matchers/panic');
require("@nomicfoundation/hardhat-chai-matchers");

const {
  shouldBehaveLikeERC20,
  shouldBehaveLikeERC20Transfer,
  shouldBehaveLikeERC20Approve,
} = require('../helpers/ERC20.behavior');


ATTACH_TO_LOCAL = false;

//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }, { Token: 'contracts/v2/contracts/ERC1618/ERC1618.sol:ERC1618', forcedApproval: true }];
//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }, { Token: 'contracts/v2/contracts/AssemblyERC20/AssemblyERC20.sol:AssemblyERC20' }];
//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }];
const TOKENS = [{ Token: 'contracts/v2/contracts/mocks/ERC1618Mock.sol:ERC1618Mock' }];

const name = 'My Token';
const symbol = 'MTKN';
const decimals = 9;
const initialSupply = BigInt(ethers.utils.parseUnits("1", 24));

async function attachContractByName(tokenName) {
    geniusContractGeniusTokenAddress = '0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f';

    let Contract, contract;
    switch (tokenName) {
        case "contracts/v2/contracts/Genius.sol:Genius":
            // Attach Genius
            Contract = await ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius");
            contract = await Contract.attach(geniusContractGeniusTokenAddress);
            break;
//        case "ERC721Token":
//            contractFactory = await ethers.getContractFactory("ERC721Token");
//            break;
//        // Add more cases for other token types
        default:
            throw new Error("Unsupported token type: " + tokenName);
    }

    contract = await Contract.attach(geniusContractGeniusTokenAddress);
    return contract;
}

describe('ERC20', function () {
  for (const { Token, forcedApproval } of TOKENS) {
    describe(Token, function () {
      const fixture = async () => {
        // this.accounts is used by shouldBehaveLikeERC20
        const accounts = await ethers.getSigners();
        let [owner, holder, recipient] = accounts;

        console.log("recipient: ")
        console.log(recipient)

        let token;

        if (ATTACH_TO_LOCAL){
            token = await attachContractByName(Token);
        }
        else{
            token = await ethers.deployContract(Token, [name, symbol]);
        }

        await token.transfer(holder.address, initialSupply);
//        await token.mint(holder, initialSupply);
        recipient = recipient.address;
        return { accounts, holder, recipient, token };
      };

      beforeEach(async function () {
        Object.assign(this, await loadFixture(fixture));
//        this.recipient = this.recipient.address;
        console.log("this.recipient");
        console.log(this.recipient)
      });

      shouldBehaveLikeERC20(initialSupply, { forcedApproval });

      it('has a name', async function () {
        expect(await this.token.name()).to.equal(name);
      });

      it('has a symbol', async function () {
        expect(await this.token.symbol()).to.equal(symbol);
      });

      it('has expected decimals', async function () {
        expect(await this.token.decimals()).to.equal(decimals);
      });

      describe('mint', function () {
        const value = 50n;
        it('rejects a null account', async function () {
          await expect(this.token.mint(ethers.ZeroAddress, value))
            .to.be.revertedWithCustomError(this.token, 'ERC20InvalidReceiver')
            .withArgs(ethers.ZeroAddress);
        });

        it('rejects overflow', async function () {
          console.log("IN OVERFLOW...")
          console.log(this.recipient)
          await expect(this.token.mint(this.recipient, ethers.MaxUint256)).to.be.revertedWithPanic(
            PANIC_CODES.ARITHMETIC_UNDER_OR_OVERFLOW,
          );
        });

        describe('for a non zero account', function () {
          beforeEach('minting', async function () {
            this.tx = await this.token.mint(this.recipient, value);
          });

          it('increments totalSupply', async function () {
            await expect(await this.token.totalSupply()).to.equal(initialSupply + value);
          });

          it('increments recipient balance', async function () {
            await expect(this.tx).to.changeTokenBalance(this.token, this.recipient, value);
          });

          it('emits Transfer event', async function () {
            await expect(this.tx).to.emit(this.token, 'Transfer').withArgs(ethers.ZeroAddress, this.recipient, value);
          });
        });
      });

      describe('_burn', function () {
        it('rejects a null account', async function () {
          await expect(this.token.burn(ethers.ZeroAddress, 1n))
            .to.be.revertedWithCustomError(this.token, 'ERC20InvalidSender')
            .withArgs(ethers.ZeroAddress);
        });

        describe('for a non zero account', function () {
          it('rejects burning more than balance', async function () {
            await expect(this.token.burn(this.holder, initialSupply + 1n))
              .to.be.revertedWithCustomError(this.token, 'ERC20InsufficientBalance')
              .withArgs(this.holder, initialSupply, initialSupply + 1n);
          });

          const describeBurn = function (description, value) {
            describe(description, function () {
              beforeEach('burning', async function () {
                this.tx = await this.token.burn(this.holder, value);
              });

              it('decrements totalSupply', async function () {
                expect(await this.token.totalSupply()).to.equal(initialSupply - value);
              });

              it('decrements holder balance', async function () {
                await expect(this.tx).to.changeTokenBalance(this.token, this.holder, -value);
              });

              it('emits Transfer event', async function () {
                await expect(this.tx).to.emit(this.token, 'Transfer').withArgs(this.holder, ethers.ZeroAddress, value);
              });
            });
          };

          describeBurn('for entire balance', initialSupply);
          describeBurn('for less value than balance', initialSupply - 1n);
        });
      });

      describe('_update', function () {
        const value = 1n;

        beforeEach(async function () {
          this.totalSupply = await this.token.totalSupply();
        });

        it('from is the zero address', async function () {
          const tx = await this.token.update(ethers.ZeroAddress, this.holder, value);
          await expect(tx).to.emit(this.token, 'Transfer').withArgs(ethers.ZeroAddress, this.holder, value);

          expect(await this.token.totalSupply()).to.equal(this.totalSupply + value);
          await expect(tx).to.changeTokenBalance(this.token, this.holder, value);
        });

        it('to is the zero address', async function () {
          const tx = await this.token.update(this.holder, ethers.ZeroAddress, value);
          await expect(tx).to.emit(this.token, 'Transfer').withArgs(this.holder, ethers.ZeroAddress, value);

          expect(await this.token.totalSupply()).to.equal(this.totalSupply - value);
          await expect(tx).to.changeTokenBalance(this.token, this.holder, -value);
        });

        describe('from and to are the same address', function () {
          it('zero address', async function () {
            const tx = await this.token.update(ethers.ZeroAddress, ethers.ZeroAddress, value);
            await expect(tx).to.emit(this.token, 'Transfer').withArgs(ethers.ZeroAddress, ethers.ZeroAddress, value);

            expect(await this.token.totalSupply()).to.equal(this.totalSupply);
            await expect(tx).to.changeTokenBalance(this.token, ethers.ZeroAddress, 0n);
          });

          describe('non zero address', function () {
            it('reverts without balance', async function () {
              await expect(this.token.update(this.recipient, this.recipient, value))
                .to.be.revertedWithCustomError(this.token, 'ERC20InsufficientBalance')
                .withArgs(this.recipient, 0n, value);
            });

            it('executes with balance', async function () {
              const tx = await this.token.update(this.holder, this.holder, value);
              await expect(tx).to.changeTokenBalance(this.token, this.holder, 0n);
              await expect(tx).to.emit(this.token, 'Transfer').withArgs(this.holder, this.holder, value);
            });
          });
        });
      });

      describe('_transfer', function () {
        beforeEach(function () {
          this.transfer = this.token.transfer;
        });

        shouldBehaveLikeERC20Transfer(initialSupply);

        it('reverts when the sender is the zero address', async function () {
          await expect(this.token.transfer(ethers.ZeroAddress, this.recipient, initialSupply))
            .to.be.revertedWithCustomError(this.token, 'ERC20InvalidSender')
            .withArgs(ethers.ZeroAddress);
        });
      });

      describe('_approve', function () {
        beforeEach(function () {
          this.approve = this.token.approve;
        });

        shouldBehaveLikeERC20Approve(initialSupply);

        it('reverts when the owner is the zero address', async function () {
          await expect(this.token.approve(ethers.ZeroAddress, this.recipient, initialSupply))
            .to.be.revertedWithCustomError(this.token, 'ERC20InvalidApprover')
            .withArgs(ethers.ZeroAddress);
        });
      });
    });
  }
});
