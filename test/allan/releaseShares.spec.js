const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

const testData = [
  {
    geniusPrincipal: 100000,
    promiseDays: 500,
    policy: 1,
    promiseDayBonus: 34271.98,
    sizeBonus: 10,
    rewardShares: 51.29,
  },
  {
    geniusPrincipal: 32132,
    promiseDays: 500,
    policy: 0,
    promiseDayBonus: 11012.27,
    sizeBonus: 1.03,
    effectiveGenius: 16.48,
  },
  {
    geniusPrincipal: 2095172,
    promiseDays: 300,
    policy: 1,
    promiseDayBonus: 430258.54,
    sizeBonus: 4389.75,
    effectiveGenius: 966.31,
  },
];

const deployContract = async (contract, params) => {
  let c = await ethers.getContractFactory(contract);
  if (params) c = await c.deploy(...params);
  else c = await c.deploy();
  return await c.deployed();
};

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("Genius - releseShares tests", async () => {
    describe("ReleaseShares ", function () {
        let deployer;
        let genius;
        let alice;
        let bob;
        let origin;
        let legacyGenius;
        let originPrivileged;
        let sally;
        let calendar;
        let stability;
        let token;
        let auction;
        let penalty;
        let miners;
        let mock;
        let initRate = '1400000000000000';

        it("deploys contracts", async () => {
        [deployer, alice, origin, originPrivileged, legacyGenius, bob, sally] =
            await ethers.getSigners();
        // deploy token contract

        genius = await (
            await ethers.getContractFactory("Genius")
        ).deploy(deployer.address, deployer.address);
        
        auction = await (
            await ethers.getContractFactory("GeniusAuctionHouse")
        ).deploy(genius.address);
       
        calendar = await (
            await ethers.getContractFactory("Calendar")
        ).deploy(genius.address, auction.address);
        
        stability = await (
            await ethers.getContractFactory("StabilityPool")
        ).deploy(genius.address, deployer.address, deployer.address);

        penalty = await (
            await ethers.getContractFactory("PenaltyCounter")
        ).deploy(genius.address, calendar.address, auction.address);
        
        mock = await (
            await ethers.getContractFactory("ERC")
        ).deploy();

        miners = await (
            await ethers.getContractFactory("Miners")
        ).deploy(genius.address, penalty.address, calendar.address, stability.address, auction.address, mock.address);

        token = await(
            await ethers.getContractFactory("ERC")
        ).deploy();

        exodus = await(
            await ethers.getContractFactory("ExodusReceiver")
        ).deploy();

        await genius.setStabilityPoolAddress(stability.address);

        await genius.setAuctionContract(auction.address);

        await genius.setCalendarContract(calendar.address);

        await genius.setPenaltyContract(penalty.address);

        await genius.setMinersContract(miners.address);


        });


        it("releaseShares basic miner", async () => {
            await genius.connect(bob).testMint("10000000000000000");
            expect(await genius.balanceOf(bob.address)).to.equal("10000000000000000");
            await miners.connect(bob).newGeniusMiner("10000000000000000", 0, 1);
            await ethers.provider.send("evm_increaseTime", [86400 * 3]);
            await ethers.provider.send("evm_mine");
            await calendar.makeGeniusDaySummary(3);
            await genius.connect(alice).releaseShares();
        });
        
    });

});
