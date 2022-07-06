const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("Genius", function (){
  it("Should Release Shares", async function(){
    const Genius = await ethers.getContractFactory("Genius");
    const genius = await Genius.deploy();
    //deploy contract
    await genius.deployed();
    var tokenAddress = genius.address;
    var myAddress = "";
    //transfer geni into
    genius.transfer(tokenAddress, myAddress, 10000);
    genius.

      }
    }));
