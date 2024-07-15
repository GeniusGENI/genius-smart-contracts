// Test via: npx hardhat test contracts/v2/test/unit/test-auctions.spec.js
// or npx hardhat test contracts/v2/test/unit/test-auctions.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage, PackedNewGeniusMiner, ERC1618Supply, OwnerCappedDistCredit,
        MinerAccountStorage, TodayStorage, MinerStorage, MinerCollateralAuctionStorage,
        PackedMintNft } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, advanceBlockchainTime, ownerCappedDistCredit,
        getCurrentBlockTimestamp, currentGeniusDayGivenTempo, analyzeAndPrintEvents, GeniusCalculator,
        getEventsByName, modifyAllContractsFile} = require('../../utils/index.js');
const { PHI_CALCULATED, GENFT_READY_BLOCKS, PHI_NPOW_5, PHI_PRECISION, GENIUS_PRECISION } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const { auctionTransferResults } = require("./calculatedResults/auctions.js")
const path = require('path');

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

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

        const modifications = [
//            { contractName: 'GENIUS_CONTRACT_AUCTIONS', address: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f" },
            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f" },
        ];
        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)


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

        // deploy mock auction
        cAuctions = await hre.ethers.getContractFactory(
            'contracts/v2/contracts/mock/MockCollateralAuctions.sol:MockCollateralAuctions',
             {signer: owner});
        cAuctions = await cAuctions.deploy(); // Grantor address as parameters for grantor, treasury
        await cAuctions.deployed();
        console.log("cAuctions address.")
        console.log(cAuctions.address);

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

        amountForMiner = ethers.BigNumber.from("1000000000000"); // daiBal.div(100000000000000); // daiBal.div(1000);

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

    describe("claimEarlyLiquidity function", function () {
        let ruAccess = 0;
        let treasuryAddress, minerKey, auctionIndex, highestBid;

        beforeEach(async function () {
            // approve vault to transfer dai
            await dai.approve(vault.address, amountForMiner);
            await dai.connect(addr1).approve(vault.address, amountForMiner);

            // create miner through vault
            tx = await vault.connect(addr1).issueGeniusCredit(packedNewGeniusMiner);

            // get events, minerKey
            const rec = await tx.wait();
            events = rec.events;

            const myEvents = getEventsByName(miners, rec, "MinerNew");
            const minerNewEvent = myEvents[0];
            minerKey = minerNewEvent.args.minerKey;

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



            // get auctionStorage
            let auctionStorage = new MinerCollateralAuctionStorage(
                                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

            // approve cAuctions to transfer dai
            firstBid = auctionStorage.highestBid;
            await dai.connect(addr2).approve(cAuctions.address, firstBid);
        });


// TODO -- implement NFT ability and gating
            it("calling directly reverts w/ EMustUseNFT???",
                async function () {
                await expect(cAuctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex))
                    .to.be.revertedWith("EMustUseNFT???");
            });

// TODO -- access through NFT ability
        describe("prohibited", function () {
            it("index 0 reverts with EFirstIndexProhibited",
                async function () {
                await expect(cAuctions.connect(addr1)
                    .claimEarlyLiquidity(0))
                    .to.be.revertedWith("EFirstIndexProhibited");
            });

            // endingOn is set in firstBid
            it("auction with null endingOn reverts with EInvalidAuction",
                async function () {
                await expect(cAuctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex))
                    .to.be.revertedWith("EInvalidAuction");
            });

            it("index out of range reverts with ErrorNoAuction",
                async function () {
                await expect(cAuctions.connect(addr1)
                    .claimEarlyLiquidity(999))
                    .to.be.revertedWith("ErrorNoAuction");
            });

            it("if amountClaimed != 0, reverts with EAlreadyClaimed",
                async function () {

                // first bid
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                await cAuctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex);

                const auctionStorage = new MinerCollateralAuctionStorage(
                    ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

                await expect(auctionStorage.amountClaimed,
                    "amountClaimed should not be 0").to.not.equal(0);

                await expect(cAuctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex))
                    .to.be.revertedWith("EAlreadyClaimed");
            });

            it("calling as non-owner reverts with EUnauthorized",
                async function () {
                // first bid
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                await expect(cAuctions.connect(addrs[0])
                    .claimEarlyLiquidity(auctionIndex),
                    "arbitrary account should not be able to claim")
                             .to.be.revertedWith("EUnauthorized");
            });

            it("calling twice reverts with EAlreadyClaimed",
                async function () {
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                await cAuctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex);

                await expect(cAuctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex))
                    .to.be.revertedWith("EAlreadyClaimed");
            });

        }); // end "prohibited"

        describe("successful claim", function () {
            let highestBid, dist, outflow, auctionStorage, geniusBalBefore;

            beforeEach(async function () {
                // first bid
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                auctionStorage = new MinerCollateralAuctionStorage(
                    ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

                // override non-local
                highestBid = auctionStorage.highestBid;
                dist = ownerCappedDistGenius(highestBid);
                geniusBalBefore = await genius.balanceOf(addr1.address);

                // claim
                await cAuctions.connect(addr1)
                    .claimEarlyLiquidity(auctionIndex);
            });

            it("owner receives genius as expected", async function () {
                const geniusBalAfter = await genius.balanceOf(addr1.address);

                expect(geniusBalBefore.add(dist.owner))
                      .to.equal(geniusBalAfter);
            });

            it("auction.amountClaimed as expected", async function () {
                const auctionStorageFinal =
                    new MinerCollateralAuctionStorage(
                    ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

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
                    auctionStorage = new MinerCollateralAuctionStorage(
                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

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
                    let myTx = await cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, treasuryAddress, 0);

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
                        let auctionStorage = new MinerCollateralAuctionStorage(
                            ... (await cAuctions.connect(owner).collateralAuction(auctionIndex)));

                        await expect(auctionStorage.minerKey).to.be.equal(minerKey);
                    }
                });

            }); // end "after transfer"

        }); // end "successful transfer"

    }); // end "transfer"

}); // // end "Collateral Auctions Contract"
