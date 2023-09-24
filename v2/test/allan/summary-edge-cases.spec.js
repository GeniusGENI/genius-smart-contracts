const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");

use(solidity);

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 9));
};

describe("Calendar.sol - sumary tests", async () => {
    describe("calednar ", function () {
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
        
        mock = await (
            await ethers.getContractFactory("ERC")
        ).deploy();

        miners = await (
            await ethers.getContractFactory("Miners")
        ).deploy(genius.address, penalty.address, geniusCalendar.address, stability.address, mock.address);

        token = await(
            await ethers.getContractFactory("ERC")
        ).deploy();

        await auction.setCalendarContract(geniusCalendar.address);

        await genius.setAuctionContract(auction.address);

        await genius.setStabilityPoolAddress(stability.address);

        await genius.setCalendarContract(geniusCalendar.address);

        await genius.setMinersContract(miners.address);

        await genius.setPenaltyContract(penalty.address);

        });

        
  });
});