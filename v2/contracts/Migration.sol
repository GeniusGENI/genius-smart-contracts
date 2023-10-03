// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023. All Rights Reserved.
pragma solidity ^0.8.4;
import "./GeniusCore.sol";
import "./GeniusLib.sol";

/*******************************************************************************
 *
 * Genius Migration
 *
 * This contract manages the migration of contract state data from Genius v1 to
 * Genius v2.  The intention is that this Migration contract is deployed in the
 * following order:
 *
 *      1. EOA deploys this Migration contract to mainnet.
 *      2. Vanity EOAs deploy the Genius v2 contracts, specifying this contract
 *         address as the "migration" contract in each Genius v2 contract's
 *         constructor.
 *      3. After the EOA confirms that each v2 contract was deployed properly,
 *         the EOA calls the "ownerSetUpgradeContracts" to set each Genius v2
 *         contract.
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

error EDeadlineReached();
error EWaitUntilDeadline();

// TODO: only use this error if we do single miner registrations -- and we should!  because it's expensive!
//error EMinerRegistrationIneligible();
// TODO: only use this error if we do single miner upgrades -- and we should!  because it's expensive!
//error EMinerUpgradeIneligible();
// ^-- maybe we can make the gas worth it?  For example, if we give out 1 Billion GENI (and it comes from
// the hexodus supply remaining), then we eh... then that might be worth the gas for people? :D
// But then we gotta remember that they may be able to redeem those v2 tokens for v1 tokens later...

//error ECannotUpgradeMiners;     // not used yet
//error ECannotRegisterMiners;    // not used yet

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
    function minerStore(address owner, uint256 minerIndex) external view
        returns(GeniusLib.LegacyMiner memory);

    function minerStoreLength(address owner) external view returns(uint256);

    function getMiners(address owner) external view
        returns(GeniusLib.LegacyMiner[] memory);
}

// Interface for v2 Miners privileged function access
interface IMinersMigrationAccess {
    function migrationAddMiners(address owner, GeniusLib.Miner[] calldata miners)
        external;
}

interface ICollateralVaultV1 {
// TODO: for v2's interface, is it better on gas to do uint96? ;x  less memory...
    function minerCollateralToken(address owner, uint256 minerIndex) external
        returns(address);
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
uint256 constant MIGRATION_DEADLINE_DAY = 554;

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
    constructor(
        address _v1genius,
        address _v1miners,
        address _v1cv
    ) {
        // Set version 1 and version 2 contracts
        if (GENIUS_ENVIRONMENT == ENV_MAINNET) {
            // This will ignore the parameters passed during construction.
            v1genius = IGeniusV1(V1_GENIUS_TOKEN_CONTRACT);
            v1miners = IMinersV1(V1_GENIUS_MINERS_CONTRACT);
            v1cv = ICollateralVaultV1(V1_GENIUS_COLLATERAL_VAULT_CONTRACT);

            // Set Version 2 and check whether Version 2 contracts are valid.
            // Here, we will add an additional check (other than the library)
            // because we need to know if these are indeed Genius v2 contracts.
            // These checks will revert if there's an issue.
            GeniusLib.checkForGenius(GENIUS_TOKEN_CONTRACT);
            GeniusLib.checkForGenius(GENIUS_MINERS_CONTRACT);
            GeniusLib.checkForGenius(GENIUS_CALENDAR_CONTRACT);
            _v2check(GENIUS_TOKEN_CONTRACT);
            _v2check(GENIUS_MINERS_CONTRACT);
            _v2check(GENIUS_CALENDAR_CONTRACT);

            // Set the Version 2 contracts
            v2genius = GeniusLib.IGeniusPublic(GENIUS_TOKEN_CONTRACT);
            v2miners = IMinersMigrationAccess(GENIUS_MINERS_CONTRACT);
            v2calendar = GeniusLib.ICalendarPublic(GENIUS_CALENDAR_CONTRACT);

            // TODO: we need a way to verify that each of these contracts are
            // provably the expected contract.  I suggest we call a function that we
            // know is the contract.
            //
            // BUT DO WE REALLY NEED THIS???
            //
            // Example:
            // v2genius.totalSupply()
        }
        else if (GENIUS_ENVIRONMENT == ENV_TESTNET) {
            // TODO: Use the GeniusCore contract constants once the official
            // Genius v1 is deployed to testnets.
            //
            // TODO: before launch, test this code during a testnet run, as if
            // it were mainnet, to ensure this functionality works properly.
            //
            // Or, Johnathan: have the deploy scripts' test suite do this?
            v1genius = IGeniusV1(_v1genius);
            v1miners = IMinersV1(_v1miners);
            v1cv = ICollateralVaultV1(_v1cv);

            // TODO: Johnathan

            // Set Version 2 and check whether Version 2 contracts are valid.
            // Here, we will add an additional check (other than the library)
            // because we need to know if these are indeed Genius v2 contracts.
            // These checks will revert if there's an issue.
//            GeniusLib.checkForGenius(...);
//            GeniusLib.checkForGenius(...);
//            GeniusLib.checkForGenius(...);
//            _v2check(...);
//            _v2check(...);
//            _v2check(...);

            // TODO: Johnathan

            // Set the Version 2 contracts
//            v2genius = GeniusLib.IGeniusPublic(...);
//            v2miners = IMinersMigrationAccess(...);
//            v2calendar = GeniusLib.ICalendarPublic(...);
        }
        else {
            // Environment is assumed to be ENV_HARDHAT.
            // TODO: Johnathan, work your magic here :)  Set the contracts as
            // they are determined with the hardhat addresses.

            // Version 2
            // TODO: set these contracts the same exact way in the prior
            // conditional scope.  This way, we know that the code is working
            // properly.
        }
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
    GeniusLib.IGeniusPublic public immutable v2genius;
    IMinersMigrationAccess public immutable v2miners;
    GeniusLib.ICalendarPublic public immutable v2calendar;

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

    // TODO: Johnathan
    // Will these even be useful?
    // Please mark the event variables that you want to be indexed.
    //
    // modify as you see useful for the interface
    event MigrationAbort(uint16 abortDay);

    // NOTE: only the Genius Treasury has a balance >18 Billion (uint64).
    // 72 bits (max 4.7 Trillion GENI) will be the balance storage.
    event TokensUpgraded(address account, uint72 userBalance);

    // TODO: Johnathan
    // Is the 'owner' all we want?  I think so... I cannot imagine how having
    // the miner index and/or total number of miners will matter for the UI :)
    event MinersRegistered(address owner);//, uint16 offset, uint16 total);
    event MinersUpgraded(address owner);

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

    // TODO: Does creating/accessing cost less gas if this is internal? :D
    // it may not matter (if the write/read/update gas is the same) since the UI
    // should know whether the address/index is registered already...
    mapping(address => mapping(uint256 => bool)) public registration;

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
        if (GeniusLib.currentGeniusDay() >= MIGRATION_DEADLINE_DAY ||
            global.abort)
        {
            revert EDeadlineReached();
        }
        _;
    }

    modifier onlyGrantor {
        if (msg.sender != v2genius.grantor()) {
            revert ERequiresGrantor();
        }
        _;
    }

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev Signals to abort the v2 Migration.  Only callable by the v2 Grantor.
     */
    function orderAbort() external onlyGrantor onlyBeforeDeadline {
        // The Grantor can only order to abort BEFORE the migration deadline
// TODO: discuss!  Should we always allow the Grantor to order for an "abort"?  This would be like the Grantor
// telling everyone that they can redeem v2 for v1 tokens if they "want to go back" because of some serious flaw
// discovered...  likewise, when the Grantor aborts, can users with upgraded miners get their v1 tokens back
// upon POE?
//
//      -> No.  Upgraded Miners cannot get back their v1 tokens.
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

        global = GlobalStorage({
            abort: true,
            abortDay: uint16(GeniusLib.currentGeniusDay())
        });
        emit MigrationAbort(uint16(GeniusLib.currentGeniusDay()));
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev instead of the UI calling registration(owner, miner key) one-at-a-
     * time, the UI can use this view to get a batch of miners to see if they
     * had been registered.
     */
    function registrationBatch(address owner, uint256 offset, uint256 length)
        external view returns(uint16[] memory)
    {
// TODO: Johnathan, heads up!  remove this TODO if you agree to this view being created, and if you will
// also implement it in the UI and find it useful... ask me in a meeting if you have any questions about
// this! :)
        uint16[length] keys;
        for (uint256 i; i < length; ) {
            keys[i] = registration[owner][i + offset];
            unchecked { ++i; }
        }
        return keys;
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
        external nonReentrant
    {
        if (GeniusLib.currentGeniusDay() >= MIGRATION_DEADLINE_DAY ||
            global.abort)
        {
            revert EDeadlineReached();
        }

        GeniusLib.IGeniusPublic(address(v1genius)).permit(
            msg.sender, address(this), userBalance, 30 minutes, v, r, s);
        //v1genius.permit(msg.sender, address(this), userBalance, deadline, v, r, s);

        GeniusLib.IGeniusPublic(address(v1genius)).transferFrom(
            msg.sender, address(this), userBalance);

        // Genius v2's "exodus receiver" will mint the tokens
        v2genius.exodus(msg.sender, userBalance);

        emit TokensUpgraded(msg.sender, uint72(userBalance));
    }

    function registerMiner(uint256 minerIndex) external {
        if (GeniusLib.currentGeniusDay
    }

    /**
     * @dev registers user's miners by the batch
     *
     * uint16  offset   --> data [ 15:  0]
     * uint16  length   --> data [ 31: 16]
     */
    function registerMinersBatch(uint256 data) external {
        // STEP 1: revert if we reached the deadline day.
        if (GeniusLib.currentGeniusDay() >= MIGRATION_DEADLINE_DAY ||
            global.abort)
        {
            revert EDeadlineReached();
        }

        // STEP 2: only register Miners that are eligible.
        // auctioned = False
        // ended = 0
        // startDay < deadline
        // startDay + promiseDays >= deadline
        // (if exodus were possible to be True, then the Miner can still be
        // registered for migration.)

        for (
            // offset of the first miner to read within this batch
            uint256 i;
            // the number of of miners (length) to read for this batch
            i < uint256((uint32(data) & 0xffff0000) >> 16);
        ) {
            GeniusLib.LegacyMiner memory m = v1miners.minerStore(
                msg.sender,
                // i + offset
//                i + uint256(uint32(data) & 0x0000ffff)
// TODO: if uint16 chops off the larger bits (as assumed), then keep this functionality and remove
// this TODO.  If it does not, then keep the line of code (above).
                i + uint256(uint16(data))
            );

            if (
                m.auctioned == false &&
                m.ended == 0 &&
                m.startDay < MIGRATION_DEADLINE_DAY &&
                m.startDay + m.promiseDays >= MIGRATION_DEADLINE_DAY
            ) {
                // i + offset
//                registration[msg.sender][i + uint256(uint32(data) & 0x0000ffff)]
// TODO: if uint16 chops off the larger bits (as assumed), then keep this functionality and remove
// this TODO.  If it does not, then keep the line of code (above).
                registration[msg.sender][i + uint256(uint16(data))]
                    = true;
            }
            unchecked { ++i; }
        }

        emit MinersRegistered(msg.sender);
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
     * @dev registers all existing Miners to be upgraded on/after the deadline.
     */
    function registerMiners() external {
// TODO: we should inform users that registering their miners is going to be expensive...
// ...and so is upgrading them :( !  Perhaps we can have a "scholarship" to give people funds to do this?
// for example, we can give people "shill work" to do...  and in exchange, they get gas moneyz <3

// TODO: we should have a function where the end user can specify a single Miner's index or specify
// an entire range.  For example: offset, total.  if total = 0, then read ALL.  If total = 1, then
// read only 1.  If total + offet > length, then only read until length...
        // NOTE: some accounts have 100's of miners... yeaaa...
        // So should we also allow a method that only registers a range of certain miner indexes?

        // STEP 1: revert if we reached the deadline day.
        if (GeniusLib.currentGeniusDay() >= MIGRATION_DEADLINE_DAY ||
            global.abort)
        {
            revert EDeadlineReached();
        }

        // STEP 2: only register Miners that are eligible.
        // auctioned = False
        // ended = 0
        // startDay < deadline
        // startDay + promiseDays >= deadline
        // (if exodus were possible to be True, then the Miner can still be
        // registered for migration.)

        GeniusLib.LegacyMiner[] memory miners = v1miners.getMiners(msg.sender);
        // miners.length is not cached because the value is already in memory.
        for (uint256 i; i < miners.length; ) {
            // TODO: is gas saved by using `m` instead of `miners[i]`?
            GeniusLib.LegacyMiner memory m = miners[i];
            if (
                m.auctioned == false &&
                m.ended == 0 &&
                m.startDay < MIGRATION_DEADLINE_DAY &&
                m.startDay + m.promiseDays >= MIGRATION_DEADLINE_DAY
            ) {
                registration[msg.sender][i] = true;
            }
            unchecked { ++i; }
        }

// TODO: IMPLEMENTATION
// need to move the Miners' Genius to the Miners contract.
            // FINALLY: move the allocated miner tokens from this Migration
            // contract to the v2 Miners contract.  The allocated amount of tokens.
// TODO: WAIT!!! discuss how this accounting will work!!  shouldn't these tokens be minted? :|
// Here are our options...
//      1. With each Registration, do we really need tokens locked up into the Miners contract?
//      2. For the "upgrade", shall we mint the locked up tokens?  This will have to be special
//          functionality for the Genius token contract...
            IGeniusPublic(address(v2genius)).transfer(
                address(v2miners), minersTotalGenius);

// TODO: uncomment and remove the first 'emit' if we'll have the offset and length logged
        emit MinersRegistered(msg.sender);//, 0, uint16(miners.length));
//        emit MinersRegistered(msg.sender, 0, uint16(miners.length));
    }

    /**
     * @dev registers user's miners by the batch
     *
     * uint16  offset           --> data [ 15:  0]
     * uint16  length           --> data [ 31: 16]
     * address registeredUser   --> data [191: 32]
     */
    function upgradeMinersBatch(uint256 data) external nonReentrant {
        // STEP 0: fail if any Genius days need to be summarized
        uint256 cgd = GeniusLib.currentGeniusDay();
        if (v2calendar.geniusDay() < cgd) {
            // TODO: UI ask user if they want to do the summary?
            revert EMustSummarizeDays();
        }

        // STEP 1: revert if today is the deadline
        if (cgd < MIGRATION_DEADLINE_DAY) {
            revert EWaitUntilDeadline();
        }

        // STEP 2: upgrade the batch of eligible miners
        // for i; i < length;
// TODO: these uint32(data) are assuming that casting down simply ignores the higher bits...
// HELP: does casting work like this?  Need to research... and leave the answer here in a NOTE :)
        for (uint256 i; i < uint256((uint32(data) & 0xffff0000) >> 16); ) {
            GeniusLib.LegacyMiner memory miner = v1miners.minerStore(
                msg.sender,
                // miner index = i + offset
                i + uint256(uint16(data))
            );

            if (
                // Users who failed to register their miner cannot upgrade.
                // Likewise, when the end user upgrades their miners, then this
                // registration mapping will be deleted so that the end user
                // cannot upgrade the miner again.
                // miner index = i + offset
                registration[msg.sender][i + uint256(uint16(data))] &&
                // Users who auctioned their miner cannot Upgrade
                m.auctioned == false &&
                // Users who ended their miner early cannot Upgrade
                m.ended == 0
            ) {
                // STEP 3: Upgrade the Miner by converting the v1 Miner data to
                // the new v2 data.
                GeniusLib.Miner memory newMiner = _upgradeLegacyMiner(
                    // the registered user
                    address(uint160(data >> 32)),
                    miner
                );

                // STEP 4: Clean up for that gas rebate
                // miner index = i + offset
                delete registration[msg.sender][i + uint256(uint16(data))];

                // FINALLY: Add the miners to storage.  This functionality is
                // expected to also update all of the accounting for us.  Yay.
                IMinersMigrationAccess(v2miners).migrationAddMiners(
                    msg.sender,
                    // the registered user
                    address(uint160(data >> 32)),
                    newMiner
                );
            }
            unchecked { ++i; }
        }

// TODO: update this if we're going to log the offset and number of miners
        emit MinersUpgraded(msg.sender);
    }

    /**
     * @dev Upgrades the user's Miners that were previously registered.
     * @param  registeredUser is set to address(0) if no registered user will be
     *         set, yet.  However, keep in mind that if a registered user is
     *         already set for the Mining account, then this parameter will be
     *         ignored.
     */
    function upgradeMiners(address registeredUser) external nonReentrant {
// TODO: gas savings pointers
// - Specify an offset and length for miners.
// - If only 1 miner is being upgraded at a time, then call a different function
// - Make a separate external call for extra parameters, such as registered user
// - implement miner IDs as a parameter (array calldata) ?  This would be like a
//   batch call.

        // TODO
        // NOTE: some accounts have 100's of miners... yeaaa...
        // So should we also allow a method that only upgrades a range of certain miner indexes?

        // STEP 0: VERY IMPORTANT!!!
        // If the latest summarized Genius Day is less than the current Genius
        // day, then we must summarize the days until they are caught-up ;(  So
        // let's do the user a solid and revert with an error that let's them
        // know that the Days must be summarized before upgrading.  And you wish
        // to save them all the gas.

        // Extra scope used to prevent stack too deep.  If that will be the case
        // then we may as well just call the GeniusLib function twice.
        //{
        uint256 cgd = GeniusLib.currentGeniusDay();
        if (v2calendar.geniusDay() < cgd) {
            // TODO: UI ask user if they want to do the summary?
            revert EMustSummarizeDays();
        }

        // STEP 1: revert if today is before the deadline day.  The account must
        // wait until the deadline comes.
        //
        // NOTE: if the Grantor ordered the Migration contract to abort, then it
        // will not prevent people from experimenting and upgrading all of their
        // Miners!
        if (cgd < MIGRATION_DEADLINE_DAY) {
            revert EWaitUntilDeadline();
        }
        //}
        // ^-- end extra scope to prevent stack too deep

// NOTE: we won't need this variable any more.
        // We will need to track the number of miners upgraded, because the
        // Miners contract's GeniusAccount that accounts for the number of
        // Miners must be incremented by this many.
        //
        // TODO: idea - if only 1 contract has access to a certain function,
        // then use a special naming convention to include the calling contract
        // name within the receiving contract's function name.
//        uint256 numberUpgraded;
        GeniusLib.LegacyMiner[] memory miners = v1miners.getMiners(msg.sender);
        GeniusLib.Miner[miners.length] memory newMiners;

        // STEP 2: upgrade all of the eligible miners
        // miners.length will not be cached because it is already in memory
        for (uint256 i; i < miners.length; ) {
            // TODO: is it better on gas to store the array element into `m`?
            GeniusLib.LegacyMiner memory m = miners[i];

            if (
                // Users who failed to register their miner cannot upgrade.
                // Likewise, when the end user upgrades their miners, then this
                // registration mapping will be deleted so that the end user
                // cannot upgrade the miner again.
                registration[msg.sender][i] &&
                // Users who auctioned their miner cannot Upgrade
                m.auctioned == false &&
                // Users who ended their miner early cannot Upgrade
                m.ended == 0
            ) {
                // STEP 3: Upgrade the Miner by converting the v1 Miner data to
                // the new v2 data.
                newMiners[i] = _upgradeLegacyMiner(registeredUser, m);

                // STEP 4: Clean up for that gas rebate
                delete registration[msg.sender][i];
// It looks like we do not need this variable...the miner's contract can figure
// it out.
//                unchecked { ++numberUpgraded; }
            }
            unchecked { ++i; }
        }

        // FINALLY: Add the miners to storage.  This functionality is expected
        // to also update all of the accounting for us.  Yay.
        IMinersMigrationAccess(v2miners).migrationAddMiners(
            msg.sender, registeredUser, newMiners);

// TODO: update this if we're going to log the offset and number of miners
        emit MinersUpgraded(msg.sender);
    }

    /**
     * @dev redeems Genius v2 tokens for Genius v1 tokens
     */
// TODO: discuss
// is there a way that liquidity providers can redeem their v1 if SHTF? @.@
// We may need to allow tokens to do this... FCFS, and only after 1 week of the abort day?
// ...or allow people to redeem anytime after 1 week of abort day *OR* 1 week after the deadline day?
    function redeemTokens() external nonReentrant {
        // TODO: implement restrictions
        _redeemTokens();
    }

    // TODO: discuss
    // Maybe we don't run an "exodus receiver" function, but instead, we have an "abort" function that inspects all v2
    // miners, verifies that they can do POE, marks them as exodus=True, and then transfers GENI v1 to the primary
    // owner's account?
//    function exodusReceiver(address beneficiary, uint256 amountGenitos, ) external nonReentrant {
//        // TODO: discuss
//        // We have a problem.  That problem is that we want to redeem GENI v2 tokens for GENI v1 tokens locked up within
//        // this contract.  It's not that simple because even if all GENI v1 tokens were transferred to this contract,
//        // the amount of available GENI v2 tokens will ultimately grow larger than the "locked up" GENI v1 supply.  This
//        // is because GENI v2 tokens are not only minted from v1 tokens, but they're also minted by summarizing and v2
//        // mining.
//        //
//        // Suggestion:
//        // How about only Advanced Miners that start "before abort day" (or deadline day) and end after "abort day" (or
//        // deadline day) are able to get their v1 back in the amount equal to the Miner's Genius on a FIRST COME, FIRST
//        // SERVE basis?  Those miners must also have the right "state".  Here are all of the parameters necessary:
//        //
//        // 1. Start Day is before the Abort Day or Deadline, and is not 0 (miner didn't exist).
//        // 2. End Day is after the Abort Day or Deadline , and is not 0 (miner didn't exist).
//        // 3. State.collecting = False
//        // 4. State.exodus = False
//        // 5. State.auction = False
//        // 6. Share.credit = False      <-- this miner was created with collateral and NOT possibly Genius v1! :)
//        // 7. First come, first serve.
//        //
//        // Other States to discuss:
//        // 1. State.allowReserve = ?
//        // 2. State.lemClaimed = ?
//        // 3. State.auction = ?
//        // 4. State.guaranteed = ?
//        // 5. Share.policy = ?          <-- This shouldn't matter as long as rewards not scraped and start/end day
//    }

    // TODO: note
    // With Genius v2, having our own standard may break the 'permit' feature.
    // Therefore, make sure there is testing to ensure that the standard permit
    // method works for Genius v2 :)
    //
    // https://soliditydeveloper.com/erc20-permit
    //
    // Hehe, nice one on DAI:
    // https://github.com/makerdao/developerguides/blob/master/dai/how-to-use-permit-function/how-to-use-permit-function.md

    // TODO: suggestion
    // Is it better that once the deadline day is reached, that we burn all of
    // this contract's GENI v2 tokens?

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
            revert GeniusLib.ENullGenius();
        }

        try IGeniusPublic(_contractToCheck).VERSION()
            returns(uint8 version)
        {
            if (version != 2) {
                revert GeniusLib.EInvalidGenius();
            }
        }
        catch {
            revert GeniusLib.EInvalidGenius();
        }
    }

    /**
     * @dev who will be able to redeem their tokens again?
     */
    function _redeemTokens() internal {
// TODO: design and implement
    }

    function _upgradeLegacyMiner(
        address calldata registeredUser,
        GeniusLib.LegacyMiner calldata miner
    ) internal returns(GeniusLib.Miner memory) {
        return GeniusLib.Miner({
            state: GeniusLib.MinerState({
                collecting: false,
                exodus: false,
                allowReserve: false,
                lemClaimed: m.lemClaimDay > 0,
                nonTransferable: false,
// TODO: UI can allow a Registered Miner right here, right now...
                ruAccess: (registeredUser != address(0)),
                auction: false,
                guaranteed: false
            }),

            genius: m.genius,
            promiseDays: m.promiseDays,

            share: GeniusLib.MinerShare({
                amount: m.rewardShares,
// TODO: we can use this 'reserved' flag to silently (without publicly-
// documented knowledge) let things be known that these shares were minted from
// a Miner that was upgraded from v1... do any of you see this flag to possibly
// be useful at all??
//
// With this information, we can prevent V2 Miners from POE-ing (in the event
// that SHTF) to receive V1 tokens.  THEY SHOULD NOT RECEIVE V1 TOKENS BECAUSE
// THEY NEVER BURNED THEM!!!
//
// In other words, w/ this info, only v2 miners that were a result of locking
// up v2 tokens
//
// The idea is that v2 tokens can be redeemed for v1 tokens if the admin calls
// for there to be an "abort".
                reserved: false,
                beneficiary: false,
                coAccess: false,
                released: false,
                credit: m.creditIssueRate > 0,
                policy: m.policy
            }),

            startDay: m.startDay,
            collectStart: 0,
            premiumStart: uint256(uint32(
                m.premiumStart / PREMIUM_NEW_CONVERSION)),

// TODO: hmm, it's going to be pretty rare that we have reserved data...
            reserved: GeniusLib.MinerReserved({
                lemClaimDay: m.lemClaimDay,
                reserved: 0
            }),

// TODO: miner function that adds 'credit' needs to ignore these variables when
// creditIssueRate == 0.
            credit: GeniusLib.MinerCredit({
                collateral: m.creditIssueRate > 0
                    ? v1cv.minerCollateralToken(msg.sender, i)
                    : address(0),
                creditIssueRate: m.creditIssueRate
            })

        });
    }
}
