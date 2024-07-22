// Test via: npx hardhat test contracts/v2/test/unit/test-collateral-auctions.spec.js
// or npx hardhat test contracts/v2/test/unit/test-collateral-auctions.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { MinerAuctionStorage, PackedNewGeniusMiner, ERC1618Supply, OwnerCappedDistCredit,
        MinerAccountStorage, TodayStorage, MinerStorage, MinerCollateralAuctionStorage,
        MinerOwnershipStorage } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, advanceBlockchainTime, ownerCappedDistCredit,
        getCurrentBlockTimestamp, currentGeniusDayGivenTempo, analyzeAndPrintEvents, GeniusCalculator,
        getEventsByName, modifyAllContractsFile} = require('../../utils/index.js');
const { PHI_CALCULATED, GENFT_READY_BLOCKS, PHI_NPOW_5, PHI_PRECISION, GENIUS_PRECISION,
        NULL_ADDRESS
        } = require('../../utils/constants.js');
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
    let gift, miners, genius, calendar, cAuctions, vault, dai,
    nftContract, controller, rewardsContract, royalty, v2Contracts;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;

    const nftId = 1;
    const nftValue = 10;

    const geniusCalculator = new GeniusCalculator();

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();

        const modifications = [
//            { contractName: 'GENIUS_CONTRACT_AUCTIONS', address: "0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f" },
            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0x4A679253410272dd5232B3Ff7cF5dbB88f295319" },
            { contractName: 'GENIUS_CONTRACT_TRUST', address: "0x9bAaB117304f7D6517048e371025dB8f89a8DbE5" },
            { contractName: 'GENIUS_CONTRACT_NFT_ROYALTIES', address: "0x95bD8D42f30351685e96C62EDdc0d0613bf9a87A" }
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
        controller = myContracts.v2.genftContractV2;
        nftContract = myContracts.v2.editionContractV2;
        trustManager = myContracts.v2.trustManagerContractV2;
        royalty = myContracts.v2.royaltyReceiverContractV2;
        v2Contracts = myContracts.v2;

        // deploy mock auction
        cAuctions = await hre.ethers.getContractFactory(
            'contracts/v2/contracts/mock/MockCollateralAuctions.sol:MockCollateralAuctions',
             {signer: owner});
        cAuctions = await cAuctions.deploy(); // Grantor address as parameters for grantor, treasury
        await cAuctions.deployed();

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        // advance a day to make colleral viable for auction (must wait a day)
        await advanceBlockchainTime(ethers.provider, 24*3600);

//        await vault.connect(geniusOAWallet)
//             .beginCreditIssuance(dai.address, 1000000000000000);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.connect(owner)
            .transfer(addr1.address, daiBal.div(4));
        await dai.connect(owner)
            .transfer(addr2.address, daiBal.div(4));

        amountForMiner = 1000000// daiBal.div(10000000); // daiBal.div(1000);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        packedNewGeniusMiner = new PackedNewGeniusMiner(
            dai.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            49152,                // flags (uint16) auctions: 32768; cAuctions: 49152
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            NULL_ADDRESS,     // coAccess address
            0                 // unused2 (uint96)
        );

    }); // end beforeEach

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("ownerCappedDistCredit function", function () {
        const firstBid = hre.ethers.BigNumber
            .from("1000000000000000000");

        it("offchain calcs match onchain", async function () {
            const dist = new OwnerCappedDistCredit(...
                await cAuctions.ownerCappedDistCreditMock(firstBid));
            const expectedDist = ownerCappedDistCredit(firstBid);
            expect(dist).to.deep.equal(expectedDist)
        });
    }); // end "ownerCappedDistCredit function"

    describe("transferTokensMock function", function () {

        beforeEach(async function () {

            // Initial funding of the cAuctions contract with both ETH and Dai
            await owner.sendTransaction({
                to: cAuctions.address,
                value: ethers.utils.parseEther("10") // Sending 10 ETH
            });

            await dai.connect(owner).transfer(
                cAuctions.address, ethers.utils.parseUnits("10000", 18));
        });

        it("should transfer ETH to the recipient when collateral is NULL_ADDRESS", async function () {
            const initialBalance = await ethers.provider.getBalance(addr1.address);
            const transferAmount = ethers.utils.parseEther("1");

            await cAuctions.transferTokensMock(addr1.address, transferAmount, NULL_ADDRESS);

            const finalBalance = await ethers.provider.getBalance(addr1.address);
            expect(finalBalance.sub(initialBalance)).to.equal(transferAmount);
        });

        it("should transfer Dai to the recipient when collateral is dai.address", async function () {
            const initialBalance = await dai.balanceOf(addr1.address);
            const transferAmount = ethers.utils.parseUnits("1000", 18);

            await cAuctions.transferTokensMock(addr1.address, transferAmount, dai.address);

            const finalBalance = await dai.balanceOf(addr1.address);
            expect(finalBalance.sub(initialBalance)).to.equal(transferAmount);
        });

        it("should revert if transferring more ETH than available balance", async function () {
            const transferAmount = ethers.utils.parseEther("20"); // More than the available ETH balance

            await expect(
                cAuctions.transferTokensMock(addr1.address, transferAmount, NULL_ADDRESS)
            ).to.be.revertedWith("ETransfer");
        });

        it("should revert if transferring more Dai than available balance", async function () {
            const transferAmount = ethers.utils.parseUnits("20000", 18); // More than the available Dai balance

            // reverts before "ETransfer" is sent
            await expect(
                cAuctions.transferTokensMock(addr1.address, transferAmount, dai.address)
            ).to.be.revertedWith("ERC20: transfer amount exceeds balance");
        });
    }); // end "transferTokensMock function"

    describe("claimEarlyLiquidity function", function () {
        let ruAccess = 0;
        let treasuryAddress,
            minerKey,
            auctionIndex,
            highestBid;

        beforeEach(async function () {
            // approve vault to transfer dai
            await dai.approve(vault.address, amountForMiner);
            await dai.connect(addr1).approve(vault.address, amountForMiner);

            // create miner through vault
            tx = await vault.connect(addr1).issueGeniusCredit(
                packedNewGeniusMiner,
                "0x0000000000000000000000000000000000000000000000000000000000000000");

            // get events, minerKey
            const rec = await tx.wait();
            events = rec.events;

            const myEvents = await getEventsByName(miners, rec, "MinerNew");
            const minerNewEvent = myEvents[0];
            minerKey = minerNewEvent.args.minerKey;

            // define argument accounts
// TODO -- understand and give actual values (ruAccess too)
            beneficiary = NULL_ADDRESS;
            acct = NULL_ADDRESS;

            // mint NFT with dev function
            await nftContract.freeMint(addr1.address, nftId, nftValue);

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

        it("calling directly reverts w/ EUnauthorized",
            async function () {
            await expect(cAuctions.connect(addr1)
                .claimEarlyLiquidity(addr1.address, auctionIndex, minerKey))
                .to.be.revertedWith("EUnauthorized");
        });

// TODO -- highestBid coming up very large and making it impossible to bid

        describe("prohibited", function () {
            it("index 0 reverts with EFirstIndexProhibited",
                async function () {
                await expect(controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, 0, minerKey))
                    .to.be.revertedWith("EFirstIndexProhibited");
            });

            // endingOn is set in firstBid
            it("auction with null endingOn reverts with EInvalidAuction",
                async function () {
                await expect(controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, auctionIndex, minerKey))
                    .to.be.revertedWith("EInvalidAuction");
            });

            it("index out of range reverts with ErrorNoAuction",
                async function () {
                await expect(controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, 999, minerKey))
                    .to.be.revertedWith("ErrorNoAuction");
            });

// TODO -- this is reverting because highestBid is too high (incorrect)
            it("if amountClaimed != 0, reverts with EAlreadyClaimed",
                async function () {

//                let auctionStorage = new MinerCollateralAuctionStorage(
//                    ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));
//                const myDai = await dai.balanceOf(addr2.address);
//
//                console.log({myDai});
//                console.log({auctionStorage});
//

                // first bid
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                await controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, auctionIndex, minerKey);

                let auctionStorage = new MinerCollateralAuctionStorage(
                    ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

                await expect(auctionStorage.amountClaimed,
                    "amountClaimed should not be 0").to.not.equal(0);

                await expect(controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, auctionIndex, minerKey))
                    .to.be.revertedWith("EAlreadyClaimed");
            });

            it("calling as non-owner reverts with EUnauthorized",
                async function () {
                // first bid
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                await expect(controller.connect(addrs[0])
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, auctionIndex, minerKey),
                    "arbitrary account should not be able to claim")
                             .to.be.revertedWith("EUnauthorized");
            });

            it("calling twice reverts with EAlreadyClaimed",
                async function () {
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                await controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, auctionIndex, minerKey);

                await expect(controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, auctionIndex, minerKey))
                    .to.be.revertedWith("EAlreadyClaimed");
            });

            it("calling twice reverts with ENFTMISSING???",
                async function () {
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                await expect(controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId + 1, auctionIndex, minerKey))
                    .to.be.revertedWith("ENFTMISSING???");
            });

            it("wrong minerKey reverts with EInvalidAuction",
                async function () {
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                await expect(controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, auctionIndex, minerKey+1))
                    .to.be.revertedWith("EInvalidAuction");
            });

        }); // end "prohibited"

        describe("successful claim", function () {
            let firstBid, dist, outflow, auctionStorage, geniusBalBefore;

            beforeEach(async function () {
                // first bid
                await cAuctions.connect(addr2).firstBid(auctionIndex);

                auctionStorage = new MinerCollateralAuctionStorage(
                    ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

                // override non-local
                firstBid = auctionStorage.highestBid;
                dist = ownerCappedDistCredit(firstBid);
                geniusBalBefore = await genius.balanceOf(addr1.address);

                // claim
                await controller.connect(addr1)
                    .abilityClaimEarlyCollateralAuctionLiquidity(
                    nftId, auctionIndex, minerKey);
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
                let initialSupply,
                    auctionOwnerInitBal,
                    dist,
                    auctionOwnerFinalBal,
                    finalSupply,
                    events,
                    initialTodayStorage,
                    highestBid,
                    txReceipt;
                // phase 3 sends tokens to vault;2 -> royalty receiver
                const PHASE_THREE = false;

                beforeEach(async function () {
                    // transfer the rest of owner's balance for addrs[0]
                    const daiBal = await dai.balanceOf(owner.address);
                    await dai.connect(owner)
                        .transfer(addrs[0].address, daiBal);

                    // set allowance
                    newBidder = addrs[0];
                    await dai.connect(newBidder).approve(cAuctions.address, firstBid.mul(2));
                    await cAuctions.connect(newBidder).bid(auctionIndex, firstBid.mul(110).div(100));

                    auctionStorage = new MinerCollateralAuctionStorage(
                        ... (await cAuctions.connect(addr1).collateralAuction(auctionIndex)));

                    // override non-local
                    highestBid = auctionStorage.highestBid;
                    dist = ownerCappedDistCredit(firstBid);

                    // Calculate the total remaining distribution
                    const redistribution = dist.owner.sub(
                        auctionStorage.amountClaimed);

                    // Set owner's share to zero
                    dist.owner = 0;

                    dist.vault = dist.vault.add(redistribution);

                    // define for clarity
                    const auctionOwnerAddress = addr1.address;

                    // get values before transfer
                    auctionOwnerInitBal = await dai
                        .balanceOf(auctionOwnerAddress);
                    initialSupply = new ERC1618Supply(...
                        (await genius.supply()));
                    initialTodayStorage = new TodayStorage(...
                        (await calendar.today()));
                    vaultOrRewardsInitBal = await dai.balanceOf(
                                             PHASE_THREE ? vault.address : royalty.address);


                    // advance time to after end of auction
                    await advanceBlockchainTime(ethers.provider, 7*24*3600);

// todo -- transfer parameters have changed. treasury removed.
                    // transfer the auction
                    let myTx = await cAuctions.connect(addr1).transfer(auctionIndex, ruAccess, addr1.address, addr2.address, 0);

                    // get events
                    txReceipt = await myTx.wait();
                    events = txReceipt.events;

                    // get values after transfer
                    auctionOwnerFinalBal = await dai.balanceOf(auctionOwnerAddress); // owner of the miner and auction listing
                    finalSupply = new ERC1618Supply(... (await genius.supply()));
                    vaultOrRewardsFinalBal = await dai.balanceOf(
                                             PHASE_THREE ? vault.address : royalty.address);
                });

                it("auctionOwner receives nothing", async function () {
                    await expect(auctionOwnerInitBal, "auctionOwner did not receiver as expected")
                                 .to.be.equal(auctionOwnerFinalBal);
                });

                // this is showing incorrect because of overflow, caused by another issue
                it("vault (or rewards) receives as expected", async function () {
                    const fees = firstBid.sub(firstBid.mul(999).div(1000).add(1));
                    await expect(vaultOrRewardsInitBal.add(dist.vault).add(fees),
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

                    expect(transferEvents.length, "expected two transfer events").to.be.equal(1);
                    const fees = firstBid.sub(firstBid.mul(999).div(1000).add(1));

                    console.log("addresses:");
                    console.log(vault.address);
                    console.log(royalty.address);
                    console.log(addr1.address);
                    console.log(addr2.address);

                    const expectedReturns = [
//                            {
//                              from: cAuctions.address,
//                              to: addr1.address,
//                              value: distValues.owner
//                            },
                            {
                              from: cAuctions.address,
                              to: PHASE_THREE ? vault.address : royalty.address,
                              value: dist.vault.add(fees)
                            }
                        ]

                    for (let i =0; i<1; i++) {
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

// TODO -- review as .minerAccount was removed and structure has changed. trying collateralAuction
//                    const winnerMinerAccountStorage = new MinerAccountStorage(... (await miners.minerAccount(newBidder.address)));
                    const minerOwnershipStorage = new MinerOwnershipStorage(...
                      (await trustManager.minerOwnership(addr2.address)));


                    // Check the event arguments
                    const { collateral, powner, minerKey, newOwner, newMinerKey, winningBid, pownerTokens,
                            extraRevenue } = miningAuctionTransferEvent.args;
                    expect(collateral, "collateral mismatch").to.equal(dai.address);
                    expect(powner, "owner mismatch").to.equal(addr1.address);
                    expect(minerKey, "minerKey mismatch").to.equal(minerKey);
                    expect(newOwner, "highestBidder mismatch").to.equal(newBidder.address);
                    // use winnerMinerAccountStorage.nextMinerKey -1 because key has already been made
                    expect(newMinerKey, "nextMinerKey mismatch").to.equal(minerOwnershipStorage.nextMinerKey - 1);
                    expect(winningBid, "highestBid mismatch").to.equal(secondBid);
                    expect(pownerTokens, "ownerDist mismatch").to.equal(dist.owner);
                    expect(extraRevenue, "revenueDist mismatch").to.equal(dist.vault);
                });

                // TODO -- what is expected revenue for calendar?
                it("calendar revenue does not change", async function () {
                    const finalTodayStorage = new TodayStorage(... (await calendar.today()));
                    await expect(initialTodayStorage.revenue)
                          .to.be.equal(finalTodayStorage.revenue);
                });

            }); // end "after transfer"

        }); // end "successful transfer"

    }); // end "transfer"

}); // // end "Collateral Auctions Contract"
