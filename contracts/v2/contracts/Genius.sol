// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity 0.8.23;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-ERC20Permit.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "./ERC1618/ERC1618.sol";
import "./Core.sol";
import "./LibGenius.sol";
import "./ERC1618/extensions/ERC1618Permit.sol";
// TODO V2: remove irrelevant console comments
//import "@openzeppelin/contracts/utils/Strings.sol";
//import "hardhat/console.sol";

/*******************************************************************************
 *
 * The Genius Token
 *
 * Official Dapp:
 * https://geni.app
 *
 * Community Website:
 * https://theGeniusToken.com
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

// TODO: version 1 errors -- consider using what's in LibGenius instead
error ErrorCannotReleaseShares();
error ErrorCannotReleaseAuctionedShares();
error ErrorNotLaunchedYet();
error NoClaimExists();
error CannotShutdown();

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

interface IGeniusV1 {
    function canClaim(address participant, uint256 amount, bytes32[] calldata proof) external view returns(bool);

// TODO: may not use these either...
    function oaGrantor() external returns(address);
    function oaBeneficiary() external returns(address);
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

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract Genius is GeniusCore, ERC1618, ERC1618Permit {
    constructor(
// TODO: JOHNATHAN: remove the grantor/treasury parameters...we will grab them
// from Genius V1.
        address _grantor,
        address _treasury
    ) ERC1618("Genius", "GENI") ERC1618Permit("Genius") {
        if (_grantor == address(0) || _treasury == address(0)) {
            revert ENullAddress();
        }

// TODO: remove when done with DEVELOPMENT_MODE
        if (DEVELOPMENT_MODE) {
            // NOTE: why is this even a problem?  what code fails as a result of
            // there being no exiled supply?  This should be documented, here,
            // so that we can 1) fix the issue, or 2) be aware that there will
            // be no issue once we launch to production :)
            _exile(address(0), 1000000000000000000);
        }

        _v1genius = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN);
//        grantor = _grantor;
//        treasury = _treasury;

// TODO: this doesn't work now, but with the upgrade to solidity 0.8.23, this
// may work!
//        grantor = _v1genius.oaGrantor();
//        treasury = _v1genius.oaBeneficiary();
        grantor = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN).oaGrantor();
        treasury = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN).oaBeneficiary();

        _v2vault = IVaultAccess(GENIUS_CONTRACT_VAULT);
        _v2auction = IAuctionAccess(GENIUS_CONTRACT_AUCTIONS);
// TODO: we will likely need the following contracts, too:
//      - v2colAuction (collateral auction)
//      - v2rewards
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
// TODO: ^-- check that any of these are even still being used ;)

// TODO: update treasury / grantor cache in each connected contract
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    IGeniusV1 internal immutable _v1genius;

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    IVaultAccess internal immutable _v2vault;
    IAuctionAccess internal immutable _v2auction;
    ICalendarAccess internal immutable _v2calendar;

    /***************************************************************************
     *
     *
     * Event Logging
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs?
     *
     **************************************************************************/

    event SacrificeClaim(
        address claimant,
        // NOTE: this is the "helper"
        uint64 amount
    );

// TODO: Johnathan heads up!  these events were renamed.  Remove TODOs with your name on them
// once you have done them (and have Pull Request)
    event NewGrantor(address account);

// TODO: Johnathan heads up!  these events were renamed.  Remove TODOs with your name on them
// once you have done them (and have Pull Request)
    event NewTreasury(address account);

// TODO: DEVELOPMENT_MODE: remove this entire function {mintFree}
    function mintFree() external nonReentrant {
        if (DEVELOPMENT_MODE) {
            // Mints 12,987,555 GENI
            _mint(msg.sender, 12987555 * GENIUS_PRECISION);
        }
    }

    /***************************************************************************
     *
     * LEGACY
     * GENIUS V1 STATE DATA
     * --> These will all be deprecated
     *
     * The purpose of this coding section is to help with converting the Genius v1
     * contract to a Genius v2 contract.  We should organize the code so that we are
     * completely aware of which state data will *only* remain as Genius v1.  Once
     * we are done with the contract, all state variables under this section can be
     * removed to lessen the contract byte size.
     *
     **************************************************************************/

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

    // Genius v2
// TODO: we may need to have the oaGrantor and oaBeneficiary functions publicly
// available to fetch these values ;(
//
// TODO: enforce that the new grantor (or new treasury) accepts their new position
// this can prevent erroneously setting these values.  Since Genius does depend
// on some decision maker for certain items!
// functionality!
//
// NOTE: we *could* get rid of a Grantor, though... hmmm... explore whether that
// is a possibility...
    address public grantor;
    address public treasury;

    // Have these users claimed their sacrifice?  This is *only* the V2 claim
    // data.  All v1 claim data is still on _v1genius.
    mapping(address => bool) public claimed;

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

    // Genius v1

    // Genius v2

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    // TODO V2
    // Consider creating an Exodus Receiver contract.  This way, this contract
    // can receive an Exodus from future "accepted" contract.  The acceptable
    // receiver could be set by the Grantor at any time.  However, the Grantor
    // then becomes a problem...
    // ...perhaps the "acceptable" accounts is the list of accounts that the
    // end user had exodused FROM this contract to?
    //
    // for example, when someone exoduses to contract 0x2222, then we set the
    // mapping exoduses[0x2222][account] = true -- actually, this mapping should
    // have an array of all miner indexes that were exodused! and then, if
    // someone wants to exodus BACK to this contract from 0x2222, the Exodus
    // receiver will...
    //      1. check exoduses[0x2222][account] == a non-empty array?
    //      2. find miners (is there a way to do this?? if there is not a way to
    //         do this...then we must create one)) and re-enable those mienrs.
    //         as in, set exodus=false :) lots of security issues here...
    //         NOTE: this is important because remember...when EXODUS happens,
    //         the IQ-Shares are not burned.
    //      3. re-mint GENI.
    //
    // this may be useless, tho, considering if the new contract was "fucked up"
    // then the end user should just go to another one...?  then again, there
    // will be an initial issue with liquidity for all future contracts, so
    // therefore... we may want that backwards compatibility...

    /**
     * @dev Receives a Genius Exodus, thereby minting the upgraded token.
     */
    function exodus(address account, uint256 amount) external nonReentrant {
// TODO: consider NOT ALLOWING certain addresses to do this.  Such as the grantor
// and the treasury ;)
//
// NOOOOO this costs a lot :(  damn.  Oh well.  BETTER IDEA:  do not allow the
// grantor or the treasury to have the functionality to call 'exodus'.
//        if (msg.sender == grantor || msg.sender == treasury) {
//        }
// ^-- WAIT!  it's ok for treasury/grantor to do this ;)  This is the migration thing.

        if (msg.sender != GENIUS_CONTRACT_EXODUS) {
            revert EUnauthorized();
        }

// TODO: there will possibly be many functions calling this "mint" function, and
// if that is the case, then consider implementing an internal _mintGated which
// ONLY allows approved functions.  Then again, these functions should all be
// within their own internal function with their own gate and their own
// descriptive function name (and comment block) so that the public can be made
// aware of what's going on!  They're going to want an explanation.
        _mint(account, amount);
        // NOTE: since this is a Genius-to-Genius exodus, the msg.sender
        // contract will be responsible for emitting the event log.
    }

    /**
     * @dev Exodus Receiver for the Miner tokens -- This only comes from the
     * Miners Contract.
     */
//    function exodusMiners(address account, uint256 amount) external nonReentrant {
//        if (msg.sender != GENIUS_CONTRACT_MINERS) {
//            revert EUnauthorized();
//        }
//
//// TODO: implement a version of 'mint' that 'locks tokens directly'
////        _mintLocked(account, amount);
//    }

    /**
     * @dev only callable by Grantor, set oaBeneficiary address
     */
// TODO: Johnathan abi change
    function changeTreasury(address _treasury) external {
// TODO V2: perhaps all of the beneficiary and things should be part of a
// "Dao Controller" contract? instead of nft/Controller.sol, it will be:
//      an/VoteController.sol
//
// DAO should have President / Vice President, Treasury, and Technologist
//  -> technologist is expected to be the one to deploy contracts to extend
//  -> the Genius DAO?  These contracts can be the things that people vote
//  -> upon... cool :)

// TODO V2: this should only be changed if the beneficiary account is able to
// accept the change.  Therefore, this proves that the account is actually a
// real account.  I think in order for this to happen, there has to be proof
// that 1) it is an EOA, or 2) it is a contract with the proper functionality
// to spend native tokens, ERC20s, and ERC-1155's (GENFTs).
        if (_treasury == address(0)) revert ENullAddress();
        if (msg.sender != grantor) revert EUnauthorized();
        treasury = _treasury;
        emit NewTreasury(_treasury);

// TODO: update treasury / grantor cache in each connected contract
    }

    /**
     * @dev only callable by Grantor, change Grantor
     */
// TODO: Johnathan abi change
    function changeGrantor(address _newGrantor) external {
        if (_newGrantor == address(0)) revert ENullAddress();
        if (msg.sender != grantor) revert EUnauthorized();
        grantor = _newGrantor;
        emit NewGrantor(_newGrantor);

// TODO: update treasury / grantor cache in each connected contract
    }

    /**
     * @dev only callable by auction contract.  Mints Genius token.
     */
    function mint(address owner, uint256 amount) external {
// TODO: is this 'mint' function even called anymore?  If not, remove it.  But
// if so, consider refactoring it so the function call does not scare the shit
// out of paranoid, amateur "security analysts" :D
        if (msg.sender != GENIUS_CONTRACT_AUCTIONS) revert EUnauthorized();
        _mint(owner, amount);
    }

    /**
     * @dev only callable by stability pool, auction, miners, or hexodus.
     *      Burns Genius token.
     */
    function burn(address owner, uint256 amount) external {
// TODO: REMOVE THIS!!!  Considering that ERC1618 keeps an account of the burned
// supply as the Exiled Supply, there are likely no functions that actually want
// to burn the supply.  Except maybe the Collateral Vault... (check Genius v2
// accounting policies!)
//
// ^-- NO!  The CV needs to 'burn'.
//
// Here's a better "TODO" alternative...
//
// TODO: look through all 'privileged access' and remove contracts that are no-
// longer using the privileged access.
//
// TODO: for all privileged access, put the most likely (higher traffic) address
// checks first-most.
        if (
            msg.sender != GENIUS_CONTRACT_VAULT &&
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_MINERS
        ) {
            revert EUnauthorized();
        }
        // TODO V2: so eh, this "burn" will reduce the totalSupply(); make sure
        // that the burnedSupply is increased for every function that calls the
        // Genius#burn functionality :)
        _burn(owner, amount);
    }

    function exile(address owner, uint256 amount) external {
// TODO: do not use address(v2miners) for any function gates!  instead,
// use the constant address itself.
        if (
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_MINERS &&
            msg.sender != GENIUS_CONTRACT_GIFT_TOKEN
        ) {
            revert EUnauthorized();
        }
        _exile(owner, amount);
    }

    /**
     * @dev Releases GENI tokens from the Vault.  May only be called from the
     * Vault contract.
     * @param receiver of the Net Genius
     * @param amount that the `receiver` will receive
     * @param premium is the amount of GENI that will be exiled from the Vault
     */
    function vaultRelease(address receiver, uint256 amount, uint256 premium)
        external
    {
// TODO: waiiiiittt... should this be protected from re-entrancy??
        if (msg.sender != GENIUS_CONTRACT_VAULT) {
            revert EUnauthorized();
        }

// TODO: gas optimization: these can be combined to reduce reads / updates ;x
// Also notice that != 0 is being done so we do not needless do a transfer.
        if (amount != 0) {
            _update(GENIUS_CONTRACT_VAULT, receiver, amount);
        }

        if (premium != 0) {
            _exile(GENIUS_CONTRACT_VAULT, premium);
        }
    }

    /**
     * @dev Genius contract access to batch accounting entries.  Note: all
     * contracts that use this must emit their own ERC1618.Transfer logs.
     */
    function batch(
        AccountingEntry[] calldata journal,
        TransferEvent[] calldata txs
    ) external {
// TODO: yeaaaa should probably non reentrant this one... eh?  Imagine someone using the
// Auction contract to get back their tokens...lots of them =X
        if (msg.sender != GENIUS_CONTRACT_AUCTIONS) {
            revert EUnauthorized();
        }
        _batch(journal, txs);
    }

    function admit(address owner, uint256 amount) external {
        if (msg.sender != GENIUS_CONTRACT_AUCTIONS) {
            revert EUnauthorized();
        }
        _admit(owner, amount);
    }

    /**
     * @dev This is {_admit} except the `to` account will be the MINING_ACCOUNT
     */
    function mintShareToken(uint256 amount) external {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
            revert EUnauthorized();
        }

        // STEP 1: check that account balances are sufficient
        SupplyAccounting memory s = supply();
        if (s.exiled < amount) {
            revert ERC1618ExiledSupplyInsufficient();
        }

        // STEP 2: transact and adjust accounting
        unchecked {
            s.exiled -= amount;
            s.mining += amount;
        }

        // FINALLY: save and log these accounting changes
        // Overflow not possible because no new supply is introduced.
        _saveSupply(s);
        emit Transfer(EXILED_ACCOUNT, MINING_ACCOUNT, amount);
    }

    /**
     * @dev transfers tokens FROM a user to the Genius Treasury
     */
// TODO: are there any security issues?  for example, can't anyone just call this
// function and automatically send someone's tokens to the treasury?  That'd suck :D
//
// Yea, should gate this for audited Genius contracts.  Any other security issues?
// ...why will anyone use this function???
// I guess it makes sense cause a CCC would be IERC(GeniusAddress).transfer -.-
    function transferToTreasury(address from, uint256 amount) external {
// TODO: does this need to be nonReentrant? o.O
// TODO: Miners contract is not using this yet...maybe Rewards contract will?
        if (msg.sender != GENIUS_CONTRACT_MINERS &&
            msg.sender != GENIUS_CONTRACT_VAULT
        ) {
            revert EUnauthorized();
        }

// TODO: make test case that shows this to succeed.  I'm not clear on who "message sender"
// is in this context... I believe it is the Miners contract, which means that
// 'transferFrom' will likely work incorrectly :(
        transferFrom(from, treasury, amount);
    }

//    /**
//     * @notice Use this when all days must be caught up to assist Genius Supply
//     * calculations, such as when Starting a Miner, Release Shares, etc.  Do not
//     * use this when Ending Miners or doing a Forced Shutdown.
//     *
//     * @dev This summarizes the available calculations for days that a Miner has
//     * already served.  This *only* summarizes the days; it does not perform
//     * calculations for the multi-day periods.
//     */
//    function summarizeServedDays(
//// TODO: For whatever function that calls {summarizeServedDays}, THAT FUNCTION
//// NEEDS TO BE PREPARED TO TELL GENIUS TO MINT THESE REWARDS FOR THE MESSAGE
//// SENDER.
////
//// TODO: it may be best for the Calendar to do this function.  Why?  Because,
//// ultimately, it is not Genius that needs to call summarize Served Days, but
//// it is other contract functions that need to call this functionality, and they
//// may as well refer to the Calendar.
////
//// TODO: implement Packed parameter structure if it saves us gas <3
//        address beneficiary,
//        uint256 startDay,
//        uint256 promiseDays,
//        bool mintNft
//    ) external {
//// TODO: is there a simpler way to do this?  Such as just summarizing all single
//// days until the most current day?
//        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
//            revert EUnauthorized();
//        }
//
//        // STEP 1: Grab all data from the Genius and Miners contract necessary
//        // for running the daily summary calculations...
//        SupplyAccounting memory s = supply();
//        PackedCalendarSummarize memory packed = PackedCalendarSummarize({
//            mintNft: minftNft ? 1 : 0,
//            summarizer: beneficiary,
//            miningSupply: 0,//uint88(s.mining),
//            maxWork: 0,
//            period: 1,
//// TODO: it may be better for us to simply just..........
//// 1. Implement this function in the Genius contract
//// 2. implement a Genius function that returns bth the supply and reserved supply total?
//// 3. or shiz, how about the calculated function is put into Genius Core?
////            exiledSupply: 0,//uint88(s.exiled),
//            entireSupply: 0    //_entireSupply(s)
//        });
//
//        LibGenius.ShareSummary memory shares;// = _v2miners.shareSummary();
//        TodayStorage memory t;// = today;
//        uint256 cgd = currentGeniusDay();
//        uint256 lastDayServed;
//
//        // STEP 2: calculate the Miner's number of days served and the last
//        // Genius day served by the Miner.
//        unchecked {
//            uint256 servedDays = (
//                cgd < (startDay + promiseDays)
//                    ? cgd
//                    : (startDay + promiseDays)
//            ) - startDay;
//            lastDayServed = startDay + servedDays - 1;
//        } // end unchecked
//
//        // STEP 3: calculate the number of days that require summarization, i.e.
//        // the number of "Periods that Require Summarization" (PRS).  Note: the
//        // "last day summarized" is the index minus 1.
//        if (t.daySummaries <= lastDayServed) {
//            // Set the maximum amount of work (days to summarize) as the PRS.
//            // Overflow is not possible because it is prevented by the above
//            // logic.
//            unchecked {
//                packed.maxWork = lastDayServed - t.daySummaries + 1;
//            }
//
//            _v2calendar.miningCalculations(packed);
////            _summarizeGeniusDay(t, packed, shares);
//        }
//    }
//
//    /**
//     * @notice all periods within the SERVED DAYS are summarized
//     * @dev define it as private so it can cost gas less than inernal
//     * @param beneficiary the EOA that will receive any summary rewards.
//     * @param startDay the Genius day that the miner started.
//     * @param promiseDays the number of days the miner promised to serve.
//     * @param mintNft if true, the end user has a chance of minting an NFT.
//     */
//// TODO: move this to the Rewards contract...may as well (if there's byte
//// space available for more contract items.
//
//// IDEA: put this function into the Genius contract?
//
//    /**
//     * @notice use this for Miners that are Ending Normally!
//     * @dev Runs the summary calculations for all periods served by the Miner.
//     */
//    function summarizeServedPeriods(
//// TODO: check all calls for this function (and the other summarized functions)
//// and determine: is it better that the calling function passes the TodayStorage
//// struct and/or ShareSummary struct?
////
//// WAIT, if the Calendar contract is calling this... then we need to just simply
//// implement this into the calendar contract! xD
//        address beneficiary,
//        uint256 startDay,
//        uint256 promiseDays,
//        bool mintNft
//// TODO: implement Packed parameter structure if it saves us gas <3
//    ) external {
//// TODO: For whatever function that calls {summarizeServedPeriods}, THAT FUNCTION
//// NEEDS TO BE PREPARED TO TELL GENIUS TO MINT THESE REWARDS FOR THE MESSAGE
//// SENDER.
//        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
//            revert EUnauthorized();
//        }
//
//        SupplyAccounting memory s = supply();
//        PackedCalendarSummarize memory packed = PackedCalendarSummarize({
//            mintNft: minftNft ? 1 : 0,
//            summarizer: beneficiary,
//            miningSupply: uint88(s.mining),
//            maxWork: 0,
//            period: 1,
//// TODO: it may be better for us to simply just..........
//// 1. Implement this function in the Genius contract
//// 2. implement a Genius function that returns bth the supply and reserved supply total?
//// 3. or shiz, how about the calculated function is put into Genius Core?
//            exiledSupply: uint88(s.exiled),
//            entireSupply: _entireSupply(s)
//        });
//
//        LibGenius.ShareSummary memory shares = _v2miners.shareSummary();
////        TodayStorage memory t = today;
//        uint256 cgd = currentGeniusDay();
//        uint256 lastDayServed;
//
//        unchecked {
//            uint256 servedDays = (
//                cgd < (startDay + promiseDays)
//                    ? cgd
//                    : (startDay + promiseDays)
//            ) - startDay;
//            lastDayServed = startDay + servedDays - 1;
//        } // end unchecked
//
//// TODO:
//// WHAT IF CGD = the day they started the miner???
//            // CGD = 10, start day = 11 -- NOTE: miner cannot "end" on day 10 because
//            //                              they have not started Mnining yet.
//
//// TODO: IMPORTANT IMPLEMENTATION and testing!!!
////  - what happens if the miner attempts to End Mining on the day they create the miner?
////      * expected: they are not allowed to end, and instead, they're expected to pay 1
////          GENFT to cancel their mining.
////  - what happens if the miner attempts to End Mining on the first day they begin
////      mining?
////      * expected: they are only allowed to end if it is a basic miner that does not
////          have any blackout days.  (For example, a Basic Miner with 1-5 promise day(s))
////      * expected: the basic miner pays back all Genius and 0 rewards.
////      * expected: the function to "end miner" doesn't blow up and end up summarizing
////          days that don't exist, or overflowing, or coming up with a bogus amount of
////          PPS for the end user.
//
//// TODO:
//// WHAT IF ZERO DAYS ARE SERVED????
//
//        // The total periods requiring summarization (PRS) is...
//        // PRS = Last Served Day - (Total Periods - 1)
//        // PRS = LSD - TP - 1
//        //
//        // Since Total Periods - 1 could overflow, we'll change the math:
//        // PRS = LSD - TP + 1
//        //
//        // But now we have a problem where we could still overflow with LSD - TP
//        // PRS = (LSD > TP) ? LSD - TP + 1 : ...
//
////        uint256 prs = (t.daySummaries > lastDayServed)
////            ? 0
////            : lastDayServed - t.daySummaries + 1;
//
//        // STEP 1: calculate the number of days that require summarization, i.e.
//        // the number of "Periods that Require Summarization" (PRS).  Note: the
//        // "last day summarized" is the index minus 1.
//        if (t.daySummaries <= lastDayServed) {
//            // Set the maximum amount of work (days to summarize) as the PRS.
//            unchecked {
//                packed.maxWork = lastDayServed - t.daySummaries + 1;
//                t.daySummaries +=
//                    _summarizeGeniusDay(t, packed, shares).numPeriods;
//            }
//        }
//
//        // Last Served Day = Start Day + Served Days - 1;
//        // number of periods to summarize = Last Served Day - Last Summarized Day Period
//
//        // STEP 2: calculate the number of 10-day periods needing summarization
//// TODO: prove this calculation method works
//        if (t.daySummaries / 10 > t._10daySummaries) {
//            packed.period = 10;
//            unchecked {
//                packed.maxWork = t.daySummaries / 10 - t._10daySummaries;
//// TODO: wait... do we even NEED `shares` for the multi-day summaries? o.O
//// do the values need to update?
//                t._10daySummaries += _summarize10days(t, packed, shares);
//            }
//        }
//
//        // STEP 3: calculate the  number of 100-day periods to summarize
//        if (t._10daySummaries / 10 > t._100daySummaries) {
//            packed.period = 100;
//            unchecked {
//                packed.maxWork = t._10daySummaries / 10 - t._100daySummaries;
//                t._100daySummaries += _summarize100days(t, packed, shares);
//            }
//        }
//
//// TODO: finish implementation of summarize 10, 100, and 1,000 days.  This must
//// work with the new data format :)
//
//        // STEP 4: calculate the  number of 1,000-day periods to summarize
//        if (t._100daySummaries / 10 > t._1000daySummaries) {
//            packed.period = 1000;
//            unchecked {
//                packed.maxWork = t._100daySummaries / 10 - t._1000daySummaries;
//            }
//            //t._1000daySummaries += _summarize1000days(t, packed, shares);
//            // We do not need to store the new cached 1000-day summaries total
//            _summarize1000days(t, packed, shares);
//        }
//
//// TODO V2: this function could be called from the "end miner" contract to
//// simplify things greatly!
////
//// Also, the gas savings can be done here... (for example, do not call function
//// if there are no served days to be summarized!)
////
//// THIS FUNCTION DOES NOT SUMMARIZE THE SINGLE DAY PERIODS!
////
//// This function intended to summarize the single day periods, and therefore,
//// this is considered a bug that needs to be fixed!
//
//// This code was replaced with the code, above.
////        _summarize10days(lastDayServed / 10, beneficiary, mintNft);
////        _summarize100days(lastDayServed / 100, beneficiary, mintNft);
////        _summarize1000days(lastDayServed / 1000, beneficiary, mintNft);
//
//// TODO: revert.  cause we should pay attention to when we call this function.
//// This function does not summarize the DAYS, only the periods.  Soooo, is some
//// code meaning to also summarize the days when it does this?  Is the code that
//// invokes this function aware that it is not summarizing the single day periods
//// as well?
//
//// No need to revert!  Let's test the code and see how it works :)
////        revert EUnauthorized();
//    }
//
//    /**
//     * @notice use this for Miners that are Ending Early or Late.  The extra gas
//     * they will pay may be compensated with summaries, and as well, the initial
//     * costs to End Mining during times that go against the Miner's original
//     * commitment (promise days) must do extra work for the Genius economy.
//     *
//     * @dev Runs the summary calculations for all periods served by the Miner.
//     */
//    function summarizeAllPeriods(
//        address beneficiary,
//        bool mintNft
//// TODO: implement Packed parameter structure if it saves us gas <3
//    ) internal {
//// TODO: maybe this will be available for the ERA Scraping functions?  In other
//// words, for any miners that are scraping rewards early, we may want to require
//// that *all* summary calculations are up-to-date.
//        if (msg.sender != GENIUS_CONTRACT_CALENDAR) {
//            revert EUnauthorized();
//        }
//
//        SupplyAccounting memory s = supply();
//        PackedCalendarSummarize memory packed = PackedCalendarSummarize({
//            mintNft: minftNft ? 1 : 0,
//            summarizer: beneficiary,
//            miningSupply: uint88(s.mining),
//            maxWork: 0,
//            period: 1,
//// TODO: it may be better for us to simply just..........
//// 1. Implement this function in the Genius contract
//// 2. implement a Genius function that returns bth the supply and reserved supply total?
//// 3. or shiz, how about the calculated function is put into Genius Core?
//            exiledSupply: uint88(s.exiled),
//            entireSupply: _entireSupply(s)
//        });
//
//        LibGenius.ShareSummary memory shares = _v2miners.shareSummary();
//        TodayStorage memory t = today;
//
//        if (t.daySummaries < currentGeniusDay()) {
//            unchecked {
//                t.daySummaries +=
//                    _summarizeGeniusDay(t, packed, shares).numPeriods;
//            }
//        }
//
//        // Last Served Day = Start Day + Served Days - 1;
//        // number of periods to summarize = Last Served Day - Last Summarized Day Period
//
//        // STEP 2: calculate the number of 10-day periods needing summarization
//// TODO: prove this calculation method works
//        if (t.daySummaries / 10 > t._10daySummaries) {
//            packed.period = 10;
//// TODO: wait... do we even NEED `shares` for the multi-day summaries? o.O
//// do the values need to update?
//            unchecked {
//                t._10daySummaries += _summarize10days(t, packed, shares);
//            }
//        }
//
//        // STEP 3: calculate the  number of 100-day periods to summarize
//        if (t._10daySummaries / 10 > t._100daySummaries) {
//            packed.period = 100;
//            unchecked {
//                t._100daySummaries += _summarize100days(t, packed, shares);
//            }
//        }
//
//// TODO: finish implementation of summarize 10, 100, and 1,000 days.  This must
//// work with the new data format :)
//
//        // STEP 4: calculate the  number of 1,000-day periods to summarize
//        if (t._100daySummaries / 10 > t._1000daySummaries) {
//            packed.period = 1000;
//            _summarize1000days(t, packed, shares);
//        }
//    }

    /**
     * @dev In regards to Miner End Payouts, all functions have noted the supply
     * accounting changes that must be made.  Note that if any Miner's released
     * shares resulted in an LEM Claim Reward being paid, the LEM Claim Reward
     * must be added to Net Genius (below) in order for the accounting to
     * balance.
     *
     * With these accounting changes, the following marks and definitions are as
     * follows:
     *
     *      (+) means a credit to this account.
     *      (-) means a debit from this account.
     *      (o) means that there is no change, no credit/debit, and the note is
     *          only here for illustrative purposes.
     *
     *      Genius: the Miner's Genius.
     *      Genius Premium: the Premium paid (from the Miner's Genius) in order
     *          to perform the Miner end function at the owner's desired time.
     *      Net Genius: the Miner's Genius minus the Genius Premium.
     *
     *      Rewards: the Miner's Rewards, not yet paid out.  If a Miner Share
     *          Beneficiary is specified, then these are always paid to the
     *          Beneficiary--even if the owner chooses the benevolence mode of
     *          ending their Miner.
     *      Rewards Premium: the Premium paid (from the Miner's Rewards) so that
     *          the Miner could end at the owner's desired time.
     *      Net Rewards: the Miner's unpaid Rewards minus the Rewards Premium.
     *
     *      Total Premium: the Genius Premium plus the Rewards Premium.  This is
     *          always paid to the Treasury.
     */

    /**
     * @dev Early End Mining (non-credit)
     * @param owner of the miner
     * @param benevolence means that the miner's owner will be donating their
     * Genius and Rewards to the crowd.  Note that if the owner has a rewards
     * beneficiary, the rewards are given to the Beneficiary instead of being
     * donated to the crowd.
     * @param miner is the final end-result data of the Miner
     * @param rs is a summary of the rewards earned and all premiums
     *
     * Genius Supply:
     *  -> (+) Net Genius to msg.sender (not benevolence)
     *  -> (+) Net Rewards to Reward Beneficiary OR msg.sender (not benevolence)
     *  -> (+) Total Premium for EEM is sent to the Treasury
     *
     * Mining Supply:
     *  -> (-) Genius
     *
     * Exiled Supply:
     *  -> (+) Genius Premium
     *  -> (-) Net Rewards
     *  -> (o) Rewards Premium
     *  -> (-) Total Premium for EEM
     *
     *
     */
// TODO: pack parameters
    function eePayout(
        address owner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external {
// TODO: does this need to be nonReentrant?  maybe
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: gas optimization:
// Put allllll of these transactions into batch transactions :D <3
// This will limit the number of reads/updates to storage.

// TODO: responsibly implement 'unchecked'

        // STEP 1: payout the Net Genius to the owner
        if (miner.data.genius - rs.premiumGenius != 0) {
            if (benevolence == 0) {
                // Payout goes to the owner -- Note that it is not possible in
                // the EEM mode for the Miner's shares to be released, and
                // therefore we do not need to check whether this has happened.
                _unlock(owner, miner.data.genius - rs.premiumGenius);
            }

            // EEM mode is Benevolence
            else {
// TODO: research:
// If we are doing POB on the Miner, does the entire Mining supply (Genius and
// Rewards) get distributed to the Revenue pool and Genius Treasury?
                _lockExiled(miner.data.genius - rs.premiumGenius);
            }
        } // End payout Net Genius

// TODO: implement:
// It will be super useful to have a function that takes the total reward premium
// and determines the Net Genius and Net Rewards to go to the owner!

        // STEP 2: payout the Net Rewards

// TODO: research, specs, and implementation:
// If there is a beneficiary, they will get all of the rewards.  Else the
// rewards will be distributed per the POB Mining specifications.
        if (rs.rewards - rs.premiumRewards != 0) {
            // Else if the EEM mode is NOT `benevolence`, then we pay the owner
            // of the miner.

            // If the EEM mode is NOT benevolence, then we will pay some real
            // account the Rewards.
            if (benevolence == 0) {
                // Who do we pay?  Pay the owner by default.
                if (miner.beneficiary == address(0)) {
                    _admit(owner, rs.rewards - rs.premiumRewards);
                }

                // Else: when a Miner's rewards beneficiary is specified, then
                // pay them the rewards instead.
                else {
                    _admit(miner.beneficiary, rs.rewards - rs.premiumRewards);
                }
            }

            // Else: no action is necessary, because when ending mode is POB,
            // no one will be paid the rewards.  In this situation, the rewards
            // just stay in the Exiled Supply.
        }
    }

    /**
     * @dev Normal End Mining (non-credit)
     *
     * Genius Supply:
     *  -> (+) Genius to msg.sender
     *  -> (+) Rewards to the Rewards Beneficiary OR the msg.sender
     *
     * Mining Supply:
     *  -> (-) Genius
     *
     * Exiled Supply:
     *  -> (-) Rewards
     */
// TODO: pack parameters
    function nePayout(
        address owner,
        uint16 benevolence,
// NOICE, this fits perfect for packing into 1 slot :)
        uint80 rewards,
        LibGenius.MinerEndResults calldata miner
    ) external {
// TODO: does this need to be nonReentrant?  maybe
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: gas optimization:
// Combine these transactions so that there are less reads/updates to storage.
// Perhaps ERC1618 can have a combined function?  {unlockAndAdmit} ?

// TODO: responsibly implement 'unchecked'

        // STEP 1: payout the Genius to the owner
        if (benevolence == 0) {
// TODO: research:
// This is the right thing to do only if the miner's shares were NOT RELEASED.
// I believe if the shares WERE released, then the Miner's Genius will already
// be in the Exiled Supply.
            if (miner.data.share & MINER_SHARE_RELEASED == 0) {
                _unlock(owner, miner.data.genius);
            }
            else {
                _admit(owner, miner.data.genius);
            }
        }

        // Else the ending mode is POB, and the Miner's Genius will go to the
        // Exiled Supply--if it is not already in the Exiled Supply from having
        // its shares released!
        else if (miner.data.share & MINER_SHARE_RELEASED == 0) {
            _lockExiled(miner.data.genius);
        }

        // STEP 2: payout the Miner's Rewards.  Note that it is possible that
        // the Miner had zero shares, and therefore, it is possible that the
        // Miner earned no rewards :(
        if (rewards != 0) {
            if (benevolence == 0) {
                // Pay the owner by default
                if (miner.beneficiary == address(0)) {
                    _admit(owner, rewards);
                }

                // Else: the Miner has a Rewards Beneficiary to receive the
                // Rewards.
                else {
                    _admit(miner.beneficiary, rewards);
                }
            }

            // Else: no action is necessary since the rewards are already in the
            // Exiled Supply.  The Mining rewards will remain there when the
            // ending mode is POB.
        }
    }

// TODO: IMPORTANT!!!!!  we need a way to communicate the new Miner Key for
// whenever a new miner is created.  Where/how do we communicate this?  Check...
// because if contracts make miners for themselves, they may want to assign a
// miner key to someone that is interacting with the contract.

    /**
     * @dev Late End Mining (non-credit)
     */
    function lePayout(
        address owner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external {
// TODO: does this need to be nonReentrant?  maybe
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }
// TODO: ^-- can the contract byte code be lessened with a modifier?

// TODO: gas optimization:
// Put allllll of these transactions into batch transactions :D <3
// This will limit the number of reads/updates to storage.

// TODO: responsibly implement 'unchecked'

        // STEP 1: payout the Net Genius to the owner
        if (miner.data.genius - rs.premiumGenius != 0) {
            if (benevolence == 0) {
                // Payout goes to the owner

// TODO: research:
// This is the right thing to do only if the miner's shares were NOT RELEASED.
// I believe if the shares WERE released, then the Miner's Genius will already
// be in the Exiled Supply.
                if (miner.data.share & MINER_SHARE_RELEASED == 0) {
                    _unlock(owner, miner.data.genius - rs.premiumGenius);
                }
                else {
// TODO: verify that rs.premiumGenius includes the LEM Claim reward
// And is it proper to remove {_admit} the difference?  Seems right... but need
// to verify.
                    _admit(owner, miner.data.genius - rs.premiumGenius);
                }
            }

            // EEM mode is Benevolence
            else {
// TODO: research:
// If we are doing POB on the Miner, does the entire Mining supply (Genius and
// Rewards) get distributed to the Revenue pool and Genius Treasury?
//
// TODO: combine this 'if' into an 'else if', replacing the 'else' above
                if (miner.data.share & MINER_SHARE_RELEASED == 0) {
                    _lockExiled(miner.data.genius - rs.premiumGenius);
                }
                // Do nothing if the shares have already been released because
                // all Genius is already in the Exiled Supply.
            }
        } // End payout Net Genius

// TODO: implement:
// It will be super useful to have a function that takes the total reward premium
// and determines the Net Genius and Net Rewards to go to the owner!

        // STEP 2: payout the Net Rewards

// TODO: research, specs, and implementation:
// If there is a beneficiary, they will get all of the rewards.  Else the
// rewards will be distributed per the POB Mining specifications.
        if (rs.rewards - rs.premiumRewards != 0) {
            // Else if the EEM mode is NOT `benevolence`, then we pay the owner
            // of the miner.

            // If the EEM mode is NOT benevolence, then we will pay some real
            // account the Rewards.
            if (benevolence == 0) {
                // Who do we pay?  Pay the owner by default.
                if (miner.beneficiary == address(0)) {
                    _admit(owner, rs.rewards - rs.premiumRewards);
                }

                // Else: when a Miner's rewards beneficiary is specified, then
                // pay them the rewards instead.
                else {
                    _admit(miner.beneficiary, rs.rewards - rs.premiumRewards);
                }
            }

            // Else: no action is necessary, because when ending mode is POB,
            // no one will be paid the rewards.  In this situation, the rewards
            // just stay in the Exiled Supply.
        }

// TODO: research LEM distribution.  I believe Advanced Miners and others get a
// piece, and that must be implemented...
//
// HOWEVER, the RS Premium must be known if this has happened, or a data struct
// that includes the payouts to be distributed (minus the RS Premium).
    }

    /**
     * @dev In regards to Miner End *CREDIT* Payouts, all functions use the
     * same notations for the supply accounting changes that will be made.  Note
     * that if any Miner's released shares resulted in an LEM Claim Reward being
     * paid, the LEM Claim Reward must be added to Net Genius Genius (below) in
     * order for the accounting to balance.  Also remember that when Releasing
     * Shares on a Credit Miner does not result in Genius being paid to the
     * msg.sender, but instead it results in an attempt to settled Genius Credit
     * for the Miner's collateral held within the Vault.  The msg.sender may or
     * may not receive Genius Credit collateral tokens.
     *
     * With these necessary accounting changes, the following keys are reserved
     * and introduced only for Credit Miner endings:
     *
     *      Genius Credit: the Miner's Genius Credit.  This amount is always
     *          removed from the Vault's accounting when the Miner's Credit is
     *          cleared.
     *      Genius Credit Premium: this is the Genius to be paid, as a result
     *          of the Miner's Credit portion that has already been settled by
     *          the crowd, as a premium for ending late.
     *      Net Genius Credit: the Miner's Genius Credit minus the Genius Credit
     *          Premium.
     *
     *      Net Collateral: this is the portion of the Genius Credit that has
     *          not been settled by the crowd, and therefore, it will be sent
     *          back to the owner (minus the Settlement Premium).  Note that
     *          the owner will never receive their Gross Collateral back because
     *          once the Miner's Genius Credit is cleared, the Miner pays a
     *          premium for borrowing the Genius Credit.
     *
     * NOTE: Genius Credit is never "paid out".  Instead, the portion of the
     * Miner's Genius Credit settlement is paid in Genius token.  In this
     * context, "Genius Credit" means the portion of Genius Credit, in Genius,
     * that did not need to be settled to clear the Credit Miner's outstanding
     * credit.
     *
     * Likewise, the prior Rewards definitions refer to only Genius being paid
     * out.  Rewards are always paid in Genius token.
     *
     *      Total Premium: a portion of the Rewards Premium, only, that is paid
     *          to the Genius Treasury.  In other words, this is a Premium that
     *          only applies to the Genius (not Genius Credit) amount.  In
     *          regards to any Premium paid from the Collateral, that Premium
     *          will remain in the Vault and is automatically managed (by the
     *          Vault) to increase the price of GENI.
     */

    /**
     * @dev CREDIT Normal End Mining (non-credit)
     */
// TODO: pack parameters
    function neCreditPayout(
        address owner,
        uint16 benevolence,
        uint80 rewards,
        LibGenius.MinerEndResults calldata miner
    ) external {
// TODO: does this need to be nonReentrant?  maybe
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: gas optimization:
// Combine these transactions so that there are less reads/updates to storage.
// Perhaps ERC1618 can have a combined function?  {unlockAndAdmit} ?

// TODO: responsibly implement 'unchecked'

        // STEP 1: return the Genius Credit to the Vault and calculate the
        // Net Genius to give to the owner.

// TODO: gas optimization:
// If *only* Genius calls clearGeniusCredit ... wait, nah, no, it's not.  But if
// possible, maybe it's OK for only Genius to call this function?  Actually yea
// that makes sense considering that we can lessen the CCCs by having Genius
// work intimately with 'clear genius credit'...

        // The amount of Genius Credit "returned" to the Vault.  Any amount of
        // the Genius Credit that was not returned to the Vault is permitted to
        // enter circulation as Genius token! :)

// TODO: research: it has not been determined yet whether netGenius will need
// the RS Reward removed from it.  Once this is determined, `netGenius` must be
// documented (via comment here) to clarify whether or not it includes the RS
// Premium.  Furthermore, the comment must also clarify whether or not the RS
// Premium needs to be removed from the `netGenius`.
//
// NOTE: this function is for "Normal Ending", and when this happens, it is not
// possible for there to be an RS Premium.
        uint256 netGenius;
        uint256 premiumGenius;
        uint256 treasuryGenius;

        unchecked {
// TODO: implement:
// We may want {clearGeniusCredit} to also return the settlement fee?  This is
// also applied to the netGenius, and that amount will go from the mining supply
// to the exiled supply.
//
// Also, it may be less calculations to simply calculate the GROSS Genius Credit
            // Remember: Genius Credit may never enter the Normal Supply.  This
            // credit will be burned.
            uint256 netGeniusCredit = _v2vault.clearGeniusCredit(
                PackedClearGeniusCredit({
                    owner: owner,
                    minerKey: miner.key,
                    genius: miner.data.genius,
                    beneficiary: miner.beneficiary,
                    startDay: miner.data.startDay,
                    benevolence: benevolence,
                    unused: 0
                })
            );

// TODO: implement: we should remove the RS Premium from the netGenius!  There
// must be an overflow check without reverting.
// TODO: implement: RS Premium should also give a lil piece to the Treasury and
// Advanced Miners... ;x  Since those Advanced Miners did lose a piece ;x
            // All Genius Credit is returned to the Vault, and what is remaining
            // is the raw GENI tokens permitted to enter the Normal Supply.
            netGenius = miner.data.genius - netGeniusCredit;

// TODO: need comment proving that overflow is not possible

            // It's possible, but highly improbable, that the netGenius will
            // ever be zero.  This can only happen when no one redeemed the
            // Miner's collateral token.  Therefore, we will not perform this
            // logical check unless necessary to prevent an Overflow.
            // if (netGenius != 0) {
            uint256 premium
                = creditPremium(currentGeniusDay() - miner.data.startDay);

            // Note: if netGenius is < 20, then it is not possible for there to
            // be any premium, and we do not need to distribute the premium.
            if (netGenius > 19) {
// TODO: discuss: should the premium be based on the entire Genius Credit amount?
// probably not since {clearGeniusCredit} applies a premium only to the amount of
// Collateral that has been unlocked -- NOT to the entirety of the Genius Credit.
                premiumGenius = netGenius * premium / PHI_PRECISION;

                if (premiumGenius == 0) {
                    ++premiumGenius;
                    --netGenius;
                }
                else {
                    // STEP 2: Calculate the extra revenue to give to Advanced
                    // Miners and the Treasury's revenue.

                    // Overflow not possible: the `premiumGenius` is a portion
                    // of `netGenius`.
                    netGenius -= premiumGenius;

                    // Else if the premium is greater than 1:
                    // (This is the same as != 0 and != 1, and therefore this is
                    // used just to save the smallest pip of gas!)
                    if (premiumGenius != 1) {
// TODO: research:
// Consider 'revenue' being accounted for within the Genius contract instead of
// the Calendar contract?  Only if this reduces overall CCCs throughout the
// entire contract ecosystem.
                        // We do not need to store the extra revenue calculation
                        // into memory.  This value can just be added to the
                        // overall extra revenue, accounted by the Calendar.
                        // The remainder of the premium is the amount that will
                        // stay in the exiled supply, indefinitely.
                        _v2calendar.increaseRevenue(
                            premiumGenius * PHI_NPOW_1 / PHI_PRECISION);

                        if (premiumGenius > 6) {
                            treasuryGenius
                                = premiumGenius * PHI_NPOW_4 / PHI_PRECISION;
                        }
                    }
                }
            }
        } // end unchecked

        // STEP 3: handle Normal (or Exiled) Supply accounting
// TODO: gas optimization: the accounting can be simplified to prevent redundant
// reads and updates.  Ultimately, these are the accounting operations that we
// want to happen:

        // If the Genius (Credit) was *not* already Exiled due to a RS Premium
        // paid out for the Release of this Miner's Shares...
// TODO: replace 'true' with a conditional check to ensure no RS Premium was
// removed from the Genius Credit, which would result in the Miner's Genius
// Credit being in the Exiled Supply.
//
// WAIT!  It's probably better to just remove the RS Premium from the Mining
// Supply.

// TODO: gas optimization: perhaps it's better to simply perform these operations
// in the code above when the items are being calculated?  It may even become
// unnecessary to store the calculations into memory :D

// TODO: gas optimization: may not be possible to optimize gas since the extra
// operations to perform the logical checks may net 0 gas savings.
        // - `netGenius` to be paid to the owner.  Net Genius does not
        //   include the Premium amount that was used for holding the
        //   Credit since the day the Miner was created.
        //
        // - All Genius Credit (miner.data.genius) must be removed from the
        //   Mining Supply.
        //
        // - Premium (minus the amount that will go to the treasury) must be
        //   in the Exiled Supply.
        //
        // - treasuryGenius comes from the Premium, which was derived (and
        //   removed) from the netGenius amount.
        //
        // - All rewards are given to the end user -- from the Exiled Supply :)
        //   Because that's what Miners do: extract from the Exiled Supply.

        // Remove the entire Genius Credit from the Mining Supply, and the
        // owner's account will receive the `netGenius`.
// TODO: check accounting math :|

// TODO: research:
// When doing benevolence on Mining, do the tokens that WOULD have been received
// by the Miner owner all get burned?  Or are they redistributed?  Probably
// better for the ecosystem that they're redistributed!

        // With the Benevolence ending mode, the only supply that will get into
        // the Normal Supply is the Treasury's revenue.
        if (benevolence == 0) {
// TODO: gas optimization: is it better to have the more probable condition in
// the beginning of the if/else ?   Or is it better to have the condition that
// refrains from negating the condition?  (e.g. using !, !=, etc.)
            if (netGenius == 0) {
                _burnMining(miner.data.genius);
            }
            else {
                _unlock(owner, netGenius);
                unchecked {
                    _burnMining(miner.data.genius - netGenius);
                }
            }

            if (rewards != 0) {
                _admit(
                    miner.beneficiary == address(0) ? owner
                        : miner.beneficiary,
                    rewards
                );
            }
        }
        else {
            _burnMining(miner.data.genius);
            // No need to pay the Miner's Rewards -- they will remain in the
            // Exiled Supply.
        }

// TODO: check if premiumGenius and/or treasuryGenius is zero -- because we won't do this
// stuff if it's zero.
        if (treasuryGenius == 0) {
// TODO: gas optimization:
// It is probably better to do this operation once the math is calculated (above)
            if (premiumGenius != 0) {
                _exile(address(0), premiumGenius);
            }
        }
        else {
            // When `treasuryGenius` > 0, it's not possible for the Premium to
            // be 0.
            _exile(address(0), premiumGenius - treasuryGenius);
            // We are 'minting' because the premium amount of GENI was
            // burned with {_burnMining}.
            _mint(treasury, treasuryGenius);
        }
    }

    /**
     * @dev CREDIT Late End Mining (non-credit)
     */
    function leCreditPayout(
        address owner,
        uint16 benevolence,
        LibGenius.MinerEndResults calldata miner,
        LibGenius.RewardSummary calldata rs
    ) external {
// TODO: does this need to be nonReentrant?  maybe
        if (msg.sender != GENIUS_CONTRACT_REWARDS) {
            revert EUnauthorized();
        }

// TODO: review this code for accuracy once all TODOs are handled for the
// neCreditPayout.

        // STEP 1: return the Genius Credit to the Vault and calculate the
        // Net Genius to give to the owner.

        // The amount of Genius Credit "returned" to the Vault.  Any amount of
        // the Genius Credit that was not returned to the Vault is permitted to
        // enter circulation as Genius token! :)

// TODO: research: it has not been determined yet whether netGenius will need
// the RS Reward removed from it.  Once this is determined, `netGenius` must be
// documented (via comment here) to clarify whether or not it includes the RS
// Premium.  Furthermore, the comment must also clarify whether or not the RS
// Premium needs to be removed from the `netGenius`.
        uint256 netGenius;
        // These are the Premiums for holding Genius Credit -- they are
        // different Premiums from those calculated for the Miner's Reward
        // Summary.
        uint256 premiumGeniusCredit;
        uint256 treasuryGeniusCredit;

        unchecked {
// TODO: implement:
// We may want {clearGeniusCredit} to also return the settlement fee?  This is
// also applied to the netGenius, and that amount will go from the mining supply
// to the exiled supply.
//
// Also, it may be less calculations to simply calculate the GROSS Genius Credit
            // Remember: Genius Credit may never enter the Normal Supply.  This
            // credit will be burned.
            uint256 netGeniusCredit = _v2vault.clearGeniusCredit(
                PackedClearGeniusCredit({
                    owner: owner,
                    minerKey: miner.key,
                    genius: miner.data.genius,
                    beneficiary: miner.beneficiary,
                    startDay: miner.data.startDay,
                    benevolence: benevolence,
                    unused: 0
                })
            );

// TODO: implement: we should remove the RS Premium from the netGenius!  There
// must be an overflow check without reverting.
// TODO: implement: RS Premium should also give a lil piece to the Treasury and
// Advanced Miners... ;x  Since those Advanced Miners did lose a piece ;x
            // All Genius Credit is returned to the Vault, and what is remaining
            // is the raw GENI tokens permitted to enter the Normal Supply.

// TODO: we need to prove this calculation
            // Overflow not possible because _min() constrains the value to be
            // no larger than the Miner's Genius (Credit).
            netGenius = miner.data.genius - _min(
                miner.data.genius,
                netGeniusCredit + miner.rsPremium
            );
// TODO: ^-- the math may be easier for accounting to not include the RS Premium

            // For LEM, it's much more probable that the `netGenius` can be 0.
            // It is worth the logical check.
            if (netGenius != 0) {
                // `premium` will be stored in PHI_PRECISION
// TODO: need comment proving that overflow is not possible
                uint256 premium
                    = creditPremium(currentGeniusDay() - miner.data.startDay);

                // Note: if `netGenius` is < 20, then it is not possible for
                // there to be any premium, and we do not need to distribute the
                // premium.
                if (netGenius > 19) {
                    premiumGeniusCredit = netGenius * premium / PHI_PRECISION;

                    if (premiumGeniusCredit == 0) {
                        ++premiumGeniusCredit;
                        --netGenius;
                    }
                    else {
                        // STEP 2: Calculate the extra revenue to give to
                        // Advanced Miners and the Treasury's revenue.

                        // Overflow not possible: the `premiumGenius` is a
                        // portion of `netGenius`.
                        netGenius -= premiumGeniusCredit;

                        // Else if the premium is greater than 1:
                        // (This is the same as != 0 and != 1, and therefore
                        // this is used just to save the smallest pip of gas!)
                        if (premiumGeniusCredit != 1) {
                            _v2calendar.increaseRevenue(premiumGeniusCredit
                                * PHI_NPOW_1 / PHI_PRECISION);

                            if (premiumGeniusCredit > 6) {
                                treasuryGeniusCredit = premiumGeniusCredit
                                    * PHI_NPOW_4 / PHI_PRECISION;
                            }
                        }
                    }
                }
            }
        } // end unchecked

        // STEP 3: handle Normal (or Exiled) Supply accounting

        // If the Genius (Credit) was *not* already Exiled due to a RS Premium
        // paid out for the Release of this Miner's Shares...
//        if (miner.rsPremium == 0) {
// TODO: gas optimization: may not be possible to optimize gas since the extra
// operations to perform the logical checks may net 0 gas savings.

        // - `netGenius` to be paid to the owner.  Net Genius does not include
        //   the Premium amount that was used for holding the Credit since the
        //   day the Miner was created.
        //
        // - All Genius Credit (miner.data.genius) must be removed from the
        //   Mining Supply.
        //
        // - Premium (minus the amount that will go to the treasury) must be in
        //   the Exiled Supply.
        //
        // - treasuryGenius comes from the Premium, which was derived (and
        //   removed) from the netGenius amount.

        // Remove the entire Genius Credit from the Mining Supply, and the
        // owner's account will receive the `netGenius`.
// TODO: check accounting math :|

        // STEP 1: handle the Net Genius
        if (benevolence == 0) {
// TODO: update all NEM and LEM code: the Mining Supply will always remain in
// the Mining Supply -- Release Shares will not move Mining -> Exiled.
//
// ^-- And because of this, we may be able to merge the "End Mining" payout
// functions?
            if (netGenius == 0) {
                _burnMining(miner.data.genius);
            }
            else {
                _unlock(owner, netGenius);
                unchecked {
                    _lockExiled(miner.data.genius - netGenius);
                }
            }

            // Payout the rewards to the proper receiver
            // NOTE: 'rewards' and 'premiumRewards' could be 0
// TODO: gas optimization: do we bother to ignore the subtraction if premiumRewards is 0?
// TODO: research:
// Is it possible for the Credit Premium to be charged to the rewards?  I don't
// think so, but I also don't know the answer!  This is important because if
// this is true, then we will need to remove some value from the Rewards.
            if (rs.premiumRewards == 0) {
                if (rs.rewards != 0) {
                    _admit(
                        miner.beneficiary == address(0) ? owner
                            : miner.beneficiary,
                        rs.rewards
                    );
                }
            }
            else {
                // When `rs.premiumRewards` is > 0, it's not possible for
                // the Miner's Rewards to be 0.
                unchecked {
                    _admit(
                        miner.beneficiary == address(0) ? owner
                            : miner.beneficiary,
                        // Overflow not possible: `premiumRewards` is a
                        // fraction of the Miner's Rewards.
                        rs.rewards - rs.premiumRewards
                    );
                }
            }
        }

        // Else this Miner was ended benevolently, and all Net Genius and Net
        // Premium will be burned.
        else {
            // PART A: Miner Genius accounting
            if (netGenius == 0) {
                _burnMining(miner.data.genius);
            }
            else {
                _burnMining(netGenius);
                unchecked {
                    _lockExiled(miner.data.genius - netGenius);
                }
            }

            // PART B: Miner Rewards accounting -- no (trans)action necessary
            // because the rewards will remain in the Exiled Supply.
// TODO: implement: also for NEM Benevolence we will pay the beneficiary if a
// Miner Rewards Beneficiary is specified.
            if (miner.beneficiary != address(0)) {
                unchecked {
                    _admit(miner.beneficiary, rs.rewards - rs.premiumRewards);
                }
            }
        }

        // PART C: Treasury Revenue (next scope after this condition)
        if (treasuryGeniusCredit == 0) {
            if (premiumGeniusCredit != 0) {
                _exile(address(0), premiumGeniusCredit);
            }
        }
        else {
            // When `treasuryGenius` > 0, it's not possible for the Premium to
            // be 0.
            _exile(address(0), premiumGeniusCredit - treasuryGeniusCredit);
            // We are 'minting' because the premium amount of GENI was
            // burned with {_burnMining}.
            _mint(treasury, treasuryGeniusCredit);
        }
// TODO: ^-- the above can be much more DRY !
    }

    /***************************************************************************
     *
     *
     * EXTERNAL VIEWS only for the UI (not internal, not public)
     *
     *
     **************************************************************************/

    /**
     * @dev Market price of Genius relative to the token parameter
     */

    /**
     * @dev The Price of GENI relative to the `token`.  If the Genius token is
     * passed as the `token`, then the value will be 1.
     */
    function price(address token) public view override returns(uint256) {
        return _v2vault.price(token);
    }

    /**
     * @dev Market Cap -- Price * Total Supply
     */
    function marketcap(address token)
        external view override returns(uint256)
    {
// TODO: test that this is giving us the proper value that we want
// TODO: maybe do not do 'unchecked' since this will likely only be a view that is not
// used within any Genius contracts?  If these market insights functions are not used
// within any contracts, then:
//
// 1. They should definitely be 'external'
// 2. Sure, let's use unchecked
        unchecked {
            return price(token) * totalSupply();
        }
    }

    /**
     * @dev The Fully-Diluted Market Cap -- Price * Max Supply
     */
    function fdmc(address token) external view override returns(uint256) {
        unchecked {
            return price(token) * maxSupply();
        }
    }

    /**
     * @dev The Total Locked Value -- Price * Mining Supply
     *
     * As simple as the equation is, calculating this is extremely complex;
     * however, the calculations (which involved the Genius Vault issued credit
     * and outstanding credit) can be drastically simplified by using the Mining
     * Supply :)
     */
    function tvl(address token) external view override returns(uint256) {
        unchecked {
            return price(token) * supply().mining;
        }
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    function virtualSupply() public view override returns(uint256) {
        return _v2vault.virtualSupply();
    }

    /**
     * @dev Let's the world know if Genius is in Phase 3
     */
    function phase3() external view returns(bool) {
        SupplyAccounting memory s = supply();
        return s.genius < _v2vault.virtualSupply();
    }

    /**
     * @dev Claims for initial GENI distribution
     * @param participant is the sacrifice participant that can claim
     * @param amount claimant's amount of GENI to distribute
     * @param proof  array of hashes up the merkleTree
     * @param mintNft  The EOA's preference of whether or not to spend gas for
     *                 the chance of minting an NFT.
     */
    function claimGenius(
        address participant,
        uint256 amount,
        bytes32[] calldata proof,
        bool mintNft
    ) external nonReentrant {
        // STEP 1: use the pre-exodus Genius contract to claim sacrifice tokens
        if (currentGeniusDay() < EXODUS_DEADLINE_DAY) {
            revert EWaitUntilDeadline();
        }

        // STEP 2: on or after the exodus deadline, users may only claim Genius
        // if they had not claimed their Genius on the pre-exodus contract AND
        // they haven't claimed their Genius on v2.
        if (
            !canClaim(participant, amount, proof) &&
            !_v1genius.canClaim(participant, amount, proof)
        ) {
            revert NoClaimExists();
        }

        // STEP 3: they will now claim their Genius!
        claimed[participant] = true;
        if (mintNft) {
// TODO: test that this guarantees a mint (100% probability)
            _v2nftController.mintNft(participant, PackedMintNft({
                chances: uint96(PHI_PRECISION),
                mode: 0,
                weight: 0,
                salt: 1,
                unused: 0
            }));
        }

// TODO: need test cases for this new implementation of {claimGenius}
        if (participant == msg.sender) {
//            ERC20(address(this)).transfer(participant, amount);
            _mint(participant, amount);
            emit LibGenius.ClaimGenius(participant, uint64(amount));
            return;
        }

        // the msg.sender will receive 100 GENI, and the remainder goes to the
        // lazy owner of the claim :)
//        ERC20(address(this)).transfer(msg.sender, 100000000000);
        _mint(msg.sender, 100000000000);
        unchecked {
//            ERC20(address(this)).transfer(participant, amount - 100000000000);
            _mint(participant, amount - 100000000000);
        }

        emit LibGenius.ClaimGenius(participant, uint64(amount));
    }

// TODO: if we have time, allow us to "claimToken" on any Genius contract -.-
// Implement on the GeniusCore.lib level.  It's ridiculous how much value people
// send to contracts!!!  Of course, this functionality must be overridden on the
// Collateral Vault so that the Grantor may only take collateral tokens that do
// not 'exist' as a CV managed token.
//
// Likewise, GENI token on other contracts, which are expected to utilize a GENI
// balance within the contract, should also not allow the Grantor to claim those
// tokens.


// TODO: implement this into the Mining contract (if we can)
// ...because this function require that the user already HAS a miner (or that the
// user is creating their miner for the first time and will have a miner soon...)

//    /**
//     * @dev Mining Calculations
//     */
//// TODO: consider packing these parameters... because gas research shows it saves gas when the UI packs these.
//// period will be 1, 10, 100, or 1000. (16 bit)
//// max days is 24 bits
//// if it's better on gas for mintNft to be uint8 versus bool, then reimplement to do uint8
//    function miningCalculations(uint256 period, uint256 maxWork, bool mintNft) external nonReentrant {
//        // STEP 1: user must own a Miner
//// TODO: require the user to have a miner?  if so, required the minerKey as a parameter
//
//        // STEP 2: Prepare summarizer parameters
//        PackedCalendarSummarize memory packed = PackedCalendarSummarize({
//            mintNft: mintNft ? 1 : 0,
//// do we actually need to know or set the summarizer? ;x
////      Yes.  GENFT Minter needs it.
//            summarizer: msg.sender,
//            // The Genius Supply accounts will be provided only if the miner
//            // will perform calculations for single day summaries.
//            miningSupply: 0,
//            maxWork: uint16(maxWork),
//            period: uint16(period),
//            entireSupply: 0
//// IDEA: also pass other values from other contracts.  if these values do not exist,
//// then let's take it as a hint that the Calendar contract needs to grab these values
//// themselves :D
//        });
//
//        // STEP 3: execute the calculations to create the summary(ies).  We will
//        // calculate the mining rewards for the end user during this Step.
//        if (period == 1) {
//            // STEP 3A: the single-day summary calculations need to know the
//            // Genius Supply information as well as Mining Shares.
//            SupplyAccounting memory s = supply();
//// TODO: it appears that we do not need the mining nor exiled supply for these
//// summarizations, and therefore, we will see how the compilation results when we
//// remove them :)
////            packed.miningSupply = uint88(s.mining);
////            packed.exiledSupply = uint88(s.exiled);
//            packed.entireSupply = calculateReserveSupply(s);
//            _updateSupplyBySummary(msg.sender, period,
//                _v2calendar.miningCalculations(packed));
//        }
//        else {
//            _admitBySummary(msg.sender, period,
//                _v2calendar.makeGeniusSummary(packed));
//        }
//    }

// TODO: we may not need this function because it appears that summarization
// calculations only need to know the reserve supply.  Aka, the "ENTIRE" supply.
//    function exiledAndReserveSupply()
//        external view returns(uint88 exiledSupply, uint88 entireSupply)
//    {
//        SupplyAccounting memory s = supply();
//        exiledSupply = uint88(s.exiled);
//        entireSupply = _entireSupply(s);
//    }

    function updateSupplyBySummary(
        address beneficiary,
        uint256 period,
        CalendarResults memory results
    ) external {
        if (msg.sender != GENIUS_CONTRACT_CALENDAR) {
            revert EUnauthorized();
        }

        _updateSupplyBySummary(beneficiary, period, results);
    }

    function admitBySummary(
        address beneficiary,
        uint256 period,
        uint256 numPeriods
    ) external {
        if (msg.sender != GENIUS_CONTRACT_CALENDAR) {
            revert EUnauthorized();
        }

        _admitBySummary(beneficiary, period, numPeriods);
    }

// TODO: gas optimization: make a separate function that does not update the
// exiled supply.  Only the SINGLE DAY SUMMARY functions need to do this, and
// the other functions can simply {_admin}.
    function _updateSupplyBySummary(
        address beneficiary,
        uint256 period,
        CalendarResults memory results
    ) internal {
// TODO: should we give this function a less ambiguous name to indicate that the
// Genius supply is updating for a single day summary?
        if (period != 1) {
            revert DevInvalidPeriod(period);
        }

        _exile(NULL_ACCOUNT, results.minted);
        _admit(beneficiary, results.numPeriods * SUMMARY_REWARD_1_DAY);

// TODO: gas optimization: if it's possible to implement the pseudo code, below,
// then we can reduce 1 update storage operation.  The {_exile} and {_admin}
// calls can do this, instead:
//
// YES!  Of course it is possible.  There is plenty of contract space and this
// contract has direct access to the ERC1618 abstract.  Therefore, we should do
// more complex accounting to save the extra read/write.  However, we should
// also experiment to see if the 'refactored' version (the one that prevents the
// extra read/write to storage) actually does save gas or not :)

//        // Update accounting -- may need to grab this from the ERC1618 interface
//        int88 totalReward = results.numPeriods * SUMMARY_REWARD_1_DAY;
//        int88 totalExiled = int88(results.minted - totalReward);
//
//        AccountingEntry[] memory journal = new AccountingEntry[](2);
//        journal[0] = AccountingEntry({
//            account: NULL_ACCOUNT,
//            genius: 0,
//            mining: 0,
//            exiled: totalExiled,
//            none: -totalExiled
//        });
//        txs[0] = TransferEvent({
//            from: NULL_ACCOUNT,
//            to: EXILED_ACCOUNT,
//            value: totalExiled
//        });
//
//        journal[1] = AccountingEntry({
//            account: EXILED_ACCOUNT,
//            genius: totalReward,
//            mining: 0,
//            exiled: -totalReward,
//            none: 0
//        });
//        txs[1] = TransferEvent({
//            from: NULL_ACCOUNT,
//            to: EXILED_ACCOUNT,
//            value: totalExiled
//        });
//// TODO: test cases to ensure this 'accounting entry' method does our math right :D
//// ...and does the transfer events correctly <3
//
//// TODO: gas optimization: does this '_batch' method really save gas versus simply
//// calling the {_exile} and {_admit} functions?
//        _batch(journal, txs);

        // Does {_exile} emit the Transfer log when minting to exile?  If so:
//        emit Transfer(NULL_ACCOUNT, EXILED_ACCOUNT, results.minted);
//        emit Transfer(EXILED_ACCOUNT, beneficiary, results.numPeriods * SUMMARY_REWARD_1_DAY);
        // ^-- but wait!  I do not believe we are able to access the Transfer log declaraction
        // from within Genius... are we?

// ^-- HOWEVER, {_exile} and {_admit} do very important overflow checks.  We will
// want to include those in the implementation, too.
    }

    function _admitBySummary(
        address beneficiary,
        uint256 period,
        uint256 numPeriods
    ) internal {
        uint256 miningRewards;

// TODO: the summary rewards can be made to guarantee profit.  How?  Do this:
//
// 1: reimburse the end user's gas in GENI by a factor of 2 *and* give them the
//    default summary reward in addition?
//
// 2: be aware of exactly how much gas summarization needs.
//
// 3: determine the price of GENI relative to ETH (use the 'price' function)
//    NOTE: this function will become more expensive because there will be an
//    extra CCC and another read from storage to determine this price.
//
//    ALSO NOTE: it's possible to skip the CCC if the end user is issuing
//    Genius Credit and has already hit the Vault contract before running into
//    this contract...
//
// 4: calculate the amount of GENI to receive so that it is "profitable" for the
// Miner to summarize the period.  A limit should be specified so that the Miner
// cannot receive more than X% of the entire daily revenue's inflation.
//
// Additional facts pertinent to this possible implementation:
//      - The minimum daily inflation is 27,660,276.6 GENI
//      - 10,000 GENI (for every day) is 0.03% of the supply
//      - 100,000 GENI (for every 10 days) is 0.3% of the supply
//      - 1,000,000 GENI (for every 1,000 days) is 3% of the supply
//
// Perhaps an acceptable "max" can be 4.236% ? :D
// And for the 1,000th day, the maximum "max" can be 7.236%
// (The maximum gas reimbursement with GENI will be 4.236%, and the actual
// mining reward will be another 3%)

        if (period == 10) {
            miningRewards = numPeriods * SUMMARY_REWARD_10_DAYS;
        }
        else if (period == 100) {
            miningRewards = numPeriods * SUMMARY_REWARD_100_DAYS;
        }
        else if (period == 1000) {
            miningRewards = numPeriods * SUMMARY_REWARD_1000_DAYS;
        }
        else {
            revert DevInvalidPeriod(period);
        }

        _admit(beneficiary, miningRewards);
    }

// TODO V2: required to support Miners contract ability to upgrade a miner

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/

    /**
     * @dev helper for validating if an address has GENI to claim
     * @return true if claimant has not already claimed and the data is valid, false otherwise
     */
    function canClaim(
        address participant,
        uint256 amount,
        bytes32[] calldata proof
    ) public view returns (bool) {
        bytes32 node = keccak256(abi.encodePacked(participant, amount));
        return
            !claimed[participant] &&
            MerkleProof.verify(proof, MERKLE_ROOT, node);
    }

    /**
     * @dev Adds the entirety of GENI from the account to be extra revenue for
     * Advanced Miners.
     */
    function addRevenue(uint256 amount) external nonReentrant {
// TODO: do we even need to worry about reentrancy?
        // Exile the tokens so miners can extract them
        _exile(msg.sender, amount);
        _v2calendar.increaseRevenue(amount);
    }

// TODO: make a batch function for merchant use

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/
}
