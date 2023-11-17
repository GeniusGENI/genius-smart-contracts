// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-ERC20Permit.sol";
import "@openzeppelin/contracts/utils/cryptography/MerkleProof.sol";
import "./ERC1618/ERC1618.sol";
import "./GeniusCore.sol";
import "./GeniusLib.sol";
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

// TODO: version 1 errors -- consider using what's in GeniusLib instead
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

// TODO: We may not need to access these.  If that's the case, remove them.  If we do need to access
// them, then put them ABOVE this TODO.
    function advLockedSupply() external view returns(uint256);
    function basicLockedSupply() external view returns(uint256);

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
        address _grantor,
        address _treasury
    ) ERC1618("Genius", "GENI") ERC1618Permit("Genius") {
        if (_grantor == address(0) || _treasury == address(0)) {
            revert ENullAddress();
        }
        grantor = _grantor;
        treasury = _treasury;

        // TODO: this is still being determined and specified
        // STEP 1: Migrate Pertinent Genius accounting

        _v1genius = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN);
// TODO: alternatively, set the grantor/treasury that is within the Genius v1 contract.
//        grantor = _v1genius.oaGrantor();
//        treasury = _v1genius.oaBeneficiary();

        _v2cv = ICollateralVaultAccess(GENIUS_CONTRACT_COLLATERAL_VAULT);
        _v2auction = IAuctionAccess(GENIUS_CONTRACT_AUCTIONS);
// TODO: we will likely need the following contracts, too:
//      - v2colAuction (collateral auction)
//      - v2rewards
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
        _v2premium = IPremiumAccess(GENIUS_CONTRACT_PREMIUM);
// TODO: ^-- check that any of these are even still being used ;)

// TODO: update treasury / grantor cache in each connected contract
    }

/**
 * @dev Contract Setter Functions
 *
 * TODO: The goal is to remove all of these functions, entirely.  They will exist here, and be
 * removed from time-to-time, once the constructors for all other contracts have been finished
 * and are verified / peer-reviewed to "setup" properly.
 */

// TODO: remove setAuctionContract.  Having constants will likely resolve the need to do this :)
//    /**
//     * @notice public facing, shielded. Only OA can set the auction.
//     * @notice auction house must be set before auction functions are operable
//     */
//    function setAuctionContract(address _auction) external {
//// NOTE: OA Grantor check removed because deployment will include these "set"
//// functions.  The actual gate that will prevent the Auction Contract being
//// set again is the requirement that address(v2auction) is not yet set.
////        require(msg.sender == oaGrantor && address(v2auction) == address(0), "u");
//        if (_auction == address(0)) revert ENullAddress();
//        if (address(v2auction) != address(0)) revert EUnauthorized();
//        address(v2auction) = _auction;
//        v2auction = IGeniusAuction(_auction);
//        v2cv.setAuctionContract(_auction);
//    }

// TODO: remove setStabilityPoolAddress.  Contract constants will likely resolve the need for this.
//    /**
//     * @dev only callable by oaGrantor, set stability pool address (only callable once)
//     */
//    function setStabilityPoolAddress(address _stabilityPool) external {
//// NOTE: this prevents Stability Pool from being set again AFTER deployment
//// by ensuring that the contract address has not already been set.
////        require(msg.sender == oaGrantor && address(v2cv) == address(0), "u");
//        if (_stabilityPool == address(0)) revert ENullAddress();
//        if (address(v2cv) != address(0)) revert EUnauthorized();
//        address(v2cv) = _stabilityPool;
//        v2cv = IStabilityPool(_stabilityPool);
//        // NOTE: to prevent a circular dependency, the OA Grantor will need to
//        // call this separately.
//        //v2auction.setStabilityContract(_stabilityPool);
//    }

// TODO: remove setCalendarContract.  New constants will likely resolve the need for this.
//    /**
//     * @dev only callable by oaGrantor, set calendar address and calls setters on calendar and auction (only callable once)
//     */
//    function setCalendarContract(address _calendar) external {
//// NOTE: this prevents Calendar from being set again AFTER deployment by
//// ensuring that the contract address has not already been set.
//        if (_calendar == address(0)) revert ENullAddress();
//        if (address(v2calendar) != address(0)) revert EUnauthorized();
//        address(v2calendar) = _calendar;
//        v2calendar = IGeniusCalendar(_calendar);
//        v2auction.setCalendarContract(_calendar);
//    }

// TODO: remove setPenaltyContract.  New constants will likely resolve the need for this.
//    /**
//     * @dev only callable by oaGrantor, set penalty address and calls setters on calendar, stability pool and auction (only callable once)
//     */
//    function setPenaltyContract(address _pcAddress) external {
//// NOTE: this prevents Penalty from being set again AFTER deployment by
//// ensuring that the contract address has not already been set.  The deploy
//// scripts manage and ensure that this is set at launch.
//        if (_pcAddress == address(0)) revert ENullAddress();
//        if (address(v2premium) != address(0)) revert EUnauthorized();
////        require(
////            msg.sender == oaGrantor &&
////            address(v2premium) == address(0) &&
////            address(v2calendar) != address(0) &&
////            address(v2cv) != address(0) &&
////            address(v2auction) != address(0)
////        , "u");
//
//// NOTE: combining these saves 0.111 KB.
////        require(msg.sender == oaGrantor && address(v2premium) == address(0), "u");
////        require(address(v2calendar) != address(0), "1");
////        require(address(v2cv) != address(0), "2");
////        require(address(v2auction) != address(0), "3");
//        v2premium = IPenalty(_pcAddress);
//        address(v2premium) = _pcAddress;
//        v2calendar.setPenaltyContract(_pcAddress);
//        v2cv.setPenaltyContract(_pcAddress);
//        v2auction.setPenaltyAddress(_pcAddress);
//    }

// TODO: remove setMinersContract.  New constants will likely resolve the need for this.
//    /**
//     * @dev only callable by oaGrantor, sets miners address and calls setters on auction, calendar and stability pool (only callable once)
//     */
//    function setMinersContract(address _minersAddress) external {
//// NOTE: this prevents Miners from being set again AFTER deployment by
//// ensuring that the contract address has not already been set.  The deploy
//// scripts manage and ensure that this is set at launch.
////        require(msg.sender == oaGrantor && address(v2miners) == address(0), "u");
//        if (_minersAddress == address(0)) revert ENullAddress();
//        if (address(v2miners) != address(0)) revert EUnauthorized();
//        address(v2miners) = _minersAddress;
//        v2miners = IMiners(_minersAddress);
//        v2auction.setMinersContract(_minersAddress);
//        v2calendar.setMinersContract(_minersAddress);
//        v2cv.setMinersContract(_minersAddress);
//        v2premium.setMinersContract(_minersAddress);
//    }

// TODO: remove setHexodusContract.  New constants will likely resolve the need for this.
//    function setHexodusContract(address _hexodus) external {
//        if (_hexodus == address(0)) revert ENullAddress();
//        if (msg.sender != oaGrantor || hexodusAddress != address(0)) {
//            revert EUnauthorized();
//        }
//        hexodusAddress = _hexodus;
//        v2miners.setHexodusContract(_hexodus);
//        v2calendar.setHexodusContract(_hexodus);
//    }

// TODO: remove setGnftContract.  New constants will likely resolve the need for this.
//    /**
//     * @notice set up Genius NFT controller
//     * @dev allowed only by OA grantor or deployer
//     * @param _gnftAddress address of genius NFT controller
//     */
//    function setGnftContract(address _gnftAddress) external {
//// NOTE: GNFT will be launched after the core Genius contracts, and therefore,
//// it is necessary to also gate the setting of GNFT's address by limiting this
//// action to the OA Grantor.
//        if (_gnftAddress == address(0)) revert ENullAddress();
//        if (msg.sender != oaGrantor || address(v2nftController) != address(0)) {
//            revert EUnauthorized();
//        }
//        address(v2nftController) = _gnftAddress;
//        v2nftController = IGnft(_gnftAddress);
//
//        v2auction.setGnftContract(_gnftAddress);
//        v2calendar.setGnftContract(_gnftAddress);
//        v2miners.setGnftContract(_gnftAddress);
//        v2cv.setGnftContract(_gnftAddress);
//    }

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
    ICollateralVaultAccess internal immutable _v2cv;
    IAuctionAccess internal immutable _v2auction;
    ICalendarAccess internal immutable _v2calendar;
    IPremiumAccess internal immutable _v2premium;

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

// TODO: REMOVE THIS FUNCTIONALITY BEFORE GOING LIVE!!!
    function mintFree() external nonReentrant {
        // Mints 12,987,555 GENI
        _mint(msg.sender, 12987555 * GENIUS_PRECISION);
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

// NOTE: adv+basic locked is now stored in this._supplyStorage.locked
// TODO: IMPLEMENT MIGRATION
    uint256 public advLockedSupply;
    uint256 public basicLockedSupply;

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
    address public grantor;
    address public treasury;

    // Have these users claimed their sacrifice?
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
// TODO: is this 'mint' function even called anymore?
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
        if (
            msg.sender != GENIUS_CONTRACT_COLLATERAL_VAULT &&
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
     * @dev transfers tokens FROM a user to the Genius Treasury
     */
// TODO: are there any security issues?  for example, can't anyone just call this
// function and automatically send someone's tokens to the treasury?  That'd suck :D
//
// Yea, should gate this for audited Genius contracts.  Any other security issues?
// ...why will anyone use this function???
// I guess it makes sense cause a CCC would be IERC(GeniusAddress).transfer -.-
    function transferToTreasury(address from, uint256 amount) external {
        if (msg.sender != GENIUS_CONTRACT_MINERS) {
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
//            reserveSupply: 0    //_reserveSupply(s)
//        });
//
//        GeniusLib.ShareSummary memory shares;// = _v2miners.shareSummary();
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
//            reserveSupply: _reserveSupply(s)
//        });
//
//        GeniusLib.ShareSummary memory shares = _v2miners.shareSummary();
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
//            reserveSupply: _reserveSupply(s)
//        });
//
//        GeniusLib.ShareSummary memory shares = _v2miners.shareSummary();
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

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    function creditUnsettled() public view override returns(uint256) {
// TODO: update this to just use 1 accounting thing :)
// btw, should the Stability Pool just use the Genius contract for accounting
// for issued credit???

// TODO: call the cv only once instead of twice.
        return _v2cv.totalIssuedGenitos() + _v2cv.totalClearedGenitos();
    }

//// TODO V2: have a function to grab the Stability Pool's total issued - total settled.

// TODO V2: phase3 boolean function -- tells end user if we're in Phase 3 or not.
    /**
     * @dev  let's the world know if we are in "phase 3" or not.
     */
    function phase3() external view returns (bool) {
        // Genius is in Phase 3 if the circulating supply (not locked) is not
        // enough to drain the Collateral Vault.

//        console.log("==========================================================");
//        console.log("total supply:");
//        console.log(Strings.toString(totalSupply()));
//        console.log("burned supply:");
//        console.log(Strings.toString(v2calendar.burnedSupply()));
//        console.log("advLocked supply:");
//        console.log(Strings.toString(advLockedSupply));
//        console.log("basicLocked supply:");
//        console.log(Strings.toString(basicLockedSupply));
//        console.log("----------------------------------------------------------");
//        console.log("CV - Total Issued:");
//        console.log(Strings.toString(v2cv.totalIssuedGenitos()));
//        console.log("CV - Total Settled:");
//        console.log(Strings.toString(v2cv.totalSettledGenitos()));
////        console.log("CV - Total Cleared:");
////        console.log(Strings.toString(v2cv.totalClearedGenitos()));
//        console.log("==========================================================");

        // TODO V2:
        // IMPORTANT: if this calculation does 2 contract calls (extra gas!) then simplify
        // this function to simply call stabilityPool.phase3() and pass the total supply.
        // Or another way.  Right now, there are 2 calls.  This must be simplified.

// TODO V2: totalSuppy() - _balanceOf(v2miners) <
// ^-- do this because the Miners contract will include the total supply.
// NOTE: shouldn't the Rewards contract have it?  Because the rewards contract is where people
// end mining....
//
// In that case, this will be easier with new ERC1618 accounting:
// return supply.total - supply.locked < cv.totalIssued - cv.totalSettled;
// NOTE: there may be something now (ERC1618) for determining the 'circulating supply'.
        return totalSupply() <
            // TODO: call the cv only once instead of twice.
            _v2cv.totalIssuedGenitos() -
            _v2cv.totalSettledGenitos();
    }
// ^-- TODO V2: end code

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

        // STEP 2: may only claim Genius if it had not been claimed on the pre-
        // exodus contract AND their Genius had not been claimed on this
        // contract.
        if (
            !canClaim(participant, amount, proof) &&
            !_v1genius.canClaim(participant, amount, proof)
        ) {
            revert NoClaimExists();
        }

        // STEP 3: they will now claim their Genius!
        claimed[participant] = true;
        if (mintNft) {
            _v2nftController.mintNft(participant, 1);
        }

// TODO: need test cases for this new implementation of {claimGenius}
        if (participant == msg.sender) {
//            ERC20(address(this)).transfer(participant, amount);
            _mint(participant, amount);
            emit GeniusLib.ClaimGenius(participant, uint64(amount));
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

        emit GeniusLib.ClaimGenius(participant, uint64(amount));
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
//            reserveSupply: 0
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
//            packed.reserveSupply = calculateReserveSupply(s);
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
//        external view returns(uint88 exiledSupply, uint88 reserveSupply)
//    {
//        SupplyAccounting memory s = supply();
//        exiledSupply = uint88(s.exiled);
//        reserveSupply = _reserveSupply(s);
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
            revert DeveloperInvalidPeriod(period);
        }

        _exile(NULL_ACCOUNT, results.minted);
        _admit(beneficiary, results.numPeriods * SUMMARY_REWARD_1_DAY);

// TODO: gas optimization: if it's possible to implement the pseudo code, below,
// then we can reduce 1 update storage operation.  The {_exile} and {_admin}
// calls can do this, instead:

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
            revert DeveloperInvalidPeriod(period);
        }

        _admit(beneficiary, miningRewards);
    }

// REMOVED THIS!  it was freaking people out (and scripts) that auto check DeFi
// contracts.  And Genius was getting "false-flagged" as a security issue >.<
//
//    /**
//     * @dev only callable by calendar, mint summary rewards calculated by
//     * summarize functions in calendar.
//     */
//// TODO: instead, have users call this function from here.
//// This way, the address(v2calendar) gate doesn't freak people out :)
////
//// Users will need to call the "makeSummary" functions from Genius instead of
//// calling them directly on the Calendar contract.  Maybe that'll help people
//// chill out and not rushingly jump-to-conclusions to call Genius a scam?
//    function mintSummaryReward(address _to, uint256 _amount) external {
//// TODO: is this function even necessary any more?
//        if (msg.sender != GENIUS_CONTRACT_CALENDAR) {
//            revert EUnauthorized();
//        }
//        _mint(_to, _amount);
//    }

    /**
     * @dev only callable by Miners contract, advLockedSupply accounting.
     */
    function incAdvLockedSupply(uint256 _amount) external {
// TODO: I believe this function will be unnecessary since the Miners contract
// will have the ability to lock supply on its own.
        if (msg.sender != GENIUS_CONTRACT_MINERS) revert EUnauthorized();
// TODO: ? -> locked
        unchecked { advLockedSupply += _amount; }
    }

    /**
     * @dev only callable by Miners contract, basicLockedSupply accounting.
     */
    function incBasicLockedSupply(uint256 _amount) external {
// TODO: I believe this function will be unnecessary since the Miners contract
// will have the ability to lock supply on its own.
        if (msg.sender != GENIUS_CONTRACT_MINERS) revert EUnauthorized();
// TODO: ? -> locked
        unchecked { basicLockedSupply += _amount; }
    }

// TODO V2: required to support Miners contract ability to upgrade a miner

    /**
     * @dev  only callable by Miners contract; moves basic locked supply to adv
     */
// TODO: DEPRECATED!!!  Things work differently, now!
// TODO: non reentrant???
//    function moveBasicToAdvancedSupply(uint256 _amount) external {
//        if (msg.sender != address(v2miners)) revert EUnauthorized();
//        unchecked {
//// TODO: locked supply does not change.  only the Miner's accounting changes.  so yay,
//// this can probably continue to live on the Miners contract ;D
//            basicLockedSupply -= _amount;
//            advLockedSupply += _amount;
//        }
//    }
// ^-- TODO V2: end code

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

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/
}
