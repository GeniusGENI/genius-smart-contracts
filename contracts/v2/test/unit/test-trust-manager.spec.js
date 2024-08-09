// Test via: npx hardhat test contracts/v2/test/unit/test-trust-manager.spec.js
// or npx hardhat test contracts/v2/test/unit/test-trust-manager.spec.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { ShareSummary, PackedCalendarEndMining, MinerEnd, TodayStorage, PackedCalendarSummarize,
        PerformanceStorage, PackedTotalPps, PackedNewGeniusMiner, CalendarResults, AdvShareStorage, BasicShareStorage,
        MinerStorage, RewardSummary, MinerOwnershipStorage, TrustStorage, MinerOwnerKey, MinerFlags,
        PackedAbilitySetTrust
      }
       = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { parse, advanceBlockchainTime, calculateEffectiveGenius, calculateRewardShares,
      CalendarDaySummarizer, getCurrentBlockTimestamp, currentGeniusDayGivenTempo,
      analyzeAndPrintEvents, getEventsByName, checkDataFitsClass, modifyAllContractsFile,
      MinerShareData
      } = require('../../utils/index.js');
const { GENIUS_LAUNCH_TIME, NULL_ADDRESS, MinerFlagsEnums, MinerTrusteeStatus
      } = require('../../utils/constants.js');
const { deploy, deployAll } = require("../../utils/deployment")
const { totalPpsResults, miningCalculationsResults, makeGeniusSummaryResults, calculatePpsResults
      } = require("./calculatedResults/calendar")

const path = require('path');

require('dotenv').config();

const TRUST_PARAM_MINER_BASIS = 2 ** 1;


describe("Trust Manager Contract", function () {
  let myContracts;
  let Gift, Miners, Genius;
  let gift, miners, genius, calendar, auctions, controller, tManager,
   mockTrustee;
  let owner, addr1, addr2, addrs;
  let snapshotId, snapshotIdBeforeStage, amountForMiner, packedNewGeniusMiner;
  let shareRate, rewardShares, shareSummary, packedMintNft, daiForMiner;

  const collAuctionFlags = 49152;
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

    mockTrustee = await hre.ethers.getContractFactory(
        'contracts/v2/contracts/mock/MockTrustee.sol:MockTrustee',
         {signer: owner});
    mockTrustee = await mockTrustee.deploy();
    await mockTrustee.deployed();

    console.log(miners.address)
    console.log(tManager.address)
    console.log(controller.address)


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

  }); // end before

  afterEach(async () => {
    // Revert to the snapshot
    await hre.ethers.provider.send('evm_revert', [snapshotId]);
    snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
  });

  describe("Basic Tests", function () {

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


    /***************************************************************************
     *
     *
     * Unit Tests
     *
     *
     **************************************************************************/

//acceptAssignment
//declineAssignment
//resign
//replaceTrustee
//setOwnershipTrustee



// TODO -- Review this, as the solidity code didn't seem right
  describe("auctionMiningTransfer Tests", function () {
    const myMinerOwnerKey = new MinerOwnerKey();
    let myMinerOwnership;
    let minerTrust;

    beforeEach(async function () {
      myMinerOwnerKey.owner = addr1.address;

      myMinerOwnership = new MinerOwnershipStorage();
      myMinerOwnership.minerCount = 25;

      minerTrust = new TrustStorage(addr1.address, 1, 0)
      await tManager.createMinerTrust(addr1.address, 0, minerTrust);
      await tManager.createMinerBeneficiary(addr1.address, 0, addr2.address);
      await tManager.createMinerOwnership(addr1.address, myMinerOwnership);
      await tManager.createMinerOwnership(addr2.address, myMinerOwnership);
    });

    it("direct call reverts w/ EUnauthorized", async function () {
      await expect(tManager.auctionMiningTransfer(
        myMinerOwnerKey, addr1.address))
        .to.be.revertedWith("EUnauthorized");
    });

    it("minerOwnership.minerAccount of receiver +=1", async function () {
        await miners.auctionMiningTransferDirectMock(myMinerOwnerKey, addr2.address);
        const myMinerOwnershipAfter = new MinerOwnershipStorage(
            ... await tManager.minerOwnership(addr2.address))

        await expect(myMinerOwnershipAfter.minerCount).to.be.equal(
          myMinerOwnership.minerCount+1);
    });

    it("minerOwnership.minerAccount of param.owner -=1", async function () {
        await miners.auctionMiningTransferDirectMock(myMinerOwnerKey, addr2.address);
        const myMinerOwnershipAfter = new MinerOwnershipStorage(
            ... await tManager.minerOwnership(myMinerOwnerKey.owner))

        await expect(myMinerOwnershipAfter.minerCount).to.be.equal(
          myMinerOwnership.minerCount-1);
    });

    it("nextMinerKey of receiver increases", async function () {
      await miners.auctionMiningTransferDirectMock(myMinerOwnerKey, addr2.address);
      const myMinerOwnershipAfter = new MinerOwnershipStorage(
          ... await tManager.minerOwnership(addr2.address))

      await expect(myMinerOwnership.nextMinerKey+1, "should +=1")
        .to.be.equal(myMinerOwnershipAfter.nextMinerKey);
      await expect(myMinerOwnershipAfter.nextMinerKey, "should be 1")
        .to.be.equal(1);
    });

    // TODO -- I am not sure what is supposed to be returned. Review
    it("minerKey returned correctly as nextMinerKey of receiver", async function () {
      const minerKey = await miners.callStatic.auctionMiningTransferDirectMock(
          myMinerOwnerKey, addr2.address
      );

      await miners.auctionMiningTransferDirectMock(myMinerOwnerKey, addr2.address);
      const myMinerOwnershipAfter = new MinerOwnershipStorage(
          ... await tManager.minerOwnership(addr2.address))

      await expect(minerKey, "should match new nextMinerKey").to.be.equal(
        myMinerOwnershipAfter.nextMinerKey);
      await expect(minerKey, "should be 1").to.be.equal(1);
    });

    // Create flag values. These are different than the ones that use MinerShareData
    // because those are, at the very least, bit shifted. They also may have different values
    // and flags -- confusing.
    const minerFlags = new MinerFlags();

    minerFlags.coAccess = true;
    const coAccessFlags = minerFlags.encodeFlags();
    minerFlags.beneficiary = true;
    const beneficiaryAndCoAccessFlags = minerFlags.encodeFlags();
    minerFlags.coAccess = false;
    const beneficiaryFlags = minerFlags.encodeFlags();

    // 4 scenarios, covering all cases of flag possibilities (2^2)
    const benCoAccFlagScenariosNoShares = [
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

    benCoAccFlagScenariosNoShares.forEach((scenario) => {
      describe(`${scenario.description}`, function () {
        let myMinerOwnerKeyTwo;
        beforeEach(async function () {
          myMinerOwnerKeyTwo = { ...myMinerOwnerKey, reserved: scenario.flags };
          await miners.auctionMiningTransferDirectMock(
            myMinerOwnerKeyTwo, addr2.address);
        });


        it("if beneficiary flag, owner minerBeneficiary deleted", async function () {
            const expected = scenario.beneficiary ? NULL_ADDRESS : addr2.address;
            const beneficiary = await tManager.minerBeneficiary(
              myMinerOwnerKey.owner, 0);

            await expect(beneficiary).to.be.equal(expected);
        });

        it("if coAccess flag, owner minerTrust deleted", async function () {
            const expected = scenario.coAccess ? new TrustStorage() : minerTrust;
            const minerTrustAfter = new TrustStorage(... await tManager.minerTrust(
              myMinerOwnerKey.owner, 0));

            await expect(minerTrustAfter).to.deep.equal(expected);
        });

      }); // end scenario
    }); // end benCoAccFlagScenariosNoShares loop
  }); // end "auctionMiningTransfer Tests"

// TODO -- implement later, as newMiner solidity seems incomplete
  describe("newMiner Tests", function () {
    // _param
    const myPackedAbilitySetTrust = new PackedAbilitySetTrust();
    // _miner
    const myMinerStorage = new MinerStorage();

    it("if caller isn't miners, reverts w/ EUnauthorized", async function () {
      const myMinerOwnerKey = new MinerOwnerKey();
      await expect(tManager.newMiner(myPackedAbilitySetTrust, myMinerStorage))
        .to.be.revertedWith("EUnauthorized");
    });

    // 4 scenarios, covering all cases of flag possibilities (2^2)
    const newMinerScenarios = [
      { description: "trustee and beneficiary addresses set",
        beneficiary: true,
        trust: true
      },
      { description: "no addresses set",
        beneficiary: false,
        trust: false
      },
      { description: "beneficiary address set",
        beneficiary: true,
        trust: false
      },
      { description: "trust address set",
        beneficiary: false,
        trust: true
      }
    ];
    // param.ruAccess

    newMinerScenarios.forEach((scenario) => {
      describe(`${scenario.description}`, function () {
        let minerTwo, myMinerOwnershipBefore, myMinerOwnershipAfter, tx;

        beforeEach(async function () {
          // adjust params base off of base values
          params = { ...myPackedAbilitySetTrust, owner: addr1.address };

          if(scenario.beneficiary){
            params.beneficiary = addr2.address;
          }
          if(scenario.trust){
            params.trust = addrs[0].address;
          }

          myMinerOwnershipBefore = new MinerOwnershipStorage(
              ... await tManager.minerOwnership(params.owner));

          tx = await miners.newMinerDirectMock(
            params, myMinerStorage);

          myMinerOwnershipAfter = new MinerOwnershipStorage(
              ... await tManager.minerOwnership(params.owner));
        });

        it("minerCount of myPackedAbilitySetTrust.owner += 1", async function () {
          await expect(myMinerOwnershipBefore.minerCount + 1)
            .to.be.equal(myMinerOwnershipAfter.minerCount);
        });

        it("minerKey returned as current key of myPackedAbilitySetTrust.owner ",
          async function () {

          // this would be a second call
          const minerKey = await miners.callStatic.newMinerDirectMock(
            params, myMinerStorage);

          // We use myMinerOwnershipAfter as our static call comes after
          await expect(minerKey).to.be.equal(myMinerOwnershipAfter.nextMinerKey);
        });

        it("test 1", async function () {
          await miners.newMinerDirectMock(myPackedAbilitySetTrust, myMinerStorage);
          await expect(0, "not implemented").to.be.equal(1);
        });


        // if trustee or beneficiary
          //


      }); // end < scenario description >

    }); // end newMinerScenarios loop

// if this happens, we make changes. Otherwise not.
//         if (_param.trustee != address(0) || _param.beneficiary != address(0)) {

  }); // end "newMiner Tests"


  describe("setTrustees Tests", function () {
    // _param
    const myPackedAbilitySetTrust = new PackedAbilitySetTrust();
    // _miner
    const myMinerStorage = new MinerStorage();
    const minerStorageForced = new MinerStorage(0, 10000, 4444, 0, 100, 0,0);

    it("if caller isn't miners, reverts w/ EUnauthorized", async function () {
      const myMinerOwnerKey = new MinerOwnerKey();
      await expect(tManager.newMiner(myMinerStorage, myPackedAbilitySetTrust))
        .to.be.revertedWith("EUnauthorized");
    });

  // fill with null values and populate in 'before' when addrs is defined
  let myAddresses = Array(4).fill(null);

  myAddresses.forEach((beneficiary, beneficiaryIndex) => {
    myAddresses.forEach((trustee, trusteeIndex) => {
        [true, false].forEach((ruAccess) => {

          describe(`beneficiary: ${beneficiary}, trustee: ${trustee}`, function () {
            let minerTwo,
                myMinerOwnershipBefore,
                myMinerOwnershipAfter,
                tx,
                txReceipt,
                myMinerStorageBefore,
                myMinerStorageAfter,
                param,
                myMinerTrustBefore,
                myMinerTrustAfter,
                expectedStatus,
                minerBeneficiaryBefore,
                minerBeneficiaryAfter;

            before(async function () {
              myAddresses = [NULL_ADDRESS, addr1.address, addr2.address, addrs[0].address];
            });

            beforeEach(async function () {

              // update beneficiary
              beneficiary = myAddresses[beneficiaryIndex];

              // update trustee
              trustee = myAddresses[trusteeIndex];

              // adjust params base off of base values
              param = { ...myPackedAbilitySetTrust,
                owner: addr1.address,
                beneficiary: beneficiary,
                trustee: trustee,
              };

              miner = { ...myMinerStorage, ruAccess: ruAccess };

              // Force a particular minerStorage state
              await miners.updateMinerStorageMock(
                addr1.address,   // The owner's address
                0,                  // The key
                minerStorageForced  // The MinerStorage structure
              );

              myMinerOwnershipBefore = new MinerOwnershipStorage(
                  ... await tManager.minerOwnership(param.owner));
              myMinerStorageBefore = new MinerStorage(
                  ... await miners.minerStorage(param.owner, param.key));
              myMinerTrustBefore = new TrustStorage(
                  ... await tManager.minerTrust(param.owner, param.key));
              minerBeneficiaryBefore = await tManager.minerBeneficiary(
                param.owner, param.key);

              tx = await miners.newMinerDirectMock(
                param, myMinerStorage);
              txReceipt = await tx.wait(1);

              myMinerOwnershipAfter = new MinerOwnershipStorage(
                  ... await tManager.minerOwnership(param.owner));
              myMinerStorageAfter = new MinerStorage(
                  ... await miners.minerStorage(param.owner, param.key));
              myMinerTrustAfter = new TrustStorage(
                  ... await tManager.minerTrust(param.owner, param.key));
              minerBeneficiaryAfter = await tManager.minerBeneficiary(
                param.owner, param.key);

// TODO -- revisit autoaccept status.
// we are currently setting all autoaccept to 0
// this is not testing the autoaccept capabilitites
// We will need to create a mock function that uses autoAcceptTrust
// and send that contract address as parameter trustee (param.trustee)
              expectedStatus = MinerTrusteeStatus.ASSIGNED;
            });

            it("if ruAccess flag set, set flag on miner.state", async function () {
                //uint8 constant MINER_STATE_RUACCESS = 2**5;
                const expectedFlags = myMinerStorageBefore.state |=
                  2**MinerFlagsEnums.State.RU_ACCESS;
                await expect(myMinerStorageAfter.state).to.be.equal(expectedFlags);
            });

            it("minerStorage updated as...", async function () {
              // updated if trustee not null or same as param.owner
              if(param.trustee != NULL_ADDRESS && param.trustee != param.owner){
                const myMinerShareData = new MinerShareData(myMinerStorageBefore.share)

                // MINER_SHARE_COACCESS
                await expect(myMinerShareData.coAccess, "coAccess should get turned on")
                  .to.be.equal(true);
              } else {
              // not updated
                await expect(myMinerStorageBefore, "case B").to.deep.equal(myMinerStorageAfter);
              }
            });

            it("minerTrust updated as...", async function () {
              if(param.trustee != NULL_ADDRESS && param.trustee != param.owner){
                await expect(myMinerTrustAfter.trustee, "trustee mismatch")
                .to.be.equal(param.trustee);

                await expect(myMinerTrustAfter.status, "status mismatch")
                .to.be.equal(expectedStatus);

              } else {
                await expect(myMinerTrustBefore, "trust should not change")
                  .to.deep.equal(myMinerTrustAfter);
              }
            });

// TODO -- decide if we want to check if these events are only emitted once.
// Currently, looks like bug has them emitted twice
            it("MinerTrusteeAssigned or MinerTrusteeAccepted event emitted correctly", async function () {
              if (param.trustee != NULL_ADDRESS && param.trustee != param.owner) {
                if (expectedStatus == MinerTrusteeStatus.ASSIGNED) {
                  await expect(tx)
                    .to.emit(tManager, "MinerTrusteeAssigned")
                    .withArgs(param.owner, param.trustee, param.key);

                  // expect MinerTrusteeAccepted to not be emitted
                  await expect(tx)
                    .not.to.emit(tManager, "MinerTrusteeAccepted");
                } else {
                  await expect(tx)
                    .to.emit(tManager, "MinerTrusteeAccepted")
                    .withArgs(param.owner, param.trustee, param.key);

                  // expect MinerTrusteeAssigned to not be emitted
                  await expect(tx)
                    .not.to.emit(tManager, "MinerTrusteeAssigned");
                }
              } else {
                // expect MinerTrusteeAssigned to not be emitted
                await expect(tx)
                  .not.to.emit(tManager, "MinerTrusteeAssigned");

                // expect MinerTrusteeAccepted to not be emitted
                await expect(tx)
                  .not.to.emit(tManager, "MinerTrusteeAccepted");
              }
            });

            it("RewardsBeneficiaryAssigned event emitted correctly",
              async function () {

              if(param.beneficiary != NULL_ADDRESS
                && param.trustee != param.owner){

                  await expect(tx)
                    .to.emit(tManager, "RewardsBeneficiaryAssigned")
                    .withArgs(param.owner, param.trustee, param.key);

                } else {
                  await expect(tx)
                    .not.to.emit(tManager, "RewardsBeneficiaryAssigned");
                }
            });

            it("miner.share gets MINER_SHARE_BENEFICIARY flag (as needed)",
              async function () {

              const myMinerShareDataBefore =
                new MinerShareData(myMinerStorageBefore.share)
              const myMinerShareDataAfter =
                new MinerShareData(myMinerStorageBefore.share)

              if(param.beneficiary != NULL_ADDRESS
                && param.trustee != param.owner){

                  await expect(myMinerShareDataAfter.beneficiary,
                   "beneficiary not assigned").to.be.equal(true);

                } else {

                  await expect(myMinerShareDataBefore.beneficiary,
                   "beneficiary mismatch").to.be.equal(myMinerShareDataAfter.beneficiary);

                }
            });

            it("minerBeneficiary updated",
              async function () {

              if(param.beneficiary != NULL_ADDRESS
                && param.trustee != param.owner){

                  await expect(minerBeneficiaryAfter, "beneficiary not updated")
                    .to.be.equal(param.beneficiary);

                } else {

                  await expect(minerBeneficiaryBefore, "beneficiary changed")
                    .to.be.equal(minerBeneficiaryAfter);

                }
            });

          }); // end < scenario description >

        }); // end forEach loop of setTrusteeScenarios

      }); // end forEach loop of true/false

    }); // end forEach loop of MinerTrusteeStatus

  }); // end "setTrustees Tests"

// TODO --
  describe("transferToTrustee Tests", function () {
    it("test 1", async function () {
        await expect(0, "not implemented").to.be.equal(1);
    });
  }); // end "transferToTrustee Tests"


  describe("acceptAssignment Tests", function () {

    // we will populate these with addr1.address and mockTrustee.address
    // with the beforeEach statement
    let trustees = [null, null];

    trustees.forEach((trustee, trusteeIndex) => {
      Object.entries(MinerTrusteeStatus).forEach(([statusName, status]) => {
        [true, false].forEach((minerBasis) => {
          describe(`minerBasis: ${minerBasis}, statusName: ${statusName},
            trusteeIndex: ${trusteeIndex} `, function () {

            let trust,
                expectRevert,
                sender,
                txPromise,
                myTrustStorage,
                myMinerOwnerKey,
                myMinerTrustBefore,
                myMinerOwnershipBefore,
                expectedTrust;

            beforeEach(async function () {
              sender = addr1;
              // update trustee after
              trustee = trusteeIndex == 0 ? sender : mockTrustee;

              myMinerOwnerKey = new MinerOwnerKey(
                trustee.address,
                0,
                minerBasis ? TRUST_PARAM_MINER_BASIS : 0);

              myTrustStorage = new TrustStorage(
                trustee.address, status, 0);

              expectedTrust = new TrustStorage(
                trustee.address, MinerTrusteeStatus.ACCEPTED, 0);

              let trust;
              if(minerBasis==false) {
                // store expected value in minerOwnership
                let myMinerOwnership = new MinerOwnershipStorage();
                myMinerOwnership.trust = myTrustStorage;

                await tManager.createMinerOwnership(
                  myMinerOwnerKey.owner, myMinerOwnership);


                trust = (new MinerOwnershipStorage(
                ... await tManager.minerOwnership(myMinerOwnerKey.owner))).trust;
              } else {

                  // store expected value in minerTrust
                  await tManager.createMinerTrust(
                    myMinerOwnerKey.owner, 0, myTrustStorage);

                trust = new TrustStorage(... await tManager.minerTrust(
                  myMinerOwnerKey.owner, 0));
              }

              expectRevert = !(sender.address == trust.trustee
                && (trust.status == MinerTrusteeStatus.ASSIGNED ||
                  trust.status == MinerTrusteeStatus.REPLACED))

              // get initial values
              myMinerTrustBefore = new TrustStorage(
                  ... await tManager.minerTrust(
                    myMinerOwnerKey.owner, myMinerOwnerKey.key));
              myMinerOwnershipBefore = new MinerOwnershipStorage(
                  ... await tManager.minerOwnership(myMinerOwnerKey.owner));

              txPromise = tManager.connect(addr1).acceptAssignment(myMinerOwnerKey);

            });

            it("Reverts w/ EUnauthorized if !(msg.sender==trustee && " +
               "(status==ASSIGNED or REPLACED))", async function () {

                if(expectRevert){
                  await expect(txPromise).to.be.revertedWith("EUnauthorized");
                }
                else{
                  await txPromise;
                }

            });

            it("TrusteeAccepted emitted when MINER_BASIS not set",
              async function () {

                if(expectRevert){
                  return;
                }

                if(minerBasis==false){
                  await expect(txPromise)
                    .to.emit(tManager, "TrusteeAccepted")
                    .withArgs(myMinerOwnerKey.owner, sender.address);
                }
                else {
                  await expect(txPromise)
                    .to.not.emit(tManager, "TrusteeAccepted");
                }

            });

            it("MinerTrusteeAccepted emitted when MINER_BASIS set",
              async function () {

                if(expectRevert){
                  return;
                }

                if(minerBasis){
                  await expect(txPromise)
                    .to.emit(tManager, "MinerTrusteeAccepted")
                    .withArgs(
                      myMinerOwnerKey.owner,
                      sender.address,
                      myMinerOwnerKey.key);
                }
                else {
                  await expect(txPromise)
                    .to.not.emit(tManager, "MinerTrusteeAccepted");
                }

            });


            describe("After Transaction", function () {
              let myMinerTrustAfter,
                  myMinerOwnershipAfter;

              beforeEach(async function () {

                if(expectRevert){
                  return;
                }

                await txPromise;

                myMinerTrustAfter = new TrustStorage(
                    ... await tManager.minerTrust(
                      myMinerOwnerKey.owner, myMinerOwnerKey.key));
                myMinerOwnershipAfter = new MinerOwnershipStorage(
                    ... await tManager.minerOwnership(myMinerOwnerKey.owner));

              });


              // when trust updates, only status is changed
              it("when MINER_BASIS set, minerTrust is updated",
                async function () {

                if(expectRevert){
                  return;
                }

                if(minerBasis){
                  await expect(myMinerTrustAfter).to.deep
                    .equal(expectedTrust);
                }
                else {
                  await expect(myMinerTrustBefore).to.deep
                    .equal(myMinerTrustAfter);
                }
              });

              it("when MINER_BASIS set, minerOwnership is NOT updated",
                async function () {

                if(expectRevert){
                  return;
                }

                if(minerBasis){
                  await expect(myMinerOwnershipBefore).to.deep
                    .equal(myMinerOwnershipAfter);
                }
                else {
                  await expect(myMinerOwnershipAfter.trust).to.deep
                    .equal(expectedTrust);
                }

              });
            }); // end After Transaction

          }); // end minerBasis describe
        }); // end forEach loop over minerBasis
      }); // end forEach loop over MinerTrusteeStatus
    }); // end forEach loop over trustee
  }); // end "acceptAssignment Tests"



  describe("declineAssignment Tests", function () {

    // we will populate these with addr1.address and mockTrustee.address
    // with the beforeEach statement
    let trustees = [null, null];

    trustees.forEach((trustee, trusteeIndex) => {
      Object.entries(MinerTrusteeStatus).forEach(([statusName, status]) => {
        [true, false].forEach((minerBasis) => {
          describe(`minerBasis: ${minerBasis}, statusName: ${statusName},
            trusteeIndex: ${trusteeIndex} `, function () {

            let trust,
                expectRevert,
                sender,
                txPromise,
                myTrustStorage,
                myMinerOwnerKey,
                myMinerTrustBefore,
                myMinerOwnershipBefore,
                expectedTrust;

            beforeEach(async function () {
              sender = addr1;
              // update trustee after
              trustee = trusteeIndex == 0 ? sender : mockTrustee;

              myMinerOwnerKey = new MinerOwnerKey(
                trustee.address,
                0,
                minerBasis ? TRUST_PARAM_MINER_BASIS : 0);

              myTrustStorage = new TrustStorage(
                trustee.address, status, 0);

              expectedTrust = new TrustStorage(
                trustee.address, MinerTrusteeStatus.ASSIGNED, 0);

              let trust;
              if(minerBasis==false) {
                // store expected value in minerOwnership
                let myMinerOwnership = new MinerOwnershipStorage();
                myMinerOwnership.trust = myTrustStorage;

                await tManager.createMinerOwnership(
                  myMinerOwnerKey.owner, myMinerOwnership);


                trust = (new MinerOwnershipStorage(
                ... await tManager.minerOwnership(myMinerOwnerKey.owner))).trust;
              } else {

                  // store expected value in minerTrust
                  await tManager.createMinerTrust(
                    myMinerOwnerKey.owner, 0, myTrustStorage);

                trust = new TrustStorage(... await tManager.minerTrust(
                  myMinerOwnerKey.owner, 0));
              }

              expectRevert = !(sender.address == trust.trustee
                && (trust.status == MinerTrusteeStatus.ASSIGNED ||
                  trust.status == MinerTrusteeStatus.REPLACED))

              // get initial values
              myMinerTrustBefore = new TrustStorage(
                  ... await tManager.minerTrust(
                    myMinerOwnerKey.owner, myMinerOwnerKey.key));
              myMinerOwnershipBefore = new MinerOwnershipStorage(
                  ... await tManager.minerOwnership(myMinerOwnerKey.owner));

              txPromise = tManager.connect(addr1).declineAssignment(myMinerOwnerKey);

            });

            it("Reverts w/ EUnauthorized if !(msg.sender==trustee && " +
               "(status==ASSIGNED or REPLACED))", async function () {

                if(expectRevert){
                  await expect(txPromise).to.be.revertedWith("EUnauthorized");
                }
                else{
                  await txPromise;
                }

            });

            it("TrusteeDeclined emitted when MINER_BASIS not set",
              async function () {

                if(expectRevert){
                  return;
                }

                if(minerBasis==false){
                  await expect(txPromise)
                    .to.emit(tManager, "TrusteeDeclined")
                    .withArgs(myMinerOwnerKey.owner, sender.address);
                }
                else {
                  await expect(txPromise)
                    .to.not.emit(tManager, "TrusteeDeclined");
                }

            });

            it("MinerTrusteeDeclined emitted when MINER_BASIS set",
              async function () {

                if(expectRevert){
                  return;
                }

                if(minerBasis){
                  await expect(txPromise)
                    .to.emit(tManager, "MinerTrusteeDeclined")
                    .withArgs(
                      myMinerOwnerKey.owner,
                      sender.address,
                      myMinerOwnerKey.key);
                }
                else {
                  await expect(txPromise)
                    .to.not.emit(tManager, "MinerTrusteeDeclined");
                }

            });


            describe("After Transaction", function () {
              let myMinerTrustAfter,
                  myMinerOwnershipAfter;

              beforeEach(async function () {

                if(expectRevert){
                  return;
                }

                await txPromise;

                myMinerTrustAfter = new TrustStorage(
                    ... await tManager.minerTrust(
                      myMinerOwnerKey.owner, myMinerOwnerKey.key));
                myMinerOwnershipAfter = new MinerOwnershipStorage(
                    ... await tManager.minerOwnership(myMinerOwnerKey.owner));

              });


              // when trust updates, only status is changed
              it("when MINER_BASIS set, minerTrust is updated",
                async function () {

                if(expectRevert){
                  return;
                }

                if(minerBasis){
                  await expect(myMinerTrustAfter).to.deep
                    .equal(expectedTrust);
                }
                else {
                  await expect(myMinerTrustBefore).to.deep
                    .equal(myMinerTrustAfter);
                }
              });

              it("when MINER_BASIS set, minerOwnership is NOT updated",
                async function () {

                if(expectRevert){
                  return;
                }

                if(minerBasis){
                  await expect(myMinerOwnershipBefore).to.deep
                    .equal(myMinerOwnershipAfter);
                }
                else {
                  await expect(myMinerOwnershipAfter.trust).to.deep
                    .equal(expectedTrust);
                }

              });
            }); // end After Transaction

          }); // end minerBasis describe
        }); // end forEach loop over minerBasis
      }); // end forEach loop over MinerTrusteeStatus
    }); // end forEach loop over trustee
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


// TODO -- _autoAccept and related functionality will likely need to be adjusted
  describe("setOwnershipTrustee Tests", function () {
    let myMinerTrustBefore,
        myMinerOwnershipBefore,
        myMinerOwnershipAfter,
        myMinerOwnerKey;

    beforeEach(async function () {
      myMinerOwnerKey = new MinerOwnerKey(
        mockTrustee.address, 0, 0);

      myMinerTrustBefore = new TrustStorage(
          ... await tManager.minerTrust(
            myMinerOwnerKey.owner, myMinerOwnerKey.key));

      myMinerOwnershipAfter = new MinerOwnershipStorage(
          ... await tManager.minerOwnership(myMinerOwnerKey.owner));

    });

    const statuses = [
      { status: MinerTrusteeStatus.OPEN, shouldRevert: false },
      { status: MinerTrusteeStatus.LOCKED, shouldRevert: true },
      { status: MinerTrusteeStatus.ASSIGNED, shouldRevert: false },
      { status: MinerTrusteeStatus.ACCEPTED, shouldRevert: true },
      { status: MinerTrusteeStatus.REPLACED, shouldRevert: false,
        afterSevenDays: true },
      { status: MinerTrusteeStatus.REPLACED, shouldRevert: true,
        afterSevenDays: false },
    ];

    [true, false].forEach((reserved) => {
      [true, false].forEach((autoAcceptPolicy) => {
        statuses.forEach(({ status, shouldRevert, afterSevenDays }) => {
          describe(`trust.status == ${Object.keys(MinerTrusteeStatus)[status]},
            reserved: ${reserved}, autoAcceptPolicy: ${autoAcceptPolicy},
            afterSevenDays: ${afterSevenDays}`, function () {
            let tx,
              eStatus,
              txPromise,
              myMinerOwnership;

            beforeEach(async function () {

              // get current timestamp
              const block = await ethers.provider.getBlock("latest");
              const ts = block.timestamp;
              const replacedOn = ts - (afterSevenDays ? 8*24*3600 : 0);

              // create TrustStorage with the current status
              // set current trust as different than the mockTrustee contract
              const minerTrust = new TrustStorage(
                addr2.address, status, replacedOn);

              myMinerOwnership = new MinerOwnershipStorage();
              myMinerOwnership.trust = minerTrust;
              myMinerOwnership.reserved = reserved ? 1 : 0;

              await tManager.createMinerOwnership(addr1.address, myMinerOwnership);

              // set policy on MockTrustee
              await mockTrustee.setAutoAcceptResponse(autoAcceptPolicy ? 1 : 0)

              eStatus = status;

              if(eStatus == MinerTrusteeStatus.REPLACED && afterSevenDays){
                expectedStatus =  MinerTrusteeStatus.ASSIGNED
              }

              if(eStatus == MinerTrusteeStatus.OPEN
                || MinerTrusteeStatus.ASSIGNED){

                if(myMinerOwnerKey.reserved == 0){
                  expectedStatus =  MinerTrusteeStatus.ASSIGNED;
                }
                else {
                  // autoAcceptPolicy would be called here in the contract
                  expectedStatus =  autoAcceptPolicy;
                }
              }

              txPromise = tManager.connect(addr1).setOwnershipTrustee(myMinerOwnerKey);

            });

            it(`${shouldRevert ? "reverts" : "does not revert"} with EUnauthorized`
              , async function () {

              if (shouldRevert) {
                await expect(txPromise).to.be.revertedWith("EUnauthorized");
              } else {
                await expect(txPromise).to.not.be.reverted;
              }

            });

            it(`TrusteeAssigned emitted if expectedStatus == ASSIGNED`, async function () {

              if(shouldRevert){
                return;
              }

              if (expectedStatus == MinerTrusteeStatus.ASSIGNED) {
                await expect(txPromise)
                  .to.emit(tManager, "TrusteeAssigned")
                  .withArgs(addr1.address, myMinerOwnerKey.owner);
              } else {
                // Check that TrusteeAssigned was not emitted
                await expect(txPromise)
                  .to.not.emit(tManager, "TrusteeAssigned");
              }
            });

            it(`TrusteeAccepted emitted if expectedStatus != ASSIGNED`, async function () {

              if(shouldRevert){
                return;
              }

              if (expectedStatus != MinerTrusteeStatus.ASSIGNED) {
                await expect(txPromise)
                  .to.emit(tManager, "TrusteeAccepted")
                  .withArgs(addr1.address, myMinerOwnerKey.owner);
              } else {
                // Check that TrusteeAccepted was not emitted
                await expect(txPromise)
                  .to.not.emit(tManager, "TrusteeAccepted");
              }
            });

            it(`minerOwnership[msg.sender].trust modified `, async function () {

              if(shouldRevert){
                return;
              }

              const tx = await txPromise;

              // set expTrustee to either original status or new trustee
              const expTrustee = ( expectedStatus == MinerTrusteeStatus.ASSIGNED
                || expectedStatus == MinerTrusteeStatus.OPEN )
                ? myMinerOwnerKey.owner : myMinerOwnership.trust.trustee;

              const myMinerOwnershipAfter = new MinerOwnershipStorage(
                  ... await tManager.minerOwnership(addr1.address))
              const myTrustAfter = myMinerOwnershipAfter.trust;

              await expect(myTrustAfter.trustee, "trustee mismatch")
                .to.be.equal(expTrustee);
              await expect(myTrustAfter.status, "status mismatch")
                .to.be.equal(expectedStatus);

            });

          }); // end describe: "trust.status =="
        }); // end forEach status
      }); // end forEach autoAcceptPolicy
    }); // end forEach reserved
  }); // end "setOwnershipTrustee Tests"

  describe("removeMiner Tests", function () {
    const myMinerShareData = new MinerShareData();

    myMinerShareData.coAccess = true;
    const coAccessFlags = myMinerShareData.getShareDataNumber();
    myMinerShareData.beneficiary = true;
    const beneficiaryAndCoAccessFlags = myMinerShareData.getShareDataNumber();
    myMinerShareData.coAccess = false;
    const beneficiaryFlags = myMinerShareData.getShareDataNumber();

    // 4 scenarios, covering all cases of flag possibilities (2^2)
    const benCoAccFlagScenarios = [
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

    benCoAccFlagScenarios.forEach((scenario) => {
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

    }); // end benCoAccFlagScenarios

  }); // end "removeMiner tests"

}); // // end "Trust Manager Contract"


// genft ability

// TODO --
  describe("assignmentLock Tests", function () {
    it("test 1", async function () {
        await expect(0, "not implemented").to.be.equal(1);
    });
  }); // end "assignmentLock Tests"


// TODO --
  describe("replaceBeneficiary Tests", function () {
    it("test 1", async function () {
        await expect(0, "not implemented").to.be.equal(1);
    });
  }); // end "replaceBeneficiary Tests"


// TODO --
  describe("enableOnchainData Tests", function () {
    it("test 1", async function () {
        await expect(0, "not implemented").to.be.equal(1);
    });
  }); // end "enableOnchainData Tests"



// Internal functions

  describe("_autoAccept Tests", function () {
    it("test 1", async function () {
        await expect(0, "not implemented").to.be.equal(1);
    });
  }); // end "_autoAccept Tests"


// X Means ready to test
// L Means use Lucid chart
// O Wait ( empty test)

/***************************************************************************
 *
 *
 * Gated
 *
 *
 **************************************************************************/

//removeMiner X
//auctionMiningTransfer X
//newMiner X
//setTrustees X
//transferToTrustee L

/***************************************************************************
 *
 *
 * Non-gated
 *
 *
 **************************************************************************/

//acceptAssignment X
//declineAssignment X
//resign X
//replaceTrustee X
//setOwnershipTrustee X

/***************************************************************************
 *
 *
 * Internal
 *
 *
 **************************************************************************/

//_autoAccept X
//_setTrustees X

/***************************************************************************
 *
 *
 * Grantor
 *
 *
 **************************************************************************/

// None
