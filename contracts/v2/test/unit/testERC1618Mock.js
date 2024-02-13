const { ethers } = require('hardhat');
const { expect } = require('chai');
const { loadFixture } = require('@nomicfoundation/hardhat-network-helpers');
const { PANIC_CODES } = require('@nomicfoundation/hardhat-chai-matchers/panic');


const { shouldBehaveLikeERC20 } = require('../helpers/ERC20.behavior');
const { shouldBehaveLikeERC1618 } = require('../helpers/ERC1618.behavior');

ATTACH_TO_LOCAL = false;

//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }, { Token: 'contracts/v2/contracts/ERC1618/ERC1618.sol:ERC1618', forcedApproval: true }];
//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }, { Token: 'contracts/v2/contracts/AssemblyERC20/AssemblyERC20.sol:AssemblyERC20' }];
//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }];
const TOKENS = [{ Token: 'contracts/v2/contracts/mocks/ERC1618Mock.sol:ERC1618Mock' }];

const name = 'MyMock';
const symbol = 'MTKN';
const decimals = 9;
const initialSupply = BigInt(ethers.utils.parseUnits("1", 24));

describe(`ERC1618: ${name}`, function () {
    let smallAmount, snapshotId;
    Token = 'contracts/v2/contracts/mocks/ERC1618Mock.sol:ERC1618Mock';
    describe(Token, function () {
        const fixture = async () => {
            const accounts = await ethers.getSigners();
            let token;

            if (ATTACH_TO_LOCAL){
                token = await attachContractByName(Token);
            }
            else{
                token = await ethers.deployContract(Token, [name, symbol]);
            }

            return { accounts, token };
        };
//
//    before(async () => {
//      // snapshot of evm to save time. Do all intial setup before here
//      snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
//    });

// todo -- we are having issues because the state of the blockchain is not reverting each time.
        beforeEach(async function () {
//           await hre.ethers.provider.send('evm_revert', []);
           Object.assign(this, await loadFixture(fixture));
        });

        shouldBehaveLikeERC1618(initialSupply);
        describe("Supply", function () {
            it("EDGE CASES", async function () {
                expect(0, "test not implemented").to.be.equal(1);
            });
        });

        });
});
