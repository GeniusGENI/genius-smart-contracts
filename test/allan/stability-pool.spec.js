const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");
const { hexStripZeros } = require("ethers/lib/utils");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("endMiner summary tests", async () => {
    describe("EM ", function () {
        let deployer;
        let genius;
        let alice;
        let bob;
        let origin;
        let legacyGenius;
        let originPrivileged;
        let sally;
        let geniusCalendar;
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
       
        geniusCalendar = await (
            await ethers.getContractFactory("Calendar")
        ).deploy(genius.address, auction.address);
        
        stability = await (
            await ethers.getContractFactory("StabilityPool")
        ).deploy(genius.address, deployer.address, deployer.address);

        penalty = await (
            await ethers.getContractFactory("PenaltyCounter")
        ).deploy(genius.address, geniusCalendar.address, auction.address);
        
        mock = await (
            await ethers.getContractFactory("ERC")
        ).deploy();

        miners = await (
            await ethers.getContractFactory("Miners")
        ).deploy(genius.address, penalty.address, geniusCalendar.address, stability.address, auction.address, mock.address);

        token = await(
            await ethers.getContractFactory("ERC")
        ).deploy();

        exodus = await(
            await ethers.getContractFactory("ExodusReceiver")
        ).deploy();

        await genius.setStabilityPoolAddress(stability.address);

        await genius.setAuctionContract(auction.address);

        await genius.setCalendarContract(geniusCalendar.address);

        await genius.setPenaltyContract(penalty.address);

        await genius.setMinersContract(miners.address);


        });

        it("issueGeniusDebt && issueRate", async () => {
            await stability.connect(deployer).beginCollateral(token.address, initRate);

            let issueRate = await stability.issueRate(token.address);
            console.log("issueRate before forward", issueRate);
            await ethers.provider.send("evm_increaseTime", [86400]);
            await ethers.provider.send("evm_mine");
            issueRate = await stability.issueRate(token.address);
            console.log("issueRate : ", issueRate);

            await ethers.provider.send("evm_increaseTime", [86400]);
            await ethers.provider.send("evm_mine");
            issueRate = await stability.issueRate(token.address);
            console.log("issueRate : ", issueRate);

            await token.transfer(bob.address, '1000000000000000000000');
            await token.connect(bob).approve(stability.address, '1000000000000000000000');
            await stability.connect(bob).issueGeniusDebt(token.address, '1000000000000000000000', 90);
            await ethers.provider.send("evm_increaseTime", [86400]);
            await ethers.provider.send("evm_mine");
            await geniusCalendar.makeGeniusDaySummary(0);
            let miner = await miners.minerStore(bob.address, 0);
            console.log("miner", miner);
            let counterDelta = await penalty.getCounterDelta(miner.principal);
            console.log("counterDelta", counterDelta);
            let collat = await stability.collateral(token.address);
            console.log("collateral after issue : ", collat);
            issueRate = await stability.issueRate(token.address);
            console.log("issueRate : ", issueRate);

        });
        
     
        
    });

});

