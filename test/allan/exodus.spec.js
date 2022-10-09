const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("Miners.sol - exodus tests", async () => {
    describe("Exodus ", function () {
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


        it("exodus miner(s)", async () => {
            await genius.connect(bob).testMint("10000000000000000"); //10 million geni
            //first miner 100k geni advanced miner
            await miners.connect(bob).newGeniusMiner("100000000000000", 1, 140);
            //expect bob balance after first miner 10 million - 100k = 9 million 900k geni
            expect(await genius.balanceOf(bob.address)).to.equal("9900000000000000");
            //second miner 500k geni simple miner
            await miners.connect(bob).newGeniusMiner("500000000000000", 0, 400);
            //expect bob balance after second miner  9 million 900k geni - 500k = 9 million 400k geni
            expect(await genius.balanceOf(bob.address)).to.equal("9400000000000000");
            await miners.connect(bob).newGeniusMiner("2000000000000000", 1, 90); // miner 2 million geni
            await miners.connect(bob).newGeniusMiner("4000000000000000", 0, 50); // miner 4 million geni
            await miners.connect(bob).newGeniusMiner("900000000000000", 1, 400); // miner 900k geni
            expect(await genius.balanceOf(bob.address)).to.equal("2500000000000000");
            await miners.connect(bob).proofOfExodus(exodus.address);
            expect(await exodus.balanceOf(bob.address)).to.equal("10000000000000000");
            console.log("bob exodus balance : ", await exodus.balanceOf(bob.address));
            let miners = await miners.getMiners(bob.address);
            for(i = 0; i < miners.length; i++) {
                expect(miners[i].exodus).to.equal(true);
            }
            expect(await genius.balanceOf(bob.address)).to.equal("0");
            console.log("bob genius balance after exodus : ", await genius.balanceOf(bob.address));
        });
        
    });

});
