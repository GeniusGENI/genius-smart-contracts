// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023-2024. All Rights Reserved.
pragma solidity 0.8.23;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "./Core.sol";
import "./LibGenius.sol";

/*******************************************************************************
 *
 * Exodus Wish List
 *
 * 1 -- For people who do not get to burn their tokens on time, Special Access
 *      people can "report" a balance ANY TIME before the deadline.  When the
 *      deadline comes, MIN(reported balance, deadline balance) can still be
 *      claimed by the user or the reporter/claimer :)
 *
 *      Reporter gets 10% of the tokens!
 *
 *      Claimer gets the other 10% of the tokens!
 *
 * 2 -- Allow the "crowd" to unlock miners for people?  They gotta get something
 *      for doing that tho... some of the principal? ;x  It can be done!
 *
 * 3 -- Is there a way to "report" a Miner that hasn't been registered?
 *      Maybe someone can "upgrade" a miner for someone else?
 *      *AND* if they registered the miner (without the original account owner
 *      registering it after them!), then they reserve the ability to be the
 *      one to "unlock" the miner.  Unlocking the Miner will set them (the non-
 *      account owner) as the Beneficiary to the rewards.  So ya, the person
 *      better do it!!!
 *
 * 4 -- Calendar Summary migrations -- need a special reward to people for doing
 *      that shiz... maybe for each one they do, they get extra GENI, the "first
 *      right of refusal" to Mine a Genius v2 day before the deadline (of course,
 *      new/end miners will get precendence).
 *
 ******************************************************************************/

// TODO: put this into the new ERC Standard for Genius.
//
// TODO: note
// With Genius v2, having our own standard may break the 'permit' feature.
// Therefore, make sure there is testing to ensure that the standard permit
// method works for Genius v2 :)
//
// https://soliditydeveloper.com/erc20-permit
//
// Hehe, nice one on DAI:
// https://github.com/makerdao/developerguides/blob/master/dai/how-to-use-permit-function/how-to-use-permit-function.md


/*******************************************************************************
 *
 * Genius Migration
 *
 * This contract manages the migration of contract state data from Genius v1 to
 * Genius v2.  Within the public Genius source code, this is referred to as the
 * "Exodus Contract".
 *
 ******************************************************************************/

/*******************************************************************************
 *
 * PRIVATE ERRORS SPECIFIC TO THIS CONTRACT
 *
 * Only put errors here if there is a reason to not show these errors to the
 * public, such as Migration errors or errors that specifically refer to Genius
 * "version 1" or "version 2".  Genius v1 errors will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

error EMustAbortFirst();
error EMinerUnlockFailed();
error ECannotUpgradeMiners();
error ECannotUnlockMiners();

/*******************************************************************************
 *
 * PRIVATE INTERFACES SPECIFIC TO THIS CONTRACT
 *
 * Only put interfaces here if there's a reason to not show the interface data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

// This interface can only be used for Genius v1
interface IGeniusV1 {
    function oaGrantor() external returns(address);
    function oaBeneficiary() external returns(address);
}

interface IMinersV1 {
    function minerStore(address owner, uint256 minerKey) external view
        returns(LibGenius.LegacyMiner memory);

    function minerStoreLength(address owner) external view returns(uint256);

    function getMiners(address owner) external view
        returns(LibGenius.LegacyMiner[] memory);
}

interface ICollateralVaultV1 {
    function minerCollateralToken(address owner, uint256 minerKey) external
        returns(address);
}

interface IGeniusMigrationAccess {
    function VERSION() external view returns(uint8);
    function exodus(address account, uint256 amount) external;
}

// Interface for v2 Miners privileged function access
interface IMinersMigrationAccess {
    function exodusAddMiner(
        address owner,
        address registeredUser,
        LibGenius.Miner calldata miners
    ) external;

    function exodusBatchAddMiners(
        address owner,
        address registeredUser,
        LibGenius.Miner[] calldata miners
    ) external;
}

/*******************************************************************************
 *
 * PRIVATE CONSTANTS SPECIFIC TO THIS CONTRACT
 *
 * Only put constants here if there's a reason to not show the constant data,
 * such as Migration-specific functions within other contracts or interfaces
 * only for Genius v1.  Genius v1 information will not be made public in the
 * Genius Library.
 *
 ******************************************************************************/

// Since the Genius contracts respect the first day as "0" and the UI shows the
// first day as "1", this deadline will be displayed to Genius users as 1 day
// higher than the contract constant.
//
// Whatever this value is, it must provide ample time (at least 180 days) for
// users to begin the migration.
//
// NOTE: this will now live within the LibGenius.sol as EXODUS_DEADLINE_DAY
//uint256 constant MIGRATION_DEADLINE_DAY = 554;

// To convert the v1 Penalty Counter to the v2 Premium, divide by this
uint256 constant PREMIUM_NEW_CONVERSION = 10**8;

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract Migration is GeniusCore {
    /**
     * @dev pass the Genius v1 and v2 contract addresses through here only for
     * testnet and hardhat.
     */
    constructor() {
        // Set version 1 contracts
        v1genius = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN);
        v1miners = IMinersV1(V1_GENIUS_CONTRACT_MINERS);
        v1cv = ICollateralVaultV1(V1_GENIUS_CONTRACT_VAULT);

// TODO: now that the contract addresses are hard-coded, do we really need to
// check these "for Genius"?  And if we want, we can check the contract IDs
// (to ensure they are the contract we want) by simply having the contract set
// (or override) a contract member '_id' (for example) that is equal to a
// constant GENIUS_ID_TOKEN / MINERS / REWARDS / etc. (for example).

        // Set Version 2 and check whether Version 2 contracts are valid.
        // Here, we will add an additional check (other than the library)
        // because we need to know if these are indeed Genius v2 contracts.
        // These checks will revert if there's an issue.
        /** @dev removed for testing and need to updated */
        // checkForGenius(GENIUS_CONTRACT_TOKEN);
        // checkForGenius(GENIUS_CONTRACT_MINERS);
        // checkForGenius(GENIUS_CONTRACT_CALENDAR);
        // _v2check(GENIUS_CONTRACT_TOKEN);
        // _v2check(GENIUS_CONTRACT_MINERS);
        // _v2check(GENIUS_CONTRACT_CALENDAR);

        // Set the Version 2 contracts
        v2genius = IGeniusPublic(GENIUS_CONTRACT_TOKEN);
        v2miners = IMinersMigrationAccess(GENIUS_CONTRACT_MINERS);
        v2calendar = ICalendarPublic(GENIUS_CONTRACT_CALENDAR);

// TODO: we need a way to verify that each of these contracts are provably the
// expected contract.  I suggest we call a function known to be in the contract.
//
// BUT DO WE REALLY NEED THIS???
//
// Example:
// v2genius.totalSupply()
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Someone believes that interfaces are stored as 'address'.
    // https://ethereum.stackexchange.com/questions/112260/how-much-storage-is-required-to-store-an-interface

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    IGeniusV1 public immutable v1genius;
    IMinersV1 public immutable v1miners;
    ICollateralVaultV1 public immutable v1cv;

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    IGeniusPublic public immutable v2genius;
    IMinersMigrationAccess public immutable v2miners;
    ICalendarPublic public immutable v2calendar;

    /***************************************************************************
     *
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/

    // NOTE: only the Genius Treasury has a balance >18 Billion (uint64).
    // 72 bits (max 4.7 Trillion GENI) will be the balance storage.
    event TokensUpgraded(address account, uint72 userBalance);
    event PreExodusTokensRedeemed(address account, uint72 amount);

// TODO: implement the upgrade/unlock event logs to show the offset and length
// of Miners that were upgraded/unlocked.
    event MinersUpgraded(address owner, uint16 offset, uint16 length);
    event MinersUnlocked(address owner, uint16 offset, uint16 length);

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

    struct GlobalStorage {
        // If the Migration must be aborted due to a serious flaw discovered,
        // then the Genius Grantor specifying this will be the community's only
        // hope!  Either way, everyone must still wait until the migration
        // deadline until they are permitted to begin testing Genius v2 miners.
        bool abort;
        uint16 abortDay;
    }

    /***************************************************************************
     *
     * PUBLIC ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    GlobalStorage public global;

    // For miners that are listed as "upgraded", they are able to have their V2
    // functionality "unlocked" on/after the Deadline Day.
    mapping(address => mapping(uint256 => uint256)) public upgraded;

    /***************************************************************************
     *
     * INTERNAL ACCESS STATE DATA
     *
     * This is state data from Genius v1 that will be re-used for Genius v2.
     * This section is meant to help the developer understand what legacy data
     * we will re-use and is compatible with Genius v1.  Compatibility does not
     * matter; however, being aware of how the state data changes (or does not
     * change) is useful.
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

    modifier onlyBeforeDeadline {
        if (currentGeniusDay() >= EXODUS_DEADLINE_DAY ||
            global.abort)
        {
            revert EDeadlineReached();
        }
        _;
    }

    /**
     * @dev only on/after the migration deadline.  Daily summaries must be done.
     */
    modifier onlyOnAfterDeadline {
        // STEP 1: fail if any Genius days need to be summarized
        //
        // If the latest summarized Genius Day is less than the current Genius
        // day, then we must summarize the days until they are caught-up ;(  So
        // let's do the user a solid and revert with an error that let's them
        // know that the Days must be summarized before upgrading.  And you wish
        // to save them all the gas.
        if (v2calendar.geniusDay() < currentGeniusDay()) {
            revert EMustSummarizeDays();
        }

        // STEP 2: fail if the deadline has not been reached
        if (currentGeniusDay() < EXODUS_DEADLINE_DAY) {
            revert EWaitUntilDeadline();
        }

        _;
    }

// TODO: upon project completely, if this is still unused, delete it! :)
// Besides, shouldn't something like this go into GeniusCore so that all Genius
// contracts can use it?
//
//    modifier onlyGrantor {
//        if (msg.sender != v2genius.grantor()) {
//            revert ERequiresGrantor();
//        }
//        _;
//    }

// TODO: upon project completely, if this is still unused, delete it! :)
// Besides, shouldn't something like this go into GeniusCore so that all Genius
// contracts can use it?
//
//    modifier onlyWhenAborted {
//        if (!global.abort) {
//            revert EMustAbortFirst();
//        }
//        _;
//    }

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev Signals to abort the v2 Migration.  Only callable by the v2 Grantor
     * before the deadline.
     */
    function orderAbort() external onlyBeforeDeadline {
        if (msg.sender != v2genius.grantor()) {
            revert ERequiresGrantor();
        }
        global = GlobalStorage({
            abort: true,
            abortDay: uint16(currentGeniusDay())
        });
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev instead of the UI calling upgraded(owner, miner key) one-at-a-
     * time, the UI can use this view to get a batch of miners to see if they
     * had been upgraded.
     */
    function upgradedBatch(address owner, uint256 offset, uint256 length)
        external view returns(uint256[] memory keys)
    {
        uint256 i;
        do {
            keys[i] = upgraded[owner][i + uint256(offset)];
            unchecked { ++i; }
        } while(i < length);
    }

    /**
     * @dev upgrades all of an account's Genius v1 tokens.
     */
// TODO: discuss:
// should we even allow a regular approval? or only permit?
// can the userBalance be taken out as a parameter and just assumed to be the balance when they instantiate
// the UI call?  The worst that could happen is--before calling this function--the balance changes and the
// UI is not aware of it...then the user's tx will fail...right?  I'm not sure.  Need help.
    function upgradeTokens(uint256 userBalance, uint8 v, bytes32 r, bytes32 s)
        external nonReentrant onlyBeforeDeadline
    {
// TODO:  Notice that there are 3 CCCs here!!!  Instead, we should just call 1 function:
// _v2genius.exodusTokens();
// then emit the log TokensUpgraded :)
// ...and no need for a Permit!:)

        IGeniusPublic(address(v1genius)).permit(
            msg.sender, address(this), userBalance, 30 minutes, v, r, s);
        //v1genius.permit(msg.sender, address(this), userBalance, deadline, v, r, s);

        IGeniusPublic(address(v1genius)).transferFrom(
            msg.sender, address(this), userBalance);

        // Genius v2's "exodus receiver" will mint the tokens
        IGeniusMigrationAccess(address(v2genius)).exodus(
            msg.sender, userBalance);

        emit TokensUpgraded(msg.sender, uint72(userBalance));
    }

    /**
     * @dev upgrades a single miner
     */
    function upgradeMiner(uint256 minerKey) external onlyBeforeDeadline {
        // Only upgrade a Miner when it is eligible by the following specifics:
        //      auctioned == false
        //      ended == 0
        //      startDay < deadline
        //      end day >= deadline
        //
        // NOTE: if exodus were possible from v1, then the Miner can still be
        // upgraded for migration regardless of the status of `exodus`.
        LibGenius.LegacyMiner memory miner = v1miners.minerStore(
            msg.sender, minerKey);

        if (
            miner.auctioned == false &&
            miner.ended == 0 &&
            miner.startDay < EXODUS_DEADLINE_DAY &&
            miner.startDay + miner.promiseDays >= EXODUS_DEADLINE_DAY
        ) {
            upgraded[msg.sender][minerKey] = 1;
        }
        else {
            revert ECannotUpgradeMiners();
        }

        emit MinersUpgraded(msg.sender, uint16(minerKey), 1);
    }

    /**
     * @dev upgrades the user's miners by the batch
     *
     * uint16  offset   --> data [ 15:  0]
     * uint16  length   --> data [ 31: 16]
     */
// TODO: packed calls will be ONLY if more than 1 parameter is saved.
// data
    function upgradeMinersBatch(uint256 offset, uint256 length) external onlyBeforeDeadline {
        uint256 eligible;
        uint256 i;
        do {
            LibGenius.LegacyMiner memory m = v1miners.minerStore(
                msg.sender,
                i + offset
            );

            if (
                m.auctioned == false &&
                m.ended == 0 &&
                m.startDay < EXODUS_DEADLINE_DAY &&
                m.startDay + m.promiseDays >= EXODUS_DEADLINE_DAY
            ) {
                // i + offset
                upgraded[msg.sender][i + offset] = 1;
                eligible = 1;
            }

            unchecked { ++i; }
        } while(i < length);

        if (eligible == 0) {
            revert ECannotUpgradeMiners();
        }

        emit MinersUpgraded(msg.sender, uint16(offset), uint16(length));
// TODO: uncomment if we'll have the offset and length emitted
//            msg.sender,
//            // offset parameter
// NOTE: just case uint16 if the bigger bits get chopped off automatically ;x
//            uint16(uint32(data) & 0x0000ffff),
//            // length parameter
//            uint16((uint32(data) & 0xffff0000) >> 16)
//        );
    }

    /**
     * @dev registers all existing Miners to be unlocked on/after the deadline.
     */
    function upgradeAllMiners() external onlyBeforeDeadline {
// TODO: Why not save gas by asking the Miners contract if the miner can be registered?  There will be no
// need to pay for the memory gas.
        LibGenius.LegacyMiner[] memory miners = v1miners.getMiners(msg.sender);
        uint256 eligible;

        // miners.length is not cached because the value is already in memory.
        uint256 i;
        do {
            LibGenius.LegacyMiner memory m = miners[i];

            if (
                m.auctioned == false &&
                m.ended == 0 &&
                m.startDay < EXODUS_DEADLINE_DAY &&
                m.startDay + m.promiseDays >= EXODUS_DEADLINE_DAY
            ) {
                upgraded[msg.sender][i] = 1;
                eligible = 1;
            }

            unchecked { ++i; }
        } while(i < miners.length);

        if (eligible == 0) {
            revert ECannotUpgradeMiners();
        }

        emit MinersUpgraded(msg.sender, 0, uint16(miners.length));
    }

    /**
     * @dev unlocks a single miner's Genius v2 features.
     *
     * uint16  offset           --> data [ 15:  0]
     * address registeredUser   --> data [175: 16]
     */
    function unlockMiner(uint256 data) external onlyOnAfterDeadline {
        LibGenius.LegacyMiner memory miner = v1miners.minerStore(
            msg.sender,
            uint256(uint16(data))
        );

        if (
            // Users who failed to register their miner cannot unlock.
            // Likewise, when the end user unlocks their miners, then this
            // upgraded mapping will be deleted so that the end user cannot
            // unlock the miner again.
            upgraded[msg.sender][uint256(uint16(data))] == 1 &&
            // Users who auctioned their miner cannot Unlock
            miner.auctioned == false &&
            // Users who ended their miner early cannot Unlock
            miner.ended == 0
        ) {
            // STEP 1: Unlock the Miner by converting the v1 Miner data to the
            // new v2 data.
            LibGenius.Miner memory newMiner = _unlockV2(
                // the registered user
                address(uint160(data >> 16)),
                // Miner Index
                uint256(uint16(data)),
                miner
            );

            // STEP 2: Clean up for that gas rebate
            delete upgraded[msg.sender][uint256(uint16(data))];

            // FINALLY: Add the miners to storage.  This functionality is
            // expected to also update all of the accounting for us.  Yay.
            IMinersMigrationAccess(v2miners).exodusAddMiner(
                msg.sender,
                // the registered user
                address(uint160(data >> 16)),
                newMiner
            );
        }
        else {
            revert EMinerUnlockFailed();
        }

        emit MinersUnlocked(msg.sender, uint16(data), 1);
    }

    /**
     * @dev registers user's miners by the batch
     *
     * uint16  offset           --> data [ 15:  0]
     * uint16  length           --> data [ 31: 16]
     * address registeredUser   --> data [191: 32]
     */
// TODO: test that this actually does less gas than spelling out the parameters =X
struct PackedUnlockMinersBatch {
    uint16 offset;
    uint16 length;
    address registeredUser;
}

    function unlockMinersBatch(PackedUnlockMinersBatch calldata packed)
        external nonReentrant onlyOnAfterDeadline
    {
        LibGenius.Miner[] memory newMiners = new LibGenius.Miner[](packed.length);
        uint256 eligible;

        // STEP 1: unlock the batch of eligible miners
        // for i; i < length;
        uint256 i;
//        for (uint256 i; i < uint256(uint32(data) >> 16); ) {
        do {
            LibGenius.LegacyMiner memory miner = v1miners.minerStore(
                msg.sender,
                // miner index = i + offset
                i + uint256(packed.offset)
            );

            if (
                // miner index = i + offset
                upgraded[msg.sender][i + uint256(packed.offset)] == 1 &&
                miner.auctioned == false &&
                miner.ended == 0
            ) {
                // STEP 2: Unlock the Miner
                newMiners[i] = _unlockV2(
                    // the registered user
//                    address(uint160(data >> 32)),
                    packed.registeredUser,
                    i + uint256(packed.offset),
                    miner
                );

                // STEP 3: Clean up for that gas rebate
                // miner index = i + offset
                delete upgraded[msg.sender][i + uint256(packed.offset)];
                eligible = 1;
            }
            unchecked { ++i; }
        } while(i < packed.length);

        if (eligible == 0) {
            revert ECannotUnlockMiners();
        }

        // FINALLY: Add the miners to storage.
        IMinersMigrationAccess(v2miners).exodusBatchAddMiners(
            msg.sender,
            packed.registeredUser,
            newMiners
        );

        emit MinersUnlocked(msg.sender, packed.offset, packed.length);
    }

    /**
     * @dev Unlocks the user's Miners that were previously registered.
     * @param  registeredUser is set to address(0) if no registered user will be
     *         set, yet.  However, keep in mind that if a registered user is
     *         already set for the Mining account, then this parameter will be
     *         ignored.
     */
    function unlockAllMiners(address registeredUser)
        external nonReentrant onlyOnAfterDeadline
    {
        LibGenius.LegacyMiner[] memory miners = v1miners.getMiners(msg.sender);
        LibGenius.Miner[] memory newMiners = new LibGenius.Miner[](miners.length);
        uint256 eligible;

        // STEP 1: unlock all of the upgraded miners
        // miners.length will not be cached because it is already in memory
        uint256 i;
//        for (uint256 i; i < miners.length; ) {
        do {
            LibGenius.LegacyMiner memory m = miners[i];

            if (
                upgraded[msg.sender][i] == 1 &&
                m.auctioned == false &&
                m.ended == 0
            ) {
                // STEP 2: Unlock the Miner
                newMiners[i] = _unlockV2(registeredUser, i, m);

                // STEP 3: Clean up for that gas rebate
                delete upgraded[msg.sender][i];
                eligible = 1;
            }
            unchecked { ++i; }
        } while(i < miners.length);

        if (eligible == 0) {
            revert ECannotUnlockMiners();
        }

        // FINALLY: Add the miners to storage.
        IMinersMigrationAccess(v2miners).exodusBatchAddMiners(
            msg.sender, registeredUser, newMiners);

        emit MinersUnlocked(msg.sender, 0, uint16(miners.length));
    }

// TODO: discuss!  Should we always allow the Grantor to order for an "abort"?  This would be like the Grantor
// telling everyone that they can redeem v2 for v1 tokens if they "want to go back" because of some serious flaw
// discovered...  likewise, when the Grantor aborts, can users with unlocked miners get their v1 tokens back
// upon POE?
//
//      -> No.  Unlocked Miners cannot get back their v1 tokens.
//
// I do not believe there is a perfect solution to allow anyone to get back their v1 tokens.  I believe the best
// we can do is only allow tokens to be converted on a first-come, first-serve basis.  Here's why:
//
//      -> All users will still have their v1 miners.
//      -> The only people who lost v1 tokens are people who converted their v1 tokens to v2.
//
// The safest thing anyone can do in case SHTF is allocate all of their v1 tokens into Miners and then register
// the miners to be migrated.  The end day for the Miners should be the deadline day so that everyone will have
// v1 and v2 tokens on the deadline day.

    /**
     * @dev redeems Genius v2 tokens for Genius v1 tokens
     *
     * @param amount  of Genius v2 tokens to exchange for v1.
     */
    function redeemTokens(uint256 amount) external nonReentrant {
        if (!global.abort) {
            revert EMustAbortFirst();
        }

        // STEP 1: set the maximum number of tokens the end user can redeem.
        // This is equal to the balance of v1 tokens held within this contract.
        {
            uint256 maxTokens = ERC20(address(v1genius)).balanceOf(
                address(this));

            if (amount > maxTokens) {
                amount = maxTokens;
            }
        }

        // STEP 2: receive user's v2 tokens to this contract
        ERC20(address(v2genius)).transferFrom(msg.sender, address(this), amount);

        // STEP 3: return v1 tokens to the user
        ERC20(address(v1genius)).transfer(msg.sender, amount);

        emit PreExodusTokensRedeemed(msg.sender, uint72(amount));
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev checks if the contract is exactly version 2.
     * @param _contractToCheck is the contract to check if it's version 2.
     */
    function _v2check(address _contractToCheck) internal view {
        if (_contractToCheck == address(0)) {
            revert ENullAddress();
        }

        try IGeniusMigrationAccess(_contractToCheck).VERSION()
            returns(uint8 version)
        {
            if (version != 2) {
                revert EInvalidGenius();
            }
        }
        catch {
            revert EInvalidGenius();
        }
    }

    function _unlockV2(
        address registeredUser,
        uint256 minerKey,
        LibGenius.LegacyMiner memory miner
    ) internal returns(LibGenius.Miner memory) {
        return LibGenius.Miner({
            state: LibGenius.MinerState({
                era: false,
                exodus: false,
                allowReserved: false,
                lemClaimed: miner.rsPremiumDay > 0,
                nonTransferable: false,
                ruAccess: (registeredUser != address(0)),
                auction: false,
                guaranteed: false
            }),

            genius: miner.genius,
            promiseDays: miner.promiseDays,

            share: LibGenius.MinerShare({
                amount: miner.shares,
                beneficiary: false,
                coAccess: false,
                released: false,
                credit: miner.creditIssueRate > 0,
                policy: miner.policy
            }),

            startDay: miner.startDay,
            eraStart: 0,
            premiumStart: uint256(uint32(
                miner.premiumStart / PREMIUM_NEW_CONVERSION)),

            reserved: LibGenius.MinerReserved({
                rsPremiumDay: miner.rsPremiumDay,
// TODO: set creation data
                creation: 0,
                reserved: 0
            }),

            credit: LibGenius.MinerCredit({
                collateral: miner.creditIssueRate > 0
                    ? v1cv.minerCollateralToken(msg.sender, minerKey)
                    : address(0),
                creditIssueRate: miner.creditIssueRate
            })

        });
    }
}
