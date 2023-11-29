const { ethers } = require("hardhat");
const { expect } = require("chai");
const { format } = require("../../../utils");

describe("mintSummary", function () {
    let genius, calendar;

    beforeEach(async function () {
        [deployer, ...addrs] = await ethers.getSigners();

        genius = await ethers.getContractFactory("Genius");
        calendar = await ethers.getContractFactory("Calendar");
    
        genius = await genius.deploy(
          deployer.address,
          deployer.address,
          deployer.address
        );
    
        calendar = await calendar.deploy(genius.address);

        await genius.setCalendarContract(calendar.address)


    });
    it("Should return days snapshot", async () => {

        await calendar.makeGeniusDaySummary(1);

        await calendar.geniusSummarySnapshot(0, 1, 1)
        await calendar.genius10DaySummarySnapshot(0, 1, 1)
        await calendar.genius100DaySummarySnapshot(0, 1, 1)
        await calendar.genius1000DaySummarySnapshot(0, 1, 1)
    })
});
