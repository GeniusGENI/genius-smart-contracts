const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("genius.sol - benevolence, exodus tests", async () => {
  describe("benevolence", function () {
    let result;
    let mockResult;
    let tree;
    let mockTree;
    let deployer;
    let genius;
    let geniusMock;
    let alice;
    let origin;
    let legacyGenius;
    let originPrivileged;


    it("deploys contracts", async () => {
      [deployer, alice, origin, originPrivileged, legacyGenius] =
        await ethers.getSigners();
      // deploy token contract

      genius = await (
        await ethers.getContractFactory("Genius")
      ).deploy(originPrivileged.address, origin.address, legacyGenius.address);
    });

    it("proofOfBenevolence burns tokens and adds to _burnedSupply", async () => {
      await ethers.provider.send("evm_increaseTime", [86400*11]);
      await ethers.provider.send("evm_mine");

      let totalSupply = await genius.totalSupply();
      let reservedSupply = await genius._reservedSupply();

      expect(totalSupply).to.equal("240000000000000000000");
      expect(reservedSupply).to.equal("240000000000000000000");

      await genius.connect(alice)._summarizeGeniusDay();

      reservedSupply = await genius._reservedSupply();
      let burnedSupply = await genius._burnedSupply();
      console.log("burnedSupply: ", burnedSupply);
      console.log("reservedSupply after summarize: ", reservedSupply);

      expect(await genius.totalSupply()).to.equal("240000110000000000000")                                                                     
      expect(await genius.balanceOf(alice.address)).to.equal("110000000000000");
      
      await genius.connect(alice).proofOfBenevolence("110000000000000", 0);

      expect(await genius.totalSupply()).to.equal("240000000000000000000");
      reservedSupply = await genius._reservedSupply();
      burnedSupply = await genius._burnedSupply();
      console.log("burnedSupply after benevolence: ", burnedSupply);
      console.log("reservedSupply after benevolence: ", reservedSupply);
    });

    it("proofOfBeneveolence + endMiner()", async () => {}); //need to add miner tests after endMining() is complete

    it("proofOfExodus", async () => {
      await ethers.provider.send("evm_increaseTime", [86400*10]);
      await ethers.provider.send("evm_mine");

      let totalSupply = await genius.totalSupply();

      expect(totalSupply).to.equal("240000000000000000000");

      await genius.connect(alice)._summarizeGeniusDay();

      expect(await genius.balanceOf(alice.address)).to.equal("110000000000000");
      expect(await genius.totalSupply()).to.equal("240000110000000000000")

      await genius.connect(alice).proofOfExodus();

      expect(await genius.balanceOf(alice.address)).to.equal("0");
      expect(await genius.totalSupply()).to.equal("240000000000000000000")


      // need to add miner tests once end miner is complete.
    });

  });
});
