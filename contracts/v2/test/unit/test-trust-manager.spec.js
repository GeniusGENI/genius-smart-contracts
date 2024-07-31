// Test via: npx hardhat test contracts/v2/test/unit/test-trust-manager.spec.js
// or npx hardhat test contracts/v2/test/unit/test-trust-manager.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { ShareSummary, PackedCalendarEndMining, MinerEnd, TodayStorage, PackedCalendarSummarize,
        PerformanceStorage, PackedTotalPps, PackedNewGeniusMiner, CalendarResults, AdvShareStorage, BasicShareStorage,
        MinerStorage, RewardSummary, MinerOwnershipStorage, TrustStorage, MinerOwnerKey, MinerFlags
      }
       = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares,
      CalendarDaySummarizer, getCurrentBlockTimestamp, currentGeniusDayGivenTempo,
      analyzeAndPrintEvents, getEventsByName, checkDataFitsClass, modifyAllContractsFile,
      MinerShareData
      } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME, NULL_ADDRESS } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
      } = require("./calculatedResults/calendar")

const path = require('path');

//const { parse } = require("../../utils");

// TODO -- lingering questions/concerns
/// 1. because of the interconnectedness of the contracts, it is hard to know what is happening where
/// and what is supposed to be happening. It will be good to thoroughly review expectations.
//
/// 2. In endMining, I'm not sure if the days are fully calculated before they are summed.
/// TODO -- make a test for this ^^^, comparing both scenarios
//  3. It would be good to fully review the expectations of the functions and make sure they are aligned with the tests

// TODO -- miningCalculations has been removed from the contract, and it was used a lot. Review how to replace it.

require('dotenv').config();

var geniusContractGiftTokenAddress = process.env.GENIUS_CONTRACT_GIFT_TOKEN;
var geniusContractMinersAddress = process.env.GENIUS_CONTRACT_MINERS;
var geniusContractGeniusTokenAddress = process.env.GENIUS_CONTRACT_TOKEN;

const publicKey = new ethers.Wallet(geniusContractGiftTokenAddress).publicKey;

DEVELOPMENT_MODE = true

describe("Trust Manager Contract", function () {
    let myContracts;
    let Gift, Miners, Genius;
    let gift, miners, genius, calendar, auctions, controller, tManager;
    let owner, addr1, addr2, addrs;
    let snapshotId, snapshotIdBeforeStage, amountForMiner, packedNewGeniusMiner;
    let shareRate, rewardShares, shareSummary, packedMintNft, daiForMiner;

    const collAuctionFlags = 49152;
// TODO -- I am assuming this is a basic miner flag
    const geniusAuctionFlags = 32768;

    before(async function () {
        // get addresses from ethers
        [owner, addr1, addr2, ...addrs] = await ethers.getSigners();


        const modifications = [
            { contractName: 'GENIUS_CONTRACT_MINERS', address: "0x09635F643e140090A9A8Dcd712eD6285858ceBef" },
            { contractName: 'GENIUS_CONTRACT_TRUST', address: "0x4A679253410272dd5232B3Ff7cF5dbB88f295319" },
            { contractName: 'GENIUS_CONTRACT_NFT_CONTROLLER', address: "0x7a2088a1bFc9d81c55368AE168C2C02570cB814F" },
        ];
        const pathToAllContracts = path.resolve(__dirname, '../../contracts/AllContracts.sol');
        modifyAllContractsFile(pathToAllContracts, modifications)


        ////////////////////////////////////////
        // Deploying/Attaching the contracts
        ////////////////////////////////////////

        myContracts = await deployAll(false);
        genius = myContracts.v2.geniusContractV2;
        miners = myContracts.v2.minersContractV2;
        auctions = myContracts.v2.auctionsContractV2;
        calendar = myContracts.v2.calendarContractV2;
        rewards = myContracts.v2.rewardsContractV2;
        controller = myContracts.v2.gecontrollerV2;
        vault = myContracts.v2.vaultContractV2;
        dai = myContracts.v2.daiContract;
//        tManager = myContracts.v2.trustManagerContractV2;

        // deploy mock auction
        tManager = await hre.ethers.getContractFactory(
            'contracts/v2/contracts/mock/MockTrustManager.sol:MockTrustManager',
             {signer: owner});
        tManager = await tManager.deploy(); // Grantor address as parameters for grantor, treasury
        await tManager.deployed();

        controller = await hre.ethers.getContractFactory(
            'contracts/v2/contracts/mock/MockNftController.sol:MockNftController',
             {signer: owner});
        controller = await controller.deploy(); // Grantor address as parameters for grantor, treasury
        await controller.deployed();

        miners = await hre.ethers.getContractFactory(
            'contracts/v2/contracts/mock/MockMiners.sol:MockMiners',
             {signer: owner});
        miners = await miners.deploy(); // Grantor address as parameters for grantor, treasury
        await miners.deployed();

//        console.log(miners.address)


        // mint free genius
        await genius.connect(owner).mintFree();
        await genius.connect(addr1).mintFree();

        snapshotIdBeforeStage = await hre.ethers.provider.send('evm_snapshot', []);

        const daiBal = await dai.balanceOf(owner.address);
        await dai.transfer(addr1.address, daiBal.div(4));
        daiForMiner = daiBal.div(100);

        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);

        let bal = await genius.balanceOf(addr1.address);
        amountForMiner = bal.div(10000);
        packedNewGeniusMiner = new PackedNewGeniusMiner(
            genius.address, // token address
            amountForMiner,            // amount (uint96)
            addr1.address,  // beneficiary address
            geniusAuctionFlags,   // flags (uint16)
            4444,              // promiseDays (uint16)
            0,                // unused1 (uint64)
            NULL_ADDRESS,     // coAccess address
            0                 // unused2 (uint96)
        );

//        shareRate = await miners.shareRate();
//        rewardShares = calculateRewardShares(packedNewGeniusMiner.amount, packedNewGeniusMiner.promiseDays, shareRate);
//        shareSummary = await miners.shareSummary();

    }); // end before

    afterEach(async () => {
        // Revert to the snapshot
        await hre.ethers.provider.send('evm_revert', [snapshotId]);
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    describe("Basic Tests", function () {
//        it("g_share mapping exists and is of correct type", async function () {
//            const g_share = await miners.g_share();
//            checkDataFitsClass(g_share, AdvShareStorage);
//        });
//        it("minerCoAccess mapping exists and is of correct type", async function () {
//            const minerCoAccess = await miners.minerCoAccess("0x0000000000000000000000000000000000000000", 0);
//            expect(minerCoAccess).to.be.a('string'); // Assuming address is returned as a string
//        });
//

        it("minerOwnership (MinerOwnershipStorage) matches local structure", async function () {
            const minerOwnership = await tManager.minerOwnership(
                addr1.address);
            checkDataFitsClass(minerOwnership, MinerOwnershipStorage);
        });

        it("minerTrust (TrustStorage) matches local structure", async function () {
            const minerTrust = await tManager.minerTrust(addr1.address, 0);
            checkDataFitsClass(minerTrust, TrustStorage);
        });

        it("minerBeneficiary is a valid address", async function () {
            const minerBeneficiary = await tManager.minerBeneficiary(
                addr1.address, 0);

            // Check if minerBeneficiary is a valid Ethereum address
            expect(ethers.utils.isAddress(minerBeneficiary)).to.be.true;
        });

    }); // end "Basic Tests"

    describe("Modifier Tests", function () {
        describe("genftAbility", function () {
            it("reverts if not from GENIUS_CONTRACT_NFT_CONTROLLER", async function () {
                await expect(tManager.genftAbilityMock()).to.be.revertedWith(
                "EUnauthorized");
            });

            it("does not revert from GENIUS_CONTRACT_NFT_CONTROLLER", async function () {
                await expect(controller.connect(addr1).callTrustManagerMock())
                    .to.not.be.reverted;
            });
        }); // end "genftAbility"

        describe("validTrustee", function () {
            it("reverts if _trustee is Null Address", async function () {
                await expect(tManager.validTrusteeMock(
                    ethers.constants.AddressZero))
                    .to.be.revertedWith("EInvalidTrustee");
            });

            it("reverts if _trustee is msg.sender", async function () {
                await expect(tManager.connect(addr1).validTrusteeMock(
                addr1.address)).to.be.revertedWith("EInvalidTrustee");
            });

            it("no reverts for all others", async function () {
                await expect(tManager.connect(addr1).validTrusteeMock(addr2.address)).to.not.be.reverted;
            });
        }); // end "validTrustee"
    }); // end "Modifier Tests"


    /***************************************************************************
     *
     *
     * Situational Tests
     *
     *
     **************************************************************************/

// TODO --
    describe("auctionMiningTransfer Tests", function () {
        it("test 1", async function () {
            await expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "auctionMiningTransfer Tests"

// TODO --
    describe("newMiner Tests", function () {
        it("test 1", async function () {
            await expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "newMiner Tests"

// TODO --
    describe("setTrustees Tests", function () {
        it("test 1", async function () {
            await expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "setTrustees Tests"

// TODO --
    describe("transferToTrustee Tests", function () {
        it("test 1", async function () {
            await expect(0, "not implemented").to.be.equal(1);
        });
    }); // end "transferToTrustee Tests"


    /***************************************************************************
     *
     *
     * Unit Tests
     *
     *
     **************************************************************************/

//createMinerTrust
//createMinerBeneficiary
//acceptAssignment
//declineAssignment
//resign
//replaceTrustee
//setOwnershipTrustee


  describe("createMinerTrust Tests", function () {
      it("test 1", async function () {
          await expect(0, "not implemented").to.be.equal(1);
      });
  }); // end "createMinerTrust Tests"

  describe("createMinerBeneficiary Tests", function () {
      it("test 1", async function () {
          await expect(0, "not implemented").to.be.equal(1);
      });
  }); // end "createMinerBeneficiary Tests"

  describe("acceptAssignment Tests", function () {
      it("test 1", async function () {
          await expect(0, "not implemented").to.be.equal(1);
      });
  }); // end "acceptAssignment Tests"

  describe("declineAssignment Tests", function () {
      it("test 1", async function () {
          await expect(0, "not implemented").to.be.equal(1);
      });
  }); // end "declineAssignment Tests"

  describe("resign Tests", function () {
      it("test 1", async function () {
          await expect(0, "not implemented").to.be.equal(1);
      });
  }); // end "resign Tests"

  describe("replaceTrustee Tests", function () {
      it("test 1", async function () {
          await expect(0, "not implemented").to.be.equal(1);
      });
  }); // end "replaceTrustee Tests"

  describe("setOwnershipTrustee Tests", function () {
      it("test 1", async function () {
          await expect(0, "not implemented").to.be.equal(1);
      });
  }); // end "setOwnershipTrustee Tests"

  describe("removeMiner Tests", function () {

    const myMinerShareData = new MinerShareData();

    myMinerShareData.coAccess = true;
    const coAccessFlags = myMinerShareData.getShareDataNumber();
    myMinerShareData.beneficiary = true;
    const beneficiaryAndCoAccessFlags = myMinerShareData.getShareDataNumber();
    myMinerShareData.coAccess = false;
    const beneficiaryFlags = myMinerShareData.getShareDataNumber();

    const miner = new MinerStorage(1,
      ethers.BigNumber.from(1000),
      30,
      beneficiaryAndCoAccessFlags,
      1,
      1,
      1
    );

    beforeEach(async function () {
      const myMinerOwnership = new MinerOwnershipStorage();
      myMinerOwnership.minerCount = 25;

      await tManager.createMinerTrust(addr1.address, 0, {
        trustee: addr2.address,
        status: 1,
        replacedOn: 0
      });
      await tManager.createMinerBeneficiary(addr1.address, 0, addr2.address);
      await tManager.createMinerOwnership(addr1.address, myMinerOwnership);
    });

    it("if caller isn't miners, reverts w/ EUnauthorized", async function () {
      const myMinerOwnerKey = new MinerOwnerKey();
      await expect(tManager.removeMiner(myMinerOwnerKey))
        .to.be.revertedWith("EUnauthorized");
    });

    // 4 scenarios, covering all cases of flag possibilities (2^2)
    const flagScenarios = [
      { description: "both flags set",
        flags: beneficiaryAndCoAccessFlags,
        beneficiary: true,
        coAccess: true
      },
      { description: "no flags set",
        flags: 0,
        beneficiary: false,
        coAccess: false
      },
      { description: "beneficiary flag set",
        flags: beneficiaryFlags,
        beneficiary: true,
        coAccess: false
      },
      { description: "coAccess flags set",
        flags: coAccessFlags,
        beneficiary: false,
        coAccess: true
      }
    ];

    flagScenarios.forEach((scenario) => {
      describe(`removeMiner with ${scenario.description}`, function () {
        let minerTwo;
        beforeEach(async function () {
          minerTwo = { ...miner, share: scenario.flags };
        });

          // TODO -- review, as code wasn't right and docs seemed wrong
          it("minerOwnership.minerCount of owner decremented", async function () {
            const myMinerOwnershipBefore = new MinerOwnershipStorage(
                ... await tManager.minerOwnership(addr1.address))
            await miners.connect(owner).removeMinerStorageMock(
                false, addr1.address, 0, minerTwo);
            const myMinerOwnershipAfter = new MinerOwnershipStorage(
                ... await tManager.minerOwnership(addr1.address))

            await expect(myMinerOwnershipBefore.minerCount - 1)
                .to.be.equal(myMinerOwnershipAfter.minerCount);
          });

          it("minerBeneficiary deleted", async function () {
            if(!scenario.beneficiary){
                return;
            }
            await miners.connect(owner).removeMinerStorageMock(
                false, addr1.address, 0, minerTwo);

            expect(await tManager.minerBeneficiary(addr1.address, 0))
                .to.equal(NULL_ADDRESS);
          });

          it("minerTrust deleted", async function () {
            if(!scenario.coAccess){
                return;
            }
            await miners.connect(owner).removeMinerStorageMock(
                false, addr1.address, 0, minerTwo);
            let trust = new TrustStorage(
                ... await tManager.minerTrust(addr1.address, 0));
            expect(trust).to.deep.equal(new TrustStorage())
          });

      }); // end remove miner scenarios

    }); // end flagScenarios

  }); // end "removeMiner tests"

}); // // end "Trust Manager Contract"

// Internal functions

  describe("_autoAccept Tests", function () {
      it("test 1", async function () {
          await expect(0, "not implemented").to.be.equal(1);
      });
  }); // end "_autoAccept Tests"

  describe("_setTrustees Tests", function () {
      it("test 1", async function () {
          await expect(0, "not implemented").to.be.equal(1);
      });
  }); // end "_setTrustees Tests"

/***************************************************************************
 *
 *
 * Gated
 *
 *
 **************************************************************************/

//removeMiner
//auctionMiningTransfer
//newMiner
//setTrustees
//transferToTrustee

/***************************************************************************
 *
 *
 * Non-gated
 *
 *
 **************************************************************************/

//createMinerTrust
//createMinerBeneficiary
//acceptAssignment
//declineAssignment
//resign
//replaceTrustee
//setOwnershipTrustee

/***************************************************************************
 *
 *
 * Internal
 *
 *
 **************************************************************************/

//_autoAccept
//_setTrustees

/***************************************************************************
 *
 *
 * Grantor
 *
 *
 **************************************************************************/

// None
