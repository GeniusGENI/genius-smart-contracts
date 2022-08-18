const { expect } = require("chai");
const { ethers } = require("hardhat");
const data = require("../../data/genius-account-claims.json");
const {hexToBytes, bytesToHex, minerPopulations} = require("./utils");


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
    it("Should work with percentile", async () => {
        console.log(minerPopulations);
        console.log("Total Supply: ", await genius.totalSupply());
        const principal = 9000;
        //const percentileQuad = await genius.percentileQuad(principal);
        //console.log("percentileQuad=", percentileQuad);
        //console.log("Bytes of percentileQuad=", hexToBytes(percentileQuad));
        // const percentileUInt = await genius.percentileQuadToUInt(hexToBytes(percentileQuad));
        // let a = "0x7fff8000000000000000000000000000";
        // let b = await genius.fromUInt("1000000000");
        // let c = await genius.mul(hexToBytes(a), hexToBytes(b));
        // console.log("c=", c);
        // console.log("c=", await genius.toUInt(hexToBytes(c)));
        const percentileUInt = await genius.percentileUInt(principal);
        console.log("Percentile*(10^9)=", percentileUInt);

        // a = "1000000000", b = "4000000000";
        // a1 = await genius.fromUInt(a);
        // b1 = await genius.fromUInt(b);
        // c1 = await genius.mul(hexToBytes(a1), hexToBytes(b1));
        // console.log(await genius.toUInt(await genius.mul(hexToBytes(c1), hexToBytes(await genius.fromUInt(a)))))


    })
});
