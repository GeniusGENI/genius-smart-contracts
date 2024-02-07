const { ethers } = require('hardhat');
const { expect } = require('chai');
const { loadFixture } = require('@nomicfoundation/hardhat-network-helpers');
const { PANIC_CODES } = require('@nomicfoundation/hardhat-chai-matchers/panic');
//require("@nomicfoundation/hardhat-chai-matchers");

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

        let token;

        if (ATTACH_TO_LOCAL){
            token = await attachContractByName(Token);
        }
        else{
            token = await ethers.deployContract(Token, [name, symbol]);
        }

        await token.transfer(holder.address, initialSupply);
//        await token.mint(holder, initialSupply);

        return { accounts, holder, recipient, token };
      };

      beforeEach(async function () {
        Object.assign(this, await loadFixture(fixture));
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
    });
  }
});
