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
        let miners;
        let mock;
        let initRate = '1400000000000000';

        it("deploys contracts", async () => {
        [deployer, alice, origin, originPrivileged, legacyGenius, bob, sally] =
            await ethers.getSigners();
        // deploy token contract

        genius = await (
            await ethers.getContractFactory("Genius")
        ).deploy(originPrivileged.address, origin.address);

        stability = await (
            await ethers.getContractFactory("StabilityPool")
        ).deploy(genius.address, originPrivileged.address, originPrivileged.address);
        
        auction = await (
            await ethers.getContractFactory("GeniusAuctionHouse")
        ).deploy(genius.address);
       
        geniusCalendar = await (
            await ethers.getContractFactory("Calendar")
        ).deploy(genius.address, auction.address);
        
        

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

        await genius.setStabilityPoolAddress(stability.address);

        await genius.setAuctionContract(auction.address);

        await auction.setCalendarContract(geniusCalendar.address);

        await genius.setPenaltyContract(penalty.address);

        await genius.setMinersContract(miners.address);

        await genius.setCalendarContract(geniusCalendar.address);

        });

        it("auctionBid and claimAuction", async () => {

            await genius.connect(alice).testMint("9016994374947"); //firstBid min value
            await genius.connect(bob).testMint("100000000000000");
            await miners.connect(bob).newGeniusMiner("100000000000000", 1, 140);
            console.log("bob balance after new miner: ", await genius.balanceOf(bob.address));
            await auction.connect(bob).startGeniusAuction(0);
            let auc = await auction.getGeniusAuction(0);
            // console.log("auction : ", auc);
            console.log("geniusDay :", await geniusCalendar.geniusDay());
            console.log("currentGeniusDay : ", await geniusCalendar.getCurrentGeniusDay());
            await auction.connect(alice).auctionBid(bob.address, 0, '9016994374947');
            auc = await auction.getGeniusAuction(0);
            console.log("AUCTION AFTER FIRST BID : ", auc);
            await ethers.provider.send("evm_increaseTime", [86400]);
            await ethers.provider.send("evm_mine");
            await geniusCalendar.makeGeniusDaySummary(0);
            let balBob = await genius.balanceOf(bob.address);
            let balAlice = await genius.balanceOf(alice.address);
            let balAuction = await genius.balanceOf(auction.address);
            console.log("bob balance before claim: ", balBob);
            console.log("alice balance before claim: ", balAlice);
            console.log("auction balance before claim: ", balAuction);

            await auction.connect(alice).claimAuction(bob.address, 0);
            await ethers.provider.send("evm_mine");

            balBob = await genius.balanceOf(bob.address);
            balAlice = await genius.balanceOf(alice.address);
            balAuction = await genius.balanceOf(auction.address);
            console.log("bob balance after claim: ", balBob);
            console.log("alice balance after claim: ", balAlice);
            console.log("auction balance after claim: ", balAuction);

            let miner = await genius.getGeniusMiner(alice.address, 0);

        });
        
        it("claimAuction multiple bids", async () => {
            await genius.connect(alice).testMint("901699437494"); //firstBid min value
            await genius.connect(sally).testMint("12000000000000")
            await genius.connect(bob).testMint("10000000000000");
            await miners.connect(bob).newGeniusMiner("10000000000000", 0, 140);
            console.log("bob balance after new miner: ", await genius.balanceOf(bob.address));
            await auction.connect(bob).startGeniusAuction(1);
            let auc = await auction.getGeniusAuction(0);
            console.log("auction : ", auc);
        
            await auction.connect(alice).auctionBid(bob.address, 0, '901699437494');
            auc = await auction.getGeniusAuction(0);
            console.log("AUCTION AFTER FIRST BID : ", auc);
            await auction.connect(sally).auctionBid(bob.address, 0, '12000000000000');
            auc = await auction.getGeniusAuction(0);
            console.log("AUCTION AFTER SECOND BID : ", auc);
            console.log("alice balance after second bid : ", await genius.balanceOf(alice.address));
            await ethers.provider.send("evm_increaseTime", [86400]);
            await ethers.provider.send("evm_mine");

            console.log("bob balance before claim: ", await genius.balanceOf(bob.address));
            console.log("sally balance before claim: ", await genius.balanceOf(sally.address));
            console.log("oaMintableBalance before claim: ", await genius.oaMintableBalance());
            await auction.connect(sally).claimAuction(bob.address, 0);
            console.log("bob balance after claim: ", await genius.balanceOf(bob.address));
            console.log("sally balance after claim: ", await genius.balanceOf(sally.address));
            console.log("oaMintableBalance after claim: ", await genius.oaMintableBalance());


            // await ethers.provider.send("evm_increaseTime", [86400]);
            // await ethers.provider.send("evm_mine");
            // await geniusCalendar.makeGeniusDaySummary(0);
          
        });
    });

});