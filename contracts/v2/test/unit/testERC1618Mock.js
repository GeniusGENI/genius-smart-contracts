const { ethers } = require('hardhat');
const { expect } = require('chai');
const { loadFixture } = require('@nomicfoundation/hardhat-network-helpers');
const { PANIC_CODES } = require('@nomicfoundation/hardhat-chai-matchers/panic');
const { generateSupplyEdgeCaseValues } = require('../../utils/index.js');
const { shouldBehaveLikeERC20 } = require('../helpers/ERC20.behavior');
const { shouldBehaveLikeERC1618 } = require('../helpers/ERC1618.behavior');
const { ERC1618Supply } = require('../../utils/structures.js');
const { NULL_ADDRESS } = require('../../utils/constants.js');


describe("ERC1618MOCK", function () {
    let smallAmount, snapshotId;
    Token = 'contracts/v2/contracts/mocks/ERC1618Mock.sol:ERC1618Mock';
    const name = 'MyMock';
    const symbol = 'MTKN';
    const decimals = 9;
    const initialSupply = BigInt(ethers.utils.parseUnits("1", 24)); // notice BigInt not ethers big num

    const fixture = async () => {
        const accounts = await ethers.getSigners();
        [exiledAccount, miningAccount, nullAccount] = accounts.slice(7, 10);
        let token = await ethers.deployContract(Token, [name, symbol, exiledAccount.address,
             miningAccount.address, nullAccount.address]);

        // Add values to mining and exile for greater testing
        // add to s.mining
        let maxMining = await token.maxMining();
        await token.connect(miningAccount).mintMining(maxMining.div(10));

        // add to s.exile
        let smallAmount = (await token.balanceOf(accounts[0].address)).div(1000);
        await token.exile(accounts[0].address, smallAmount);

        return { accounts, token, exiledAccount, miningAccount, nullAccount };
    };

    beforeEach(async function () {
       Object.assign(this, await loadFixture(fixture));
    });

    shouldBehaveLikeERC1618(initialSupply);

/*
    describe("batch function", function () {
        let journalEntry, batchTx;
        const maxMining = ethers.BigNumber.from("4444000000000000000");
        const transferAmount = ethers.BigNumber.from("10");// maxMining.div(10);

        beforeEach(async function () {
            journalEntry = {
                account: this.accounts[1].address,
                genius: transferAmount,
                mining: 0,
                exiled: transferAmount.mul(ethers.constants.NegativeOne), // big numbers can't do negative (well?)
                none: 0
            };

            batchTx = {
                from: this.exiledAccount.address,
                to: this.accounts[1].address,
                value: transferAmount
            }
        });

        describe("exiled to genius", function () {
            let initialMySupply;
            beforeEach(async function () {
                initialMySupply = new ERC1618Supply(...(await this.token.supply()));
            });
            describe("1x in array", function () {
                let transferEvent;
                beforeEach(async function () {
                    let tx = await this.token.batch([journalEntry], [batchTx]);
                    let txReceipt = await tx.wait();
                    transferEvent = txReceipt.events.find(event => event.event === "Transfer");
                });

                it("supply changes correctly", async function () {
                    let finalMySupply = new ERC1618Supply(...(await this.token.supply()));

                    expect(initialMySupply.genius.add(journalEntry.genius), "genius mismatch").to.equal(finalMySupply.genius);
                    expect(initialMySupply.exiled.add(journalEntry.exiled), "exiled mismatch").to.equal(finalMySupply.exiled);
                    expect(initialMySupply.mining.add(journalEntry.mining), "mining mismatch").to.equal(finalMySupply.mining);
                    expect(initialMySupply.total(), "total mismatch").to.equal(finalMySupply.total());
                });

                it("Transfer event values correctly", async function () {
                    expect(transferEvent.args.from, "'from' mismatch").to.equal(batchTx.from);
                    expect(transferEvent.args.to, "'to' mismatch").to.equal(batchTx.to);
                    expect(transferEvent.args.value, "value mismatch").to.equal(transferAmount);
                });
            });
            describe("2x in array", function () {
                let transferEvents;
                beforeEach(async function () {
                    let tx = await this.token.batch([journalEntry, journalEntry], [batchTx, batchTx]);
                    let txReceipt = await tx.wait();
                    transferEvents = txReceipt.events.filter(event => event.event === "Transfer");
                });

                it("2x -- supply changes correctly", async function () {
                    let finalMySupply = new ERC1618Supply(...(await this.token.supply()));

                    expect(initialMySupply.genius.add(journalEntry.genius.mul(2)), "genius mismatch").to.equal(finalMySupply.genius);
                    expect(initialMySupply.exiled.add(journalEntry.exiled.mul(2)), "exiled mismatch").to.equal(finalMySupply.exiled);
                    expect(initialMySupply.mining.add(journalEntry.mining.mul(2)), "mining mismatch").to.equal(finalMySupply.mining);
                    expect(initialMySupply.total(), "total mismatch").to.equal(finalMySupply.total());
                });

                it("Transfer event values correctly", async function () {
                    for (const transferEvent of transferEvents) {
                        expect(transferEvent.args.from, "'from' mismatch").to.equal(batchTx.from);
                        expect(transferEvent.args.to, "'to' mismatch").to.equal(batchTx.to);
                        expect(transferEvent.args.value, "value mismatch").to.equal(transferAmount);
                    }
                });
            }); // end "2x in array"
        }); // end "genius to exiled"
        describe("batchFrom", function () {
        });

        it("unbalanced transfer reverts with ERC1618EntryNotBalanced", async function () {
            let modifiedJournalEntry = {...journalEntry};
            modifiedJournalEntry.mining = 10;
            await expect(this.token.batch([modifiedJournalEntry], [batchTx])).to.be.revertedWith("ERC1618EntryNotBalanced");
        });

        // TODO -- check this is wanted behavior and edit comments on ERC1618.sol
        it("overflow check", async function () {
            let modifiedJournalEntry = {...journalEntry};
            const value = ethers.BigNumber.from("2").pow(87);
            modifiedJournalEntry.mining = value;
            modifiedJournalEntry.genius = value;
            modifiedJournalEntry.exile = value;
            await expect(this.token.batch([modifiedJournalEntry], [batchTx])).to.be.reverted;
        });
    }); // end "batch function"
*/




    describe("batch function", function () {
        let journalEntry, batchTx;
        const maxMining = ethers.BigNumber.from("4444000000000000000");
        const transferAmount = ethers.BigNumber.from("10");
        let testArray;
        let initialMySupply;


        beforeEach(async function () {
            journalEntry = {
                account: this.accounts[1].address,
                genius: transferAmount,
                mining: 0,
                exiled: transferAmount.mul(ethers.constants.NegativeOne),
                none: 0
            };

            batchTx = {
                from: this.exiledAccount.address,
                to: this.accounts[1].address,
                value: transferAmount
            }

            // Define the test array
            testArray = [
                [[journalEntry], [batchTx]],
                [[journalEntry, journalEntry], [batchTx, batchTx]],
            ];

            ////////////////////////
            // add extra test cases

            let modifiedJournalEntry = {...journalEntry};
            let modifiedBatchTx = {...batchTx};

            // genius to exiled
            modifiedJournalEntry.genius = transferAmount.mul(ethers.constants.NegativeOne);
            modifiedJournalEntry.exiled = transferAmount;
            modifiedJournalEntry.mining = 0;
            modifiedBatchTx.from = this.accounts[1].address;
            modifiedBatchTx.to = this.exiledAccount.address;

            testArray.push([[modifiedJournalEntry], [modifiedBatchTx]]);

            // mining to genius
            modifiedJournalEntry.genius = transferAmount;
            modifiedJournalEntry.exiled = 0;
            modifiedJournalEntry.mining = transferAmount.mul(ethers.constants.NegativeOne);
            modifiedBatchTx.from = this.miningAccount.address;
            modifiedBatchTx.to = this.accounts[1].address;

            testArray.push([[modifiedJournalEntry], [modifiedBatchTx]]);

            // genius to mining
            modifiedJournalEntry.genius = transferAmount.mul(ethers.constants.NegativeOne);
            modifiedJournalEntry.exiled = 0;
            modifiedJournalEntry.mining = transferAmount;
            modifiedBatchTx.from = this.accounts[1].address;
            modifiedBatchTx.to = this.miningAccount.address;

            testArray.push([[modifiedJournalEntry], [modifiedBatchTx]]);

            // exiled to mining
            modifiedJournalEntry.genius = 0;
            modifiedJournalEntry.exiled = transferAmount.mul(ethers.constants.NegativeOne);
            modifiedJournalEntry.mining = transferAmount;
            modifiedBatchTx.from = this.exiledAccount.address;
            modifiedBatchTx.to = this.miningAccount.address;

            testArray.push([[modifiedJournalEntry], [modifiedBatchTx]]);

            // mining to exiled
            modifiedJournalEntry.genius = 0;
            modifiedJournalEntry.exiled = transferAmount;
            modifiedJournalEntry.mining = transferAmount.mul(ethers.constants.NegativeOne);
            modifiedBatchTx.from = this.miningAccount.address;
            modifiedBatchTx.to = this.exiledAccount.address;

            testArray.push([[modifiedJournalEntry], [modifiedBatchTx]]);

            // end -- add extra test cases
            ////////////////////////
        });

        beforeEach(async function () {
            initialMySupply = new ERC1618Supply(...(await this.token.supply()));
        });

        // Loop over the test array to create test cases
        it("various batch transfers succeed", async function () {
            for (let index = 0; index < testArray.length; index++) {
                const testData = testArray[index];
                const [journalEntries, txs] = testData;

                console.log(`transfer ${index+1}`);

                let tx = await this.token.batch(journalEntries, txs);
                let txReceipt = await tx.wait();
                let transferEvents = txReceipt.events.filter(event => event.event === "Transfer");

                let finalMySupply = new ERC1618Supply(...(await this.token.supply()));

                expect(initialMySupply.genius.add(journalEntry.genius.mul(journalEntries.length)), "genius mismatch").to.equal(finalMySupply.genius);
                expect(initialMySupply.exiled.add(journalEntry.exiled.mul(journalEntries.length)), "exiled mismatch").to.equal(finalMySupply.exiled);
                expect(initialMySupply.mining.add(journalEntry.mining.mul(journalEntries.length)), "mining mismatch").to.equal(finalMySupply.mining);
                expect(initialMySupply.total(), "total mismatch").to.equal(finalMySupply.total());

                for (const transferEvent of transferEvents) {
                    expect(transferEvent.args.from, "'from' mismatch").to.equal(batchTx.from);
                    expect(transferEvent.args.to, "'to' mismatch").to.equal(batchTx.to);
                    expect(transferEvent.args.value, "value mismatch").to.equal(transferAmount);
                }
            } // for loop through all batch test cases
        }); // end giant 'it' test

        it("unbalanced transfer reverts with ERC1618EntryNotBalanced", async function () {
            let modifiedJournalEntry = {...journalEntry};
            modifiedJournalEntry.mining = 10;
            await expect(this.token.batch([modifiedJournalEntry], [batchTx])).to.be.revertedWith("ERC1618EntryNotBalanced");
        });

        // TODO -- check this is wanted behavior and edit comments on ERC1618.sol
        it("overflow check", async function () {
            let modifiedJournalEntry = {...journalEntry};
            const value = ethers.BigNumber.from("2").pow(87);
            modifiedJournalEntry.mining = value;
            modifiedJournalEntry.genius = value;
            modifiedJournalEntry.exile = value;
            await expect(this.token.batch([modifiedJournalEntry], [batchTx])).to.be.reverted;
        });

        // TODO -- check this is wanted behavior
        it("overflow check", async function () {
            let modifiedJournalEntry = {...journalEntry};
            const value = ethers.BigNumber.from("2").pow(256).sub(1);
            modifiedJournalEntry.mining = 1;
            modifiedJournalEntry.genius = value;
            modifiedJournalEntry.exile = 0;
            await expect(this.token.batch([modifiedJournalEntry], [batchTx])).to.be.reverted;
        });


        // TODO -- verify if this is wanted
        it("1 journal 0 tx batch reverts", async function () {
            await expect(this.token.batch([journalEntry], [])).to.be.reverted;
        });

        // TODO -- verify if this is wanted
        it("0 journal 1 tx batch reverts", async function () {
            await expect(this.token.batch([], [batchTx])).to.be.reverted;
        });

        // TODO -- verify if this is wanted
        it("empty batch returns with no revert", async function () {
            await this.token.batch([], []);
        });

        it("special accounts as journal.account revert with ERC1618EntryGeniusRequiresAccount", async function () {
            const specialAccounts = [this.nullAccount.address, this.exiledAccount.address, NULL_ADDRESS ]
            let modifiedJournalEntry = {...journalEntry};

            for (const specialAccount of specialAccounts) {
                modifiedJournalEntry.account = specialAccount;
                await expect(this.token.batch([modifiedJournalEntry], [batchTx]), `${specialAccount} batch not reverted`)
                      .to.be.revertedWith("ERC1618EntryGeniusRequiresAccount");
            }
        });
    }); // end "batch function v2"
// TODO -- GO THROUGH ALL INTERNAL



    describe("BatchTxFrom", function () {
        describe("Same to/from twice", function () {
            beforeEach(async function () {
                txs = [
                  {
                    to: this.recipient.address,
                    amount: this.smallAmount.mul(1),
                    from: this.owner.address
                  },
                  {
                    to: this.recipient.address,
                    amount: this.smallAmount.mul(2),
                    from: this.owner.address
                  }
                ];
                initialBalanceFrom = await this.token.balanceOf(this.owner.address);
                initialBalanceTo = await this.token.balanceOf(this.recipient.address);

                const bal = await this.token.balanceOf(this.owner.address);

                await this.token.connect(this.owner).batchTxFrom(txs);
            });

            it("from account reduced by expected amount", async function () {
                let finalBalance = await this.token.balanceOf(this.owner.address);
                expect(initialBalanceFrom.sub(this.smallAmount.mul(3))).to.be.equal(finalBalance);
            });

            it("to account receive correct amount", async function () {
                let finalBalance;

                finalBalance = await this.token.balanceOf(this.recipient.address);
                expect(initialBalanceTo.add(this.smallAmount.mul(3))).to.be.equal(finalBalance);
            });
        }); // end "Same to/from twice"

      describe("from no-funds source", function () {
            it("reverts", async function () {
                txs = [
                  {
                    to: this.recipient.address,
                    amount: this.smallAmount.mul(1),
                    from: this.accounts[5].address
                  },
                  {
                    to: this.recipient.address,
                    amount: this.smallAmount.mul(2),
                    from: this.accounts[5].address
                  }
                ];
                await expect(this.token.connect(this.owner).batchTxFrom(txs))
                      .to.be.revertedWith("ERC1618InsufficientBalance");
            });
        }); // end "from no-funds source"

    }); // end "BatchTxFrom"

    describe("Admit", function () {
        it("admitting more than is exiled reverts with ERC1618ExiledSupplyInsufficient", async function () {
            const exiled = await this.token.exiledSupply();
            await expect(this.token.admit(this.accounts[1].address, exiled.add(1)))
                  .to.be.revertedWith("ERC1618ExiledSupplyInsufficient");
        });

        it("supply changes as expected", async function () {
            const exiled = await this.token.exiledSupply();
            const amount = exiled.div(2);

            let initialMySupply = new ERC1618Supply(...(await this.token.supply()));

            await this.token.admit(this.accounts[1].address, amount);

            let finalMySupply = new ERC1618Supply(...(await this.token.supply()));


            await expect(initialMySupply.total(), "total supply changed").to.equal(finalMySupply.total());
            await expect(initialMySupply.exiled.sub(amount), "exiled supply mismatch").to.equal(finalMySupply.exiled);
            await expect(initialMySupply.genius.add(amount), "genius supply mismatch").to.equal(finalMySupply.genius);
            await expect(initialMySupply.mining, "mining supply mismatch").to.equal(finalMySupply.mining);
        });

        it("Transfer event has correct values", async function () {
            const amount = 1231;
            await expect(this.token.admit(this.accounts[1].address, amount))
                .to.emit(this.token, 'Transfer')
                .withArgs(this.exiledAccount.address, this.accounts[1].address, amount);
        });
    }); // end "Admit"

    describe("Supply", function () {
        let edgeCaseValues = generateSupplyEdgeCaseValues();
        const maxMining = ethers.BigNumber.from("4444000000000000000");

        describe(`Supply values around 2^n, n>79:  ${edgeCaseValues.length} cases in one`, function () {
            it(`should handle all edge cases correctly`, async function () {
                let errors = [];
                let successes = 0;
                for (let x of edgeCaseValues) {
                    try {
                        let initialMySupply = new ERC1618Supply(...(await this.token.supply()));

                        const toMint = x.sub(initialMySupply.total());
                        const tx = await this.token.mint(this.recipient.address, toMint);
                        let finalMySupply = new ERC1618Supply(...(await this.token.supply()));

                        expect(finalMySupply.total()).to.be.equal(x);
                        expect(finalMySupply.mining).to.be.equal(initialMySupply.mining);
                        expect(finalMySupply.exiled).to.be.equal(initialMySupply.exiled);

                        // we burn so that we can reset the state, somewhat, what was needed to keep our tests to 1
                        await this.token.burn(this.recipient.address, toMint);
                        successes += 1;
                    } catch (error) {
                        errors.push(`Edge Case: ${x} - ${error.message}`);
                    }
                }
                if (errors.length > 0) {
                    throw new Error(`Failed edge cases:\n${errors.join('\n')}`);
                }
                expect(successes).to.be.equal(edgeCaseValues.length);
            });
        }); // end all in one 2^n tests


        describe(`Total Supply correct when over 2^80`, function () {
            it("balance of 2^^83-1 reflected in totalSupply", async function () {
                const highAmount = ethers.BigNumber.from(2).pow(83).sub(1);
                let totalSupply = await this.token.totalSupply();

                const toMint = highAmount.sub(totalSupply);
                await this.token.mint(this.recipient.address, toMint);
                totalSupply = await this.token.totalSupply();

                expect(totalSupply).to.be.equal(highAmount);
            });
        }); // end Total Supply correct when over 2^80
    }); // end "supply"
}); // end "ERC1618"
