const { ethers } = require('hardhat');
const { expect } = require('chai');
const { loadFixture } = require('@nomicfoundation/hardhat-network-helpers');
const { PANIC_CODES } = require('@nomicfoundation/hardhat-chai-matchers/panic');
const { shouldBehaveLikeERC20 } = require('../helpers/ERC20.behavior');
const { shouldBehaveLikeERC1618 } = require('../helpers/ERC1618.behavior');

ATTACH_TO_LOCAL = false;

//const TOKENS = [{ Token: 'contracts/v2/contracts/Genius.sol:Genius' }, { Token: 'contracts/v2/contracts/mocks/ERC1618Mock.sol:ERC1618Mock' }];
const TOKENS = [{ Token: 'contracts/v2/contracts/mocks/ERC1618Mock.sol:ERC1618Mock' }];

const name = 'MyMock';
const symbol = 'MTKN';
const decimals = 9;
const initialSupply = BigInt(ethers.utils.parseUnits("1", 24)); // notice this is BigInt not BigNum

/**
 * This script, ideally, allows for a test of all the tokens, in TOKENS, for ERC1618 compatibility.
 * However, currently, it does not have much flexibility for deployment, making it difficult to readily add in
 * contracts that do not meet the expected parameters for deployment
 */
describe(`ERC1618: ${name}`, function () {
  let smallAmount;
  for (const { Token, forcedApproval } of TOKENS) {
    describe(Token, function () {
        const fixture = async () => {
            const accounts = await ethers.getSigners();
            [exiledAccount, miningAccount, nullAccount] = accounts.slice(7, 10);
            let token;

            if (ATTACH_TO_LOCAL){
                token = await attachContractByName(Token);
            }
            else{
                token = await ethers.deployContract(Token, [name, symbol, exiledAccount.address,
                miningAccount.address, nullAccount.address]);
            }

            return { accounts, token, exiledAccount, miningAccount, nullAccount };
        };

      beforeEach(async function () {
        Object.assign(this, await loadFixture(fixture));
      });

      shouldBehaveLikeERC1618(initialSupply);
    });
  }
});
