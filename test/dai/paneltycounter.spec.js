const { expect } = require("chai");
const { ethers} = require("hardhat");
const {hexToBytes, bytesToHex, minerPopulations, samplePercentile, posE, negE} = require("./utils");

const PERCENT_PRECISION = 100;
const PENALTY_PRECISION = 1000_000_000_000;


describe("Penalty Counter", async () => {
    let genius;
    beforeEach(async function () {
        [deployer] = await ethers.getSigners();
        genius = await ethers.getContractFactory("GeniusMock");

        genius = await genius.deploy(
            deployer.address,
            deployer.address,
            deployer.address
        );
        for(i = 0; i <minerPopulations.length; i++)
            await genius.setPopulation(i, minerPopulations[i]);
    }),

    it("Check percentile of principal=100 * 10^12", async () => {
        const principal = posE(100, 12); 
        const real = 0.5677977936;
        const percentileUInt = await genius.getPercentile(principal);
        const percentile = percentileUInt / PERCENT_PRECISION;
        console.log("100 * 10^12: [Contract, Excel] = [%s, %s]", percentile, real);
        expect(percentile).to.be.closeTo(real, 1 / PERCENT_PRECISION);
    }), 
    it("Check percentile of principal=100 * 10^13", async () => {
        const principal = posE(100, 13); 
        const real = 0.8331238654;
        const percentileUInt = await genius.getPercentile(principal);
        const percentile = percentileUInt / PERCENT_PRECISION;
        console.log("100 * 10^13: [Contract, Excel] = [%s, %s]", percentile, real);
        expect(percentile).to.be.closeTo(real, 1 / PERCENT_PRECISION);
    }),
    it("Check percentile of between 100 * 10^12 and 100 * 10^13", async () => {
        const principal = posE(500, 12); 
        const real =0.685720492;
        const percentileUInt = await genius.getPercentile(principal);
        const percentile = percentileUInt / PERCENT_PRECISION;
        console.log("Between 12 and 13: [Contract, Excel] = [%s, %s]", percentile, real);
        expect(percentile).to.be.closeTo(real, 1 / PERCENT_PRECISION);
    }),
    
    it("Check all percentiles", async () => {
        for(i = 0; i<samplePercentile.length; i++) {
            const principal = posE(1, i);
            const percentileUInt = await genius.getPercentile(principal);
            const percentile =  percentileUInt / PERCENT_PRECISION;
            console.log("All: [Contract, Excel] = [%s, %s]", percentile, samplePercentile[i]);
            expect(percentile).to.be.closeTo(samplePercentile[i], 1 / PERCENT_PRECISION);
        } 
    }),

    it("Check increasePenaltyCounter of principal posE(500, 12)", async () => {
        const principal = posE(500, 12); ; 
        const real = 1.883808092;
        await genius._increasePenaltyCounter(principal);
        const pc = await genius.penaltyCounter() / PENALTY_PRECISION;
        console.log("Penalty Counter Delta: [Contract, Excel] = [%s, %s]", pc, real);
        expect(pc).to.be.closeTo(real, 5/PERCENT_PRECISION);
    }),

    it("Check increasePenaltyCounter of principal posE(900, 12)", async () => {
        const principal = posE(900, 12); ; 
        const real = 1.979182555;
        await genius._increasePenaltyCounter(principal);
        const pc = await genius.penaltyCounter() / PENALTY_PRECISION;
        console.log("Penalty Counter Delta: [Contract, Excel] = [%s, %s]", pc, real);
        expect(pc).to.be.closeTo(real, 5/PERCENT_PRECISION);
    })
});
