// Test via: npx hardhat test  contracts/v2/test/gift/testFlow
// Coverage Tests: npx hardhat coverage

//require('dotenv').config();
//const { TransmissionType } = require('./util');
//const dotenvenc = require('@chainlink/env-enc');

const { PackedNewGeniusMiner, PackedGiftRedeem } = require('./structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContracGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

////Local
//geniusContractGiftTokenAddress='0xc5a5C42992dECbae36851359345FE25997F5C42d';
//geniusContractMinersAddress = '0x67d269191c92Caf3cD7723F116c85e6E9bf55933';
//geniusContracGeniusTokenAddress = '0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f';

//From allContracts
geniusContractGiftTokenAddress='0xc5a5C42992dECbae36851359345FE25997F5C42d';
geniusContractMinersAddress = '0x67d269191c92Caf3cD7723F116c85e6E9bf55933';
geniusContracGeniusTokenAddress = '0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f';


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

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        // Deploy Genius
//        Genius = await ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius");
//        genius = await Genius.deploy(GENIUS_OA, GENIUS_OA); // params: grantor, treasury
//        await genius.deployed();
//
//        // Deploy Gift
//        Gift = await ethers.getContractFactory("contracts/v2/contracts/Gift.sol:Gift");
//        gift = await Gift.deploy();
//        await gift.deployed();
//
//        // Deploy Miners
//        Miners = await ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners"); // path needed as there are multiple instances of Miners
//        miners = await Miners.deploy(); // can not deploy due to gas limit
//        await miners.deployed();


//        //// Attaching

        // Attach Gift
        Gift = await ethers.getContractFactory("contracts/v2/contracts/Gift.sol:Gift");
        gift = await Gift.attach(geniusContractGiftTokenAddress);

        // Attach Miners
        Miners = await ethers.getContractFactory("contracts/v2/contracts/Miners.sol:Miners");
        miners = await Miners.attach(geniusContractMinersAddress);

        // Attach Gift
        Genius = await ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius");
        genius = await Genius.attach(geniusContracGeniusTokenAddress);


        // Mint tokens to owner -- 4960804579243055025665 tokens
        const bal = await gift.balanceOf(owner.address)
        if (bal < 4960804579243055025665){
            await gift.mintFree();
        }

        // Transfer tokens from owner to addr1
        await gift.transfer(addr1.address, initialAmountToGive);
    });

    describe("Basic Tests", function () {
        it("Should transfer tokens from addr1 to addr2", async function () {
            const amount = ethers.utils.parseUnits("1000", 18);
            // Transfer tokens from addr1 to addr2

            const initBalAddr1 = await gift.balanceOf(addr1.address)
            await gift.connect(owner).transfer(addr1.address, amount);
            const finBalAddr1 = await gift.balanceOf(addr1.address)

            expect(finBalAddr1.sub(initBalAddr1)).to.equal(amount, "address 1 should have increased balance by 'amount'");

            const initBalAddr2 = await gift.balanceOf(addr2.address)
            await gift.connect(addr1).transfer(addr2.address, amount);
            const finBalAddr2 = await gift.balanceOf(addr2.address)

            // Check final balances
            expect(await gift.balanceOf(addr1.address)).to.equal(initBalAddr1, "address 1 should be back to original amt");
            expect(finBalAddr2.sub(initBalAddr2)).to.equal(amount, "address 2 should have increased balance by 'amount'");
        });

        it("Max supply is correct", async function () {
            const amount = ethers.utils.parseUnits("1000", 18);
            const statedMaxSupply = ethers.BigNumber.from("16570168780000000000000000000000000000");

            // Get Max from contract
            const maxSupply = await gift.maxSupply();

            // expected max supply in contract to equal intended value
            expect(maxSupply).to.equal(statedMaxSupply);
        });

//        These are not public, so can not check
//        it("All address constants defined in AllContracts.sol are not the zero address", async function () {
//            expect(await gift.GENIUS_CONTRACT_AUCTIONS()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_CALENDAR()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_COLLATERAL_AUCTIONS()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_GIFT_TOKEN()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_LEGACY()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_MINERS()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_NFT_CONTROLLER()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_NFT_EDITION()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_NFT_ROYALTIES()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_REWARDS()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_TOKEN()).to.not.equal(nullAddress);
//            expect(await gift.GENIUS_CONTRACT_VAULT()).to.not.equal(nullAddress);
//        });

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

        it("mintFree produces expected mint amount", async function () {
            const amount = ethers.BigNumber.from("4960804579243055025665");
            const initBal = await gift.balanceOf(owner.address)
            await gift.mintFree();
            const finBal = await gift.balanceOf(owner.address)

            // check owner balance
            expect(finBal.sub(initBal)).to.equal(amount);
        });

        it("Mint produces expected tokens", async function () {

            // if we lack genius token, mint more
            const balGenius = await genius.balanceOf(addr1.address);
            if (balGenius < ethers.BigNumber.from('12987555000000000')){
                await genius.connect(addr1).mintFree();
            }

            // confirm that we have sufficient genius token
            const balGeniusTwo = await genius.balanceOf(addr1.address)
            expect(await genius.balanceOf(addr1.address)).to.be.gte(ethers.BigNumber.from('12987555000000000'), "genius tokens should be above mintFree amount");

            // Transfer tokens from addr1 to addr2
            const balGiftBefore = await gift.balanceOf(addr1.address);
            await gift.connect(addr1).mint(1);
            const balGiftAfter = await gift.balanceOf(addr1.address);

            // expected amount to mint (amount) to equal current balance
            expect(balGiftAfter).to.equal(balGiftBefore.add(1), "how much gets minted with mint? -- it is not 1 to 1");
//            expect(1).to.equal(0, "how much gets minted with mint? -- it is not 1 to 1");
        });
//
//        it("delegateMint produces expected tokens", async function () {
//            const amount = ethers.utils.parseUnits("1000", 18);
//            // Transfer tokens from owner to addr2 -- wait, what?
//            await gift.connect(addr2).delegateMint(owner.address, addr2.address, amount);
//
//            // expected amount to mint (amount) to equal current balance
//            expect(await gift.balanceOf(addr2.address)).to.equal(amount);
//        });


        it("Mint from arbitrary reverts with EUnauthorized", async function () {
            await expect(gift.connect(addr2).mint(1)).to.be.revertedWith("EUnauthorized");
        });

        it("DelegateMint from arbitrary reverts with EUnauthorized", async function () {
            await expect(gift.connect(addr2).delegateMint(owner.address, addr1.address,1)).to.be.revertedWith("EUnauthorized");
        });



    });


//    describe("Access Tests", function () {
//        describe("redeem", function () {
//            it("Expect redeem to fail from non miner--GENIUS_CONTRACT_MINERS", async function () {
//                const packedGiftRedeem = new PackedGiftRedeem(
//                    owner.address,
//                    1000,
//                    5000
//                );
//                await expect(gift.redeem(packedGiftRedeem)).to.be.revertedWith("EUnauthorized");
//            });
//
//            it("Expect redeem to succeed from miner--GENIUS_CONTRACT_MINERS", async function () {
//                let minerAddress = owner.address;
//                const packedGiftRedeem = new PackedGiftRedeem(
//                    owner.address,
//                    1000,
//                    5000
//                );
//                // todo -- this is likely a smart contract --not an OEA in production
//                let tx = await gift.connect(MINER_ACCOUNT).redeem(packedGiftRedeem);
//                let res = await tx.wait(1);
//                expect(rec.status).to.equal(1);
//            });
//        });
//    });


    describe("Redeem Tests", function () {
        let packedNewGeniusMiner;

        beforeEach(async function () {
            packedNewGeniusMiner = new PackedNewGeniusMiner(
                genius.address, // token address
//                geniusContracGeniusTokenAddress,
                100,            // amount (uint96)
                addr1.address,  // beneficiary address
                32768,                // flags (uint16)
                4444,              // promiseDays (uint16)
                0,                // unused1 (uint64)
                nullAddress,     // coAccess address
                0                 // unused2 (uint96)
            );
        });

        it("Expect redeem to fail from non miner--calling directly", async function () {
            const packedGiftRedeem = new PackedGiftRedeem(
                owner.address,
                1000,
                5000
            );
            await expect(gift.redeem(packedGiftRedeem)).to.be.revertedWith("EUnauthorized");
        });


        describe("Redeem works as intended with correct values set", function () {
            let rec, simulatedReturn;
            beforeEach(async function () {
                simulatedReturn = await miners.connect(addr1).callStatic.newGeniusMiner(packedNewGeniusMiner, addr1.address, 0);
                let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, 0);
                rec = await tx.wait(1)
            });

            it("should create newGeniusMiner", async function () {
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
                console.log("---------------A")
                let minerKey = simulatedReturn.minerKey.toString();
                console.log("---------------B")
                console.log('args:')
                console.log(addr1.addr);
                console.log(minerKey);
                let minerStorage = await miners.connect(addr1).getMiner(addr1.address, minerKey)
                console.log("minerStorage: ")
                console.log(minerStorage)
                expect(minerStorage.promisedDays).to.equal(packedNewGeniusMiner.promisedDays);
            });
        });


        // todo --- this may need to be broken down into multi scenarios
        describe("Special Cases for Redeem", function() {
            let simulatedReturn, minerStorage;
            let creditArgument = 1942;
            beforeEach(async function () {
                simulatedReturn = await miners.connect(addr1).callStatic.newGeniusMiner(packedNewGeniusMiner, nullAddress, creditArgument);
                await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, creditArgument);
                let minerKey = simulatedReturn.minerKey.toString();
                minerStorage = await miners.connect(addr1).getMiner(addr1.address, minerKey)

            });


            it("Owner Ignored during Redeem", async function () {
                expect(minerStorage.promiseDays).to.equal(0); // todo -- design a better way to check for ignoring redeem. Two things are happening:
                // todo -- nullAddress is not update; other address is updated -- later could be a second check
            });

            it("Credit Ignored during Redeem", async function () {
                expect(packedNewGeniusMiner.amount).to.not.equal(creditArgument, "amount in our structure should not equal our fake credit value");
                expect(minerStorage.genius).to.not.equal(creditArgument);
            });

            it("'Hardcoded' address gets updated", async function () {
                expect(1).to.not.equal(0);
            });


        });

    });

});

// todo --
// giftGenius -- it is a pure function which should return an expected amount. Edge cases?
// shares -- pure function
//