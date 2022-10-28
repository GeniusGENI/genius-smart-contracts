const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");
const { hexStripZeros } = require("ethers/lib/utils");
const { incDays } = require("./utils");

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
            await ethers.getContractFactory("GeniusMock")
        ).deploy(deployer.address, deployer.address);

        auction = await (
            await ethers.getContractFactory("GeniusAuctionHouse")
        ).deploy(genius.address);

        geniusCalendar = await (
            await ethers.getContractFactory("CalendarMock")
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


        // it("end miner advanced miner", async () => {
        //     await genius.connect(bob).testMint("10000000000000000"); //10 million geni
        //     //first miner 100k geni advanced miner
        //     await miners.connect(bob).newGeniusMiner("100000000000000", 1, 140);
        //     await expect(genius.connect(bob).endMiner(0, false))
        //         .to.be.revertedWith(
        //                 "D"
        //             );
            
        //     await incDays(1);
        //     let bobMiners = await miners.getMiners(bob.address);
        //     console.log("currentGeniusDay after 1 day", await geniusCalendar.getCurrentGeniusDay());
        //     // console.log("Bob's Miners : ", bobMiners);
        //     expect(bobMiners[0].startDay).to.equal("0"); // 0 because if start = 1 start = start - 1;
        //     await expect(genius.connect(bob).endMiner(0, false))
        //         .to.be.revertedWith(
        //             "R"
        //         );
            
        //     await incDays(199); // we want to hit exactly day 180
            
        //     await geniusCalendar.makeGeniusDaySummary(50);
        //     //console.log("currentGeniusDay after 179 days", await geniusCalendar.getCurrentGeniusDay());
        //     await genius.connect(bob).endMiner(0, false);
        //     let days = await geniusCalendar.geniusSummarySnapshot(0,9);
        //     let tenday = await geniusCalendar.genius10DaySummarySnapshot(0, 20);
        //     let hunday = await geniusCalendar.genius100DaySummarySnapshot(0, 1);
        //     let thouday = await geniusCalendar.genius1000DaySummarySnapshot(0, 1);
        //     //console.log("10 day snapshot 0 - 14 : ", tenday);
        //     //console.log("100 day snapshot 0 - 1", hunday);
        //     //console.log("1000 day snapshot 0 - 1 : ", thouday);
        // });

        it("sum of 10 days summary should be same as 10 day summary", async () => {
            
            let currentGeniusDay = await geniusCalendar.getCurrentGeniusDay();
            let minerStartDay = currentGeniusDay + 1;
            let minerPromiseDays = 100;
            
            const geniMint      =   "10000000000000000"; //10 million geni
            const geniPrincipal =   "100000000000000"; // 100k geni
            let minerPolicy = true; //basic miner
            
            await genius.connect(alice).testMint(geniMint); 
            
            await incDays(1);
            
            await miners.connect(alice).newGeniusMiner(geniPrincipal, minerPolicy, minerPromiseDays);

            const servedDays = (
                currentGeniusDay < (minerStartDay + minerPromiseDays)
                    ? currentGeniusDay
                    : (minerStartDay + minerPromiseDays)
            );
            
            console.log("=> currentGeniusDay: ", currentGeniusDay);
            console.log("   servedDays: ", servedDays);
            
            
            await incDays(101);
            
            // After 99 days
            console.log("currentGeniusDay after 100 days", await geniusCalendar.getCurrentGeniusDay());

            // minerIndex = 0, benevolence = false
            await genius.connect(alice).endMiner(0, false);
            await incDays(10);
            await geniusCalendar.makeGeniusDaySummary(50);
            let days = await geniusCalendar.geniusSummarySnapshot(0,9);
            let tenday = await geniusCalendar.genius10DaySummarySnapshot(0, 1);
            let hunday = await geniusCalendar.genius100DaySummarySnapshot(0, 1);
            let thouday = await geniusCalendar.genius1000DaySummarySnapshot(0, 1);
            console.log("1-day snapshots : ", days);
            console.log("10-day snapshots : ", tenday);
            console.log("100-day snapshots : ", hunday);
            console.log("1000-day snapshots : ", thouday);
        });

    });

});