const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("genius.sol - summary tests", async () => {
    describe("summary execution", function () {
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
        let initRate = '1400000000000000';

        it("deploys contracts", async () => {
        [deployer, alice, origin, originPrivileged, legacyGenius, bob, sally] =
            await ethers.getSigners();
        // deploy token contract

        genius = await (
            await ethers.getContractFactory("Genius")
        ).deploy(originPrivileged.address, origin.address, legacyGenius.address);
        
        auction = await (
            await ethers.getContractFactory("GeniusAuctionHouse")
        ).deploy(genius.address);
       
        geniusCalendar = await (
            await ethers.getContractFactory("Calendar")
        ).deploy(genius.address, auction.address);
        
        stability = await (
            await ethers.getContractFactory("StabilityPool")
        ).deploy(genius.address, originPrivileged.address);

        token = await(
            await ethers.getContractFactory("ERC")
        ).deploy();

        await auction.setCalendarContract(geniusCalendar.address);

        await genius
            .connect(originPrivileged)
            .setCalendarContract(geniusCalendar.address);
       

        await genius
            .connect(originPrivileged)
            .setAuctionContract(auction.address);

        });

        // it("_issueRate()", async () => {
        //     await stability.connect(originPrivileged).beginCollateral(token.address, initRate, 18);
        //     let issueRate = await stability.issueRate(token.address);
        //     await ethers.provider.send("evm_increaseTime", [86400]);
        //     await ethers.provider.send("evm_mine");
        //     issueRate = await stability.issueRate(token.address);
        //     console.log("issueRate : ", issueRate);
        // });

        it("auctionBid day 0", async () => {
            await genius.connect(alice).testMint("9016994374947");
            await genius.connect(bob).testMint("100000000000000");
            await genius.connect(bob).newGeniusMiner("100000000000000", 1, 140);
            await auction.connect(bob).startGeniusAuction(0);
            let auc = await auction.getGeniusAuction(0);
            console.log("auction : ", auc);
            console.log("geniusDay :", await geniusCalendar.geniusDay());
            console.log("currentGeniusDay : ", await geniusCalendar.getCurrentGeniusDay());
            await auction.connect(alice).auctionBid(bob.address, 0, '9016994374947');
            auc = await auction.getGeniusAuction(0);
            console.log("AUCTION AFTER FIRST BID : ", auc);

        });
    });

});
