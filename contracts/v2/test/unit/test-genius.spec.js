// Test via: npx hardhat test contracts/v2/test/unit/test-genius.spec.js
// or npx hardhat test contracts/v2/test/unit/testGift.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedSettleGeniusCredit, PackedNewGeniusMiner, TotalCreditStorage, RefundStorage,
        MinerCreditStorage, CreditAccountingStorage, CreditRateStorage, RefundAccounting,
        TodayStorage, ERC1618Supply, CalendarResults } = require('../../utils/structures.js');
const { expect } = require("chai");
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares, modifyAllContractsFile,
        checkDataFitsClass, genMTree, getEventsByName} = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME, GENIUS_PRECISION, MIN_PUMPABLE_RATE, PHI_PRECISION, PHI,
        GENIUS_AND_VAULT_PRECISION, VAULT_PRECISION, MAX_REDEEM_RATE, PHI_NPOW_1,
        MAX_ISSUE_RATE, PHI_NPOW_6, PREMIUM_PRECISION, NULL_ADDRESS, BASIC_MINER_FLAGS,
        PHI_NPOW_3, SUMMARY_REWARD_1_DAY, SUMMARY_REWARD_10_DAYS, SUMMARY_REWARD_100_DAYS,
        SUMMARY_REWARD_1000_DAYS, EXODUS_DEADLINE_DAY} = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
//const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
//      } = require("./calculatedResults/calendar")
const { setBalance } = require("@nomicfoundation/hardhat-network-helpers");

const claimList = require("../../data/genius-account-claims.json");
const path = require('path');
//const { parse } = require("../../utils");


require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new hre.ethers.Wallet(geniusContractGiftTokenAddress).publicKey;
const GENIUS_OA_PRIVATE_KEY = process.env.GENIUS_OA_PRIVATE_KEY;
const geniusOAWallet = new hre.ethers.Wallet(GENIUS_OA_PRIVATE_KEY, hre.ethers.provider);
const GENIUS_OA = geniusOAWallet.address;

describe("Genius Contract", function () {
    let Gift, Miners, Genius;
//    let gift, miners, genius, calendar, auctions;
    let genius, dai, vault, calendar, miners, myContracts,
        edition;
    let owner, addr1, addr2, addrs;
    let snapshotId, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary;

    before(async function () {
        // get addresses from hre.ethers
        [owner, addr1, addr2, ...addrs] = await hre.ethers.getSigners();

        ////////////////////////////////////////
        // Adjust AllContracts.sol
        ////////////////////////////////////////

        // In order to do mocks, we must adjust AllContracts.sol
        // But in order to know the address, we must already have deployed the contract (when done in this way) -- order matters
        // The easiest way to do this, given the current setup, is to run this once and then hardcode the address in

        // GENIUS_CONTRACT_COLLATERAL_AUCTIONS added because of bug
        const modifications = [
            { contractName: 'GENIUS_CONTRACT_TOKEN', address: "0x322813Fd9A801c5507c9de605d63CEA4f2CE6c44" },
//            { contractName: 'GENIUS_CONTRACT_COLLATERAL_AUCTIONS', address: "0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1" },
        ];
        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)

        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////
        myContracts = await deployAll(false,  false);
        genius = myContracts.v2.geniusContractV2;
        dai = myContracts.v2.daiContract;
        miners = myContracts.v2.minersContractV2;
//        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
//        rewards = myContracts.v2.rewardsContractV2;
        vault = myContracts.v2.vaultContractV2;
        edition = myContracts.v2.editionContractV2;

        // deploy mock genius
        genius = await hre.ethers.getContractFactory('contracts/v2/contracts/mock/MockGenius.sol:MockGenius', {signer: owner});
        genius = await genius.deploy(GENIUS_OA, GENIUS_OA); // Grantor address as parameters for grantor, treasury
        await genius.deployed();
//        console.log(genius.address);

        // issue credit here because mockGenius is defined after regular contracts
        await vault.connect(geniusOAWallet).beginCreditIssuance(dai.address, 1000000000000000);

        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();
        await genius.connect(addr2).mintFree();

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        await dai.transfer(addr2.address, daiBal.div(4));

        const bal = await dai.balanceOf(addr1.address);
        amountForMiner = bal.div(10000);
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            BASIC_MINER_FLAGS,                // flags (uint16) auctions: 32768; cAuctions: 49152
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            NULL_ADDRESS,     // coAccess address
            0                 // unused2 (uint96)
        );

//        await dai.approve(vault.address, amountForMiner);
//        await vault.connect(owner).issueGeniusCredit(packedNewGeniusMiner);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {

// TODO -- we take grantor as parameter but ignore it
        it("grantor assigned IGeniusV1(V1_GENIUS_CONTRACT_TOKEN).oaGrantor()", async function () {
            const v1grantor = await myContracts.v1.geniusContractV1.oaGrantor();
            const grantor = await genius.grantor();
            expect(grantor).to.be.equal(v1grantor);
        });

// TODO -- we take treasury as parameter but ignore it
        it("treasury assigned IGeniusV1(V1_GENIUS_CONTRACT_TOKEN).oaBeneficiary()", async function () {
            const v1treasury = await myContracts.v1.geniusContractV1.oaBeneficiary();
            const treasury = await genius.treasury();
            expect(treasury).to.be.equal(v1treasury);
        });

        it("_v1genius assigned correctly", async function () {
            const expected = myContracts.v1.geniusContractV1.address;
            const myGenius = await genius.v1geniusMock();

            expect(myGenius).to.be.equal(expected);
        });

        it("_v2vault assigned correctly", async function () {
            const expected = vault.address;
            const myVault = await genius.v2vaultMock();

            expect(myVault).to.be.equal(expected);
        });

        it("_v2calendar assigned correctly", async function () {
            const expected = calendar.address;
            const myCalendar = await genius.v2calendarMock();

            expect(myCalendar).to.be.equal(expected);
        });

        it("claimed is of type bool", async function () {
            const claimed = await genius.claimed(addr1.address);
            expect(typeof claimed).to.equal('boolean', "claimed is not a boolean");
        });

    }); // end "Basic Tests"

// "Situational" Tests -- do later

// TODO -- Situational Test
    describe("forceShutdownNoPremium Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "forceShutdownNoPremium Function"

// TODO -- Situational Test
    describe("distributeFsReward Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "distributeFsReward Function"

// TODO -- Situational Test
    describe("permittedTransfer Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "permittedTransfer Function"


// TODO -- Situational Test
    describe("exodus Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "exodus Function"

// TODO -- Situational Test
    describe("mint Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "mint Function"

// TODO -- Situational Test
    describe("burn Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "burn Function"


// TODO -- Situational Test
    describe("exile Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "exile Function"

// TODO -- Situational Test
    describe("miningToExiled Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "miningToExiled Function"


// TODO -- Situational Test
    describe("vaultRelease Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "vaultRelease Function"


// TODO -- Situational Test
    describe("batch Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "batch Function"


// TODO -- Situational Test
    describe("admit Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "admit Function"


// TODO -- Situational Test
    describe("mintShareToken Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "mintShareToken Function"


// TODO -- Situational Test
    describe("transferToTreasury Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "transferToTreasury Function"

// TODO -- Situational Test
    describe("updateSupplyBySummary Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "updateSupplyBySummary Function"


// TODO -- Situational Test
    describe("admitBySummary Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "admitBySummary Function"


// TODO -- Situational Test
    describe("releaseSharesAccounting Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "releaseSharesAccounting Function"


// TODO -- Situational Test
    describe("eePayout Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "eePayout Function"

// TODO -- Situational Test
    describe("eraPayout Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "eraPayout Function"

// TODO -- Situational Test
    describe("nePayout Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "nePayout Function"

// TODO -- Situational Test
    describe("lePayout Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "lePayout Function"

// TODO -- Situational Test
    describe("neCreditPayout Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "neCreditPayout Function"

// TODO -- Situational Test
    describe("leCreditPayout Function", function () {
        it("test1", async function () {
            this.skip();
            expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "leCreditPayout Function"


    // Unit Tests
    describe("changeTreasury Function", function () {

        it("should revert if not grantor with correct error", async function () {
            await expect(
                genius.connect(addr1).changeTreasury(addr2.address)
            ).to.be.revertedWith("EUnauthorized");
        });

        it("should revert if treasury is address(0) with correct error", async function () {
            await expect(
                genius.connect(owner).changeTreasury(NULL_ADDRESS)
            ).to.be.revertedWith("ENullAddress");
        });

        it("should set treasury correctly", async function () {
            await genius.connect(owner).changeTreasury(addr1.address);
            const newTreasury = await genius.treasury();
            expect(newTreasury).to.equal(addr1.address);
        });

        it("should emit NewTreasury event correctly", async function () {
            await expect(
                genius.connect(owner).changeTreasury(addr1.address)
            ).to.emit(genius, 'NewTreasury').withArgs(addr1.address);
        });

    }); // end "changeTreasury Function"

    describe("changeGrantor Function", function () {

        it("should revert if not grantor with correct error", async function () {
            await expect(
                genius.connect(addr1).changeGrantor(addr2.address)
            ).to.be.revertedWith("EUnauthorized");
        });

        it("should revert if new grantor is address(0) with correct error", async function () {
            await expect(
                genius.connect(owner).changeGrantor(NULL_ADDRESS)
            ).to.be.revertedWith("ENullAddress");
        });

        it("should set grantor correctly", async function () {
            await genius.connect(owner).changeGrantor(addr1.address);
            const newGrantor = await genius.grantor();
            expect(newGrantor).to.equal(addr1.address);
        });

        it("should emit NewGrantor event correctly", async function () {
            await expect(
                genius.connect(owner).changeGrantor(addr1.address)
            ).to.emit(genius, 'NewGrantor').withArgs(addr1.address);
        });

    }); // end "changeGrantor Function"

    describe("price Function", function () {

// TODO -- this is what the contract does, but I believe it is wrong and should GENIUS_PRECISION
        it("should return 1 for GENIUS_CONTRACT_TOKEN", async function () {
            const price = await genius.price(genius.address);
            expect(price).to.equal(1);
        });

        it("should return the price from vault.price(token) for genius", async function () {
            const vaultPrice = await vault.price(genius.address);
            const price = await genius.price(genius.address);
            expect(price).to.equal(vaultPrice);
        });

        it("should return the price from vault.price(token) for dai.address", async function () {
            const vaultPrice = await vault.price(dai.address);
            const price = await genius.price(dai.address);
            expect(price).to.equal(vaultPrice);
        });

        it("should return the price from vault.price(token) for NULL_ADDRESS (ETH)", async function () {
            const vaultPrice = await vault.price(NULL_ADDRESS);
            const price = await genius.price(NULL_ADDRESS);
            expect(price).to.equal(vaultPrice);
        });

// TODO -- review and decide upon wanted behavior
        it("should revert when getting price for addr1.address (a wallet)", async function () {
            await expect(genius.price(addr1.address)).to.be.reverted;
        });

    }); // end "price Function"

    describe("marketcap Function", function () {
        let tokens = new Array(3);

        before(async function () {
            tokens = [NULL_ADDRESS, genius.address, dai.address];
        });

        for (let i = 0; i < tokens.length; i++) {
            it(`should return correct marketcap for tokens[${i}]`, async function () {
                const token = tokens[i];
                const tokenPrice = await genius.price(token);
                const tokenTotalSupply = await genius.totalSupply();
                const expectedMarketCap = tokenPrice.mul(tokenTotalSupply);
                const marketCap = await genius.marketcap(token);
                expect(marketCap).to.equal(expectedMarketCap);
            });
        }

        it("should not overflow", async function () {
            for (let i = 0; i < tokens.length; i++) {
                const token = tokens[i];
                const tokenPrice = await genius.price(token);
                const tokenTotalSupply = await genius.totalSupply();
                const marketCap = await genius.marketcap(token);

                // Check for overflow by ensuring the marketCap is not less than the multipliers individually
                expect(marketCap.gte(tokenPrice), " marketcap >= tokenPrice").to.be.true;
                expect(marketCap.gte(tokenTotalSupply), "marketcap >= tokenTotalSupply").to.be.true;
            }
        });
    }); // end "marketcap Function"

    describe("fdmc Function", function () {
        let tokens = new Array(3);

        before(async function () {
            tokens = [NULL_ADDRESS, genius.address, dai.address];
        });

        for (let i = 0; i < tokens.length; i++) {
            it(`should return correct fdmc for tokens[${i}]`, async function () {
                const token = tokens[i];
                const tokenPrice = await genius.price(token);
                const tokenMaxSupply = await genius.maxSupply();
                const expectedFdmc = tokenPrice.mul(tokenMaxSupply);
                const fdmc = await genius.fdmc(token);
                expect(fdmc, `fdmc mismatch for token ${i}`).to.equal(expectedFdmc);
            });
        }

        it("should not overflow", async function () {
            for (let i = 0; i < tokens.length; i++) {
                const token = tokens[i];
                const tokenPrice = await genius.price(token);
                const tokenMaxSupply = await genius.maxSupply();
                const fdmc = await genius.fdmc(token);

                // Check for overflow by ensuring the fdmc is not less than the multipliers individually
                expect(fdmc.gte(tokenPrice), `fdmc < price for token ${i}`).to.be.true;
                expect(fdmc.gte(tokenMaxSupply), `fdmc < maxSupply for token ${i}`).to.be.true;
            }
        });
    }); // end "fdmc Function"

    describe("tvl Function", function () {
        let tokens = new Array(3);

        beforeEach(async function () {
            tokens = [NULL_ADDRESS, genius.address, dai.address];

            // send tokens to mining address
            const myBal = await genius.balanceOf(owner.address);
            await genius.connect(owner).transfer(miners.address, myBal);
        });

        for (let i = 0; i < tokens.length; i++) {
            it(`should return correct tvl for tokens[${i}]`, async function () {
                const token = tokens[i];
                const tokenPrice = await genius.price(token);
                const tokenMiningSupply = (await genius.supply()).mining;
                const expectedTvl = tokenPrice.mul(tokenMiningSupply);
                const tvl = await genius.tvl(token);
                expect(tvl, `tvl mismatch for token ${i}`).to.equal(expectedTvl);
            });
        }

        it("should not overflow", async function () {
            for (let i = 0; i < tokens.length; i++) {
                const token = tokens[i];
                const tokenPrice = await genius.price(token);
                const supply = (await genius.supply());
                const tokenMiningSupply = (await genius.supply()).mining;
                const tvl = await genius.tvl(token);

                // Check for overflow by ensuring the tvl is not less than the multipliers individually
                expect(tvl.gte(tokenPrice), `tvl < price for token ${i}`).to.be.true;
                expect(tvl.gte(tokenMiningSupply), `tvl < miningSupply for token ${i}`).to.be.true;
            }
        });
    }); // end "tvl Function"

    describe("virtualSupply Function", function () {
        it("should return correct virtual supply", async function () {
            const expectedVirtualSupply = (await vault.totalCredit()).issued;
            const virtualSupply = await genius.virtualSupply();
            expect(virtualSupply, "virtualSupply mismatch").to.equal(expectedVirtualSupply);
        });
    }); // end "virtualSupply Function"

    describe("phase3 Function", function () {
        it("should return correct phase3 status", async function () {
            const s = await genius.supply();
            const outstandingCredit = await vault.outstandingCredit();
            const expectedPhase3 = s.normal.lt(outstandingCredit);

            const phase3Status = await genius.phase3();
            expect(phase3Status, "phase3 status mismatch").to.equal(expectedPhase3);
        });
    }); // end "phase3 Function"

    describe("claimGenius Function", function () {
        const [root, tree] = genMTree(claimList);

        const participant = "0x6fbfd0fdddbbbdd15daf5ba06ea5b55e02affe39";
        const amount = hre.ethers.BigNumber.from("39255122643918500");
        // Generate the leaf
        const leafHex = ethers.utils.solidityKeccak256(["address", "uint256"], [participant, amount.toString()]);
        const leafBuffer = Buffer.from(leafHex.substr(2), 'hex');
        // just for naming convention
        const leaf = leafBuffer;

        const proof = tree.getHexProof(leaf);
        const mintNft = true;

        it("Calling before EXODUS_DEADLINE_DAY reverts with EWaitUntilDeadline", async function () {
            const cgd = await genius.getCurrentGeniusDayMock();

            await expect(
                cgd < EXODUS_DEADLINE_DAY, "cgd should be < edd").to.be.true;

            await expect(
                genius.claimGenius(addr1.address, 0, [], false))
                .to.be.revertedWith("EWaitUntilDeadline");
        });

        describe("after EXODUS_DEADLINE_DAY", function () {
            beforeEach(async function () {
                await advanceBlockchainTime(ethers.provider, EXODUS_DEADLINE_DAY*24*3600);
            });

            it("claim[participant]==false reverts with NoClaimExists", async function () {
                // override higher scope
                const participant = addr1.address;
                const amount = 0;
                const proof = [];
                const mintNft = true;

                await expect(
                    genius.claimGenius(
                    participant, amount, proof, mintNft))
                    .to.be.revertedWith("NoClaimExists");

                await expect(
                    genius.claimGenius(
                    NULL_ADDRESS, amount, proof, mintNft))
                    .to.be.revertedWith("NoClaimExists");

            });

            it("not claimed, initially", async function () {
                const isClaimed = await genius.claimed(participant);
                expect(isClaimed).to.be.false;
            });

// TODO -- WARNING -- The logic in the solidity code looks wrong and should be reviewed
/// it seems like the potential for infinite claims due to
            describe("reverts w/ NoClaimExists if already claimed", function () {
                it("claimed first on v1, reverts with NoClaimExists", async function () {
                    await myContracts.v1.geniusContractV1.claimGenius(
                        participant, amount, proof, mintNft);

                    await expect(
                        genius.claimGenius(
                        participant, amount, proof, mintNft))
                        .to.be.revertedWith("NoClaimExists");
                });

                it("claimed first on v2, reverts with NoClaimExists", async function () {
                    await genius.claimGenius(
                        participant, amount, proof, mintNft);

                    await expect(
                        genius.claimGenius(
                        participant, amount, proof, mintNft))
                        .to.be.revertedWith("NoClaimExists");
                });

                it("claimed first on v1, reverts with NoClaimExists", async function () {
                    await myContracts.v1.geniusContractV1.claimGenius(
                        participant, amount, proof, mintNft);

                    await expect(
                        genius.claimGenius(
                        participant, amount, proof, mintNft))
                        .to.be.revertedWith("NoClaimExists");
                });

    // TODO -- this should not even be a test, but things seemed strange
                it("claimed first on v1, and v2, reverts with NoClaimExists", async function () {
                    await myContracts.v1.geniusContractV1.claimGenius(
                        participant, amount, proof, mintNft);

                    try{
                        await genius.claimGenius(
                            participant, amount, proof, mintNft);
                    }
                    catch{}

                    await expect(
                        genius.claimGenius(
                        participant, amount, proof, mintNft))
                        .to.be.revertedWith("NoClaimExists");
                });

                it("MULTICLAIM claimed first on v2, reverts with NoClaimExists", async function () {
                    await genius.claimGenius(
                        participant, amount, proof, mintNft);

                    await genius.claimGenius(
                        participant, amount, proof, mintNft);

                    await genius.claimGenius(
                        participant, amount, proof, mintNft);

                    await genius.claimGenius(
                        participant, amount, proof, mintNft);

                    await genius.claimGenius(
                        participant, amount, proof, mintNft);

                    await expect(
                        genius.claimGenius(
                        participant, amount, proof, mintNft))
                        .to.be.revertedWith("NoClaimExists");
                });

            }); // end "reverts w/ NoClaimExists if already claimed"

    // TODO -- unable to test unless we override merkle root
            describe("sender is 'participant'", function () {
                it("participant receives total geni", async function () {
                    this.skip();
                    expect(0, "not implemented").to.be.equal(1);
                });

                it("ClaimGenius emitted with full genius value", async function () {
                    this.skip();
                    expect(0, "not implemented").to.be.equal(1);
                });

                it("claimed gets set to true", async function () {
                    this.skip();
                    expect(0, "not implemented").to.be.equal(1);
                });

                it("nft minted", async function () {
                    this.skip();
                    expect(0, "not implemented").to.be.equal(1);
                });

            }); // end "sender is participant"

            describe("sender is not 'participant'", function () {
                let sender;
                let senderBalanceInit;
                let participantBalanceInit;
                let txReceipt;

                beforeEach(async function () {
                    sender = addr1;
                    senderBalanceInit = await genius.balanceOf(sender.address);
                    participantBalanceInit = await genius.balanceOf(participant);
                    txReceipt = await genius.connect(addr1).claimGenius(participant, amount, proof, mintNft);
                });

                it("sender receives 100 geni", async function () {
                    const senderBalance = await genius.balanceOf(addr1.address);
                    expect(senderBalance.sub(senderBalanceInit))
                         .to.equal(GENIUS_PRECISION.mul(100));
                });

                it("participant receives (amount - 100) geni", async function () {
                    const participantBalance = await genius.balanceOf(participant);
                    expect(participantBalance.sub(participantBalanceInit))
                         .to.equal((amount.sub(GENIUS_PRECISION.mul(100))));
                });

                it("can not claimGenius w/ same participant and get more tokens", async function () {
                    await genius.connect(addr1).claimGenius(participant, amount, proof, mintNft);
                    const senderBalance = await genius.balanceOf(addr1.address);
                    const participantBalance = await genius.balanceOf(participant);

                    expect(senderBalance.sub(senderBalanceInit))
                         .to.equal(GENIUS_PRECISION.mul(100));
                    expect(participantBalance.sub(participantBalanceInit))
                         .to.equal((amount.sub(GENIUS_PRECISION.mul(100))));
                });


// TODO -- note that participant (and likely all address in our merkle tree) are not equal due to checksum mismatch
                it("ClaimGenius emitted with full genius amount value and participant address", async function () {
                    console.log({participant});
                    await expect(txReceipt)
                        .to.emit(genius, 'ClaimGenius')
                        .withArgs(participant, amount);
                });


                it("claimed gets set to true", async function () {
                    const isClaimed = await genius.claimed(participant);
                    expect(isClaimed).to.be.true;
                });

                it("nft minted", async function () {
                    await expect(genius.connect(addr1).claimGenius(participant, amount, proof, mintNft))
                        .to.emit(edition, 'GenftNewClaim');
                });

                it("nft minted to sender", async function () {
                    const event = getEventsByName(genius, txReceipt, "GenftNewClaim");

                    // Check that the event was emitted
                    expect(event.length, "event not emitted").to.be.greaterThan(0);

                    // Check that the sender address matches
                    const emittedEvent = event[0];
                    expect(emittedEvent.args.account, "sender mismatch")
                        .to.equal(sender.address);
                });



                it("should not underflow", async function () {
                    // shadows non-local
                    // This is the leaf with the smallest amount of Genius
                    // We could create our own, but we are not permitted to update the merkle root
                    const participantX = "0xc6f6d39abba940bb1d86cb3d448aa470670c0975";
                    const amountX = hre.ethers.BigNumber.from("245739991493");
                    // Generate the leaf
                    const leafHex = ethers.utils.solidityKeccak256(["address", "uint256"], [participantX, amountX.toString()]);
                    const leafBuffer = Buffer.from(leafHex.substr(2), 'hex');
                    // just for naming convention
                    const leaf = leafBuffer;
                    const proofX = tree.getHexProof(leaf);

                    await genius.connect(addr1).claimGenius(participantX, amountX, proofX, true)

                    const participantBalance = await genius.balanceOf(participant);

                    expect(participantBalance.sub(participantBalanceInit))
                         .to.equal((amount.sub(GENIUS_PRECISION.mul(100))));
                });

            }); // end "sender is not participant"

        }); // end "after EXODUS_DEADLINE_DAY"

    }); // end "claimGenius Function"

    describe("proofOfBenevolence Function", function () {
        const callbackContract = NULL_ADDRESS;
        const mintNft = true;

        let tokenAmount, toAdv, burnedIndefinitely, toOa;

        beforeEach(async function () {
            tokenAmount = await genius.balanceOf(addr1.address)
// TODO -- review these calculations are correct, as I simply matched to solidity code
            toAdv = tokenAmount.mul(PHI_PRECISION).div(PHI);
            burnedIndefinitely = tokenAmount.mul(PHI_NPOW_3).div(PHI_PRECISION);
            toOa = tokenAmount.sub(toAdv).sub(burnedIndefinitely);
        });

        it("tokenAmount != 0", async function () {
            expect(tokenAmount).to.not.be.equal(0);
        });

        it("should revert with ERC1618InsufficientBalance if sacrificing more than balance", async function () {
            await expect(
                genius.proofOfBenevolence(
                tokenAmount.mul(2), callbackContract, mintNft)
            ).to.be.revertedWith("ERC1618InsufficientBalance");
        });

        describe("results in", function () {
            let revBefore, supplyBefore, treasuryBalBefore, treasury, txReceipt;

            beforeEach(async function () {
                todayBefore = new TodayStorage(... await calendar.today());
                supplyBefore = new ERC1618Supply(... await genius.supply());
                treasury = await genius.treasury();
                treasuryBalBefore = await genius.balanceOf(treasury);

                txReceipt = await genius.connect(addr1).proofOfBenevolence(
                    tokenAmount, callbackContract, mintNft);
            });

// TODO -- option to test for more details on all nfts minted (ie,
 // none of the nft minting has been finely tested for values)
            it("nft minted to sender", async function () {
                event = getEventsByName(edition, txReceipt, "GenftNewClaim");

                it("test1", async function () {
                    expect(0, "not implemented").to.be.equal(1);
                });

            });

            it("revenue increases by toAdv in calendar", async function () {
                todayAfter = new TodayStorage(... await calendar.today());
                expect(todayBefore.revenue.add(toAdv)).to.be.equal(todayAfter.revenue);
            });

            it("msg.sender balance reduced by tokenAmount (all)", async function () {
                const bal = await genius.balanceOf(addr1.address);
                expect(bal).to.be.equal(0);
            });

            it("toAdv + burnedIndefinitely sent to exile from msg.sender", async function () {
                supplyAfter = new ERC1618Supply(... await genius.supply());
                expect(supplyAfter.exiled).to.be.equal(
                    supplyBefore.exiled.add(toAdv).add(burnedIndefinitely));
            });

            it("treasury receives toOa", async function () {
                const treasuryBalAfter = await genius.balanceOf(treasury);
                expect(treasuryBalAfter).to.be.equal(treasuryBalBefore.add(toOa));
            });

            it("ProofOfBenevolence emitted w/ correct values", async function () {
                await expect(txReceipt)
                    .to.emit(genius, 'ProofOfBenevolence')
                    .withArgs(addr1.address, tokenAmount);
            });

// TODO -- adjust after callback funcitonality has been implemented in smart contract
            it("callback function works as intended", async function () {
                this.skip();
                expect(0, "not implemented").to.be.equal(1);
            });
        }); // end "results in"
    }); // end "proofOfBenevolence Function"

    describe("canClaim Function", function () {
        const [root, tree] = genMTree(claimList);

        const participant = "0x6fbfd0fdddbbbdd15daf5ba06ea5b55e02affe39";
        const amount = hre.ethers.BigNumber.from("39255122643918500");
        // Generate the leaf
        const leafHex = ethers.utils.solidityKeccak256(["address", "uint256"], [participant, amount.toString()]);
        const leafBuffer = Buffer.from(leafHex.substr(2), 'hex');
        // just for naming convention
        const leaf = leafBuffer;

        const proof = tree.getHexProof(leaf);

        it("base case returns true", async function () {
            const result = await genius.canClaim(participant, amount, proof);
            expect(result).to.be.true;
        });

        it("After claiming, base case returns false ", async function () {
            await genius.claimGenius(
                participant, amount, proof, true)
            const result = await genius.canClaim(NULL_ADDRESS, amount, proof);
            expect(result).to.be.false;
        });

        it("nullAddress + base case returns false ", async function () {
            const result = await genius.canClaim(NULL_ADDRESS, amount, proof);
            expect(result).to.be.false;
        });

        it("addr1 + base case returns false ", async function () {
            const result = await genius.canClaim(addr1.address, amount, proof);
            expect(result).to.be.false;
        });

        it("0 amount + base case returns false ", async function () {
            const result = await genius.canClaim(participant, 0, proof);
            expect(result).to.be.false;
        });

        it("2x amount + base case returns false ", async function () {
            const result = await genius.canClaim(participant, amount.mul(2), proof);
            expect(result).to.be.false;
        });

        it("[] proof + base case returns false ", async function () {
            const result = await genius.canClaim(participant, amount.mul(2), []);
            expect(result).to.be.false;
        });

        it("wrong proof + base case returns false ", async function () {
            // shadows non-local
            const participantX = "0x95c4081fe47ad81052982c020d4fcc3e00d6e657";
            const amountX = hre.ethers.BigNumber.from("48435515473803900000");
            // Generate the leaf
            const leafHex = ethers.utils.solidityKeccak256(["address", "uint256"], [participantX, amountX.toString()]);
            const leafBuffer = Buffer.from(leafHex.substr(2), 'hex');
            // just for naming convention
            const leaf = leafBuffer;
            const proofX = tree.getHexProof(leaf);

            // use correct participant and amount but wrong proof (wrong for this participant)
            const result = await genius.canClaim(participant, amount, proofX);
            expect(result).to.be.false;
        });

    }); // end "canClaim Function"

// TODO -- solidity Nat Spec (comments) on what the function does is wrong. Update.
    describe("addRevenue Function", function () {
        let balInit, supplyBefore, amount, todayBefore;

        beforeEach(async function () {
            balInit = await genius.balanceOf(addr1.address);
            supplyBefore = new ERC1618Supply(... await genius.supply());
            todayBefore = new TodayStorage(... await calendar.today());

            amount = balInit;
        });

        it("exile more than balance results in ERC1618InsufficientBalance", async function () {
            await expect(
                genius.connect(addr1).addRevenue(
                balInit.mul(2))
            ).to.be.revertedWith("ERC1618InsufficientBalance");
        });

        it("amount sent to exile", async function () {
            await genius.connect(addr1).addRevenue(amount);
            supplyAfter = new ERC1618Supply(... await genius.supply());

            expect(supplyBefore.exiled.add(amount))
                 .to.be.equal(supplyAfter.exiled);
        });

        it("sender balance reduced by amount", async function () {
            await genius.connect(addr1).addRevenue(amount);
            const balFinal = await genius.balanceOf(addr1.address);

            expect(balFinal).to.be.equal(balInit.sub(amount));
        });

        it("calendar revenue increased by amount", async function () {
            await genius.connect(addr1).addRevenue(amount);
            const todayAfter = new TodayStorage(... await calendar.today());

            expect(todayAfter.revenue.sub(todayBefore.revenue)).to.be.equal(amount);
        });

    }); // end "addRevenue Function"


// TODO -- Write nat spec on these 2 solidity functions (external,internal)
    describe("_updateSupplyBySummary Function", function () {
        let beneficiary, period, calendarResults, supplyBefore;

        beforeEach(async function () {
            beneficiary = addr1.address;
            period = 1;
            calendarResults = new CalendarResults(100000, 25, 10, 0);
            supplyBefore = new ERC1618Supply(... await genius.supply());

        });

        it("period not 1 reverts with DevInvalidPeriod", async function () {
            const periods = [1, 10, 100, 1000];
            for (const period of periods) {
                if (period !== 1) {
                    await expect(
                        genius.updateSupplyBySummaryMock(beneficiary, period, calendarResults)
                    ).to.be.revertedWith("DevInvalidPeriod");
                }
            }
        });

        it("exiledSupply += calendarResults.minted - numPeriods*SUMMARY_REWARD_1_DAY", async function () {
            await genius.updateSupplyBySummaryMock(beneficiary, period, calendarResults)
            const supplyAfter = new ERC1618Supply(... await genius.supply());

            const expectedExiled = supplyBefore.exiled.add(calendarResults.minted)
                .sub(calendarResults.numPeriods*SUMMARY_REWARD_1_DAY);

            expect(supplyAfter.exiled).to.be.equal(
                expectedExiled);
        });

        it("beneficiary receives numPeriods * SUMMARY_REWARD_1_DAY", async function () {
            const myBalBefore = await genius.balanceOf(beneficiary);
            await genius.updateSupplyBySummaryMock(beneficiary, period, calendarResults)
            const myBalAfter = await genius.balanceOf(beneficiary);
            const expectedBal = myBalBefore.add(calendarResults.numPeriods *
                  SUMMARY_REWARD_1_DAY);

            expect(myBalAfter).to.be.equal(expectedBal);
        });

    }); // end "_updateSupplyBySummary Function"

    describe("_admitBySummary Function", function () {
        let beneficiary, supplyBefore, balBefore;

        beforeEach(async function () {
            beneficiary = addr1.address;
            supplyBefore = new ERC1618Supply(... await genius.supply());
            balBefore = await genius.balanceOf(beneficiary);
        });

        it("period = 1 reverts with DevInvalidPeriod", async function () {
            await expect(
                genius.connect(owner).admitBySummaryMock(beneficiary, 1, 10)
            ).to.be.revertedWith("DevInvalidPeriod(1)");
        });

        const periods = [10, 100, 1000];
        const rewards = [SUMMARY_REWARD_10_DAYS, SUMMARY_REWARD_100_DAYS, SUMMARY_REWARD_1000_DAYS];

        periods.forEach((period, index) => {
            it(`period = ${period} updates beneficiary balance correctly`, async function () {
                const numPeriods = 5; // example number of periods
                const expectedRewards = rewards[index] * numPeriods;

                await genius.connect(owner).admitBySummaryMock(beneficiary, period, numPeriods);

                const balAfter = await genius.balanceOf(beneficiary);
                expect(balAfter.sub(balBefore).toString(), "incorrect mining rewards")
                    .to.equal(expectedRewards.toString());
            });

            it(`period = ${period} updates exiled supply correctly`, async function () {
                const numPeriods = 5; // example number of periods
                const expectedRewards = rewards[index] * numPeriods;

                await genius.connect(owner).admitBySummaryMock(beneficiary, period, numPeriods);

                const supplyAfter = new ERC1618Supply(... await genius.supply());
                expect(supplyBefore.exiled.sub(supplyAfter.exiled).toString(), "exiled supply not reduced correctly")
                    .to.equal(expectedRewards.toString());
            });
        });
    }); // end "_admitBySummary Function"

}); // // end "Genius Contract"


/************************************************************************************
 *                                  GATED FUNCTIONS                                 *
 ************************************************************************************/

// 1.   forceShutdownNoPremium
// 2.   distributeFsReward
// 3.   permittedTransfer
// 4.   exodus
// 5.   mint
// 6.   burn
// 7.   exile
// 8.   miningToExiled
// 9.   vaultRelease
// 10.  batch
// 11.  admit
// 12.  mintShareToken
// 13.  transferToTreasury
// 14.  updateSupplyBySummary
// 15.  admitBySummary
// 16.  releaseSharesAccounting
// 17.  eePayout
// 18.  eraPayout
// 19.  nePayout
// 20.  lePayout
// 21.  neCreditPayout
// 22.  leCreditPayout

/************************************************************************************
 *                                GRANTOR FUNCTIONS                                 *
 ************************************************************************************/

// 1.   changeTreasury
// 2.   changeGrantor

/************************************************************************************
 *                                UNGATED FUNCTIONS                                 *
 ************************************************************************************/

// 1.   mintFree
// 2.   claimGenius
// 3.   proofOfBenevolence
// 4.   price
// 5.   marketcap
// 6.   fdmc
// 7.   tvl
// 8.   virtualSupply
// 9.   phase3
// 10.  canClaim
// 11.  addRevenue

/************************************************************************************
 *                               INTERNAL FUNCTIONS                                 *
 ************************************************************************************/

// 1.   _updateSupplyBySummary
// 2.   _admitBySummary
// 3.   _proofOfBenevolence
