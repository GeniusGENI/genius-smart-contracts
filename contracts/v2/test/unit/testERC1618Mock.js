const { ethers } = require('hardhat');
const { expect } = require('chai');
const { loadFixture } = require('@nomicfoundation/hardhat-network-helpers');
const { PANIC_CODES } = require('@nomicfoundation/hardhat-chai-matchers/panic');
const { generateSupplyEdgeCaseValues } = require('../../utils/index.js');
const { shouldBehaveLikeERC20 } = require('../helpers/ERC20.behavior');
const { shouldBehaveLikeERC1618 } = require('../helpers/ERC1618.behavior');
const { ERC1618Supply } = require('../../utils/structures.js');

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

    describe("batch function", function () {
        let journalEntry, tx;
        const maxMining = ethers.BigNumber.from("4444000000000000000");

        beforeEach(async function () {
            const transferAmount = ethers.BigNumber.from("10");// maxMining.div(10);
            journalEntry = {
                account: this.accounts[1].address,
                genius: transferAmount,
                mining: 0,
                exiled: transferAmount.mul(ethers.constants.NegativeOne), // big numbers can't do negative (well?)
                none: 0
            };

            tx = {
                from: this.exiledAccount.address,
                to: this.accounts[1].address,
                value: transferAmount
            }
        });

        describe("genius to exiled", function () {
            it("1x -- supply changes correctly", async function () {
                let initialMySupply = new ERC1618Supply(...(await this.token.supply()));
                await this.token.batch([journalEntry], [tx]);
                let finalMySupply = new ERC1618Supply(...(await this.token.supply()));

                expect(initialMySupply.genius.add(journalEntry.genius), "genius mismatch").to.equal(finalMySupply.genius);
                expect(initialMySupply.exiled.add(journalEntry.exiled), "exiled mismatch").to.equal(finalMySupply.exiled);
                expect(initialMySupply.mining.add(journalEntry.mining), "mining mismatch").to.equal(finalMySupply.mining);
                expect(initialMySupply.total(), "total mismatch").to.equal(finalMySupply.total());
            });

            it("2x -- supply changes correctly", async function () {
                let initialMySupply = new ERC1618Supply(...(await this.token.supply()));
                await this.token.batch([journalEntry, journalEntry], [tx, tx]);
                let finalMySupply = new ERC1618Supply(...(await this.token.supply()));

                expect(initialMySupply.genius.add(journalEntry.genius.mul(2)), "genius mismatch").to.equal(finalMySupply.genius);
                expect(initialMySupply.exiled.add(journalEntry.exiled.mul(2)), "exiled mismatch").to.equal(finalMySupply.exiled);
                expect(initialMySupply.mining.add(journalEntry.mining.mul(2)), "mining mismatch").to.equal(finalMySupply.mining);
                expect(initialMySupply.total(), "total mismatch").to.equal(finalMySupply.total());
            });
        });
    });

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
