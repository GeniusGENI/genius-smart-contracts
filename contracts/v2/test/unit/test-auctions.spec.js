// Test via: npx hardhat test contracts/v2/test/unit/test-auctions.spec.js
// or npx hardhat test contracts/v2/test/unit/test-auctions.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage, PackedNewGeniusMiner, ERC1618Supply, OwnerCappedDistGenius,
        MinerAccountStorage, TodayStorage, MinerStorage, PackedNewGeniusMinerMeta,
        TrustStorage, MinerOwnershipStorage
      } = require('../../utils/structures.js');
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
    let gift, miners, genius, calendar, auctions, controller, trustManager;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;
    const nftId = 1;
    // number of nfts to mint
    const nftValue = 10;

    const nullAddress = '0x0000000000000000000000000000000000000000';

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        const modifications = [
            { contractName: 'GENIUS_CONTRACT_AUCTIONS', address: "0x4A679253410272dd5232B3Ff7cF5dbB88f295319" },
            { contractName: 'GENIUS_CONTRACT_TRUST', address: "0x9bAaB117304f7D6517048e371025dB8f89a8DbE5" },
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
        controller = myContracts.v2.genftContractV2;
        trustManager = myContracts.v2.trustManagerContractV2;

        // deploy mock auction
        auctions = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockAuctions.sol:MockAuctions', {signer: owner});
        auctions = await auctions.deploy(); // Grantor address as parameters for grantor, treasury
        await auctions.deployed();

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        // mint NFT with dev function
        await nftContract.freeMint(addr1.address, nftId, nftValue);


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

            const packedNewGeniusMinerMeta = new PackedNewGeniusMinerMeta(addr1.address, amountForMiner);

            // create new Genius Miner
            let tx = await miners.connect(addr1).newGeniusMiner(
                packedNewGeniusMiner,
                packedNewGeniusMinerMeta,
                "0x0000000000000000000000000000000000000000000000000000000000000000");

            // get details of minerStorage
            const txReceipt = await tx.wait();
            minerKey = txReceipt.events.find(event => event.event ===
                "MinerNew").args.minerKey;

            // auction miner
            await auctions.connect(addr1).offerMiner(minerKey, 0);

            let auctionStorageLength = await auctions.auctionStorageLength();
            auctionIndex = auctionStorageLength.sub(1);

            // give genius to addr2
            await genius.connect(addr2).mintFree();

            treasuryAddress = await auctions.callStatic
                .updateTreasuryCache(nullAddress);
        });

        it("calling directly reverts w/ EUnauthorized",
            async function () {
            await expect(auctions.connect(addr1)
                .claimEarlyLiquidity(addr1.address, auctionIndex, minerKey))
                .to.be.revertedWith("EUnauthorized");
        });

// TODO -- access through NFT ability
        describe("prohibited", function () {
            it("index 0 reverts with EFirstIndexProhibited",
                async function () {
                await expect(controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, 0, minerKey))
                    .to.be.revertedWith("EFirstIndexProhibited");
            });

            // endingOn is set in firstBid
            it("auction with null endingOn reverts with EInvalidAuction",
                async function () {
                await expect(controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, auctionIndex, minerKey))
                    .to.be.revertedWith("EInvalidAuction");
            });

            it("index out of range reverts with ErrorNoAuction",
                async function () {
                await expect(controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, 999, minerKey))
                    .to.be.revertedWith("ErrorNoAuction");
            });

            it("if amountClaimed != 0, reverts with EAlreadyClaimed",
                async function () {

                // first bid
                await auctions.connect(addr2).firstBid(auctionIndex);

                await controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, auctionIndex, minerKey);

                const auctionStorage = new MinerAuctionStorage(
                    ... (await auctions.connect(addr1).auctionStorage(auctionIndex)));

                await expect(auctionStorage.amountClaimed,
                    "amountClaimed should not be 0").to.not.equal(0);

                await expect(controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, auctionIndex, minerKey))
                    .to.be.revertedWith("EAlreadyClaimed");
            });

            it("calling as non-owner reverts with EUnauthorized",
                async function () {
                // first bid
                await auctions.connect(addr2).firstBid(auctionIndex);

                await expect(controller.connect(addrs[0])
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, auctionIndex, minerKey),
                    "arbitrary account should not be able to claim")
                             .to.be.revertedWith("EUnauthorized");
            });

            it("calling twice reverts with EAlreadyClaimed",
                async function () {
                await auctions.connect(addr2).firstBid(auctionIndex);

                await controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, auctionIndex, minerKey);

                await expect(controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, auctionIndex, minerKey))
                    .to.be.revertedWith("EAlreadyClaimed");
            });

            it("wrong nft reverts with ENFTMISSING????",
                async function () {
                await auctions.connect(addr2).firstBid(auctionIndex);

                await expect(controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId+1, auctionIndex, minerKey))
                    .to.be.revertedWith("ENFTMISSING???");
            });

            it("wrong minerKey reverts with EInvalidAuction",
                async function () {
                await auctions.connect(addr2).firstBid(auctionIndex);

                await expect(controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, auctionIndex, minerKey+1))
                    .to.be.revertedWith("EInvalidAuction");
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
                await controller.connect(addr1)
                    .abilityClaimEarlyAuctionLiquidity(
                    nftId, auctionIndex, minerKey);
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

                expect(dist.owner)
                      .to.equal(auctionStorageFinal.amountClaimed);
            });

            describe("after transfer", function () {
                let initialSupply,
                treasuryInitBal,
                auctionOwnerInitBal,
                dist,
                auctionOwnerFinalBal,
                treasuryFinalBal,
                finalSupply,
                events,
                initialTodayStorage,
                initialMinerStorage,
                txReceipt;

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
                        .connect(addr1).minerStorage(addr1.address, minerKey)));

                    // advance time to end of auction
                    await advanceBlockchainTime(ethers.provider, 7*24*3600);

                    // transfer the auction
                    let myTx = await auctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);

                    // get events
                    txReceipt = await myTx.wait();
                    events = txReceipt.events;

                    // get values after transfer
                    auctionOwnerFinalBal = await genius.balanceOf(auctionOwnerAddress); // owner of the miner and auction listing
                    treasuryFinalBal = await genius.balanceOf(treasuryAddress);
                    finalSupply = new ERC1618Supply(... (await genius.supply()));
                });

                it("auctionOwner receives nothing", async function () {
                    await expect(auctionOwnerInitBal, "auctionOwner did not receive as expected")
                                 .to.be.equal(auctionOwnerFinalBal);
                });

                it("exiled receives as expected", async function () {
                    // notice the change in name convention, "exile" vs "exiled"
                    await expect(initialSupply.exiled.add(dist.exile).add(dist.revenue),
                                 "exile did not receive as expected").to.be.equal(finalSupply.exiled);
                });


                it("treasury receives as expected", async function () {
                    await expect(treasuryInitBal.add(dist.treasury), "treasury did not receive as expected")
                                 .to.be.equal(treasuryFinalBal);
                });

                it("supply total should be unchanged", async function () {
                    await expect(initialSupply.total(), "supply total should be unchanged")
                                 .to.be.equal(finalSupply.total());
                });

                it("Transfer events are correct", async function () {
                    const transferEvents = await getEventsByName(genius, txReceipt, "Transfer");

                    expect(transferEvents.length, "expected two transfer events").to.be.equal(1);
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

//                    const winnerMinerAccountStorage = new MinerAccountStorage(... (await miners.minerAccount(addr2.address)));
                    const minerOwnershipStorage = new MinerOwnershipStorage(...
                      (await trustManager.minerOwnership(addr2.address)));

                    // Check the event arguments
                    const { powner, minerKey, newOwner, newMinerKey, winningBid, pownerTokens, extraRevenue } = miningAuctionTransferEvent.args;
                    expect(powner, "owner mismatch").to.equal(addr1.address);
                    expect(minerKey, "minerKey mismatch").to.equal(minerKey);
                    expect(newOwner, "highestBidder mismatch").to.equal(addr2.address);
// TODO -- review if functionality has changed. Before this passed, but new structure
                    // minerOwnershipStorage.nextMinerKey -1 because it has already been made
                    expect(newMinerKey, "nextMinerKey mismatch").to
                      .equal(minerOwnershipStorage.nextMinerKey - 1);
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

}); // // end "Auctions Contract"



