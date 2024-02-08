// Test via: npx hardhat test contracts/v2/test/unit/testLibGenius
// or npx hardhat test contracts/v2/test/unit/testLibGenius.js --network localhost
// run specific test with --grep "test name" at end of above command
// Coverage Tests: npx hardhat coverage

const { PackedNewGeniusMiner, PackedGiftRedeem } = require('../../utils/structures.js');
const { ethers } = require("hardhat");
const { expect } = require("chai");
const { calculateExpectedGeniusAfterRedeemingGift, calculateExpectedGiftAfterMintingWithGenius,
        currentGeniusDayGivenTempo, getCurrentBlockTimestamp } = require('../../utils/index.js');
const { INITIAL_SHARE_RATE, SHARE_PRECISION, PHI_PRECISION, PHI_DIV_100, MIN_GENIUS_FOR_GIFT,
        MINER_MAX_GENIUS} = require('../../utils/constants.js');

require('dotenv').config();

const { shouldBehaveLikeERC20 } = require('../helpers/ERC20.behavior');
const { shouldBehaveLikeERC1618 } = require('../helpers/ERC1618.behavior');



describe("Genius Contract Tests", function () {
    let mock, snapshotId;
    let name = "myMockERC1618";
    let symbol = "MOCK"
    before(async function () {
        let Mock = await ethers.getContractFactory("contracts/v2/contracts/mocks/ERC1618Mock.sol:ERC1618Mock");
        mock = await Mock.deploy(name, symbol);
        await mock.deployed();
        snapshotId = await hre.ethers.provider.send('evm_snapshot', []);
    });

    afterEach(async () => {
        // Revert to the snapshot
        await ethers.provider.send('evm_revert', [snapshotId]);
    });

    shouldBehaveLikeERC20(initialSupply);
    shouldBehaveLikeERC1618(initialSupply);

    describe("Basic Tests", function () {
        it("correct  name", async function () {
            let cName = await mock.name();
            expect(cName).to.equal(name);
        });

        it("correct  symbol", async function () {
            let cSymbol = await mock.symbol();
            expect(cSymbol).to.equal(symbol);
        });

//        it("example", async function () {
//            expect(1, "test not implemented").to.equal(0);
//        });

    });
});