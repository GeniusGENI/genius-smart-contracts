const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("auction.sol - auction tests", async () => {
    describe("Auction ", function () {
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
        ).deploy(genius.address, originPrivileged.address, originPrivileged.address);

        penalty = await (
            await ethers.getContractFactory("PenaltyCounter")
        ).deploy(genius.address, geniusCalendar.address);

        token = await(
            await ethers.getContractFactory("ERC")
        ).deploy();

        await auction.setCalendarContract(geniusCalendar.address);

        await genius.setAuctionContract(    auction.address);

        await genius.setStabilityPoolAddress(stability.address);

        await genius.setCalendarContract(geniusCalendar.address);

        await genius.setPenaltyContract(penalty.address);

        });

        it("auctionBid and claimAuction", async () => {

            console.log("geniusDay :", await geniusCalendar.geniusDay());

            await genius.connect(alice).testMint("9016994374947"); //firstBid min value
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
            await ethers.provider.send("evm_increaseTime", [86400]);
            await ethers.provider.send("evm_mine");
            await geniusCalendar.makeGeniusDaySummary(0);
            await auction.connect(alice).claimAuction(bob.address, 0);
            let miner = await genius.getGeniusMiner(alice.address, 0);
            console.log("alice miner: ", miner);

        });
    });

});