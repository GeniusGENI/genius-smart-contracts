// Test via: npx hardhat test contracts/v2/test/gift/testFlow
// or npx hardhat test contracts/v2/test/gift/testFlow.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedNewGeniusMiner, PackedGiftRedeem } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, calculateExpectedGiftAfterMintingWithGenius } = require('../../utils/index.js');
const { INITIAL_SHARE_RATE, SHARE_PRECISION, PHI_PRECISION, PHI_DIV_100, MIN_GENIUS_FOR_GIFT,
        MINER_MAX_GENIUS} = require('../../utils/constants.js');

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

////Local
//geniusContractGiftTokenAddress='0xc5a5C42992dECbae36851359345FE25997F5C42d';
//geniusContractMinersAddress = '0x67d269191c92Caf3cD7723F116c85e6E9bf55933';
//geniusContractGeniusTokenAddress = '0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f';

geniusContractGiftTokenAddress='0xc5a5C42992dECbae36851359345FE25997F5C42d';
geniusContractMinersAddress = '0x67d269191c92Caf3cD7723F116c85e6E9bf55933';
geniusContractGeniusTokenAddress = '0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f';
const geniusContractCalendarAddress = '0x09635F643e140090A9A8Dcd712eD6285858ceBef';
const geniusContractLibGeniusAddress = '0x59b670e9fA9D0A427751Af201D676719a970857b';

describe("Gift Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar;
    let owner, addr1, addr2, addrs;
    const initialAmountToGive = ethers.utils.parseUnits("1000", 18);
    const nullAddress = '0x0000000000000000000000000000000000000000';
    const GENIUS_OA = '0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266';

    beforeEach(async function () {

        // todo -- consider creating/importing a deployment function that returns the contracts or contract-holding class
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

        // Attach Genius
        Genius = await ethers.getContractFactory("contracts/v2/contracts/Genius.sol:Genius");
        genius = await Genius.attach(geniusContractGeniusTokenAddress);

        // Attach Calendar
        Calendar = await ethers.getContractFactory("contracts/v2/contracts/Calendar.sol:Calendar");
        calendar = await Calendar.attach(geniusContractCalendarAddress);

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

            expect(finBalAddr1.sub(initBalAddr1), "address 1 should have increased balance by 'amount'").to.equal(amount);

            const initBalAddr2 = await gift.balanceOf(addr2.address)
            await gift.connect(addr1).transfer(addr2.address, amount);
            const finBalAddr2 = await gift.balanceOf(addr2.address)

            // Check final balances
            expect(await gift.balanceOf(addr1.address), "address 1 should be back to original amt").to.equal(initBalAddr1);
            expect(finBalAddr2.sub(initBalAddr2), "address 2 should have increased balance by 'amount'").to.equal(amount);
        });

        it("Max supply is correct", async function () {
            const amount = ethers.utils.parseUnits("1000", 18);
            const statedMaxSupply = ethers.BigNumber.from("16570168780000000000000000000000000000");

            // Get Max from contract
            const maxSupply = await gift.maxSupply();

            // expected max supply in contract to equal intended value
            expect(maxSupply).to.equal(statedMaxSupply);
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
                        expect(error.message, `${functionName} should be private`).to.include("is not a function");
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

        it("Local mint calculations match expectation", async function () {
            const amount = ethers.BigNumber.from('10').pow(7);
            const shareRate = ethers.BigNumber.from('3372037827506');
            const hardcodedGift = ethers.BigNumber.from('4919736739611');
            const expectedGift = calculateExpectedGiftAfterMintingWithGenius(amount, shareRate);
            expect(hardcodedGift, "hardcoded calculations not matching local calculations").to.equal(expectedGift);
        });

        describe("Mint produces expected tokens", function () {
           let balGiftBefore, balGeniusTwo, expectedGift, amount;
           beforeEach(async function () {
                amount = ethers.BigNumber.from('10').pow(7);

                // if we lack genius token, mint more
                const balGenius = await genius.balanceOf(addr1.address);
                if (balGenius < ethers.BigNumber.from('12987555000000000')){
                    await genius.connect(addr1).mintFree();
                }

                // confirm that we have sufficient genius token
                balGeniusTwo = await genius.balanceOf(addr1.address)

                // get expectedGift from minting amount at shareRate
                const shareRate = await miners.shareRate();
                expectedGift = calculateExpectedGiftAfterMintingWithGenius(amount, shareRate);

                // Transfer tokens from addr1 to addr2
                balGiftBefore = await gift.balanceOf(addr1.address);
                await gift.connect(addr1).mint(amount);
            });

            it("num gift tokens minted is correct", async function () {
                const balGiftAfter = await gift.balanceOf(addr1.address);
                // expected amount to mint (amount) to equal current balance
                const minted = balGiftAfter.sub(balGiftBefore);

                expect(minted, "Incorrect mint amount").to.equal(expectedGift);
            });

            it("num Genius tokens burned is correct", async function () {
                // expected amount to mint (amount) to equal current balance
                const balGeniusFinal = await genius.balanceOf(addr1.address)
                expect(balGeniusTwo.sub(balGeniusFinal).toString(), "Incorrect Genius burned").to.equal(amount.toString());
            });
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


        it("Mint from arbitrary reverts with ERC1618InsufficientBalance -- when no Genius tokens", async function () {
            await expect(gift.connect(addr2).mint(1)).to.be.revertedWith("ERC1618InsufficientBalance");
        });

        it("DelegateMint from arbitrary reverts with EUnauthorized", async function () {
            await expect(gift.connect(addr2).delegateMint(owner.address, addr1.address,1)).to.be.revertedWith("EUnauthorized");
        });

    });

    describe("giftGenius and shares", function () {
        const INITIAL_SHARE_RATE = ethers.BigNumber.from('2618033988749');
        const SHARE_PRECISION = ethers.utils.parseEther("1"); // 10**18
        const PHI_PRECISION = ethers.BigNumber.from('1' + '0'.repeat(27)); // 10**27
        const PHI_DIV_100 = ethers.BigNumber.from('1618033988749894848204586834').div(100);

        describe("giftGenius", function () {
            it("off-chain == onchain calculations", async function () {
                let amount = ethers.BigNumber.from("100000");
                let shareRate = ethers.BigNumber.from("100000");

                let expectedGenius = calculateExpectedGeniusAfterRedeemingGift(amount, shareRate);
                let geniusAmount = await gift.connect(addr1).giftGenius(amount, shareRate);
                expect(geniusAmount).to.equal(expectedGenius);
            });


            it("below amount threshold produces 0 Genius", async function () {
                const amountThreshold = SHARE_PRECISION.div(INITIAL_SHARE_RATE)
                expect(amountThreshold).to.equal(381966); // 381966.01125

                let shareRate = ethers.BigNumber.from("123");

                let geniusAmount = await gift.connect(addr1).giftGenius(amountThreshold, shareRate); // 381966 < 381966.01125
                expect(geniusAmount).to.equal(0);
            });

            it("Match excel calculations", async function () {
                const amount = ethers.BigNumber.from("6028820469289120000000");
                let shareRate = ethers.BigNumber.from("3557400000000");
                let excelGeniusCalculation = ethers.BigNumber.from("11427880979660800");

                let expectedGenius = calculateExpectedGeniusAfterRedeemingGift(amount, shareRate);
                let geniusAmount = await gift.connect(addr1).giftGenius(amount, shareRate); // 381966 < 381966.01125
                expect(geniusAmount, "on/off chain calculation mismatch").to.equal(expectedGenius);
                expect(geniusAmount, "calculation mismatch with Excel").to.equal(excelGeniusCalculation);

            });

            // todo -- consider the numbers here more
            it("giftGenius view function returns equal gift amount for any genius amount above MINER_MAX_GENIUS", async function () {
                const amountMax = MINER_MAX_GENIUS;
                const amountAboveMax = MINER_MAX_GENIUS.mul(2);
                let shareRate = await miners.shareRate();

                let giftMax = await gift.connect(addr1).giftGenius(amountMax, shareRate); // 381966 < 381966.01125
                let giftOverMax = await gift.connect(addr1).giftGenius(amountAboveMax, shareRate); // 381966 < 381966.01125
                expect(giftMax).to.equal(giftOverMax); //
            });

/*
            it("below rate threshold produces 0 Genius", async function () {
    //            // max rate
    //            const rateThreshold = SHARE_PRECISION.div(ethers.BigNumber.from("381967"));
    //            expect(rateThreshold).to.equal(2618027211774); // 2618027211774.839
    //            let geniusAmount = await gift.connect(addr1).giftGenius(381967, 2618027211774);
    //            expect(geniusAmount).to.equal(0);
                expect(0, "i don't think we need this test").to.equal(0);
            });
*/

        });
        describe("shares", function () {
            it("off-chain == onchain calculations", async function () {
                let amount = ethers.BigNumber.from("100000");
                let shareRate = ethers.BigNumber.from("100000");

                let expectedShares = calculateExpectedGeniusAfterRedeemingGift(amount, shareRate) * SHARE_PRECISION / amount;
                let sharesAmount = await gift.connect(addr1).shares(amount, shareRate);
                expect(sharesAmount).to.equal(expectedShares);
            });

        });

    });

//    function shares(uint256 _amount, uint256 _shareRate)
//        external pure returns(uint256 _shares)
//    {
//        unchecked {
//            // Overflow not possible:
//            // Max Value = (2^128-1) * SHARE_PRECISION --> ~187.8 bits
//            _shares = giftGenius(_amount, _shareRate) * SHARE_PRECISION
//                / _shareRate;
//        }
//    }



    describe("Redeem Tests", function () {
        let packedNewGeniusMiner, giftBalInitial, balGiftBefore;
        const giftToRedeem = ethers.BigNumber.from("1000000000");

        beforeEach(async function () {
            giftBal = await gift.balanceOf(addr1.address);
            let shareRate = await miners.shareRate();
            let expectedGenius = calculateExpectedGeniusAfterRedeemingGift(giftToRedeem, shareRate); // invest all
            balGiftBefore = await gift.balanceOf(addr1.address);

            packedNewGeniusMiner = new PackedNewGeniusMiner(
                genius.address, // token address
                expectedGenius,            // amount (uint96)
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

        it("Values above MINER_MAX_GENIUS cause failure", async function () {
            const amountMax = MINER_MAX_GENIUS;
            const amountAboveMax = MINER_MAX_GENIUS.mul(2);
            let shareRate = await miners.shareRate();
            let packedNewGeniusMinerModified = { ...packedNewGeniusMiner };

//            let giftAmountMax = await gift.connect(addr1).giftGenius(amountMax, shareRate); // 381966 < 381966.01125
//            let giftAmountOverMax = await gift.connect(addr1).giftGenius(amountAboveMax, shareRate); // 381966 < 381966.01125

//            Create Max
            packedNewGeniusMinerModified.amount = await gift.connect(addr1).giftGenius(amountMax, shareRate);
            let simulatedReturn = await miners.connect(addr1).callStatic.newGeniusMiner(packedNewGeniusMinerModified, addr1.address, 0);
            let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMinerModified, addr1.address, 0);

            // get details of minerStorage
            let minerKey = simulatedReturn.minerKey.toString();
            let minerStorageMax = await miners.connect(addr1).getMiner(addr1.address, minerKey)


//            Create Over Max
            packedNewGeniusMinerModified.amount = await gift.connect(addr1).giftGenius(amountMax, shareRate);
            simulatedReturn = await miners.connect(addr1).callStatic.newGeniusMiner(packedNewGeniusMinerModified, addr1.address, 0);
            tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMinerModified, addr1.address, 0);

            // get details of minerStorage
            minerKey = simulatedReturn.minerKey.toString();
            let minerStorageOverMax = await miners.connect(addr1).getMiner(addr1.address, minerKey)

            expect(minerStorageMax.genius, `redeeming genius for all values >= ${MINER_MAX_GENIUS} creates same credit`).to.equal(minerStorageOverMax.genius);

        });

        it("Can't maliciously burn other's tokens", async function () {
            // get balance
            let ownerBalanceBefore = await gift.balanceOf(owner.address);

            // create newGeniusMiner
            tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, owner.address, 0);

            // get balance
            let ownerBalanceAfter = await gift.balanceOf(owner.address);

            // confirm balance has not changed
            expect(ownerBalanceBefore, `EXPLOITABLE ERROR -- must not be able to burn others tokens`).to.equal(ownerBalanceAfter);
        });


        describe("Redeem works as intended with correct values set", function () {
            let rec, minerStorage, minerNewEvents, minerKey, rewardShares;
            beforeEach(async function () {
                let simulatedReturn = await miners.connect(addr1).callStatic.newGeniusMiner(packedNewGeniusMiner, addr1.address, 0);
                let tx = await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, addr1.address, 0);
                rec = await tx.wait(1)

                // get details of minerStorage
                minerKey = simulatedReturn.minerKey.toString();
                minerStorage = await miners.connect(addr1).getMiner(addr1.address, minerKey)

                // get rewardShares
                rewardShares = simulatedReturn.rewardShares.toString();

                // get event info
                minerNewEvents = rec.events?.filter(event => event.event === 'MinerNew') || [][0];
            });

            it("should create newGeniusMiner", async function () {
                expect(rec.status, "newGeniusMiner not created").to.equal(1);
            });

            it("should create newGeniusMiner", async function () {
                expect(rec.status, "newGeniusMiner not created").to.equal(1);
            });


            describe("minerNew Event", function () {
                let minerNewEvent;
                beforeEach(async function () {
                    minerNewEvent = minerNewEvents[0];
                });

                it("one minerNew event emitted", async function () {
                    expect(minerNewEvents.length, "should only be one newMiner event").to.equal(1);
                });

                it("correct powner", async function () {
                    expect(minerNewEvent.args.powner).to.equal(addr1.address);
                });

                it("correct minerKey", async function () {
                    expect(minerNewEvent.args.minerKey).to.equal(parseInt(minerKey));
                });

                // todo -- there is no current way to access libGenius.currentGeniusDay
                it("correct startDay", async function () {
                    expect(minerNewEvent.args.startDay, "We don't have a way to get startDay directly--no public access to function").to.equal("VALUE_UNKNOWN");
                });

                it("correct promiseDays", async function () {
                    expect(minerNewEvent.args.promiseDays).to.equal(packedNewGeniusMiner.promiseDays);
                });

                it("correct genius", async function () {
                    expect(minerNewEvent.args.genius).to.equal(packedNewGeniusMiner.amount);
                });

                it("correct shareFlags", async function () {
                    expect(minerNewEvent.args.shareFlags, "todo -- review").to.equal((packedNewGeniusMiner.flags >> 8));
                });

                /* -- todo --- confirm expected value for shares in minerNew event
                    //  there are two similarly named variables with slightly different implementations
                    //  please consider that (rewardShares) is emitted by this event
                    //  whereas minerStorage has a more complicated amount involving bit shifting and bit comparison
                */
                it("correct shares", async function () {
//                    expect(minerNewEvent.args.shares).to.equal( rewardShares); // if we are expecting just rewardShares as defined in the event
                    expect(minerNewEvent.args.shares).to.equal(((packedNewGeniusMiner.flags >> 8) << 80 ) | rewardShares); // if we are expecting share as defined in _minerStorage
                });

            });



            // todo -- update these to correct values
            describe("Miner Storage Tests", function () {
                it("should have correct 'state' value", async function () {
                    // Create a mask with the right number of 1s
                    const mask = (1 << 8) - 1;
                    // Extract the rightmost bits
                    const expectedState = packedNewGeniusMiner.flag & mask; // first 8 bits of flags

                    expect(minerStorage.state, "incorrect 'state' value").to.equal(expectedState);
                });

                it("should have correct 'genius' value", async function () {
                    expect(minerStorage.genius, "incorrect 'genius' value").to.equal(packedNewGeniusMiner.amount); // note the name difference
                });

                it("should have correct 'promisedDays' value", async function () {
                    expect(minerStorage.promisedDays, "incorrect 'promisedDays' value").to.equal(packedNewGeniusMiner.promisedDays);
                });

                /* -- todo --- confirm expected value for shares in minerStorage
                    //  there are two similarly named variables with slightly different implementations
                    //  please consider that (rewardShares) is emitted by this event
                    //  whereas minerStorage has a more complicated amount involving bit shifting and bit comparison
                */
                it("should have correct 'share' value", async function () {
                    const expectedShare = ((packedNewGeniusMiner.flags >> 8) << 80 ) | rewardShares;
//                    expect(minerStorage.share).to.equal(rewardShares); // todo -- this currently passes but is not as I understand it should be
                    expect(minerStorage.share).to.equal(expectedShare);
                });

                // todo -- i'm comparing versus the event not by direct calculation, which isn't ideal
                it("should have correct 'startDay' value", async function () {
                    let minerNewEvent = minerNewEvents[0];
                    expect(minerStorage.startDay, "incorrect 'startDay' value").to.equal(minerNewEvent.args.startDay); // libGenius.currentGeniusDay + 1
                });

                it("should have correct 'eraStart' value", async function () {
                    expect(minerStorage.eraStart, "incorrect 'eraStart' value").to.equal(0); // always 0
                });

                it("should have correct 'premiumStart' value", async function () {
                    let today = await calendar.today();
                    let premium = today.premium;
                    expect(minerStorage.premiumStart, "incorrect 'premiumStart' value").to.equal(premium); // value of market premium : Calendar.TodayStorage.premium ---- CALCULATE BEFOREHAND
                });

                // Additional 'it' blocks can be added here for more tests
            });

            it("Gift wallet decreases by gift redeemed", async function () {
                const balGiftAfter = await gift.balanceOf(addr1.address);
                expect(balGiftAfter.sub(balGiftBefore)).to.equal(giftToRedeem);
            });

        });


        // todo --- this may need to be broken down into multi scenarios
        // After inputting nullAddress and creditArgument as arguments for newGeniusMiner, we check to see if minerStorage
        // of the null address has been updated. We also check the expected address --the sender-- if values are correct
        describe("Special Cases for Redeem", function() {
            let simulatedReturn, nullMinerStorage, actualMinerStorage;
            let creditArgument = 1942;
            beforeEach(async function () {
                simulatedReturn = await miners.connect(addr1).callStatic.newGeniusMiner(packedNewGeniusMiner, nullAddress, creditArgument);
                await miners.connect(addr1).newGeniusMiner(packedNewGeniusMiner, nullAddress, creditArgument);
                let minerKey = simulatedReturn.minerKey.toString();
                actualMinerStorage = await miners.connect(addr1).getMiner(addr1.address, minerKey)
                nullMinerStorage = await miners.connect(addr1).getMiner(nullAddress, minerKey)

            });


            it("Argument address ignored during Redeem", async function () {
                expect(nullMinerStorage.promiseDays).to.equal(0);
            });

            it("Credit argument ignored during Redeem", async function () {
                expect(packedNewGeniusMiner.amount, "amount in our structure should not equal our fake credit value").to.not.equal(creditArgument);
                expect(actualMinerStorage.genius).to.not.equal(creditArgument);
            });

            // we first check that the hardcoded address -- msg.sender? -- gets updated
            it("Sender gets updated with correct promisedDays", async function () {
                expect(actualMinerStorage.promiseDays).to.equal(packedNewGeniusMiner.promiseDays);
            });

            // we check that credits argument is overridden by some value in contract
            it("Sender gets updated with correct credit", async function () {
                let contractCredits = packedNewGeniusMiner.amount;
                expect(actualMinerStorage.genius).to.equal(contractCredits);
            });

        });

    });

    describe("Genius > Gift > Genius", function () {
        let geniusBalanceInitial;
        const amountGeniusToBurn =  ethers.BigNumber.from('500000');
        describe("Phase 1", function () {
            it("Acquire Genius", async function () {
                // if we lack genius token, mint more
                const balGenius = await genius.balanceOf(addr1.address);
                if (balGenius < ethers.BigNumber.from('12987555000000000')){
                    await genius.connect(addr1).mintFree();
                }
                geniusBalanceInitial = await genius.balanceOf(addr1.address);
                expect(geniusBalanceInitial, "genius in account must be above burn amount").to.be.gte(amountGeniusToBurn);
            });
        });
        describe("Phase II", function () {
            it("Mint Gift with Genius", async function () {
                let shareRate = await miners.shareRate();
                let expectedGift = calculateExpectedGiftAfterMintingWithGenius(amountGeniusToBurn, shareRate);

                // Transfer tokens from addr1 to addr1
                balGiftBefore = await gift.balanceOf(addr1.address);
                await gift.connect(addr1).mint(amountGeniusToBurn);

                const balGiftAfter = await gift.balanceOf(addr1.address);
                // expected amount to mint (amountGeniusToBurn) to equal difference in balance
                const minted = balGiftAfter.sub(balGiftBefore);
                expect(minted, "Incorrect mint amount").to.equal(expectedGift);
            });
        });
        // todo -- how do I do this?
        describe("Phase III", function () {
            it("Acquire Genius via??", async function () {
                  // wait for promiseDays
                  // miner.endMiner
//                await hre.network.provider.send("evm_increaseTime", [days * 86400]);
//                await hre.network.provider.send("evm_mine");
                expect(0, "test not implemented").to.equal(1);
                //
            });
        });
    });

});