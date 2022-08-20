const { expect } = require("chai");
const { ethers} = require("hardhat");
const {hexToBytes, bytesToHex, minerPopulations, samplePercentile, posE, negE} = require("./utils");

const GENIUS_PRECISION = 1000000000;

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

    it("Check percentile of principal=100", async () => {
        const principal = 100; 
        const real = 0.0006982265047;
        const percentileUInt = await genius.percentileUInt(principal);
        const percentile = percentileUInt / GENIUS_PRECISION;
        console.log("[Contract, Excel] = [%s, %s]", percentile, real);
        expect(percentile).to.be.closeTo(real, 0.000001);
    }),
    
    it("Check all percentiles", async () => {
        for(i = 0; i<samplePercentile.length; i++) {
            const principal = posE(1, i);
            const percentileUInt = await genius.percentileUInt(principal);
            const percentile = percentileUInt / GENIUS_PRECISION;
            console.log("[Contract, Excel] = [%s, %s]", percentile, samplePercentile[i]);
            expect(percentile).to.be.closeTo(samplePercentile[i], 0.000001);
        } 
    }),

    it("Check percentile of principal 9000", async () => {
        const principal = 9000; 
        const real = 0.002141;
        const percentileUInt = await genius.percentileUInt(principal);
        const percentile = percentileUInt / GENIUS_PRECISION;
        console.log("[Contract, Excel] = [%s, %s]", percentile, real);
        expect(percentile).to.be.closeTo(real, 0.000001);
    }),

    it("Check penaltyCounterDelta of principal 100", async () => {
        const principal = 100; 
        const real = 0.0001623551334;
        await genius.increasePenaltyCounter(principal);
        const pcUint = await genius.penaltyCounter();
        const pc = pcUint / GENIUS_PRECISION;
        console.log("[Contract, Excel] = [%s, %s]", pc, real);
        //expect(pc).to.be.closeTo(real, 0.000001);
    }),

    it("Check penaltyCounterDelta of principal 200", async () => {
        const principal = 200; 
        const real = 0.0001627960171;
        await genius.increasePenaltyCounter(principal);
        const pcUint = await genius.penaltyCounter();
        const pc = pcUint / GENIUS_PRECISION;
        console.log("[Contract, Excel] = [%s, %s]", pc, real);
        //expect(pc).to.be.closeTo(real, 0.000001);
    })
});
