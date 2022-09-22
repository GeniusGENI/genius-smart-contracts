const { use, expect } = require("chai");
const { ethers } = require("hardhat");
const { solidity } = require("ethereum-waffle");
use(solidity);

const minerPrincipal = "1_000_000_000_000_000";
const minerRewards = "200_000_000_000_000";
const testData = [
  {
    minerPrincipal: minerPrincipal,
    minerRewards: minerRewards,
    initialBurnedSupply: minerRewards,
    initialLockedSupply: minerPrincipal,
    initialTotalSupply: 0,
    daysLate: 7,
    claimedFinalLateDay: true,
  },
];

const formatGenius = (amount) => {
  return Number(ethers.utils.formatUnits(amount, 12));
};

describe("releaseShares tests", async () => {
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

  beforeEach(async function () {
    [deployer, alice, origin, originPrivileged, legacyGenius, bob, sally] =
      await ethers.getSigners();

    genius = await (
        await ethers.getContractFactory("GeniusMock")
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

    penalty = await(
        await ethers.getContractFactory("PenaltyCounterMock")
    ).deploy(genius.address, geniusCalendar.address);
    
      await genius.connect(originPrivileged).setStabilityPoolAddress(stability.address);
      await genius.connect(originPrivileged).setAuctionContract(auction.address);
      await genius.connect(originPrivileged).setCalendarContract(geniusCalendar.address);
      await genius.connect(originPrivileged).setPenaltyContract(penalty.address);      
  });


});
