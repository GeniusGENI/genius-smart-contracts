const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("genius.sol - summary edge cases & gas checks", async () => {

    describe("summary edge cases", function () {
        let result;
        let mockResult;
        let tree;
        let mockTree;
        let deployer;
        let genius;
        let geniusMock;
        let alice;
        let bob;
        let origin;
        let legacyGenius;
        let originPrivileged;
        let sally;
    
        it("deploys contracts", async () => {
          [deployer, alice, origin, originPrivileged, legacyGenius, bob, sally] =
            await ethers.getSigners();
          // deploy token contract
    
          genius = await (
            await ethers.getContractFactory("Genius")
          ).deploy(originPrivileged.address, origin.address, legacyGenius.address);

          await ethers.provider.send("evm_increaseTime", [86400]);
          await ethers.provider.send("evm_mine");
          await genius.connect(alice)._summarizeGeniusDay();
        });
    
        it("does 10 day summary on day 11", async () => {
            
            for(i = 0; i < 1000; i++) {
              await ethers.provider.send("evm_increaseTime", [86400]);
              await ethers.provider.send("evm_mine");
              await genius.connect(alice)._summarizeGeniusDay();
            }
            let geniusDay = await genius.getCurrentGeniusDay();
            console.log("currentGeniusDay after 10 days: ", geniusDay);
    
            

            
        }); 
      });

  
});
