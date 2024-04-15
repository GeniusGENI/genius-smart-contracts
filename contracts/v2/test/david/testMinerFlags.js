const { expect } = require('chai');
const { ethers } = require('hardhat');
const { PackedNewGeniusMiner, MinerFlags  } = require('../../utils/structures.js');
const { GeniusCalculator, getSharesFlags, constructShareFlags } = require('../../utils/index');
const { NULL_ADDRESS } = require('../../utils/constants');
const { deploy, deployAll } = require("../../utils/deployment")

describe('Miner Flags', function () {
    let calculator, genius, miners;
    let owner, addr1, addr2, addrs;

    before(async function () {
        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;

//        calculator = new GeniusCalculator();
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

    });

    // Overflow cases will come out incorrect but will output "OVERFLOW"
    const testCases = [
        { geniusAmount: 100, promiseDays: 90,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 200, promiseDays: 900,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 490,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 4444,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 290,  shareRate: 20000, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 490,  shareRate: 9999999, tolerance: 0.001 },
        { geniusAmount: 123456789, promiseDays: 1234,  shareRate: 9999999, tolerance: 0.001 },
        { geniusAmount: 9876543210123, promiseDays: 1000,  shareRate: 99999999, tolerance: 0.001 },
        { geniusAmount: 98765432101234, promiseDays: 90,  shareRate: 88889999999, tolerance: 0.001 },
        { geniusAmount: 98765432101234, promiseDays: 4444,  shareRate: 777788889999999, tolerance: 0.001 },
    ];

/*
    | bit 88 | bit 87 | bit 86   | bit 85    | bit 84      | bit 82 - 83 | bit 81  | bit 80 ... bit 1  |
    | Policy | Credit | Released | CO Access | Beneficiary | Reserved    | mintNft | Shares            |
*/
    describe('getSharesFlags Function Tests', function () {
        // Loop over all 32 possible combinations of the 5 flags
        for (let i = 0; i < 32; i++) {
            // Add varying shares for each test case to test different scenarios
            const sharesExample = BigInt(i);  // Use the loop index as an example shares amount
            const flagsBigNumber = BigInt(i) << BigInt(80);  // Set flags at high positions
            const bigNumber = flagsBigNumber + sharesExample;  // Combine shares and flags
            const binaryString = bigNumber.toString(2);  // Convert to binary string for logging

            it(`Test with flags and shares: ${binaryString}`, async function () {
                const { shares, mintNft, beneficiary, coAccess, released, credit, policy } = getSharesFlags(bigNumber);

                // Convert each bit to boolean and compare
                const expectedMintNft = Boolean((i >> 0) & 1);
                const expectedBeneficiary = Boolean((i >> 3) & 1);
                const expectedCoAccess = Boolean((i >> 4) & 1);
                const expectedReleased = Boolean((i >> 5) & 1);
                const expectedCredit = Boolean((i >> 6) & 1);
                const expectedPolicy = Boolean((i >> 7) & 1);

                expect(mintNft, "mintNft mismatch").to.equal(expectedMintNft);
                expect(beneficiary, "beneficiary mismatch").to.equal(expectedBeneficiary);
                expect(coAccess, "coAccess mismatch").to.equal(expectedCoAccess);
                expect(released, "released mismatch").to.equal(expectedReleased);
                expect(credit, "credit mismatch").to.equal(expectedCredit);
                expect(policy, "policy mismatch").to.equal(expectedPolicy);
                expect(shares).to.equal(sharesExample, "Shares mismatch");  // Verify that the shares are correctly extracted
            });
        }
    });


    // This is a simpler tests for the 6 flags
    describe('constructShareFlags Function Tests', function () {
        // Loop to generate 64 unique configurations skipping bits 2 and 3
        for (let i = 0; i < 64; i++) {
            it(`Test scenario #${i} with flag configuration: ${i.toString(2).padStart(8, '0')}`, function () {
                // Construct flag object based on the bits in i, while ensuring bits 2 and 3 are zero
                const index = (i & 0b11111001); // Mask to clear bits 2 and 3
                const flags = {
                    policy: Boolean(index & (1 << 7)),       // Bit 7
                    credit: Boolean(index & (1 << 6)),       // Bit 6
                    released: Boolean(index & (1 << 5)),     // Bit 5
                    coAccess: Boolean(index & (1 << 4)),     // Bit 4
                    beneficiary: Boolean(index & (1 << 3)),  // Bit 3, always 0, included for completeness
                    mintNft: Boolean(index & 1)              // Bit 0
                };

                const expectedFlagsInt = index;  // The expected result is the modified index with bits 2 and 3 as zero
                const constructedFlags = constructShareFlags(flags);

                // Check if the constructed flags integer matches the expected integer
                expect(constructedFlags).to.equal(expectedFlagsInt, `Mismatch for configuration: ${index.toString(2).padStart(8, '0')}`);
            });
        }
    });

    // This takes a 100 random possibilities and tests them. 16 flags.
    describe('MinerFlags Class Tests', function () {
        for (let testIndex = 0; testIndex < 100; testIndex++) {
            it(`Random test scenario #${testIndex}`, function () {
                let randomFlags = Math.floor(Math.random() * 65536);

                // Explicitly clear bits 9, 10
                randomFlags &= ~( (1 << 9) | (1 << 10));

                const minerFlags = new MinerFlags();
                // Set each flag based on its bit position
                minerFlags.era = Boolean(randomFlags & (1 << 0));
                minerFlags.exodus = Boolean(randomFlags & (1 << 1));
                minerFlags.reserved = Boolean(randomFlags & (1 << 2));
                minerFlags.lemClaim = Boolean(randomFlags & (1 << 3));
                minerFlags.noTx = Boolean(randomFlags & (1 << 4));
                minerFlags.ruAccess = Boolean(randomFlags & (1 << 5));
                minerFlags.auction = Boolean(randomFlags & (1 << 6));
                minerFlags.guaranteed = Boolean(randomFlags & (1 << 7));
                minerFlags.mintNft = Boolean(randomFlags & (1 << 8));
                // Make sure to handle all defined flags
                minerFlags.beneficiary = Boolean(randomFlags & (1 << 11));
                minerFlags.coAccess = Boolean(randomFlags & (1 << 12));
                minerFlags.released = Boolean(randomFlags & (1 << 13));
                minerFlags.credit = Boolean(randomFlags & (1 << 14));
                minerFlags.policy = Boolean(randomFlags & (1 << 15));

                const encodedFlags = minerFlags.encodeFlags();

                // Detailed logging
//                console.log(`Test #${testIndex}:`);
//                console.log(`Random flags = ${randomFlags.toString(2).padStart(16, '0')}`);
//                console.log(`Encoded flags = ${encodedFlags.toString(2).padStart(16, '0')}`);
//                console.log(`Flag settings: ${JSON.stringify(minerFlags)}`);

                expect(encodedFlags).to.equal(randomFlags, `Mismatch for random configuration: ${randomFlags.toString(2).padStart(16, '0')}`);
            });
        }
    });

        it(`Test Flags on Genius Miner`, async function () {
            const minerFlags = new MinerFlags();
            await genius.connect(addr1).mintFree();
            const geniusAmount = 123456789;
            const promiseDays = 1122;

            // assign specific properties for miner Flags
            minerFlags.era = false;
            minerFlags.exodus = false;
            minerFlags.reserved = false;
            minerFlags.lemClaim = false;
            minerFlags.noTx = true;
            minerFlags.ruAccess = false;
            minerFlags.auction = false;
            minerFlags.guaranteed = false;
            minerFlags.mintNft = false; // TODO -- this shows up on the share flags
            minerFlags.beneficiary = false;
            minerFlags.coAccess = false;
            minerFlags.released = false;
            minerFlags.credit = false;
            minerFlags.policy = false;

            let packedNewGeniusMiner = new PackedNewGeniusMiner(
                genius.address, // token address
                geniusAmount,            // amount (uint96)
                addr2.address,  // beneficiary address
                minerFlags.encodeFlags(), // flags (uint16)
                promiseDays,              // promiseDays (uint16)
                0,                // unused1 (uint64)
                NULL_ADDRESS,     // coAccess address
                0                 // unused2 (uint96)
            );

            const tx = await miners.connect(addr1).newGeniusMiner(
                                  packedNewGeniusMiner, addr1.address, geniusAmount);
            const rec = await tx.wait();

            // Find the 'MinerNew' event in the transaction receipt
            const event = rec.events.find(e => e.event === 'MinerNew');

            // Assert that the event was found
            expect(event, "Event 'MinerNew' was not emitted").to.not.be.undefined;


//            console.log(event.args);
            // get expected share flags
            const {shareFlags} = event.args;
            console.log(shareFlags);
            const expShareFlags = constructShareFlags(minerFlags);
            console.log({expShareFlags});
            console.log(`Encoded flags = ${minerFlags.encodeFlags().toString(2).padStart(16, '0')}`);


            // check for shareFlags
            expect(shareFlags, "flags mismatch").to.equal(expShareFlags);
        });
});
