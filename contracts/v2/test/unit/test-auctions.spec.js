// Test via: npx hardhat test contracts/v2/test/unit/test-auctions.spec.js
// or npx hardhat test contracts/v2/test/unit/test-auctions.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage, PackedNewGeniusMiner, ERC1618Supply, OwnerCappedDistGenius,
        MinerAccountStorage, TodayStorage, MinerStorage } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, advanceBlockchainTime, ownerCappedDistGenius,
        getCurrentBlockTimestamp, currentGeniusDayGivenTempo, getEventsByName, modifyAllContractsFile
} = require('../../utils/index.js');
const { PHI_CALCULATED, GENFT_READY_BLOCKS, PHI_PRECISION, PHI_NPOW_15 } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const { auctionTransferResults } = require("./calculatedResults/auctions.js")
const path = require('path');

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

describe("Auctions Contract", function () {
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, auctions;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;

    const nullAddress = '0x0000000000000000000000000000000000000000';

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        const modifications = [
            { contractName: 'GENIUS_CONTRACT_AUCTIONS', address: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f" },
//            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1" },
        ];
        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)


        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        const myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        nftContract = myContracts.v2.editionContractV2;

        // deploy mock auction
        auctions = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockAuctions.sol:MockAuctions', {signer: owner});
        auctions = await auctions.deploy(); // Grantor address as parameters for grantor, treasury
        await auctions.deployed();
        console.log("auctions address.")
        console.log(auctions.address);

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        let bal = await genius.balanceOf(addr1.address);
        amountForMiner = bal.div(10000);
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            32768,                // flags (uint16)
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            nullAddress,     // coAccess address
            0                 // unused2 (uint96)
        );

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("claimEarlyLiquidity function", function () {
        let ruAccess = 0;
        let treasuryAddress;

        let minerKey;
        let auctionIndex;
        let highestBid;
        beforeEach(async function () {
            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(
                packedNewGeniusMiner, addr1.address, amountForMiner);

            // get details of minerStorage
            const txReceipt = await tx.wait();
            minerKey = txReceipt.events.find(event => event.event ===
                "MinerNew").args.minerKey;

            // auction miner
            await auctions.connect(addr1).offerMiner(minerKey);

            let auctionStorageLength = await auctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);

            // give genius to addr2
            await genius.connect(addr2).mintFree();

            treasuryAddress = await auctions.callStatic
                .updateTreasuryCache(nullAddress);
        });

        describe("prohibited", function () {
            it("index 0 reverts with EFirstIndexProhibited",
                async function () {
                await expect(auctions.connect(addr1)
                    .claimEarlyLiquidity(0))
                    .to.be.revertedWith("EFirstIndexProhibited");
            });

            // this is before firstBid
            it("auction with null endingOn reverts with EInvalidAuction",
                async function () {
                await expect(auctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex))
                    .to.be.revertedWith("EInvalidAuction");
            });

            it("index out of range reverts with ErrorNoAuction",
                async function () {
                await expect(auctions.connect(addr1)
                    .claimEarlyLiquidity(999))
                    .to.be.revertedWith("ErrorNoAuction");
            });

            it("if amountClaimed != 0, reverts with EAlreadyClaimed",
                async function () {

                // first bid
                await auctions.connect(addr2).firstBid(auctionIndex);

                await auctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex);

                const auctionStorage = new MinerAuctionStorage(
                    ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));

                await expect(auctionStorage.amountClaimed,
                    "amountClaimed should not be 0").to.not.equal(0);

                await expect(auctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex))
                    .to.be.revertedWith("EAlreadyClaimed");
            });

            it("calling as non-owner reverts with EUnauthorized",
                async function () {
                // first bid
                await auctions.connect(addr2).firstBid(auctionIndex);

                await expect(auctions.connect(addrs[0])
                    .claimEarlyLiquidity(auctionIndex),
                    "arbitrary account should not be able to claim")
                             .to.be.revertedWith("EUnauthorized");
            });

            it("calling twice reverts with EAlreadyClaimed",
                async function () {
                await auctions.connect(addr2).firstBid(auctionIndex);

                await auctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex);

                await expect(auctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex))
                    .to.be.revertedWith("EAlreadyClaimed");
            });

        }); // end "prohibited"

        describe("successful claim", function () {
            let highestBid, dist, outflow, auctionStorage, geniusBalBefore;

            beforeEach(async function () {
                // first bid
                await auctions.connect(addr2).firstBid(auctionIndex);

                auctionStorage = new MinerAuctionStorage(
                                            ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                // override non-local
                highestBid = auctionStorage.highestBid;
                dist = ownerCappedDistGenius(highestBid);
                geniusBalBefore = await genius.balanceOf(addr1.address);

                // claim
                await auctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex);
            });

            it("owner receives genius as expected", async function () {
                const geniusBalAfter = await genius.balanceOf(addr1.address);

                expect(geniusBalBefore.add(dist.owner))
                      .to.equal(geniusBalAfter);
            });

            it("auction.amountClaimed as expected", async function () {
                const auctionStorageFinal =
                    new MinerAuctionStorage(... (await
                    auctions.connect(addr1).auctionStorage(auctionIndex)));

                console.log({dist});
                console.log({auctionStorageFinal});

                expect(dist.owner)
                      .to.equal(auctionStorageFinal.amountClaimed);
            });

            describe("after transfer", function () {
                let initialSupply, treasuryInitBal, auctionOwnerInitBal, dist, auctionOwnerFinalBal,
                    treasuryFinalBal, finalSupply, events, initialTodayStorage, initialMinerStorage;
                beforeEach(async function () {
                    // owner -- gets distribution bid from exodus ( 38.1% )
                    // highestBidder -- no change
                    // treasury -- gets distribution from exodus (14.5 %)
                    // exile -- receives ( 38.1% + 9% ) = ( 47.1 % )
                    // distributions add up to highest bid
                    const auctionStorage = new MinerAuctionStorage(
                                                ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                    // override non-local
                    const highestBid = auctionStorage.highestBid;
                    dist = ownerCappedDistGenius(highestBid);

                    // Calculate the total remaining distribution
                    const redistribution = dist.owner.sub(
                        auctionStorage.amountClaimed);

                    // Set owner's share to zero
                    dist.owner = 0;

                    // Calculate the total remaining distribution (excluding the owner)
                    const scalingFactor = dist.exile.add(
                        dist.revenue).add(dist.treasury);

                    // Redistribute the claimed amount proportionally to exile, revenue, and treasury
                    dist.exile = dist.exile.add(redistribution
                        .mul(dist.exile).div(scalingFactor));
                    dist.revenue = dist.revenue.add(redistribution
                        .mul(dist.revenue).div(scalingFactor));
                    dist.treasury = dist.treasury.add(redistribution
                        .mul(dist.treasury).div(scalingFactor));


                    // define for clarity
                    const auctionOwnerAddress = addr1.address;

                    // get values before transfer
                    auctionOwnerInitBal = await genius
                        .balanceOf(auctionOwnerAddress);
                    treasuryInitBal = await genius.balanceOf(treasuryAddress);
                    initialSupply = new ERC1618Supply(...
                        (await genius.supply()));
                    initialTodayStorage = new TodayStorage(...
                        (await calendar.today()));
                    initialMinerStorage = new MinerStorage(... (await miners
                        .connect(addr1).getMiner(addr1.address, minerKey)));

                    // transfer the auction
                    let myTx = await auctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);

                    // get events
                    let txReceipt = await myTx.wait();
                    events = txReceipt.events;

                    // get values after transfer
                    auctionOwnerFinalBal = await genius.balanceOf(auctionOwnerAddress); // owner of the miner and auction listing
                    treasuryFinalBal = await genius.balanceOf(treasuryAddress);
                    finalSupply = new ERC1618Supply(... (await genius.supply()));
                });

                it("auctionOwner receives nothing", async function () {
                    await expect(auctionOwnerInitBal, "auctionOwner did not receiver as expected")
                                 .to.be.equal(auctionOwnerFinalBal);
                });

                it("exiled receives as expected", async function () {
                    // notice the change in name convention, "exile" vs "exiled"
                    await expect(initialSupply.exiled.add(dist.exile).add(dist.revenue),
                                 "exile did not receiver as expected").to.be.equal(finalSupply.exiled);
                });


                it("treasury receives as expected", async function () {
                    await expect(treasuryInitBal.add(dist.treasury), "treasury did not receiver as expected")
                                 .to.be.equal(treasuryFinalBal);
                });

                it("supply total should be unchanged", async function () {
                    await expect(initialSupply.total(), "supply total should be unchanged")
                                 .to.be.equal(finalSupply.total());
                });

                it("Transfer events are correct", async function () {
//                    transferEvents = events.filter(event => event.event === "Transfer");
                    const transferEvents = getEventsByName(genius, txReceipt, "Transfer");

                    expect(transferEvents.length, "expected two transfer events").to.be.equal(2);
                    const expectedReturns = [
                            {
                              from: "EXILED_ACCOUNT",
                              to: treasuryAddress,
                              value: dist.treasury
                            }
                        ]
                    for (let i =0; i<1; i++) {
                        const event = transferEvents[i];
                        const expectedData = expectedReturns[i];
                        // Todo -- make EXILED_ACCOUNT publicly accessible or bring it in as constant
                        // this has been done in branch: erc1618-full-encapsulation-dev
                        // waiting to merge
                        // name hay have changed to ERC1618_EXILED_ACCOUNT
//                            expect(event.args.from, "'from' mismatch").to.equal(expectedData.from);
                        expect(event.args.to, "'to' mismatch").to.equal(expectedData.to);
                        expect(event.args.value, "value mismatch").to.equal(expectedData.value);
                    }
                });

                it("should emit MiningAuctionTransfer event correctly", async function () {
                    // Find the MiningAuctionTransfer event in the transaction receipt
                    const miningAuctionTransferEvent = events.find(event => event.event === "MiningAuctionTransfer");
                    expect(miningAuctionTransferEvent, "MiningAuctionTransfer event not found").to.not.be.undefined;

                    const winnerMinerAccountStorage = new MinerAccountStorage(... (await miners.minerAccount(addr2.address)));

                    // Check the event arguments
                    const { powner, minerKey, newOwner, newMinerKey, winningBid, pownerTokens, extraRevenue } = miningAuctionTransferEvent.args;
                    expect(powner, "owner mismatch").to.equal(addr1.address);
                    expect(minerKey, "minerKey mismatch").to.equal(minerKey);
                    expect(newOwner, "highestBidder mismatch").to.equal(addr2.address);
                    // winnerMinerAccountStorage.nextMinerKey -1 because it has already been made
                    expect(newMinerKey, "nextMinerKey mismatch").to.equal(winnerMinerAccountStorage.nextMinerKey - 1);
                    expect(winningBid, "highestBid mismatch").to.equal(highestBid);
                    expect(pownerTokens, "ownerDist mismatch").to.equal(dist.owner);
                    expect(extraRevenue, "revenueDist mismatch").to.equal(dist.revenue);
                });

                it("calendar revenue increases as expected", async function () {
                    const finalTodayStorage = new TodayStorage(... (await calendar.today()));
                    await expect(initialTodayStorage.revenue.add(dist.revenue))
                          .to.be.equal(finalTodayStorage.revenue);
                });

                it("auction removed", async function () {
                    const auctionLength = await auctions.auctionStorageLength();

                    // if no new miner created and auctionIndex no longer is valid
                    if(auctionLength <= auctionIndex){
                    }
                    else{
                        let auctionStorage = new MinerAuctionStorage(... (await auctions.connect(owner).auctionStorage(auctionIndex)));
                        await expect(auctionStorage.minerKey).to.be.equal(minerKey);
                    }
                });

            }); // end "after transfer"

        }); // end "successful transfer"

    }); // end "transfer"




//https://docs.google.com/spreadsheets/d/1gfKaY_JHrrbU-WH06HE42je92qs78-CR/edit#gid=504105771
    describe("calculated expected values from excel", function () {
        console.log("this is returned early because data is not accurate.")
        return;
        for(let i=0; i<auctionTransferResults.length; i++){
            describe(`calculations comparison #${i+1}`, function () {
                let ruAccess = 0;
                let treasuryAddress, minerKey, auctionIndex, highestBid, firstBid, events, winnerMinerAccountStorage,
                    miningAuctionTransferEvent, initialSupply, winningBidderInitialBal;

                beforeEach(async function () {
                    // create new Genius Miner
                    let modifiedPacked = {... packedNewGeniusMiner};
                    modifiedPacked.amount = auctionTransferResults[i].simpleMinerPrincipal;
                    let tx = await miners.connect(addr1).newGeniusMiner(modifiedPacked, addr1.address, modifiedPacked.amount);

                    // get details of minerStorage
                    const txReceipt = await tx.wait();
                    minerKey = txReceipt.events.find(event => event.event === "MinerNew").args.minerKey;

                    // auction miner
                    await auctions.connect(addr1).offerMiner(minerKey);

                    // get index
                    let auctionStorageLength = await auctions.auctionStorageLength();
                    auctionIndex = auctionStorageLength.sub(1);

                    // give genius to addr2, others
                    await genius.connect(addr2).mintFree();
                    await genius.connect(addrs[0]).mintFree();

                    // get values
                    treasuryAddress = await auctions.callStatic.updateTreasuryCache(nullAddress);
                    const auctionStorage = new MinerAuctionStorage(
                                                ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));
                    firstBid = auctionStorage.highestBid; // note changed name from other tests

                    // make firstBid
                    await auctions.connect(addrs[0]).firstBid(auctionIndex);
                    await auctions.connect(addr2).bid(auctionIndex, auctionTransferResults[i].winningBid);

                    // advance time until auction has ended
                    await advanceBlockchainTime(ethers.provider, 6*24*3600);

                    // get values before transfer
                    initialSupply = new ERC1618Supply(... (await genius.supply()));
                    winningBidderInitialBal = genius.balanceOf(addr2.address);

                    // transfer
                    let myTx = await auctions.connect(addr2).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);
                    let rec = await myTx.wait(1);
                    events = rec.events;

                    miningAuctionTransferEvent = events.find(event => event.event === "MiningAuctionTransfer");
                    expect(miningAuctionTransferEvent, "MiningAuctionTransfer event not found").to.not.be.undefined;
                    winnerMinerAccountStorage = new MinerAccountStorage(... (await miners.minerAccount(addr2.address)));
                });

                it("firstBid correct", async function () {
                    await expect(auctionTransferResults[i].firstBid).to.be.equal(firstBid);
                });

                it("winning bid correct", async function () {
                    const { winningBid} = miningAuctionTransferEvent.args;

                    await expect(auctionTransferResults[i].winningBid).to.be.equal(winningBid);
                });

                    // Check the event arguments
//                    const { powner, minerKey, newOwner, newMinerKey, winningBid, pownerTokens, extraRevenue } = miningAuctionTransferEvent.args;

                it("remainderToDistribute correct", async function () {
                    const { winningBid} = miningAuctionTransferEvent.args;
                    const remainderToDistribute = winningBid.sub(firstBid);

                    await expect(auctionTransferResults[i].remainderToDistribute).to.be.equal(remainderToDistribute);
                });

                it("sellerLiquidity correct", async function () {
                    const { pownerTokens} = miningAuctionTransferEvent.args;
                    const winningBidderFinalBal = genius.balanceOf(addr2.address);
                    const balDiff = winningBidderFinalBal.sub(winningBidderInitialBal);
                    const sellerLiquidity = pownerTokens;

                    // event matches expectations
                    await expect(auctionTransferResults[i].sellerLiquidity).to.be.equal(sellerLiquidity);
                    // wallet changes match expectations
                    await expect(auctionTransferResults[i].sellerLiquidity).to.be.equal(balDiff);
                });

                it("excess correct", async function () {
                    const { pownerTokens} = miningAuctionTransferEvent.args;
                    const excess = auctionTransferResults[i].winningBid.sub(pownerTokens);

                    await expect(auctionTransferResults[i].excess).to.be.equal(excess);
                });

                it("excessBurned correct", async function () {
                    let finalSupply = new ERC1618Supply(... (await genius.supply()));

                    const excessBurned = finalSupply.exiled.sub(initialSupply.exiled);
                    await expect(auctionTransferResults[i].excessBurned).to.be.equal(excessBurned);
                });

                it("toAdvancedMiners correct", async function () {
                    let finalSupply = new ERC1618Supply(... (await genius.supply()));

                    const toAdvancedMiners = finalSupply.mining.sub(initialSupply.mining);;
                    await expect(auctionTransferResults[i].toAdvancedMiners).to.be.equal(toAdvancedMiners);
                });

                // TODO -- what is origin address?
                it("toOriginAddress correct", async function () {
                    const toOriginAddress = -1;
                    await expect(auctionTransferResults[i].toOriginAddress).to.be.equal(toOriginAddress);
                });

                // TODO -- currently not available data
                it("to firstBidder correct", async function () {
                    const toFirstBidder = -1;
                    await expect(auctionTransferResults[i].toFirstBidder).to.be.equal(toFirstBidder);
                });

            }); // end "calculations comparison #"
        } // end for loop
    }); // end "calculated expected values from excel"
}); // // end "Auctions Contract"



