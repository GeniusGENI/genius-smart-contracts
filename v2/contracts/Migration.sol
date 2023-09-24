// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2023. All Rights Reserved.

// TODO: should we upgrade this?  And why?
pragma solidity 0.8.4;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/utils/Multicall.sol";
import "./GeniusLib.sol";


// Errors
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


contract Migration is ReentrancyGuard, Multicall {
    // TODO: discuss
    // Will be it useful for us to just "is GeniusV2"?  The "GeniusV2" contract
    // can provide these by default.
    uint8 public constant VERSION = 2;
    uint256 public constant PHI = 1618033988749894848204586834;

    // Structs
    struct Global {
        // If the Migration must be aborted due to a serious flaw discovered,
        // then the Genius Grantor specifying this will be the community's only
        // hope!
        bool abort;
        uint16 abortDay;
    }

    struct GlobalCache {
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
    Global public global;
    // TODO: Does creating/accessing cost less gas if this is internal? :D
    // it may not matter (if the write/read/update gas is the same) since the UI
    // should know whether the address/index is registered already...
    mapping(address => mapping(uint256 => bool)) public registration;

    // Version 1 contracts
    IGeniusV1 internal immutable v1genius;
    IMinersV1 internal immutable v1miners;
    ICollateralVaultV1 internal immutable v1cv;

    // Version 2 contracts
    IGeniusPublic internal immutable v2genius;
    IMinersMigrationAccess internal immutable v2miners;
    ICalendarPublic internal immutable v2calendar;

    /**
     * @dev pass the Genius v1 and v2 contract addresses through here.
     */
    constructor(
        address _v1genius,
        address _v1miners,
        address _v1cv,
        address _v2genius,
        address _v2miners,
        address _v2calendar
    ) {
        // Check whether Version 1 contracts are valid.  This function call will
        // properly identify Version 1 and Version 2 contracts; however, we will
        // not use this function to check whether contracts are Version 2.
        //
        // TODO: note that not all of these contracts have public PHI(), and we
        // may need to implement an additional verification method for different
        // Genius v1 contracts.  See notes in the library.
        GeniusLib.checkForGenius(_v1genius);
        GeniusLib.checkForGenius(_v1miners);
        GeniusLib.checkForGenius(_v1cv);

        // Check whether Version 2 contracts are valid.  Here, we will not use
        // the library because we need to know if it is Genius v2.
        _v2check(_v2genius);
        _v2check(_v2miners);
        _v2check(_v2calendar);

        // Set version 1 contracts
        v1genius = IGeniusV1(_v1genius);
        v1miners = IMinersV1(_v1miners);
        v1cv = ICollateralVaultV1(_v1cv);

        // Set version 2 contracts
        v2genius = IGeniusPublic(_v2genius);
        v2miners = IMinersMigrationAccess(_v2miners);
        v2calendar = ICalendarPublic(_v2calendar);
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
        if (cgd >= MIGRATION_DEADLINE_DAY) {
            revert EDeadlineReached();
        }

        // TODO: does this do 2 1-slot updates?  Or 1 1-slot update?  Just for
        // my own knowledge...saving the gas likely isn't worth the time spent
        // implementing this :)
        global.abort = true;
        global.abortDay = uint16(cgd);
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
// TODO: may as well remove this because reading 'global.abort' (1 slot) is the
// same (but more gas) to call _g();
//        GlobalCache memory g = _g();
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
        IGeniusPublic(address(v1genius)).permit(msg.sender, address(this), userBalance, 30 minutes, v, r, s);
        //v1genius.permit(msg.sender, address(this), userBalance, deadline, v, r, s);

        // if the user's balance is zero, then they're going to waste gas! :(
        // TODO: should we revert if user balance is 0? why?

        // TODO: UI
        // Apparently we can save gas by doing a "multicall" here.  Is
        // that correct?  Can that be done within the contract?  Or can it only
        // be done from the UI?

        // TODO: check that open zeppelin's "multicall" actually preserves more
        // gas than calling both of these functions separately.

        // TODO: do we use 'bytes32' or 'bytes'???  I must learn the diff...
        bytes memory v1sendTokenCall = abi.encodeWithSelector(
            IGeniusPublic(address(v1genius)).transferFrom.selector, msg.sender, address(this), userBalance);

        // TODO: make sure the original 'msg.sender' remains as this contract
        bytes memory v2receiveTokenCall = abi.encodeWithSelector(
            v2genius.transfer.selector, msg.sender, userBalance);

        // TODO: maybe we want "multisend" from Openzeppelin?
        // https://github.com/safe-global/safe-contracts/blob/main/contracts/libraries/MultiSend.sol
// I have no idea how to do this...
//        Multicall.multicall([v1sendTokenCall, v2receiveTokenCall]);
        // ^-- reference: https://docs.openzeppelin.com/contracts/4.x/api/utils#Multicall-multicall-bytes---

        // Original intended function calls:
//        v1genius.transferFrom(msg.sender, address(this), userBalance);
//        v2genius.transfer(msg.sender, userBalance);

        emit GeniusTokensUpgraded(msg.sender, uint72(userBalance));
    }

    /**
     * @dev registers all existing Miners to be upgraded on/after the deadline.
     */
    function registerMiners() external {
// TODO: we should inform users that registering their miners is going to be expensive...
// ...and so is upgrading them :( !  Perhaps we can have a "scholarship" to give people funds to do this?
// for example, we can give people "shill work" to do...  and in exchange, they get gas moneyz <3

// TODO: we should have an function where the end user can specify a single Miner's index or specify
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
        // auction = False
        // ended = 0
        // startDay < deadline
        // startDay + promiseDays >= deadline
        //
        // NOTES:
        // Miners that were exodused are allowed (but this hasn't even happened yet... was impossible due to a bug!)

        GeniusLib.LegacyMiner[] memory m = v1miners.getMiners(msg.sender);
        for (uint i; i < m.length; ) {
            if (
                m[i].auctioned == false &&
                m[i].ended == 0 &&
                m[i].startDay < MIGRATION_DEADLINE_DAY &&
                m[i].startDay + m[i].promiseDays >= MIGRATION_DEADLINE_DAY
            ) {
// TODO:
// Gas savings idea: find the max number of miners anyone has, and figure out a
// way where the registrations can be an array? =X  it may not cost as much :(
// but at least they can get a gas refund when they upgrade? ;(  Oh true, there
// is a nice gas refund waiting for them.......
                // FINALLY: Register the Miner
                registration[msg.sender][i] = true;
            }
            unchecked { ++i; }
        }
    }

    /**
     *
     */
    function upgradeMiners() external nonReentrant {
        // NOTE: some accounts have 100's of miners... yeaaa...
        // So should we also allow a method that only upgrades a range of certain miner indexes?

        // when a miner is upgraded, we gotta do some accounting magic!
        // TODO: the "burned supply" for Genius needs to be converted when the ERC20 contract for v2
        // is constructed...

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

        // We will need to track the number of miners upgraded, because the
        // Miners contract's GeniusAccount that accounts for the number of
        // Miners must be incremented by this many.
        // TODO: idea - if only 1 contract has access to a certain function,
        // then use a special naming convention to include the calling contract
        // name within the receiving contract's function name.
        uint256 numberUpgraded;
        GeniusLib.LegacyMiner[] memory m = v1miners.getMiners(msg.sender);
        GeniusLib.Miner[] memory newMiners;

        // STEP 2: upgrade all of the eligible miners
        for (uint i; i < m.length; ) {
            if (
                registration[msg.sender][i] &&
                m[i].auctioned == false &&
                m[i].ended == 0
            ) {
                // TODO:
                // STEP 3: Upgrade the Miner!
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
// a Miner that was upgraded from v1...
//
// With this information, we can prevent V2 Miners from POE-ing (in the event
// that SHTF) to receive V1 tokens.  THEY SHOULD NOT RECEIVE V1 TOKENS BECAUSE
// THEY NEVER BURNED THEM!!!
                        reserved: false,
                        beneficiary: false,
                        coAccess: false,
                        released: false,
                        credit: m[i].creditIssueRate > 0,
                        policy: m[i].policy
                    }),

                    startDay: m[i].startDay,
                    collectStart: 0,
// TODO: we do not have to do the conversion here.  Shall we do it in the Miners
// contract instead?  Miners contract will need to use GeniusLib.PREMIUM_NEW_CONVERSION
// ...but we don't want to expose that... so how about we definitely do what we
// do not want exposed inside of the Migration library? :)
                    premiumStart: uint256(uint32(
                        m[i].premiumStart / PREMIUM_NEW_CONVERSION)),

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

                // STEP 4: Add the miners to storage.  This functionality is
                // expected to also update all of the accounting for us.  Yay.
                IMinersMigrationAccess(v2miners)
                    .migrationAddMiners(msg.sender, newMiners);

                // TODO: if any of this can avoid a cross-contract call, then avoid it! :D
                // STEP 4: Upgrade the Genius Accounting
                if (m[i].policy) {
                    // This is an advanced miner
                    // PART A: Advanced Supply

                    // TODO:
                    // Advanced Supply: need to mint that supply to the Miners
                    // contract so that it can transfer the Genius back to the owner...

                    // PART B: Advanced IQ Shares

                    // PART C: Miner Population - tracking and calculations for
                    // calculating Miner EEM premiums.

                    // PART D: update the Collateral's credit accounting
                    // TODO: do we save gas if the Miner's contract does a cross-contract call? ;x
                    // I doubt it ;x
                }
                else {
                    // This is a basic miner

                    // PART A: Basic Supply

                    // PART B: Basic IQ Shares

                    // PART C: Miner population

                    // PART D: Credit Accounting
                    // Do nothing.  Basic miners cannot be created from credit.
                }


                // STEP 5: Clean up for that gas rebate
                delete registration[msg.sender][i];
                unchecked { ++numberUpgraded; }
            }
            unchecked { ++i; }
        }

        // STEP 6: update the Genius Account's miner index.
// TODO

        // FINALLY: Clean up the entire registration mapping for the gas rebate.
        // Note that if we upgrade miners "out of sequence", the end user will
        // not be able to get this final gas rebate.
// TODO: aww why cannot I delete this? :(  is it because it's value is a mapping type? :(
//        delete registration[msg.sender];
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
     *
     */
    function _g() internal view returns(GlobalCache memory) {
        return GlobalCache({
            // TODO: question: does each assignment below load the 'global' from
            // storage every time?   If so, how to prevent that?
            abort: global.abort,
            abortDay: global.abortDay
        });
    }

    function _redeemTokens() internal {
    }

}
