const { ethers } = require('hardhat');
const { expect } = require('chai');
const { shouldBehaveLikeERC20 } = require('./ERC20.behavior');
const { ERC1618Supply } = require('../../utils/structures.js');
const { NULL_ADDRESS } = require('../../utils/constants.js');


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
 *    - The first account in the 'accounts' array (owner) is expected to own a substantial amount of tokens, specifically more than 1000 tokens.
 *      This ensures that there are enough tokens available for transfer, approval, and allowance tests.
 *
 * Ensuring these conditions are met before running the tests will help in evaluating the ERC20 compliance of the contract effectively.
 */
function shouldBehaveLikeERC1618(initialSupply, token, accounts, snapshotId, opts = {}) {
  let smallAmount;

    /**
     * @dev We are expecting the following values in state
     * this.accounts --> array of accounts (not addresses)
     * this.token --> token contract
     * this.exiledAccount --> exiled account
     * this.miningAccount --> mining account
     * this.nullAccount --> null account
     */
    beforeEach(async function () {
      [this.owner, this.recipient, this.other] = this.accounts;
      this.smallAmount = (await this.token.balanceOf(this.owner.address)).div(1000);
    });

    const arbTokenAddress = '0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48';

    // ERC20 compatible
    shouldBehaveLikeERC20(initialSupply);

    describe("Basic values", function () {
        describe("The Three special accounts exist as public variables", function () {
            // todo -- determine name. Currently  ERC1618_EXILED_ACCOUNT and EXILED_ACCOUNT both exist
            // suggestion: move to only EXILED_ACCOUNT
            it("ERC1618_EXILED_ACCOUNT is a valid address", async function () {
                let myVal = await this.token.ERC1618_EXILED_ACCOUNT();
                expect(ethers.utils.isAddress(myVal)).to.be.true;
            });

            it("EXILED_ACCOUNT is a valid address", async function () {
                let myVal = await this.token.EXILED_ACCOUNT();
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

            describe("Certain Values are not accessible", function () {
                it("should not allow external access to internal functions", async function () {
                    const fNames = ["OVERAGE_MASK_GENIUS", "OVERAGE_MASK_MINING", "OVERAGE_MASK_EXILED",
                                    "OVERAGE_BITS", "OVERAGE_BITS_GENIUS", "OVERAGE_BITS_MINING",
                                    "OVERAGE_BITS_EXILED", "OVERAGE_BITS_EXILED", "OVERAGE_BITS_POSITION_MINING",
                                    "OVERAGE_BITS_POSITION_EXILED"
                                   ];

                    for (const funcName of fNames) {
                        try {
                            await this.token[funcName]();
                            throw new Error(`Function ${funcName} did not throw an error as expected`);
                        } catch (error) {
                            expect(error.message).to.include("is not a function"); // Check for a specific error message indicating the function does not exist
                        }
                    }
                });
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

                describe("maxSupply", function () {
                    it("maxSupply produces valid number", async function () {
                        let maxSupply = await this.token.maxSupply();
                        maxSupply = ethers.BigNumber.from(maxSupply); // force as big number
                        let isNoneNegative = maxSupply.gte(0);
                        expect(isNoneNegative).to.be.true;
                    });

                    it("maxSupply == s.genius + s.mining - virtualSupply() + s.exiled", async function () {
                        let maxSupply = await this.token.maxSupply();
                        let mySupply = new ERC1618Supply(...(await this.token.supply()));
                        let virtualSupply = await this.token.virtualSupply();
                        virtualSupply = ethers.BigNumber.from(virtualSupply); // force as big number
                        maxSupply = ethers.BigNumber.from(maxSupply); // force as big number

                        expect(maxSupply).to.be.equal(mySupply.total().sub(virtualSupply));
                    });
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
                    let virtualSupply = await this.token.virtualSupply();
                    virtualSupply = ethers.BigNumber.from(virtualSupply); // force as big number
                    let isNoneNegative = virtualSupply.gte(0);
                    expect(isNoneNegative).to.be.true;
                });

                describe("totalSupply", function () {
                    it("totalSupply produces valid number", async function () {
                        let totalSupply = await this.token.totalSupply();
                        totalSupply = ethers.BigNumber.from(totalSupply); // force as big number
                        let isNoneNegative = totalSupply.gte(0);
                        expect(isNoneNegative).to.be.true;
                    });

                    it("totalSupply == s.genius + s.mining - virtualSupply", async function () {
                        let totalSupply = await this.token.totalSupply();
                        totalSupply = ethers.BigNumber.from(totalSupply); // force as big number

                        let mySupply = new ERC1618Supply(...(await this.token.supply()));

                        let virtualSupply = await this.token.virtualSupply();
                        virtualSupply = ethers.BigNumber.from(virtualSupply); // force as big number

                        expect(mySupply.genius.add(mySupply.mining).sub(virtualSupply)).to.be.equal(totalSupply);
                    });
                });

                describe("circulatingSupply", function () {
                    it("circulatingSupply produces valid number", async function () {
                        let circulatingSupply = await this.token.circulatingSupply();
                        circulatingSupply = ethers.BigNumber.from(circulatingSupply); // force as big number
                        let isNoneNegative = circulatingSupply.gte(0);
                        expect(isNoneNegative).to.be.true;
                    });

                    it("circulatingSupply == totalSupply", async function () {
                        let totalSupply = await this.token.totalSupply();
                        let circulatingSupply = await this.token.circulatingSupply();
                        expect(totalSupply).to.be.equal(circulatingSupply);
                    });
                });

                describe("miningSupply", function () {
                    it("miningSupply produces valid number", async function () {
                        let miningSupply = await this.token.miningSupply();
                        miningSupply = ethers.BigNumber.from(miningSupply); // force as big number
                        let isNoneNegative = miningSupply.gte(0);
                        expect(isNoneNegative).to.be.true;
                    });

                    it("miningSupply == s.mining", async function () {
                        let miningSupply = await this.token.miningSupply();
                        miningSupply = ethers.BigNumber.from(miningSupply); // force as big number

                        let mySupply = new ERC1618Supply(...(await this.token.supply()));

                        expect(miningSupply).to.be.equal(mySupply.mining);
                    });
               });


                describe("exiledSupply", function () {
                    it("exiledSupply produces valid number", async function () {
                        let exiledSupply = await this.token.exiledSupply();
                        exiledSupply = ethers.BigNumber.from(exiledSupply); // force as big number
                        let isNoneNegative = exiledSupply.gte(0);
                        expect(isNoneNegative).to.be.true;
                    });

                    it("exiledSupply ==  s.exiled", async function () {
                        let exiledSupply = await this.token.exiledSupply();
                        exiledSupply = ethers.BigNumber.from(exiledSupply); // force as big number

                        let mySupply = new ERC1618Supply(...(await this.token.supply()));

                        expect(exiledSupply).to.be.equal(mySupply.exiled);
                    });
               });

                describe("entireSupply", function () {
                    it("entireSupply produces valid number", async function () {
                        let entireSupply = await this.token.entireSupply();
                        entireSupply = ethers.BigNumber.from(entireSupply); // force as big number
                        let isNoneNegative = entireSupply.gte(0);
                        expect(isNoneNegative).to.be.true;
                    });

                    it("entireSupply ==  s.genius + s.mining + s.exiled", async function () {
                        let entireSupply = await this.token.entireSupply();
                        entireSupply = ethers.BigNumber.from(entireSupply); // force as big number

                        let mySupply = new ERC1618Supply(...(await this.token.supply()));

                        expect(entireSupply).to.be.equal(mySupply.total());
                    });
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

    // these are somewhat inaccessible and so we wont test
//        describe("Not to system", function () {
//                it("Can't ... ", async function () {
//                    await expect(this.token.mintMining(this.smallAmount)).to.be.revertedWith("ERC1618InvalidReceiver");
//                });
//        }); // Not too system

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
            describe("transfer", function () {
                // todo -- clarify if this is wanted/enforced
                it("can not transfer to self", async function () {
                    await expect(this.token.transfer(this.owner.address, this.smallAmount)).to.be.reverted;
                });
                it("can not transfer to null", async function () {
                    await expect(this.token.transfer(NULL_ADDRESS, this.smallAmount)).to.be.reverted;
                });
                it("can not transfer to NULL_ACCOUNT", async function () {
                    let NULL_ACCOUNT = await this.token.NULL_ACCOUNT();
                    await expect(this.token.transfer(NULL_ACCOUNT, this.smallAmount)).to.be.reverted;
                });
                it("can transfer 0 balance", async function () {
                    const initialBalance = await this.token.balanceOf(this.owner.address);
                    await this.token.transfer(this.other.address, 0);
                    const finalBalance = await this.token.balanceOf(this.owner.address);

                    expect(initialBalance).to.be.equal(finalBalance);
                });
                it("can transfer 6x smallAmount", async function () {
                    const initialBalance = await this.token.balanceOf(this.owner.address);
                    await this.token.transfer(this.other.address, this.smallAmount.mul(6));
                    const finalBalance = await this.token.balanceOf(this.owner.address);

                    expect(initialBalance.sub(this.smallAmount.mul(6))).to.be.equal(finalBalance);
                });
            });

            it("transferAll transfers all", async function () {
                const initialBalance = await this.token.balanceOf(this.owner.address);
                expect(initialBalance.gt(0)).to.be.true;

                await this.token.transferAll(this.other.address);

                const finalBalance = await this.token.balanceOf(this.owner.address);
                expect(finalBalance).to.be.equal(0);
            });

            describe("transferAllFrom", function () {
                it("can transfer tokens on behalf of the owner when approved", async function () {
                    const amount = this.smallAmount;
                    const initialBalance = await this.token.balanceOf(this.recipient.address);
                    await this.token.approve(this.recipient.address, amount, { from: this.owner.address });
                    await this.token.connect(this.recipient).transferFrom(this.owner.address, this.recipient.address, amount);

                    const finalBalance = await this.token.balanceOf(this.recipient.address);
                    expect(finalBalance).to.equal(initialBalance.add(amount));
                });

                it("cannot transfer more than the approved amount", async function () {
                    const approveAmount = this.smallAmount;
                    const transferAmount = approveAmount.add(1); // Attempt to transfer more than approved
                    await this.token.approve(this.recipient.address, approveAmount, { from: this.owner.address });

                    await expect(this.token.connect(this.recipient).transferFrom(this.owner.address, this.recipient.address,
                     transferAmount))
                        .to.be.reverted;
                });
            }); // end transferAllFrom

            describe("batchTx", function () {
                describe("one amount to one account", function () {
                    let txs, initialBalance;
                    let initBalanceRecipient, initBalanceOther, initBalanceFourth;
                    beforeEach(async function () {
                        txs = [
                          {
                            to: this.recipient.address,
                            amount: this.smallAmount.mul(1),
                          },
                        ];
                        initialBalance = await this.token.balanceOf(this.owner.address);
                        initBalanceRecipient = await this.token.balanceOf(this.recipient.address);

                        await this.token.connect(this.owner).batchTx(txs);
                    });

                    it("sender account reduced by expected amount", async function () {
                        let finalBalance = await this.token.balanceOf(this.owner.address);
                        expect(initialBalance.sub(this.smallAmount.mul(1))).to.be.equal(finalBalance);
                    });

                    it("recipients receive correct amount", async function () {
                        let finalBalance;

                        finalBalance = await this.token.balanceOf(this.recipient.address);
                        expect(initBalanceRecipient.add(this.smallAmount.mul(1))).to.be.equal(finalBalance);
                    });
                }); // end one amount to one account

                describe("3 different amounts to 3 different accounts", function () {
                    let txs, initialBalance;
                    let initBalanceRecipient, initBalanceOther, initBalanceFourth;
                    beforeEach(async function () {
                        txs = [
                          {
                            to: this.recipient.address,
                            amount: this.smallAmount.mul(1),
                          },
                          {
                            to: this.other.address,
                            amount: this.smallAmount.mul(2),
                          },
                          {
                            to: this.accounts[3].address,
                            amount: this.smallAmount.mul(3),
                          },
                        ];
                        initialBalance = await this.token.balanceOf(this.owner.address);
                        initBalanceRecipient = await this.token.balanceOf(this.recipient.address);
                        initBalanceOther = await this.token.balanceOf(this.other.address);
                        initBalanceFourth = await this.token.balanceOf(this.accounts[3].address);

                        await this.token.connect(this.owner).batchTx(txs);
                    });

                    it("sender account reduced by expected amount", async function () {
                        let finalBalance = await this.token.balanceOf(this.owner.address);
                        expect(initialBalance.sub(this.smallAmount.mul(6))).to.be.equal(finalBalance);
                    });

                    it("recipients receive correct amount", async function () {
                        let finalBalance;

                        finalBalance = await this.token.balanceOf(this.recipient.address);
                        expect(initBalanceRecipient.add(this.smallAmount.mul(1))).to.be.equal(finalBalance);

                        finalBalance = await this.token.balanceOf(this.other.address);
                        expect(initBalanceRecipient.add(this.smallAmount.mul(2))).to.be.equal(finalBalance);

                        finalBalance = await this.token.balanceOf(this.accounts[3].address);
                        expect(initBalanceRecipient.add(this.smallAmount.mul(3))).to.be.equal(finalBalance);
                    });
                }); // end three different amounts to 3 different accounts

                describe("3 different amounts to 1 account", function () {
                    let txs, initialBalance;
                    let initBalanceRecipient, initBalanceOther, initBalanceFourth;
                    beforeEach(async function () {
                        txs = [
                          {
                            to: this.recipient.address,
                            amount: this.smallAmount.mul(1),
                          },
                          {
                            to: this.recipient.address,
                            amount: this.smallAmount.mul(2),
                          },
                          {
                            to: this.recipient.address,
                            amount: this.smallAmount.mul(3),
                          },
                        ];
                        initialBalance = await this.token.balanceOf(this.owner.address);
                        initBalanceRecipient = await this.token.balanceOf(this.recipient.address);

                        await this.token.connect(this.owner).batchTx(txs);
                    });

                    it("sender account reduced by expected amount", async function () {
                        let finalBalance = await this.token.balanceOf(this.owner.address);
                         expect(initialBalance.sub(this.smallAmount.mul(6))).to.be.equal(finalBalance);
                    });

                    it("recipient receives correct amount", async function () {
                        let finalBalance = await this.token.balanceOf(this.recipient.address);
                        expect(initBalanceRecipient.add(this.smallAmount.mul(6))).to.be.equal(finalBalance);
                    });
                }); // end 3 different amounts to 1 account
            }); // end batchTx
        }); // end  TO_BE_CATEGORIZED
    }); // end Utility functions

    describe("Permissioned functions", function () {
        let maxMining;
        beforeEach(async function () {
            maxMining = await this.token.maxMining();
        });

        // todo -- test _saveSupply across multiple values
        describe("mintMining", function () {
          it('should revert for non-mining accounts', async function () {
            // can't assume arbitrary contract will have miner in ethers.getSigners();
            const accounts = [this.owner, this.recipient, this.other,
                              this.exiledAccount, this.miningAccount, this.nullAccount];
            const MINING_ACCOUNT = this.miningAccount.address;

            for (const account of accounts) {
              if (account.address !== MINING_ACCOUNT) {
                await expect(
                  this.token.connect(account).mintMining(this.smallAmount)
                ).to.be.revertedWith('ERC1618MustUseMiningAccount');
              }
            }
          });

          it("can not mint more than maxValue", async function () {
            let overMax = maxMining.add(1)
            await expect(
                  this.token.connect(this.miningAccount).mintMining(overMax)
                ).to.be.revertedWith('ERC1618MaxMiningOverflow');
          });

          describe("can mint maxMining", function () {
            it("Successful", async function () {
              let initialMiningSupply = await this.token.miningSupply();
              await this.token.connect(this.miningAccount).mintMining(maxMining);
              let finalMiningSupply = await this.token.miningSupply();

              expect(initialMiningSupply.add(maxMining)).to.be.equal(finalMiningSupply);
            });

            it('should emit Transfer event when minting mining tokens', async function () {
              await expect(this.token.connect(this.miningAccount).mintMining(maxMining))
                .to.emit(this.token, 'Transfer')
                .withArgs(this.nullAccount.address, this.miningAccount.address, maxMining);
            });
          }); // end can mint at maxMining
        }); // end mintMining

        describe("burnMining", function () {
          it('should revert for non-mining accounts', async function () {
            // can't assume arbitrary contract will have miner in ethers.getSigners();
            const accounts = [this.owner, this.recipient, this.other,
                              this.exiledAccount, this.miningAccount, this.nullAccount];
            const MINING_ACCOUNT = this.miningAccount.address;

            for (const account of accounts) {
              if (account.address !== MINING_ACCOUNT) {
                await expect(
                  this.token.connect(account).burnMining(this.smallAmount)
                ).to.be.revertedWith('ERC1618MustUseMiningAccount');
              }
            }
          });

          it("can not burn more than maxValue", async function () {
            let overMax = maxMining.add(1)
            await expect(
                  this.token.connect(this.miningAccount).burnMining(overMax)
                ).to.be.revertedWith('ERC1618MaxMiningOverflow');
          });

          it("can not not burn more than has", async function () {
            let initialMiningSupply = await this.token.miningSupply();
            expect(initialMiningSupply).to.be.lt(maxMining);
            if (initialMiningSupply==0){
                await this.token.connect(this.miningAccount).mintMining(maxMining.div(10));
            }

            await expect(
                  this.token.connect(this.miningAccount).burnMining(maxMining)
                ).to.be.revertedWith('ERC1618MiningSupplyInsufficient');
          });


          describe("can burn maxMining", function () {
            it("Successful", async function () {
              // mint enough to burn
              await this.token.connect(this.miningAccount).mintMining(maxMining);

              let initialMiningSupply = await this.token.miningSupply();
              await this.token.connect(this.miningAccount).burnMining(maxMining);
              let finalMiningSupply = await this.token.miningSupply();

              expect(initialMiningSupply.sub(maxMining)).to.be.equal(finalMiningSupply);
            });

            it('should emit Transfer event when burning mining tokens', async function () {
              await this.token.connect(this.miningAccount).mintMining(maxMining);
              await expect(this.token.connect(this.miningAccount).burnMining(maxMining))
                .to.emit(this.token, 'Transfer')
                .withArgs(this.miningAccount.address, this.nullAccount.address, maxMining);
            });
          }); // end can burn at maxMining
        }); // end burnMining
    }); // end Permissioned functions

    // todo -- when transfering normal/mining/exiled/null to each other, are we forced to use certain functions or...
    // we can not transfer to/from exiled or null
    describe("Edge cases", function () {
        describe("Normal token transfer to mining account", function () {
            let initialBalance, initialMiningSupply, amount;
            beforeEach(async function () {
                let maxMining = await this.token.maxMining();
                amount = maxMining.div(10);
                initialBalance = await this.token.balanceOf(this.miningAccount.address);
                initialMiningSupply = await this.token.miningSupply();
                await this.token.connect(this.owner).transfer(this.miningAccount.address, amount);
            });

            it("Goes to s.mining", async function () {
                let finalMiningSupply = await this.token.miningSupply();
                expect(finalMiningSupply).to.be.equal(initialMiningSupply.add(amount));
            });

            it("account balance stays the same", async function () {
                let finalBalance = await this.token.balanceOf(this.miningAccount.address);
                expect(finalBalance).to.be.equal(initialBalance);
            });

            it("sending to/from miner reverts with ERC1618InvalidReceiver", async function () {
                await expect(this.token.connect(this.miningAccount).transfer(this.miningAccount.address, amount))
                .to.be.revertedWith("ERC1618TransferNotAllowed");
            });
        });


        describe("Normal transfer with exiled account", function () {
            it("to exiled account revert with ERC1618InvalidReceiver", async function () {
                await expect(this.token.connect(this.owner).transfer(this.exiledAccount.address, this.smallAmount))
                .to.be.revertedWith("ERC1618InvalidReceiver");
            });

            it("from exiled account revert with ERC1618InvalidSender,", async function () {
                await expect(this.token.connect(this.exiledAccount).transfer(this.recipient.address, this.smallAmount))
                .to.be.revertedWith("ERC1618InvalidSender");
            });
        });

        describe("Normal transfer with null account", function () {
            it("to null account revert with ERC1618InvalidReceiver", async function () {
                await expect(this.token.connect(this.owner).transfer(this.nullAccount.address, this.smallAmount))
                .to.be.revertedWith("ERC1618InvalidReceiver");
            });

            it("from null account revert with ERC1618InvalidSender,", async function () {
                await expect(this.token.connect(this.nullAccount).transfer(this.recipient.address, this.smallAmount))
                .to.be.revertedWith("ERC1618InvalidSender");
            });
        });

    });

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




