// Test via: npx hardhat test  contracts/v2/test/gift/testFlow
// Coverage Tests: npx hardhat coverage

//require('dotenv').config();
//const { TransmissionType } = require('./util');
//const dotenvenc = require('@chainlink/env-enc');

const { PackedNewGeniusMiner, PackedGiftRedeem } = require('./structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");

describe("Gift Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius;
    let owner;
    let addr1;
    let addr2;
    let addrs;
    const initialAmountToGive = ethers.utils.parseUnits("1000", 18);
    const nullAddress = '0x0000000000000000000000000000000000000000';
    const GENIUS_OA = '0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266';

    beforeEach(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        // Deploying the contracts

        // Deploy Genius
        // todo -- this does not deploy here or in deployment script
//        Genius = await ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius");
//        genius = await Genius.deploy(GENIUS_OA, GENIUS_OA); // params: grantor, treasury
//        await genius.deployed();

        // Deploy Gift
        Gift = await ethers.getContractFactory("Gift");
        gift = await Gift.deploy();
        await gift.deployed();

        // Deploy Miners
// todo -- question -- why is this not able to deploy?
//        Miners = await ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners"); // path needed as there are multiple instances of Miners
//        miners = await Miners.deploy(); // can not deploy due to gas limit
//        await miners.deployed();

        // Mint tokens to owner -- 4960804579243055025665 tokens
        await gift.mintFree();

        const bal = await gift.balanceOf(owner.address)

        // Transfer tokens from owner to addr1
        await gift.transfer(addr1.address, initialAmountToGive);

        // Check balance of addr1
        expect(await gift.balanceOf(addr1.address)).to.equal(initialAmountToGive);
    });

    describe("Basic Tests", function () {
        it("mintFree produces expected mint amount", async function () {
            const amount = ethers.BigNumber.from("4960804579243055025665").sub(initialAmountToGive);
            const bal = await gift.balanceOf(owner.address)

            // check owner balance
            expect(await gift.balanceOf(owner.address)).to.equal(amount);
        });

        it("Should transfer tokens from addr1 to addr2", async function () {
            expect(await gift.balanceOf(addr1.address)).to.equal(initialAmountToGive, "address 1 should equal 'initialAmountToGive'");


            const amount = ethers.utils.parseUnits("1000", 18);
            // Transfer tokens from addr1 to addr2
            await gift.connect(addr1).transfer(addr2.address, amount);

            // Check final balances
            expect(await gift.balanceOf(addr1.address)).to.equal(0, "address 1 should have zero balance");
            expect(await gift.balanceOf(addr2.address)).to.equal(amount, "address 2 should equal 'amount'");
        });

        it("Max supply is correct", async function () {
            const amount = ethers.utils.parseUnits("1000", 18);
            const statedMaxSupply = ethers.BigNumber.from("16570168780000000000000000000000000000");

            // Get Max from contract
            const maxSupply = await gift.maxSupply();

            // expected max supply in contract to equal intended value
            expect(maxSupply).to.equal(statedMaxSupply);
        });

        it("All address constants defined in AllContracts.sol are not the zero address", async function () {
            expect(await gift.GENIUS_CONTRACT_AUCTIONS()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_CALENDAR()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_COLLATERAL_AUCTIONS()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_GIFT_TOKEN()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_LEGACY()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_MINERS()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_NFT_CONTROLLER()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_NFT_EDITION()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_NFT_ROYALTIES()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_REWARDS()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_TOKEN()).to.not.equal(nullAddress);
            expect(await gift.GENIUS_CONTRACT_VAULT()).to.not.equal(nullAddress);
        });

        it("Name as expected", async function () {
            const expectedValue = "Genius IQ Feature Token";
            expect(await gift.name()).to.equal(expectedValue);
        });

        it("Decimals as expected", async function () {
            const expectedValue = 18;
            expect(await gift.decimals()).to.equal(expectedValue);
        });

        it("Symbol as expected", async function () {
            const expectedValue = "GIFT";
            expect(await gift.symbol()).to.equal(expectedValue);
        });

        describe("Functions intended as internal are Internal", function () {
            let internalFunctionNames = ["_baseGenius", "_constantNameHash", "_mintWithGenius"];

            internalFunctionNames.forEach(functionName => {
                it(`should fail to call the internal function ${functionName}`, async function () {
                    // Attempt to call the internal function
                    try {
                        await gift[functionName](); // Dynamic function call
                        expect.fail(`Should not be able to call internal function ${functionName}`);
                    } catch (error) {
                        // Check if the error is due to the function being inaccessible
                        expect(error.message).to.include("is not a function");
                    }
                });
            });
        });
    });

    describe("Mint Tests", function () {
        it("Mint produces expected tokens", async function () {
            const amount = ethers.utils.parseUnits("1000", 18);
            // Transfer tokens from addr1 to addr2
            await gift.connect(addr2).mint(amount);

            // expected amount to mint (amount) to equal current balance
            expect(await gift.balanceOf(addr2.address)).to.equal(amount);
        });
//    function delegateMint(address _from, address _to, uint256 _genius)

        it("delegateMint produces expected tokens", async function () {
            const amount = ethers.utils.parseUnits("1000", 18);
            // Transfer tokens from owner to addr2 -- wait, what?
            await gift.connect(addr2).delegateMint(owner.address, addr2.address, amount);

            // expected amount to mint (amount) to equal current balance
            expect(await gift.balanceOf(addr2.address)).to.equal(amount);
        });

        it("delegateMint should have safeguards", async function () {
            const amount = ethers.utils.parseUnits("1000", 18);

            // Transfer tokens from owner to addr2
            await expect(gift.connect(addr2).delegateMint(owner.address, addr2.address, amount)).to.be.reverted;
        });


    });


    describe("Access Tests", function () {
        describe("redeem", function () {
            it("Expect redeem to fail from non miner--GENIUS_CONTRACT_MINERS", async function () {
                const packedGiftRedeem = new PackedGiftRedeem(
                    owner.address,
                    1000,
                    5000
                );
                await expect(gift.redeem(packedGiftRedeem)).to.be.revertedWith("EUnauthorized");
            });
            it("Expect redeem to succeed from non miner--GENIUS_CONTRACT_MINERS", async function () {
                let minerAddress = owner.address;
                const packedGiftRedeem = new PackedGiftRedeem(
                    owner.address,
                    1000,
                    5000
                );
                // todo -- this is likely a smart contract in production
//                let tx = await gift.connect(MINER_ACCOUNT).redeem(packedGiftRedeem);
//                let res = await tx.wait(1);
//                expect(rec.status).to.equal(1);
                expect(1).to.equal(0);
            });

        });


    });


    describe("Redeem Tests", function () {
        let packedNewGeniusMiner;

        beforeEach(async function () {
            packedNewGeniusMiner = new PackedNewGeniusMiner(
                '0xTokenAddress', // token address
                100,            // amount (uint96)
                addr2.address,  // beneficiary address
                32768,                // flags (uint16)
                4444,              // promiseDays (uint16)
                0,                // unused1 (uint64)
                nullAddress,     // coAccess address
                0                 // unused2 (uint96)
            );
        });

        describe("Redeem works as intended with correct values set", function () {
            beforeEach(async function () {
                let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, 0);
                console.log("miners has been newGeniusMinered")
                let rec = await tx.wait(1)
            });

            it("should create newGeniusMiner", async function () {
                console.log("here is the receipt of newGeniusMiner. Does it have a return value called minerKey?")
                console.log(rec)
                expect(rec.status).to.equal(1);
            });


//    struct MinerStorage {
//        uint8 state;
//        uint64 genius;
//        uint16 promiseDays;
//        uint88 share;
//        uint24 startDay;
//        uint24 eraStart;
//        uint32 premiumStart;
//    }
            it("should have balance in correct account", async function () {
                let minerKey = 0; // todo -- get minerKey from event or receipt
                let minerStorage = await miners.connect(addr1).minderStorage(addr1.addr, minerKey)
                expect(minerStorage.promisedDays).to.equal(packedNewGeniusMiner.promisedDays);
            });
        });

        describe("Special Cases for Redeem", function() {
            it("Owner Ignored during Redeem", async function () {
                let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, 0);
                console.log("miners has been newGeniusMinered")
                let rec = await tx.wait(1)
            });

            it("Credit Ignored during Redeem", async function () {
                let creditArgument = 1942;
                let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, creditArgument);
                console.log("miners has been newGeniusMinered")
                let rec = await tx.wait(1)

                let minerKey = 0; // todo -- get minerKey from event or receipt
                let minerStorage = await miners.connect(addr1).minderStorage(addr1.addr, minerKey)
                expect(packedNewGeniusMiner.amount).to.not.equal(creditArgument, "amount in our structure should not equal our fake credit value");
                expect(minerStorage.genius).to.not.equal(creditArgument);
            });

        });

    });

});

// todo --
// giftGenius -- it is a pure function which should return an expected amount. Edge cases?
// shares -- pure function
//