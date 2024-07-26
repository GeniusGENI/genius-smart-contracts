// Test via: npx hardhat test contracts/v2/test/unit/testGift
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage, PackedNewGeniusMiner, ERC1618Supply, OwnerCappedDistCredit,
        MinerAccountStorage, TodayStorage, MinerStorage, MinerCollateralAuctionStorage,
        PackedMintNft } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, advanceBlockchainTime, ownerCappedDistCredit,
        getCurrentBlockTimestamp, currentGeniusDayGivenTempo, analyzeAndPrintEvents, GeniusCalculator,
        getEventsByName} = require('../../utils/index.js');
const { PHI_CALCULATED, GENFT_READY_BLOCKS, PHI_NPOW_5, PHI_PRECISION, GENIUS_PRECISION } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
require('dotenv').config();

//var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
//var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
//var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;
//
//const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;
const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);

const PHASE_THREE = false;
const GENIUS_CONTRACT_NFT_ROYALTIES = '0x0165878A594ca255338adfa4d48449f69242Eb8F';

describe("Collateral Auctions Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, cAuctions, vault, dai, nftContract, rewardsContract, v2Contracts;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner, packedMintNft, editionContractV2;

    const nullAddress = '0x0000000000000000000000000000000000000000';
    const geniusCalculator = new GeniusCalculator();

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        cAuctions = myContracts.v2.collateralAuctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        vault = myContracts.v2.vaultContractV2
        dai = myContracts.v2.daiContract;
        nftContract = myContracts.v2.genftContractV2;
        editionContractV2 = myContracts.v2.editionContractV2;
        v2Contracts = myContracts.v2;

        cAuctions = await hre.ethers.getContractFactory('contracts/v2/contracts/AuctionsUnified.sol:AuctionsUnified', {signer: owner});
        cAuctions = await cAuctions.deploy();
        await cAuctions.deployed();

        console.log(cAuctions.address)
        console.log(editionContractV2.address)


        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        // advance a day to make colleral viable for auction (must wait a day)
        await advanceBlockchainTime(ethers.provider, 24*3600);

//        await vault.connect(geniusOAWallet)
//             .beginCreditIssuance(dai.address, 1000000000000000);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        await dai.transfer(addr2.address, daiBal.div(4));

        amountForMiner = daiBal.div(1000); // daiBal.div(100000000000000); // daiBal.div(1000);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        packedNewGeniusMiner = new PackedNewGeniusMiner(
            dai.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            49152,                // flags (uint16) auctions: 32768; cAuctions: 49152
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            nullAddress,     // coAccess address
            0                 // unused2 (uint96)
        );
        packedMintNft = new PackedMintNft(123456, 1, 789012, 34567, 0);

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
        it("auctionStorage(0) initialized with ....", async function () {
            let auctionStorage = new MinerCollateralAuctionStorage(...
                                     (await cAuctions.connect(owner).collateralAuction(0)));

            expect(auctionStorage.highestBidder, "highestBidder incorrect").to.be.equal(nullAddress);
            expect(auctionStorage.highestBid, "highestBid incorrect").to.be.equal(0);
            expect(auctionStorage.biddingFees, "biddingFees incorrect").to.be.equal(0);
            expect(auctionStorage.totalBids, "totalBids incorrect").to.equal(0);
            expect(auctionStorage.endingOn, "endingOn incorrect").to.be.equal(0);
            expect(auctionStorage.minerKey, "minerKey incorrect").to.be.equal(0);
            expect(auctionStorage.owner, "owner incorrect").to.be.equal(owner.address);
            expect(auctionStorage.collateral, "collateral incorrect").to.be.equal(nullAddress);
        });


        it("auctionStorageLength returns non-zero length", async function () {
            let auctionStorageLength = await cAuctions.auctionStorageLength();
            expect(auctionStorageLength.gt(0)).to.be.true;
        });
    }); // end "Basic Tests"



    describe("creating Miner through Dev function", function () {
        const nftId = 1;
        const nftValue = 1;
        let tx, events, shareRate, dPrice, issueRate, rec;

        beforeEach( async function () {
            // * First, updated localGeniusDay by  running a miner through once. This

            // approve vault to transfer dai
            await dai.approve(vault.address, amountForMiner);
            await dai.connect(addr1).approve(vault.address, amountForMiner);

            // create miner through vault
            tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

            // * Second, now create and track this new miner.

            // advance time one day so we can have a days mining calculations.
            await advanceBlockchainTime(ethers.provider, 24*3600);

            // approve vault to transfer dai
            await dai.approve(vault.address, amountForMiner);
            await dai.connect(addr1).approve(vault.address, amountForMiner);

            // get prices before state changing calls
            shareRate = await miners.shareRate();
            dPrice = await vault.price(dai.address);
            issueRate = await vault.issueRate(dai.address);

            // create miner through vault
            tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

            // get events, minerKey
            rec = await tx.wait();
            events = rec.events;

            // mint NFT with dev function
            await editionContractV2.freeMint(addr1.address, nftId, nftValue);
        });

        it("vault.issueGeniusCredit for genius token fails", async function () {
            let auctionStorageLength = await cAuctions.auctionStorageLength();
            let modifiedMiner = {... packedNewGeniusMiner};
            modifiedMiner.token = genius.address;

            await expect(genius.approve(miners.address, amountForMiner))
                         .to.be.revertedWith("ERC1618MiningAccountApprovalUnnecessary");;

            await expect(vault.connect(geniusOAWallet)
                         .issueGeniusCredit(modifiedMiner))
                         .to.be.revertedWith("ERC1618InsufficientAllowance");;
        });

        it("under 20 events", async function () {
            // Use the helper function to analyze and print events
//            analyzeAndPrintEvents(v2Contracts, events);

            // Assertion for the total number of events
            // there are 7 base events, then more for daySummaries, depending on day and implementation
            await expect(events.length).to.be.lt(20);
        });

        it("should emit MinerNew event with", async function () {
//            const event = events.find(event => event.event === "MinerNew");
            const myEvents = await getEventsByName(miners, rec, "MinerNew");
            const event = myEvents[0];

            await expect(event).to.not.be.undefined;

            const { powner, minerKey, startDay, promiseDays, genius, shareFlags, shares} = event.args;

            // get expected start day
            const tempo = await calendar.getTempo();
            const {timestamp} = await getCurrentBlockTimestamp(ethers);
            const geniusDay = currentGeniusDayGivenTempo(tempo, timestamp);
            const expectedStartDay = geniusDay + 1;

            // get expected Genius
            const expectedGenius = ethers.BigNumber.from(10).pow(9).mul(amountForMiner).div(issueRate);

            const calculatedRewardShares = geniusCalculator.calculateRewardShares(expectedGenius,
                                 packedNewGeniusMiner.promiseDays, shareRate);
            // This is the expected value that combines both flags and reward shares, bitwise
//            const expectedShares = ((packedNewGeniusMiner.flags >> 8) << 80 ) | calculatedRewardShares;

            expect(powner, "powner incorrect").to.be.equal(addr1.address);
            expect(minerKey, "minerKey incorrect").to.be.equal(1);
            expect(startDay, "startDay incorrect").to.be.equal(expectedStartDay);
            expect(promiseDays, "promiseDays incorrect").to.be.equal(packedNewGeniusMiner.promiseDays);
            expect(genius, "genius incorrect").to.be.equal(expectedGenius);
            expect(shareFlags, "shareFlags incorrect").to.be.equal(packedNewGeniusMiner.flags >> 8);
            expect(shares, "shares incorrect").to.be.equal(calculatedRewardShares);
        });


        it("minerStorage shows correct values", async function () {
            const miningCreditIssuedEvent = events.find(event => event.event === "MiningCreditIssued");
//            const minerNewEvent = events.find(event => event.event === 'MinerNew');

            const myEvents = await getEventsByName(miners, rec, "MinerNew");
            const minerNewEvent = myEvents[0];

            const minerKey = miningCreditIssuedEvent.args.minerKey;
            let minerStorage = new MinerStorage(... (await miners.connect(addr1).minerStorage(addr1.address, minerKey)));

            const expectedGenius = ethers.BigNumber.from(10).pow(9).mul(amountForMiner).div(issueRate);
            const calculatedRewardShares = geniusCalculator.calculateRewardShares(expectedGenius,
                                 packedNewGeniusMiner.promiseDays, shareRate);

            expect(miningCreditIssuedEvent, "miningCreditIssuedEvent undefined").to.not.be.undefined;
            expect(minerNewEvent, "minerNewEvent undefined").to.not.be.undefined;
            expect(minerStorage.state, "state mismatch").to.be.equal(0);
            expect(minerStorage.genius, "genius mismatch").to.be.equal(expectedGenius);
            expect(minerStorage.promiseDays, "promiseDays mismatch").to.be.equal(packedNewGeniusMiner.promiseDays);
            expect(minerStorage.share, "share mismatch").to.be.equal(calculatedRewardShares);
            expect(minerStorage.startDay, "startDay mismatch").to.be.equal(minerNewEvent.args.startDay);
            expect(minerStorage.eraStart, "eraStart mismatch").to.be.equal(0);
            expect(minerStorage.premiumStart, "premiumStart mismatch").to.be.equal(0);

            // match event
            expect(minerStorage.genius, "genius mismatch with event")
                  .to.be.equal(miningCreditIssuedEvent.args.geniusCreditIssued);
        });

        it("MiningCreditIssued event emitted", async function () {
            const eventMiningCreditIssued = events.find(event => event.event === "MiningCreditIssued");

            await expect(eventMiningCreditIssued).to.not.be.undefined;
        });


    }); // end "creating Miner ..."

    describe("offerMiner function", function () {
        const nftId = 1;
        const nftValue = 1;
        let tx, events, minerKey;

        beforeEach( async function () {
            // approve vault to transfer dai
            await dai.approve(vault.address, amountForMiner);
            await dai.connect(addr1).approve(vault.address, amountForMiner);

            // create miner through vault
            tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

            // get events, minerKey
            const rec = await tx.wait();
            events = rec.events;

            const myEvents = await getEventsByName(miners, rec, "MinerNew");
            const minerNewEvent = myEvents[0];
            minerKey = minerNewEvent.args.minerKey;

            // mint NFT with dev function
            await editionContractV2.freeMint(addr1.address, nftId, nftValue);
        });


        it("should emit MinerCollateralAuctionOffered event with correct values miner offered for auction", async function () {
//            const minerKey = events.find(event => event.event === "MinerNew").args.minerKey;
//            const minerKey = events.find(event => event.event === "MiningCreditIssued").args.minerKey;

            await expect(await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId))
                .to.emit(cAuctions, "MinerCollateralAuctionOffered")
                .withArgs(dai.address, addr1.address, minerKey);
        });

        it("auctionStorage shows correct values", async function () {
            const eventMiningCreditIssued = events.find(event => event.event === "MiningCreditIssued");

            // if "EUnauthorized" error, make sure collateralAuctions address in AllContracts is updated.
            // after that ^^ EditionAbstract may need to be updated
            const issueRate = await vault.issueRate(dai.address);
            const dPrice = await vault.price(dai.address);

            const txOfferMiner = await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);
            const recOfferMiner = await txOfferMiner.wait(1);
            const offerMinerEvents = recOfferMiner.events;

            const eventMinerCollateralAuctionOffered = offerMinerEvents.find(
                  event => event.event === "MinerCollateralAuctionOffered");

            // get details of minerStorage
            let minerStorage = new MinerStorage(... (await miners.connect(addr1).minerStorage(addr1.address, minerKey)));
            let auctionStorageLength = await cAuctions.auctionStorageLength();
            let auctionIndex = auctionStorageLength.sub(1);

            // get details of minerStorage
            auctionStorage = new MinerCollateralAuctionStorage(... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));


            console.log({dPrice})
            console.log({amountForMiner})
            const expectedGenius = ethers.BigNumber.from(10).pow(9).mul(amountForMiner).div(dPrice);
//            const floorBid = expectedGenius.mul(dPrice).mul(PHI_NPOW_5).div(PHI_PRECISION);
            // TODO -- division by GENIUS_PRECISION does not match code -- review
            const floorBid = expectedGenius.mul(dPrice).mul(PHI_NPOW_5).div(PHI_PRECISION).div(GENIUS_PRECISION);

            console.log({expectedGenius});
            console.log({floorBid});

            // "perCent" out of 1000
            const afterPrice = await vault.price(dai.address);
            console.log({afterPrice});
            const floorBidGeniusValue = ethers.BigNumber.from(10).pow(9).mul(floorBid).div(afterPrice);
            console.log({floorBidGeniusValue});
//            expect(floorBid.div(expectedGenius)*1000, "first bid is about 9% of collateral").to.be.closeTo(90,3);
            const perMilleOfCollateral = floorBidGeniusValue.mul(1000).div(expectedGenius).toNumber();
            expect(
                perMilleOfCollateral,
                "first bid is about 9% of collateral"
            ).to.be.closeTo(90, 1);



            expect(auctionStorage.highestBidder, "highestBidder incorrect").to.be.equal(nullAddress);
            expect(auctionStorage.biddingFees, "biddingFees incorrect").to.be.equal(0);
            expect(auctionStorage.highestBid, "highestBid incorrect")
                  .to.be.equal(floorBid);
            expect(auctionStorage.totalBids, "totalBids incorrect").to.equal(0);
            expect(auctionStorage.endingOn, "endingOn incorrect").to.be.equal(0);
            expect(auctionStorage.minerKey, "minerKey incorrect").to.be.equal(minerKey);
            expect(auctionStorage.owner, "owner incorrect").to.be.equal(addr1.address);
            expect(auctionStorage.collateral, "collateral incorrect").to.be.equal(dai.address);


        });

        it("nft burnt", async function () {
            const initialTokens = await editionContractV2.tokensByAccount(addr1.address);
            await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);
            const finalTokens = await editionContractV2.tokensByAccount(addr1.address);

            await expect(finalTokens.length, "account still has nft").to.be.equal(initialTokens.length - 1);
        });

        it("auctionStorageLength increased to 2", async function () {
            const initialAuctionStorageLength = await cAuctions.auctionStorageLength();
            await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);
            const finalAuctionStorageLength = await cAuctions.auctionStorageLength();

            await expect(finalAuctionStorageLength).to.be.equal(2);
            await expect(finalAuctionStorageLength).to.be.equal(initialAuctionStorageLength.add(1));
        });


        describe("reverts: ", function () {
            it("should revert with EInvalidMinerForAuction when non-owner offers miner", async function () {
                // This reverts this way because it looks for this miningIndex for the user who calls it
                await expect(cAuctions.connect(addrs[6]).offerMiner(minerKey, dai.address, nftId))
                             .to.be.revertedWith("EInvalidMinerForAuction");
            });

            it("should revert with EInvalidMinerForAuction when non-owner w/ nft offers miner", async function () {
                await editionContractV2.freeMint(addrs[6].address, nftId+1, nftValue);

                // This reverts this way because it looks for this miningIndex for the user who calls it
                await expect(cAuctions.connect(addrs[6]).offerMiner(minerKey, dai.address, nftId+1))
                             .to.be.revertedWith("EInvalidMinerForAuction");
            });

            it("should revert with EInvalidMinerForAuction when currentDay >= ( startDay + Promise Days)", async function () {
                // get minerEndDay in order to advance time beyond it
                const minerStorage = new MinerStorage(... (await miners.connect(addr1).minerStorage(addr1.address, minerKey)));
                const minerEndDay = minerStorage.startDay + minerStorage.promiseDays;

                // Get current genius day
                let tempo = await calendar.getTempo();
                let ts = await getCurrentBlockTimestamp(ethers);
                let geniusDay = currentGeniusDayGivenTempo(tempo, ts.timestamp);

                // advance time until end of mining
                await advanceBlockchainTime(ethers.provider, minerEndDay*24*3600);

                // update values
                tempo = await calendar.getTempo();
                ts = await getCurrentBlockTimestamp(ethers);
                geniusDay = currentGeniusDayGivenTempo(tempo, ts.timestamp);

                await expect(geniusDay, "genius day should be gte minerEndDay").to.be.gte(minerEndDay);
                await expect(cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId))
                             .to.be.revertedWith("EInvalidMinerForAuction");
            });

        }); // end "reverts:"
    }); // end "offerMiner

    describe("cancel function", function () {
        const nftId = 1;
        const nftValue = 1;
        let tx, events, minerKey, auctionIndex;

        beforeEach(async function () {
            // approve vault to transfer dai
            await dai.approve(vault.address, amountForMiner);
            await dai.connect(addr1).approve(vault.address, amountForMiner);

            // create miner through vault
            tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

            // get events, minerKey
            const rec = await tx.wait();
            events = rec.events;

            const myEvents = await getEventsByName(miners, rec, "MinerNew");
            const minerNewEvent = myEvents[0];
            minerKey = minerNewEvent.args.minerKey;

            // mint NFT with dev function
            await editionContractV2.freeMint(addr1.address, nftId, nftValue);

            // offer miner for auction
            const txOfferMiner = await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);

            // get auctionIndex
            let auctionStorageLength = await cAuctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);
        });

        describe("prohibited:", function () {
            it("cancelling with index 0 reverts with EFirstIndexProhibited", async function () {
                await expect(cAuctions.connect(addr1).cancel(0, addr1.address, minerKey))
                      .to.be.revertedWith("EFirstIndexProhibited");
            });

            it("canceling with index out of range reverts with ErrorNoAuction", async function () {
                await expect(cAuctions.connect(addr1).cancel(auctionIndex.add(1), addr1.address, minerKey + 1))
                      .to.be.revertedWith("ErrorNoAuction");
            });

            it("canceling with non-matching minerKey and index reverts with EUnauthorized", async function () {
                await expect(cAuctions.connect(addr1).cancel(auctionIndex, addr1.address, minerKey + 1))
                      .to.be.revertedWith("EUnauthorized");
            });

            it("canceling bid-on auction reverts with EUnauthorized", async function () {
                const auctionStorage = new MinerCollateralAuctionStorage(... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
                const actualMinerStorage = await miners.connect(addr1).minerStorage(addr1.address, minerKey)

                const bal1 = await dai.balanceOf(addr1.address);
                const bal2 = await dai.balanceOf(addr2.address);

                await dai.connect(addr2).approve(cAuctions.address, auctionStorage.highestBid);

                await genius.connect(addr2).mintFree();
                await cAuctions.connect(addr2).firstBid(auctionIndex);
                await expect(cAuctions.connect(addr1).cancel(auctionIndex, addr1.address, minerKey))
                      .to.be.revertedWith("EUnauthorized");
            });

//          rewards contract (same address as nft) not in deployment script -- not ready?
            it("canceling with GENIUS_CONTRACT_REWARDS reverts with EUnauthorized", async function () {
                // function legacyReleaseShares(address owner, uint256 minerId, bool mintNft) external nonReentrant {
                this.skip();
                expect(0, "yet to implement").to.be.equal(1);
            });

            it("canceling with non-owner reverts with EUnauthorized", async function () {
                await expect(cAuctions.connect(addr2).cancel(auctionIndex, addr1.address, minerKey))
                      .to.be.revertedWith("EUnauthorized");
            });

            it("canceling with miner-not-at-auction reverts with EUnauthorized", async function () {
                // Objective: create and auction a second miner.
                // Try canceling the first while using the id of the second.

                // approve vault to transfer dai
                await dai.approve(vault.address, amountForMiner);
                await dai.connect(addr1).approve(vault.address, amountForMiner);

                // create miner through vault
                tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

                // get events, minerKey
                const rec = await tx.wait();
                events = rec.events;

                const myEvents = await getEventsByName(miners, rec, "MinerNew");
                const minerNewEvent = myEvents[0];
                secondMinerKey = minerNewEvent.args.minerKey;
//                const secondMinerKey = events.find(event => event.event === "MinerNew").args.minerKey;

                // mint NFT with dev function
                await editionContractV2.freeMint(addr1.address, nftId, nftValue);

                // offer miner for auction
                await cAuctions.connect(addr1).offerMiner(secondMinerKey, dai.address, nftId);

                // minerKey mismatch results in EUnauthorized
                await expect(cAuctions.connect(addr1).cancel(auctionIndex, addr1.address, secondMinerKey))
                      .to.be.revertedWith("EUnauthorized");
            });

            it("can not remove cAuctions by sending in null data to cancel function", async function () {
                let auctionStorageLength = await cAuctions.auctionStorageLength();

                // this reverts, which we are not testing -- hence try
                try {
                    await cAuctions.cancel(9999, nullAddress, 0);
                }
                catch {}

                let newAuctionStorageLength = await cAuctions.auctionStorageLength();
                expect(auctionStorageLength).to.equal(newAuctionStorageLength);
            });

        }); // end "prohibited"

        it("should emit MinerCollateralAuctionCancel event when an auction is cancelled", async function () {
            // Expect the function call to emit the MinerCollateralAuctionCancel event with the specified arguments
            await expect(cAuctions.connect(addr1).cancel(auctionIndex, addr1.address, minerKey))
                .to.emit(cAuctions, "MinerCollateralAuctionCancel")
                .withArgs(dai.address, addr1.address, minerKey);
        });
    }); // end "cancel (function)"

    describe("firstBid function", function () {
        const nftId = 1;
        const nftValue = 1;
        let tx, events, minerKey, auctionIndex, minBid;

        beforeEach(async function () {
            // approve vault to transfer dai
            await dai.approve(vault.address, amountForMiner);
            await dai.connect(addr1).approve(vault.address, amountForMiner);

            // create miner through vault
            tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

            // get events, minerKey
            const rec = await tx.wait();
            events = rec.events;

            const myEvents = await getEventsByName(miners, rec, "MinerNew");
            const minerNewEvent = myEvents[0];
            minerKey = minerNewEvent.args.minerKey;

//            minerKey = events.find(event => event.event === "MinerNew").args.minerKey;

            // mint NFT with dev function
            await editionContractV2.freeMint(addr1.address, nftId, nftValue);

            // offer miner for auction
            const txOfferMiner = await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);

            // get auctionIndex, auctionStorage
            let auctionStorageLength = await cAuctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);

            let auctionStorage = new MinerCollateralAuctionStorage(
                                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

            // approve cAuctions to transfer dai
            minBid = auctionStorage.highestBid;
            await dai.connect(addr2).approve(cAuctions.address, minBid);
        });

        describe("prohibited", function () {
            it("bidding on index 0 reverts with EFirstIndexProhibited", async function () {
                await expect(cAuctions.connect(addr2).firstBid(0)).to.be.revertedWith("EFirstIndexProhibited");
            });

            it("bidding with index out of range reverts with ErrorNoAuction", async function () {
                await expect(cAuctions.connect(addr1).firstBid(auctionIndex.add(1)))
                      .to.be.revertedWith("ErrorNoAuction");
            });

            it("bidding after already bidded-on reverts with EMustBid", async function () {
                await cAuctions.connect(addr2).firstBid(auctionIndex);
                await expect(cAuctions.connect(addr2).firstBid(auctionIndex)).to.be.revertedWith("EMustBid");
            });

//            it("bidding 0 reverts with EInvalidBid", async function () {
//                await expect(cAuctions.connect(addr2).firstBid(auctionIndex)).to.be.revertedWith("EInvalidBid");
//            });

            // This is "OK". Checks can be put in place if there is gas benefit
            it("firstBid without funds reverts with 'ERC20: insufficient allowance'", async function () {
                await expect(cAuctions.connect(addrs[0]).firstBid(auctionIndex))
                      .to.be.revertedWith("ERC20: insufficient allowance");
            });

            it("firstBid w/ bal w/o approve reverts with ''ERC20: insufficient allowance'", async function () {
                await dai.connect(addr2).transfer(addrs[0].address, minBid);
                await expect(cAuctions.connect(addrs[0]).firstBid(auctionIndex))
                     .to.be.revertedWith("'ERC20: insufficient allowance");
            });

            it("can not use reentrancy attack after calling firstBid", async function () {
                this.skip();
                expect(0, "test not implemented").to.be.equal(1);
            });

        }); // end "prohibited"

        it("auction owner can firstBid", async function () {
            await dai.connect(addr1).approve(cAuctions.address, minBid);
            await cAuctions.connect(addr1).firstBid(auctionIndex);
        });


        it("auctionStorage updated correctly after firstBid", async function () {
            let auctionStorage = new MinerCollateralAuctionStorage(
                                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

            const highestBid = auctionStorage.highestBid;
            await cAuctions.connect(addr2).firstBid(auctionIndex);

            auctionStorage = new MinerCollateralAuctionStorage(
                                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
            const block = (await ethers.provider.getBlock("latest"));
            const expectedEndingOn = block.timestamp + 24*3600;

            expect(auctionStorage.highestBidder, "highestBidder incorrect").to.be.equal(addr2.address);
            expect(auctionStorage.highestBid, "highestBid incorrect").to.be.equal(highestBid);
            expect(auctionStorage.biddingFees, "biddingFees incorrect").to.be.equal(0);
            expect(auctionStorage.totalBids, "totalBids incorrect").to.equal(1);
            expect(auctionStorage.endingOn, "endingOn incorrect").to.be.closeTo(expectedEndingOn, 5);
            expect(auctionStorage.minerKey, "minerKey incorrect").to.be.equal(minerKey);
            expect(auctionStorage.owner, "owner incorrect").to.be.equal(addr1.address);
            expect(auctionStorage.collateral, "collateral incorrect").to.be.equal(dai.address);
        });

        it("should emit CollateralAuctionFirstBid event when the first bid is placed", async function () {
            const auctionStorage = new MinerCollateralAuctionStorage(
                                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

//            const bidAmount = auctionStorage.highestBid.add(1);
            const block = (await ethers.provider.getBlock("latest"));
            const expectedEndingOn = block.timestamp + 24*3600;

            // Place the first bid
            const tx = await cAuctions.connect(addr2).firstBid(auctionIndex);

            // Wait for the transaction to be mined and get the receipt
            const receipt = await tx.wait();

            // Find the CollateralAuctionFirstBid event in the receipt
            const event = receipt.events.find(e => e.event === "CollateralAuctionFirstBid");

            // Check if the AuctionFirstBid event was emitted
            expect(event, "CollateralAuctionFirstBid event not found").to.not.be.undefined;

            // Check the event arguments except for the timestamp
            expect(event.args.collateral, "owner mismatch").to.equal(dai.address);
            expect(event.args.powner, "owner mismatch").to.equal(addr1.address);
            expect(event.args.minerKey, "minerKey mismatch").to.equal(minerKey);
            expect(event.args.bidder, "bidder mismatch").to.equal(addr2.address);
            expect(event.args.amount, "amount mismatch").to.equal(auctionStorage.highestBid);

            // Check that the timestamp is within 5 seconds of the expected value
            const actualEndingOn = parseInt(event.args.expiration);
            expect(actualEndingOn, "expiration mismatch").to.be.closeTo(expectedEndingOn, 5);
        });

        it("collateral transferred correctly", async function () {
            // get initial values
            let initialSupply = new ERC1618Supply(... (await genius.supply()));
            const initialBalBidder = await dai.balanceOf(addr2.address);
            const initialBalAuctions = await dai.balanceOf(cAuctions.address);

            // bid
            const auctionStorage = new MinerCollateralAuctionStorage(
                                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
            await cAuctions.connect(addr2).firstBid(auctionIndex);

            // get final values
            let finalSupply = new ERC1618Supply(... (await genius.supply()));
            const finalBalBidder = await dai.balanceOf(addr2.address);
            const finalBalAuctions = await dai.balanceOf(cAuctions.address);

            // bidder dai balance decreases by bid
            expect(initialBalBidder.sub(auctionStorage.highestBid), "bidder collateral balance should decrease")
                  .to.be.equal(finalBalBidder);

            // cAuctions dai balance decreases by bid
            expect(initialBalAuctions.add(auctionStorage.highestBid), "vault collateral balance should decrease")
                  .to.be.equal(finalBalAuctions);
        });

        // TODO -- confirm
        it("genius remains unchanged", async function () {
            let initialSupply = new ERC1618Supply(... (await genius.supply()));

            // first bid
            const auctionStorage = new MinerCollateralAuctionStorage(
                                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
            await cAuctions.connect(addr2).firstBid(auctionIndex);

            let finalSupply = new ERC1618Supply(... (await genius.supply()));

            await expect(initialSupply.total(), "total should be the same").to.be.equal(finalSupply.total());
            await expect(initialSupply.exiled, "exiled supply stays the same")
                   .to.be.equal(finalSupply.exiled);
            await expect(initialSupply.genius, "genius supply  stays the same")
                   .to.be.equal(finalSupply.genius);
            await expect(initialSupply.mining, "mining supply stays the same")
                   .to.be.equal(finalSupply.mining);
        });

    }); // end "firstBid"

    describe("bid function", function () {
        const nftId = 1;
        const nftValue = 1;
        let tx, events, minerKey, auctionIndex, highestBid, newBidder;

        beforeEach(async function () {
            // approve vault to transfer dai
            await dai.approve(vault.address, amountForMiner);
            await dai.connect(addr1).approve(vault.address, amountForMiner);

            // create miner through vault
            tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

            // get events, minerKey
            const rec = await tx.wait();
            events = rec.events;

            const myEvents = await getEventsByName(miners, rec, "MinerNew");
            const minerNewEvent = myEvents[0];
            minerKey = minerNewEvent.args.minerKey;

//            minerKey = events.find(event => event.event === "MinerNew").args.minerKey;

            // mint NFT with dev function
            await editionContractV2.freeMint(addr1.address, nftId, nftValue);

            // offer miner for auction
            const txOfferMiner = await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);

            // get auctionIndex, auctionStorage
            let auctionStorageLength = await cAuctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);

            let auctionStorage = new MinerCollateralAuctionStorage(
                                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

            // approve cAuctions to transfer dai
            highestBid = auctionStorage.highestBid;
            await dai.connect(addr2).approve(cAuctions.address, highestBid);

            //  first bid
            await cAuctions.connect(addr2).firstBid(auctionIndex);

            // assign new bidder
            newBidder = addrs[0];

            // give tokens
            const daiBal = await dai.balanceOf(owner.address);
            await dai.transfer(newBidder.address, daiBal.div(2));

            // set allowance
            await dai.connect(newBidder).approve(cAuctions.address, highestBid.add(1));
        });

        describe("griefing and exploiting", function () {
            it("can not indefinitely extend auction by sending bids", async function () {
                const timeExtension = 4*60;
                const testPeriod = timeExtension*10;

                let bid = highestBid.add(1);
                let elapsedTime = 0;

                // set allowance
                await dai.connect(newBidder).approve(cAuctions.address, highestBid.mul(1000));

                // advance time to two minutes before auction ends
                let initialAuctionStorage = new MinerCollateralAuctionStorage(... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
                let block = (await ethers.provider.getBlock("latest"));
                const expectedEndingOn = block.timestamp + 24*3600;
                const timeRemaining = initialAuctionStorage.endingOn - block.timestamp
                const timeToAdvance = timeRemaining - 120;
                // advance time
                await advanceBlockchainTime(ethers.provider, timeToAdvance);

                while(elapsedTime < testPeriod) {
                    bid = bid.add(1);
                    elapsedTime = elapsedTime + timeExtension;
                    await cAuctions.connect(newBidder).bid(auctionIndex, bid);
                    await advanceBlockchainTime(ethers.provider, timeExtension);
                }
                await expect(elapsedTime, "did not extend long enough").to.be.gte(testPeriod);
            });

            it("can not use reentrancy attack after calling bid", async function () {
                this.skip();
                expect(0, "test not implemented").to.be.equal(1);
            });
        });

        describe("prohibited", function () {
            it("bidding on index 0 reverts with EFirstIndexProhibited", async function () {
                await expect(cAuctions.connect(newBidder).bid(0, 1)).to.be.revertedWith("EFirstIndexProhibited");
            });

            it("bidding with index out of range reverts with ErrorNoAuction", async function () {
                await expect(cAuctions.connect(addr2).bid(auctionIndex+1, 1)).to.be.revertedWith("ErrorNoAuction");
            });

            it("bidding over 2^104 - 1 reverts with EInvalidBid ", async function () {
                let invalidBidAmount = ethers.BigNumber.from(2).pow(104);
                await expect(cAuctions.connect(newBidder).bid(auctionIndex, invalidBidAmount)).to.be.revertedWith("EInvalidBid");
            });

            it("bidding before firstBid reverts with EMustTxFirstBid", async function () {
                // overriding non-local variables for this test
                // create new Genius Miner
                // approve vault to transfer dai
                await dai.approve(vault.address, amountForMiner);
                await dai.connect(addr1).approve(vault.address, amountForMiner);

                // create miner through vault
                const tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

                // get events, minerKey
                const rec = await tx.wait();
                const events = rec.events;

                const myEvents = await getEventsByName(miners, rec, "MinerNew");
                const minerNewEvent = myEvents[0];
                minerKey = minerNewEvent.args.minerKey;
//                const minerKey = events.find(event => event.event === "MinerNew").args.minerKey;

                // mint NFT with dev function
                await editionContractV2.freeMint(addr1.address, nftId, nftValue);

                // offer miner for auction
                const txOfferMiner = await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);

                // get auctionIndex, auctionStorage
                const auctionStorageLength = await cAuctions.auctionStorageLength();
                const auctionIndex = auctionStorageLength.sub(1);

                await dai.connect(addr2).approve(cAuctions.address, highestBid);

                let bidAmount = highestBid.add(1);
                await expect(cAuctions.connect(addr2).bid(auctionIndex, bidAmount)).to.be.revertedWith("EMustTxFirstBid");
            });

            it("bidding after auction ends reverts with EAuctionEnded", async function () {
                await advanceBlockchainTime(ethers.provider, 24*3600);
                await expect(cAuctions.connect(newBidder).bid(auctionIndex, highestBid.add(1))).to.be.revertedWith("EAuctionEnded");
            });

            it("lower bid reverts with EMustBidHigher", async function () {
                await expect(cAuctions.connect(newBidder).bid(auctionIndex, 1)).to.be.revertedWith("EMustBidHigher");
            });

            // this is causing underflow in ERC1618, which seems problematic
            // However, it was seen as better to save on gas and not check the accounts
            it("bidding without funds reverts with ...", async function () {
                console.log("Panic happens here -- not ERC1618InsufficientBalance.")
                await expect(cAuctions.connect(addrs[3]).bid(auctionIndex, highestBid.add(1)))
                      .to.be.reverted;
            });

            it("bidding w/ bal w/o approve reverts with 'ERC20: insufficient allowance'", async function () {
                await dai.connect(addr2).transfer(addrs[3].address, highestBid.add(1));
                await expect(cAuctions.connect(addrs[3]).bid(auctionIndex, highestBid.add(1)))
                     .to.be.revertedWith("'ERC20: insufficient allowance");
            });

            it("bidding w/o bal w/o approve reverts with 'ERC20: insufficient allowance'", async function () {
                await expect(cAuctions.connect(addrs[3]).bid(auctionIndex, highestBid.add(1)))
                     .to.be.revertedWith("'ERC20: insufficient allowance");
            });

            it("bidding when already have highest bid reverts with ???", async function () {
                await dai.connect(addr2).approve(cAuctions.address, highestBid.add(2));
                await expect(cAuctions.connect(addr2).bid(auctionIndex, highestBid.add(2))).to.be.revertedWith("E-????");
            });
        }); // end "prohibited"

        it("max bid ends auction", async function () {
            const maxBid = ethers.BigNumber.from("2").pow(104).sub(1);

            // get massive amount of dai
            try {
                await dai.connect(newBidder).mintHuge();
            }
            catch {
                console.log("this token does not have mintHuge function");
                this.skip();
            }
            // set allowance
            await dai.connect(newBidder).approve(cAuctions.address, maxBid);
            await cAuctions.connect(newBidder).bid(auctionIndex, maxBid);

            let block = (await ethers.provider.getBlock("latest"));
            let initialAuctionStorage = new MinerCollateralAuctionStorage(... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

            await expect(initialAuctionStorage.endingOn < block.timestamp).to.be.true;
        });

        it("last-minute bid extends auction 5 minutes", async function () {
            // advance time to two minutes before auction ends
            let initialAuctionStorage = new MinerCollateralAuctionStorage(... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
            let block = (await ethers.provider.getBlock("latest"));
            const expectedEndingOn = block.timestamp + 24*3600;
            const timeRemaining = initialAuctionStorage.endingOn - block.timestamp
            const timeToAdvance = timeRemaining - 120;

            // advance time
            await advanceBlockchainTime(ethers.provider, timeToAdvance);
            block = (await ethers.provider.getBlock("latest"));

            // check 1 -- check within 5 minutes
            await expect(initialAuctionStorage.endingOn - block.timestamp).to.be.closeTo(120, 10); // near 2 minutes

            // check 2 -- bid and extend time
            const bidAmount = highestBid.add(1);
            await cAuctions.connect(newBidder).bid(auctionIndex, bidAmount);

            let finalAuctionStorage = new MinerCollateralAuctionStorage(... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
            await expect(finalAuctionStorage.endingOn - block.timestamp).to.be.closeTo(300, 10); // near 5 minutes
        });

        describe("Successful bid", function () {
            let initialSupply, finalSupply, expectedDeltaExile, expectedDeltaGenius, txReceipt, bidAmount,
                initialAuctionStorage, initialBalBidder, initialBalAuctions, finalBalBidder, finalBalAuctions;

            beforeEach(async function () {
                // get values before bid
                initialAuctionStorage = new MinerCollateralAuctionStorage(
                                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
                initialSupply = new ERC1618Supply(... (await genius.supply()));
                initialBalFirstBidder = await dai.balanceOf(addr2.address);
                initialBalBidder = await dai.balanceOf(newBidder.address);
                initialBalAuctions = await dai.balanceOf(cAuctions.address);


                // New Bid
                bidAmount = highestBid.add(1);
                let tx = await cAuctions.connect(newBidder).bid(auctionIndex, bidAmount);
                txReceipt = await tx.wait();

                // get values after bid
                finalBalFirstBidder = await dai.balanceOf(addr2.address);
                finalBalBidder = await dai.balanceOf(newBidder.address);
                finalBalAuctions = await dai.balanceOf(cAuctions.address);

                expectedDeltaExile = bidAmount.sub(initialAuctionStorage.highestBid.mul(9999).div(10000).add(1));
                expectedDeltaGenius = -expectedDeltaExile;
                finalSupply = new ERC1618Supply(... (await genius.supply()));
            });

            describe("collateral transferred correctly", function () {
                it("bidder collateral balance should decrease", async function () {
                    await expect(initialBalBidder.sub(bidAmount), "bidder collateral balance should decrease")
                          .to.be.equal(finalBalBidder);
                });

                it("vault collateral balance should decrease", async function () {
                    const amountReturned = highestBid.mul(999).div(1000).add(1);
                    await expect(initialBalAuctions.add(bidAmount).sub(amountReturned), "vault collateral balance should decrease")
                          .to.be.equal(finalBalAuctions);
                });

                it("firstBidder gets funds returned as expected", async function () {
                    const amountReturned = highestBid.mul(999).div(1000).add(1);

                    await expect(initialBalFirstBidder.add(amountReturned), "first bidder collateral should be returned")
                          .to.be.equal(finalBalFirstBidder);
                });

                it("0.1% of firstBid goes to bidding fees", async function () {
                    finalAuctionStorage = new MinerCollateralAuctionStorage(
                                            ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
                    const amountReturned = highestBid.mul(999).div(1000).add(1);

                    expect(finalAuctionStorage.biddingFees).to.be.equal(highestBid.sub(amountReturned));
                });

            }); // end "collateral transferred correctly"

            // TODO -- confirm
            it("genius remains unchanged", async function () {
                await expect(initialSupply.total(), "total should be the same").to.be.equal(finalSupply.total());
                await expect(initialSupply.exiled, "exiled supply stays the same")
                       .to.be.equal(finalSupply.exiled);
                await expect(initialSupply.genius, "genius supply  stays the same")
                       .to.be.equal(finalSupply.genius);
                await expect(initialSupply.mining, "mining supply stays the same")
                       .to.be.equal(finalSupply.mining);
            });



            it("updates auctionStorage", async function () {
                const auctionStorage = new MinerCollateralAuctionStorage(
                                            ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
                const block = (await ethers.provider.getBlock("latest"));
                const expectedEndingOn = block.timestamp + 24*3600;

                const biddingFees = highestBid.sub(highestBid.mul(999).div(1000).add(1));

                await expect(auctionStorage.highestBidder, "highestBidder incorrect").to.be.equal(newBidder.address);
                await expect(auctionStorage.highestBid, "highestBid incorrect").to.be.equal(bidAmount);
                await expect(auctionStorage.biddingFees, "biddingFees incorrect").to.be.equal(biddingFees);
                await expect(auctionStorage.totalBids, "totalBids incorrect").to.equal(2);
                await expect(auctionStorage.endingOn, "endingOn incorrect").to.be.closeTo(expectedEndingOn, 10);
                await expect(auctionStorage.minerKey, "minerKey incorrect").to.be.equal(minerKey);
                await expect(auctionStorage.owner, "owner incorrect").to.be.equal(addr1.address);
                await expect(auctionStorage.collateral, "collateral incorrect").to.be.equal(dai.address);
            });

            it("should emit CollateralAuctionBid event when the first bid is placed", async function () {
                const event = txReceipt.events.find(event => event.event === "CollateralAuctionBid");
                const auctionStorage = new MinerCollateralAuctionStorage(
                                            ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
                // Check if the CollateralAuctionBid event was emitted
                expect(event, "CollateralAuctionBid event not found").to.not.be.undefined;

                // Check the event arguments
                expect(event.args.collateral, "collateral mismatch").to.equal(dai.address);
                expect(event.args.powner, "owner mismatch").to.equal(addr1.address);
                expect(event.args.minerKey, "minerKey mismatch").to.equal(minerKey);
                expect(event.args.priorBidder, "priorBidder mismatch").to.equal(addr2.address);
                expect(event.args.bidder, "bidder mismatch").to.equal(newBidder.address);
                expect(event.args.amount, "amount mismatch").to.equal(bidAmount);
                expect(event.args.newExpiration, "newExpiration mismatch").to.equal(auctionStorage.endingOn);
            });
        }); // end "Successful bid"
    }); // end "bid"

    describe("transfer function", function () {
        let ruAccess = 0;
        const nftId = 1;
        const nftValue = 1;
        let tx, events, beneficiary, minerKey, auctionIndex, firstBid, newBidder, secondBid, acct;

        beforeEach(async function () {
            // approve vault to transfer dai
            await dai.approve(vault.address, amountForMiner);
            await dai.connect(addr1).approve(vault.address, amountForMiner);

            // create miner through vault
            tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

            // get events, minerKey
            const rec = await tx.wait();
            events = rec.events;

            const myEvents = await getEventsByName(miners, rec, "MinerNew");
            const minerNewEvent = myEvents[0];
            minerKey = minerNewEvent.args.minerKey;

//            minerKey = events.find(event => event.event === "MinerNew").args.minerKey;

            // define argument accounts
            // TODO -- understand and give actual values (ruAccess too)
            beneficiary = nullAddress;
            acct = nullAddress;

            // mint NFT with dev function
            await editionContractV2.freeMint(addr1.address, nftId, nftValue);

            // offer miner for auction
            const txOfferMiner = await cAuctions.connect(addr1).offerMiner(minerKey, dai.address, nftId);

            // get auctionIndex, auctionStorage
            let auctionStorageLength = await cAuctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);
        });

        it("transferring with index out of range reverts with ErrorNoAuction", async function () {
            await expect(cAuctions.connect(addr1).transfer(999, ruAccess, acct,
                         beneficiary, 0)).to.be.revertedWith("ErrorNoAuction");
        });

        it("transferring auction with null endingOn reverts with EInvalidAuction", async function () {
            await expect(cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, acct,
                         beneficiary, 0)).to.be.revertedWith("EInvalidAuction");
        });


        describe("after first 2 bids...", function () {
            beforeEach(async function () {
                // get auctionStorage
                let auctionStorage = new MinerCollateralAuctionStorage(
                                            ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

                // approve cAuctions to transfer dai
                firstBid = auctionStorage.highestBid;
                await dai.connect(addr2).approve(cAuctions.address, firstBid);

                //  first bid
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                // assign new bidder
                newBidder = addrs[0];

                // give tokens
                const daiBal = await dai.balanceOf(owner.address);
                await dai.transfer(newBidder.address, daiBal.div(2));

                // set allowance
                secondBid = firstBid.add(1000);
                await dai.connect(newBidder).approve(cAuctions.address, secondBid);

                // second bid
                await cAuctions.connect(newBidder).bid(auctionIndex, secondBid);
            });

            describe("prohibited", function () {
                it("transferring index 0 reverts with EFirstIndexProhibited", async function () {
                    await expect(cAuctions.connect(addr1).transfer(0, ruAccess, acct,
                                 beneficiary, 0)).to.be.revertedWith("EFirstIndexProhibited");
                });

                it("transferring active auction reverts with EAuctionInProgress", async function () {
                    // first bid
                    const auctionStorage = new MinerCollateralAuctionStorage(
                                                ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

                    await expect(cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, acct,
                                 beneficiary, 0)).to.be.revertedWith("EAuctionInProgress");
                });

                it("transferring auction as non-new-owner, that has ended within past 24 hrs reverts with EUnauthorized", async function () {
                    // wait until auction is over
                    await advanceBlockchainTime(ethers.provider, 24*3600);

                    await expect(cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, acct,
                                 beneficiary, 0), "auction owner should not be able to transfer yet")
                                 .to.be.revertedWith("EUnauthorized");

                    await expect(cAuctions.connect(addrs[5]).transfer(auctionIndex, ruAccess,acct,
                                 beneficiary, 0), "arbitrary account should not be able to transfer yet")
                                 .to.be.revertedWith("EUnauthorized");
                });

                it("transferring auction as non-owner > 24 hrs after auction ends does not revert", async function () {
                    await advanceBlockchainTime(ethers.provider, 2*24*3600);
                    await cAuctions.connect(addrs[5]).transfer(auctionIndex, ruAccess, acct,
                                 beneficiary, 0);
                    // If here, success
                });

                it("transferring twice reverts with EInvalidAuction", async function () {
                    await advanceBlockchainTime(ethers.provider, 2*24*3600);
                    cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, acct,
                                 beneficiary, 0);
                    await expect(cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, acct,
                                 beneficiary, 0)).to.be.revertedWith("ErrorNoAuction");
                });

                // maybe not an error, but an example of potential issues
                it("transferring twice, with added cAuctions, reverts with EInvalidAuction", async function () {
                    // approve vault to transfer dai
                    await dai.approve(vault.address, amountForMiner);
                    await dai.connect(addr1).approve(vault.address, amountForMiner);

                    // create miner through vault
                    const tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

                    // get events, minerKey
                    const rec = await tx.wait();
                    const events = rec.events;

                    const minerNewEvent = myEvents[0];
                    secondMinerKey = minerNewEvent.args.minerKey;
                    const minerKeyTwo = events.find(event => event.event === "MinerNew").args.minerKey;

//                    const minerKeyTwo = events.find(event => event.event === "MinerNew").args.minerKey;

                    // mint NFT with dev function
                    await editionContractV2.freeMint(addr1.address, nftId, nftValue);

                    // offer miner for auction
                    const txOfferMiner = await cAuctions.connect(addr1).offerMiner(minerKeyTwo, dai.address, nftId);

                    // get auctionIndex, auctionStorage
                    let auctionStorageLength = await cAuctions.auctionStorageLength();
                    const secondAuctionIndex = auctionStorageLength.sub(1);

                    // firstBid of auction 2
                    await dai.connect(addr2).approve(vault.address, firstBid);
                    await dai.connect(addr2).approve(cAuctions.address, firstBid);
                    await cAuctions.connect(addr2).firstBid(secondAuctionIndex);

                    // advance to end of auction 1
                    await advanceBlockchainTime(ethers.provider, 2*24*3600);

                    // first transfer of auction 1
                    cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, acct,
                                 beneficiary, 0);

                    // second transfer of auction 1
                    await expect(cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, acct,
                                 beneficiary, 0)).to.be.revertedWith("EInvalidAuction");
                });

                it("can not use reentrancy attack after calling transfer", async function () {
                    this.skip();
                    expect(0, "test not implemented").to.be.equal(1);
                });

            }); // end "prohibited"

            describe("successful transfer: ", function () {
                beforeEach(async function () {
                    // advance time until auction has ended
                    await advanceBlockchainTime(ethers.provider, 6*24*3600);
                });

                describe("offchain ownerCappedDistCredit values match expectations", function () {
                    let highestBid, distValues, outflow;
                    beforeEach(async function () {
                        const auctionStorage = new MinerCollateralAuctionStorage(
                                                    ... (await cAuctions.connect(owner).collateralAuction(auctionIndex)));

                        // override non-local
                        highestBid = auctionStorage.highestBid;
                        distValues = ownerCappedDistCredit(highestBid);
                    });

                    it("highest bid should equal sum of ownerCappedDistCredit values", async function () {
                        expect(highestBid).to.equal(distValues.total());
                    });

                    it("individual values as expected", async function () {
                        // get mill rate (out of 1000) and compare to expect value within 1
                        // See Core.sol for values -- search "OwnerCappedDistCredit"
                        expect(distValues.owner.mul(1000).div(highestBid).toNumber(), "owner value mismatch")
                              .to.be.closeTo(382, 1);
                        expect(distValues.vault.mul(1000).div(highestBid).toNumber(), "revenue value mismatch")
                              .to.be.closeTo(618, 1);
                    });
                }); // end "offchain ownerCappedDistCredit values match expectations"

                describe("transfer values are correct", function () {
                    let initialSupply, vaultOrRewardsInitBal, auctionOwnerInitBal, distValues, auctionOwnerFinalBal,
                        vaultOrRewardsFinalBal, finalSupply, events, initialTodayStorage, initialMinerStorage,
                        initialBalFirstBidder, finalBalFirstBidder, txReceipt;
                    beforeEach(async function () {
                        const auctionStorage = new MinerCollateralAuctionStorage(
                                                    ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
                        // override non-local
                        const highestBid = auctionStorage.highestBid;
                        distValues = ownerCappedDistCredit(highestBid);

                        // define for clarity
                        const auctionOwnerAddress = addr1.address;

                        // get values before transfer
                        auctionOwnerInitBal = await dai.balanceOf(auctionOwnerAddress);
                        initialSupply = new ERC1618Supply(... (await genius.supply()));
                        initialTodayStorage = new TodayStorage(... (await calendar.today()));
                        initialMinerStorage = new MinerStorage(... (await miners.connect(addr1)
                            .minerStorage(addr1.address, minerKey)));
                        initialBalFirstBidder = await dai.balanceOf(addr2.address);
                        vaultOrRewardsInitBal = await dai.balanceOf(
                                                 PHASE_THREE ? vault.address : GENIUS_CONTRACT_NFT_ROYALTIES);

                        // transfer the auction
                        let myTx = await cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, acct, beneficiary, 0);

                        // get events
                        txReceipt = await myTx.wait();
                        events = txReceipt.events;

                        // get values after transfer
                        auctionOwnerFinalBal = await dai.balanceOf(auctionOwnerAddress); // owner of the miner and auction listing
                        vaultOrRewardsFinalBal = await dai.balanceOf(
                                                 PHASE_THREE ? vault.address : GENIUS_CONTRACT_NFT_ROYALTIES);
                        finalSupply = new ERC1618Supply(... (await genius.supply()));
                        finalBalFirstBidder = await dai.balanceOf(addr2.address);

                    });

                    it("firstBidder no change", async function () {
                        await expect(initialBalFirstBidder).to.be.equal(finalBalFirstBidder);
                    });

                    it("auctionOwner receives as expected", async function () {
                        await expect(auctionOwnerInitBal.add(distValues.owner),
                                    "auctionOwner did not receiver as expected")
                                    .to.be.equal(auctionOwnerFinalBal);
                    });

                    it("vault (or rewards) receives as expected", async function () {
                        const fees = firstBid.sub(firstBid.mul(999).div(1000).add(1));
                        await expect(vaultOrRewardsInitBal.add(distValues.vault).add(fees),
                                     "vault (or rewards) did not receiver as expected")
                                     .to.be.equal(vaultOrRewardsFinalBal);
                    });

                    it("supply total genius should be unchanged", async function () {
                        await expect(initialSupply.total(), "supply total should be unchanged")
                                     .to.be.equal(finalSupply.total());
                    });


                    // TODO-- do this for multiple bids
                    it("Transfer events are correct", async function () {
                        const transferEvents = await getEventsByName(genius, txReceipt, "Transfer");

//                        transferEvents = events.filter(event => event.event === "Transfer");

                        expect(transferEvents.length, "expected two transfer events").to.be.equal(2);
                        const fees = firstBid.sub(firstBid.mul(999).div(1000).add(1));

                        const expectedReturns = [
                                {
                                  from: cAuctions.address,
                                  to: addr1.address,
                                  value: distValues.owner
                                },
                                {
                                  from: cAuctions.address,
                                  to: PHASE_THREE ? vault.address : GENIUS_CONTRACT_NFT_ROYALTIES,
                                  value: distValues.vault.add(fees)
                                }
                            ]

                        for (let i =0; i<2; i++) {
                            const event = transferEvents[i];
                            const expectedData = expectedReturns[i];
                            expect(event.args.from, `'from' mismatch in transaction index ${i}`).to.equal(expectedData.from);
                            expect(event.args.to, `'to' mismatch in transaction index ${i}`).to.equal(expectedData.to);
                            expect(event.args.value, `value mismatch in transaction index ${i}`).to.equal(expectedData.value);
                        }
                    });

                    it("should emit MinerCollateralAuctionTransfer event correctly", async function () {
                        // Find the MinerCollateralAuctionTransfer event in the transaction receipt
                        const miningAuctionTransferEvent = events.find(event => event.event === "MinerCollateralAuctionTransfer");
                        expect(miningAuctionTransferEvent, "MinerCollateralAuctionTransfer event not found").to.not.be.undefined;

                        const winnerMinerAccountStorage = new MinerAccountStorage(... (await miners.minerAccount(newBidder.address)));

                        // Check the event arguments
                        const { collateral, powner, minerKey, newOwner, newMinerKey, winningBid, pownerTokens,
                                extraRevenue } = miningAuctionTransferEvent.args;
                        expect(collateral, "collateral mismatch").to.equal(dai.address);
                        expect(powner, "owner mismatch").to.equal(addr1.address);
                        expect(minerKey, "minerKey mismatch").to.equal(minerKey);
                        expect(newOwner, "highestBidder mismatch").to.equal(newBidder.address);
                        // use winnerMinerAccountStorage.nextMinerKey -1 because key has already been made
                        expect(newMinerKey, "nextMinerKey mismatch").to.equal(winnerMinerAccountStorage.nextMinerKey - 1);
                        expect(winningBid, "highestBid mismatch").to.equal(secondBid);
                        expect(pownerTokens, "ownerDist mismatch").to.equal(distValues.owner);
                        expect(extraRevenue, "revenueDist mismatch").to.equal(distValues.vault);
                    });

                    // TODO -- what is expected revenue for calendar?
                    it("calendar revenue does not change", async function () {
                        const finalTodayStorage = new TodayStorage(... (await calendar.today()));
                        await expect(initialTodayStorage.revenue)
                              .to.be.equal(finalTodayStorage.revenue);
                    });

                    it("auction removed", async function () {
                        const auctionLength = await cAuctions.auctionStorageLength();

                        // if no new miner created and auctionIndex no longer is valid
                        if(auctionLength <= auctionIndex) {
                        }
                        else{
                            let auctionStorage = new MinerCollateralAuctionStorage(...
                                                 (await cAuctions.connect(owner).collateralAuction(auctionIndex)));
                            await expect(auctionStorage.minerKey).to.be.equal(minerKey);
                        }
                    });

                    it("new owner actually owns miner", async function () {
                        // Find the MinerCollateralAuctionTransfer event in the transaction receipt
                        const miningAuctionTransferEvent = events.find(event => event.event === "MinerCollateralAuctionTransfer");
                        expect(miningAuctionTransferEvent, "MinerCollateralAuctionTransfer event not found").to.not.be.undefined;

                        // Check the event arguments
                        const { newMinerKey } = miningAuctionTransferEvent.args;
                        const newMinerStorage = new MinerStorage(... (await miners.connect(addr1)
                                                    .minerStorage(newBidder.address, newMinerKey)));

                        // Should be equal except state
                        expect(newMinerStorage.state, "state mismatch").to.be.equal(32); // 6th bit: transferred
                        expect(initialMinerStorage.genius, "genius mismatch").to.be.equal(newMinerStorage.genius);
                        expect(initialMinerStorage.promiseDays, "promiseDays mismatch").to.be.equal(newMinerStorage.promiseDays);
                        expect(initialMinerStorage.share, "share mismatch").to.be.equal(newMinerStorage.share);
                        expect(initialMinerStorage.startDay, "startDay mismatch").to.be.equal(newMinerStorage.startDay);
                        expect(initialMinerStorage.eraStart, "eraStart mismatch").to.be.equal(newMinerStorage.eraStart);
                        expect(initialMinerStorage.premiumStart, "premiumStart mismatch").to.be.equal(newMinerStorage.premiumStart);
                    });
                }); // end "transfer values are correct"


                describe("NFT minting", function () {
                    let initialSupply, treasuryInitBal, auctionOwnerInitBal, distValues, auctionOwnerFinalBal,
                        treasuryFinalBal, finalSupply, events, initialTodayStorage;
                    beforeEach(async function () {
                        const auctionStorage = new MinerCollateralAuctionStorage(
                                                    ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
                        // override non-local
                        const highestBid = auctionStorage.highestBid;
                        distValues = ownerCappedDistCredit(highestBid);

                        // define for clarity
                        const auctionOwnerAddress = addr1.address;

                        // get values before transfer
                        auctionOwnerInitBal = await dai.balanceOf(auctionOwnerAddress);
                        treasuryInitBal = await dai.balanceOf(beneficiary);
                        initialSupply = new ERC1618Supply(... (await genius.supply()));
                        initialTodayStorage = new TodayStorage(... (await calendar.today()));

                        await advanceBlockchainTime(ethers.provider, 2*24*3600);
                    });

                    // TODO -- this is failing because collateral Auctions is not whitelisted in nft controller
                    it("should emit GenftNewClaim event when msg.sender is auction non-owner, nft option=true", async function () {
                         // transfer the auction
                        let myTx = await cAuctions.connect(addr2).transfer(auctionIndex, ruAccess, acct, beneficiary, 1);

                        // get events
                        let txReceipt = await myTx.wait();
                        let events = txReceipt.events;

                        // Assuming 'events' is an array of events from the transaction
//                        const genftReadyEvent = events.find(event => event.event === "GenftNewClaim");
                        const myEvents = await getEventsByName(nftContract, txReceipt, "GenftNewClaim");
                        const genftReadyEvent = myEvents[0];

                        // Check if the GenftNewClaim event was emitted
                        expect(genftReadyEvent, "GenftNewClaim event not found").to.not.be.undefined;

                        const block = (await ethers.provider.getBlock("latest"));

                        const expectedSender = cAuctions.address;
    //                    const expectedIndex =  0;
                        const expectedReadyBlock = block.number + GENFT_READY_BLOCKS;

                        // Check the event arguments
                        expect(genftReadyEvent.args.account, "Sender mismatch").to.equal(expectedSender);
                        // No obvious way to get this index, so we just test it is a number greater than 0
                        expect(genftReadyEvent.args.index, "Index mismatch").to.be.gte(0);
                        expect(genftReadyEvent.args.readyBlock, "ReadyBlock mismatch").to.equal(expectedReadyBlock);
                    });

                    it("should NOT emit GenftNewClaim event when msg.sender is auction owner, nft option=true", async function () {
                         // transfer the auction
                        let myTx = await cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, acct, beneficiary, 1);

                        // get events
                        let txReceipt = await myTx.wait();
                        let events = txReceipt.events;

                        // Assuming 'events' is an array of events from the transaction

                        const myEvents = await getEventsByName(nftContract, txReceipt, "GenftNewClaim");
                        const genftReadyEvent = myEvents[0];

//                        const genftReadyEvent = events.find(event => event.event === "GenftNewClaim");

                        // Check if the GenftNewClaim event was emitted
                        expect(genftReadyEvent, "GenftNewClaim event found").to.be.undefined;
                    });

                    it("should NOT emit GenftNewClaim event when when msg.sender is auction owner, nft option=false", async function () {
                         // transfer the auction
                        let myTx = await cAuctions.connect(addr2).transfer(auctionIndex, ruAccess, acct, beneficiary, 0);

                        // get events
                        let txReceipt = await myTx.wait();
                        let events = txReceipt.events;

                        // Assuming 'events' is an array of events from the transaction
                        const myEvents = await getEventsByName(nftContract, txReceipt, "GenftNewClaim");
                        const genftReadyEvent = myEvents[0];

//                        const genftReadyEvent = events.find(event => event.event === "GenftNewClaim");

                        // Check if the GenftNewClaim event was emitted
                        expect(genftReadyEvent, "GenftNewClaim event found").to.be.undefined;
                    });

                    it("should NOT emit GenftNewClaim event when when msg.sender is auction non-owner, nft option=false", async function () {
                         // transfer the auction
                        let myTx = await cAuctions.connect(addr2).transfer(auctionIndex, ruAccess, acct, beneficiary, 0);

                        // get events
                        let txReceipt = await myTx.wait();
                        let events = txReceipt.events;

                        // Assuming 'events' is an array of events from the transaction
                        const myEvents = await getEventsByName(nftContract, txReceipt, "GenftNewClaim");
                        const genftReadyEvent = myEvents[0];

//                        const genftReadyEvent = events.find(event => event.event === "GenftNewClaim");

                        // Check if the GenftNewClaim event was emitted
                        expect(genftReadyEvent, "GenftNewClaim event found").to.be.undefined;
                    });
                }); // end "NFT flag set true"
            }); // end "successful transfer"
        }); // end "after first 2 bids"
    }); // end "transfer"
}); // // end "Auctions Contract"



