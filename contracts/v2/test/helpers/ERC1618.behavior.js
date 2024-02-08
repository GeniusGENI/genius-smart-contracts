const { ethers } = require('hardhat');
const { expect } = require('chai');
const { shouldBehaveLikeERC20 } = require('./ERC20.behavior');


function shouldBehaveLikeERC1618(initialSupply, opts = {}) {
  let smallAmount;
  beforeEach(async function () {
    [this.owner, this.recipient, this.other] = this.accounts;
    this.smallAmount = (await this.token.balanceOf(this.owner.address)).div(100);
  });

    // ERC20 compatible
    shouldBehaveLikeERC20(initialSupply);
}

module.exports = {
  shouldBehaveLikeERC1618
  };
