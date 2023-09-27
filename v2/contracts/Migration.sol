// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023. All Rights Reserved.
pragma solidity ^0.8.4;

/**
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
 */
import "./GeniusCore.sol";
import "./GeniusLib.sol";


// Errors
error EUnauthorized();
error ERequiresGrantor();
error EDeadlineReached();
error EWaitUntilDeadline();
error EMustSummarizeDays();
// TODO: only use this error if we do single miner registrations -- and we should!  because it's expensive!
//error EMinerRegistrationIneligible();
// TODO: only use this error if we do single miner upgrades -- and we should!  because it's expensive!
//error EMinerUpgradeIneligible();
// ^-- maybe we can make the gas worth it?  For example, if we give out 1 Billion GENI (and it comes from
// the hexodus supply remaining), then we eh... then that might be worth the gas for people? :D
// But then we gotta remember that they may be able to redeem those v2 tokens for v1 tokens later...

//error ECannotUpgradeMiners;     // not used yet
//error ECannotRegisterMiners;    // not used yet

// Constants
// TODO: is it better for gas if this is uint16?
    // TODO: should this be uint256?  why?
    // Since the Genius contracts respect the first day as "0" and the UI shows
    // the first day as "1", this deadline will be displayed to Genius users as
    // 1 day higher than the contract constant.
    //
    // Whatever this value is, it must provide ample time (at least 180 days)
    // for users to begin the migration.
uint256 constant MIGRATION_DEADLINE_DAY = 554;

// To convert the v1 Penalty Counter to the v2 Premium, divide by this
uint256 constant PREMIUM_NEW_CONVERSION = 10**8;


// This interface can only be used for Genius v1
interface IGeniusV1 {
    function oaGrantor() external returns(address);
    function oaBeneficiary() external returns(address);
}

interface IMinersV1 {
    function minerStore(address owner, uint256 minerIndex) external view
        returns(GeniusLib.LegacyMiner calldata);
    // ^-- TODO: is it proper to just say "memory" and no variable name? =X
    // ^-- should it be callback?

    function minerStoreLength(address owner) external view returns(uint256);

    function getMiners(address owner) external view
        returns(GeniusLib.LegacyMiner[] calldata);
    // ^-- TODO: is it proper to just say "memory" and no variable name? =X
    // ^-- should it be callback?
}

// Interface for v2 Miners privileged function access
interface IMinersMigrationAccess {
    function migrationAddMiners(address owner, GeniusLib.Miner[] calldata miners)
        external;
}

interface ICollateralVaultV1 {
    // TODO: for v2's interface, is it better on gas to do uint96? ;x
    function minerCollateralToken(address owner, uint256 minerIndex) external
        returns(address);
}


contract Migration is GeniusCore {
    // Structs
    struct GlobalStorage {
        // If the Migration must be aborted due to a serious flaw discovered,
        // then the Genius Grantor specifying this will be the community's only
        // hope!
        bool abort;
        uint16 abortDay;
    }

    struct Global {
        bool abort;
        uint256 abortDay;
    }

// Events
    // TODO: Johnathan
    // will these even be useful?
    event GeniusMigrationAbort();

    // TODO: indexed for account?
    // TODO: only the Genius Treasury has a balance >18 Billion (uint16).  Can
    // their stuff be split up into 2 tx's? ;x  Because remember... if SHTF, the
    // Treasury will not be able to "go back" without creating Miners before the
    // Grantor orders the contract to abort the migration.  There are lots of
    // solutions I see...
    //      -> max 4,444 Billion GENI per token upgrade?  (do a multi call?)
    //      -> just increase the damn userBalance to 72 bits? :D
    // For now, 72 bits (max 4.7 Trillion GENI) will be the one :D
    event GeniusTokensUpgraded(address account, uint72 userBalance);

    // TODO: are the values easily readable from the UI?
    GlobalStorage public global;
    // TODO: Does creating/accessing cost less gas if this is internal? :D
    // it may not matter (if the write/read/update gas is the same) since the UI
    // should know whether the address/index is registered already...
    mapping(address => mapping(uint256 => bool)) public registration;

    // Version 1 contracts -- these are public so they can be verified before
    // setting the Version 2 contracts.
    IGeniusV1 public immutable v1genius;
    IMinersV1 public immutable v1miners;
    ICollateralVaultV1 public immutable v1cv;

    // Version 2 contracts -- public so they can be verified.
    IGeniusPublic public immutable v2genius;
    IMinersMigrationAccess public immutable v2miners;
    ICalendarPublic public immutable v2calendar;

    /**
     * @dev pass the Genius v1 and v2 contract addresses through here.
     */
    constructor(
        address _v1genius,
        address _v1miners,
        address _v1cv
    ) {
        // Set version 1 and version 2 contracts
        if (GENIUS_ENVIRONMENT == ENV_MAINNET) {
            // This will ignore the parameters passed during construction.
            //
            // TODO: before launch, test this code during a testnet run, as if
            // it were mainnet, to ensure this functionality works properly.
            //
            // Or, Johnathan: have the deploy scripts' test suite do this?
            v1genius = IGeniusV1(V1_GENIUS_TOKEN_CONTRACT);
            v1miners = IMinersV1(V1_GENIUS_MINERS_CONTRACT);
            v1cv = ICollateralVaultV1(V1_GENIUS_COLLATERAL_VAULT_CONTRACT);

            // Set Version 2
            // Check whether Version 2 contracts are valid.  Here, we will add an
            // additional check (other than the library) because we need to know if
            // these are indeed Genius v2 contracts.
            _v2genius = GENIUS_TOKEN_CONTRACT;
            _v2miners = GENIUS_MINERS_CONTRACT;
            _v2calendar = GENIUS_CALENDAR_CONTRACT;
            GeniusLib.checkForGenius(_v2genius);
            GeniusLib.checkForGenius(_v2miners);
            GeniusLib.checkForGenius(_v2calendar);
            _v2check(_v2genius);
            _v2check(_v2miners);
            _v2check(_v2calendar);

            // Set version 2 contracts
            v2genius = IGeniusPublic(_v2genius);
            v2miners = IMinersMigrationAccess(_v2miners);
            v2calendar = ICalendarPublic(_v2calendar);

            // TODO: we need a way to verify that each of these contracts are
            // provably the expected contract.  I suggest we call a function that we
            // know is the contract.
            //
            // Example:
            // v2genius.totalSupply()
        }
        else if (GENIUS_ENVIRONMENT == ENV_TESTNET) {
            // Use the constructor parameters
            v1genius = IGeniusV1(_v1genius);
            v1miners = IMinersV1(_v1miners);
            v1cv = ICollateralVaultV1(_v1cv);

<<<<<<< HEAD
        // Set version 1 contracts
        v1genius = IGeniusV1(_v1genius);
        v1miners = IMinersV1(_v1miners);
        v1cv = ICollateralVaultV1(_v1cv);

        // This "owner" will be the only one capable of calling the owner
        // functions, which all begin with "owner".
        owner = msg.sender;
    }

    /**
     * @dev sets the Genius Upgraded contracts
     */
    function ownerSetUpgradeContracts(
        address _v2genius,
        address _v2miners,
        address _v2calendar
    ) external {
<<<<<<< HEAD
=======
        if (msg.sender != owner) {
            revert EUnauthorized();
=======
            // Version 2
>>>>>>> dc17f9f776c66b0a0569dddc199c44516a44894f
        }
        else {
            // Environment is assumed to be ENV_HARDHAT.
            // TODO: Johnathan, work your magic here :)  Set the contracts as
            // they are determined with the hardhat addresses.

<<<<<<< HEAD
>>>>>>> 9822687084ce90ff50b1c44391b69be7bb9f2bbc
        // Check whether Version 2 contracts are valid.  Here, we will add an
        // additional check (other than the library) because we need to know if
        // these are indeed Genius v2 contracts.
        GeniusLib.checkForGenius(_v2genius);
        GeniusLib.checkForGenius(_v2miners);
        GeniusLib.checkForGenius(_v2calendar);
        __v2check(_v2genius);
        __v2check(_v2miners);
        __v2check(_v2calendar);

        // Set version 2 contracts
        v2genius = IGeniusPublic(_v2genius);
        v2miners = IMinersMigrationAccess(_v2miners);
        v2calendar = ICalendarPublic(_v2calendar);

        // TODO: we need a way to verify that each of these contracts are
        // provably the expected contract.  I suggest we call a function that we
        // know is the contract.
        //
        // Example:
        // v2genius.totalSupply()
=======
            // Version 2
            // TODO: set these contracts the same exact way in the prior
            // conditional scope.  This way, we know that the code is working
            // properly.
        }
>>>>>>> dc17f9f776c66b0a0569dddc199c44516a44894f
    }

    /**
     * @dev Signals to abort the v2 Migration.  Only callable by the v2 Grantor.
     */
    function orderAbort() external {
        // NOTE: if the Grantor has already aborted, then they will only waste
        // gas by running this transaction.
        if (msg.sender != v2genius.grantor()) {
            revert ERequiresGrantor();
        }

        uint256 cgd = GeniusLib.currentGeniusDay();
        // Furthermore, the Grantor can only order this BEFORE the migration
        // deadline.
        //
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
        if (cgd >= MIGRATION_DEADLINE_DAY) {
            revert EDeadlineReached();
        }

        // TODO: does this do 2 1-slot updates?  Or 1 1-slot update?  Just for
        // my own knowledge...saving the gas likely isn't worth the time spent
        // implementing this :)
        global = GlobalStorage({
            abort: true,
            abortDay: uint16(cgd)
        });
//        global.abort = true;
//        global.abortDay = uint16(cgd);
        emit GeniusMigrationAbort();
    }

    /*
GENI V1 Tokens burned for Genius V2 Tokens, via the “mintUpgradeToken” function that is found within the V2 Genius ERC20 contract.  Contract storage space can be reserved by removing old, no-longer necessary functionality from V2 Genius.
    */
    // TODO: (idea)
    // Genius v2 contract "mints" the initial supply to the Migration contract?
    //
    // TODO:
    // Can this be made to use the "permit" function? :D And of course, the
    // "approval" is necessary as a UI backup, too...

    /**
     * @dev upgrades all of an account's Genius v1 tokens.
     */
// TODO: discuss:
// should we even allow a regular approval? or only permit?
// can the userBalance be taken out as a parameter and just assumed to be the balance when they instantiate
// the UI call?  The worst that could happen is--before calling this function--the balance changes and the
// UI is not aware of it...then the user's tx will fail.
    function upgradeTokens(uint256 userBalance, uint8 v, bytes32 r, bytes32 s)
        external nonReentrant
    {
        if (GeniusLib.currentGeniusDay() >= MIGRATION_DEADLINE_DAY ||
            global.abort)
        {
            revert EDeadlineReached();
        }

        // TODO: gas
        // hmm, is the read more expensive to read a GeniusV1 interface compared
        // to reading address?  Apparently it's the same.
        //
        // https://ethereum.stackexchange.com/questions/112260/how-much-storage-is-required-to-store-an-interface
        IGeniusPublic(address(v1genius)).permit(
            msg.sender, address(this), userBalance, 30 minutes, v, r, s);
        //v1genius.permit(msg.sender, address(this), userBalance, deadline, v, r, s);

        // If the user's balance is zero, then they're going to waste gas! :(
        // TODO: should we revert if user balance is 0? why?
        if (userBalance > 0) {
            IGeniusPublic(address(v1genius)).transferFrom(
                msg.sender, address(this), userBalance);
            IGeniusPublic(address(v2genius)).transfer(msg.sender, userBalance);
        }

        emit GeniusTokensUpgraded(msg.sender, uint72(userBalance));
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

        GeniusLib.LegacyMiner[] memory m = v1miners.getMiners(msg.sender);
        for (uint i; i < m.length; ) {
            if (
                m[i].auctioned == false &&
                m[i].ended == 0 &&
                m[i].startDay < MIGRATION_DEADLINE_DAY &&
                m[i].startDay + m[i].promiseDays >= MIGRATION_DEADLINE_DAY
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
    }

    /**
     *
     */
    function upgradeMiners() external nonReentrant {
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
        GeniusLib.LegacyMiner[] memory m = v1miners.getMiners(msg.sender);
        GeniusLib.Miner[m.length] memory newMiners;

        // STEP 2: upgrade all of the eligible miners
        for (uint i; i < m.length; ) {
            if (
                // Users who failed to register their miner cannot upgrade
                registration[msg.sender][i] &&
                // Users who auctioned their miner cannot Upgrade
                m[i].auctioned == false &&
                // Users who ended their miner early cannot Upgrade
                m[i].ended == 0
            ) {
                // STEP 3: Upgrade the Miner by converting the v1 Miner data to
                // the new v2 data.
                newMiners[i] = GeniusLib.Miner({

                    state: GeniusLib.MinerStateFlags({
                        collecting: false,
                        exodus: false,
                        allowReserve: false,
                        lemClaimed: m[i].lemClaimDay > 0,
                        reserved: false,
// TODO: UI can allow a Registered Miner right here, right now...
                        ruAccess: false,
                        auction: false,
                        guaranteed: false
                    }),

                    genius: m[i].genius,
                    promiseDays: m[i].promiseDays,

                    share: GeniusLib.MinerShare({
                        amount: m[i].rewardShares,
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
                        credit: m[i].creditIssueRate > 0,
                        policy: m[i].policy
                    }),

                    startDay: m[i].startDay,
                    collectStart: 0,
                    premiumStart: uint256(uint32(
                        m[i].premiumStart / PREMIUM_NEW_CONVERSION)),

// TODO: hmm, it's going to be pretty rare that we have reserved data...
                    reserved: GeniusLib.MinerReserved({
                        lemClaimDay: m[i].lemClaimDay,
                        reserved: 0
                    }),

// TODO: miner function that adds 'credit' needs to ignore these variables when
// creditIssueRate == 0.
                    credit: GeniusLib.MinerCredit({
                        collateral: m[i].creditIssueRate > 0
                            ? v1cv.minerCollateralToken(msg.sender, i)
                            : address(0),
                        creditIssueRate: m[i].creditIssueRate
                    })

                });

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
            msg.sender, newMiners);
// TODO:
// ...how expensive is it to use newMiners as calldata? =X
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

    /**
     * @dev checks if the contract is exactly version 2.
     * @param _contractToCheck is the contract to check if it's version 2.
     */
    function _v2check(address _contractToCheck) private view {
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
     *
     */
    function _g() internal view returns(Global memory) {
        return Global({
            // TODO: question: does each assignment below load the 'global' from
            // storage every time?   If so, how to prevent that?
            abort: global.abort,
            abortDay: global.abortDay
        });
    }

    function _redeemTokens() internal {
    }

}
