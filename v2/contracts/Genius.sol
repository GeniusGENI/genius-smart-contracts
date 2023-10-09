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
error ErrorNullAddress();
error ErrorUnauthorized();
error ErrorCannotReleaseShares();
error ErrorCannotReleaseAuctionedShares();
error ErrorNotLaunchedYet();

// TODO: see if these constants are even used -- or can be moved to Genius Lib
error NoClaimExists();
error CannotShutdown();
error UnauthorizedLostBonusClaiming();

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
// TODO: We may not need to access these.  If that's the case, remove them.  If we do need to access
// them, then put them ABOVE this TODO.
    function advLockedSupply() external view returns(uint256);
    function basicLockedSupply() external view returns(uint256);
}

// TODO: this interface is marked 'temporary' because this interface is only
// TEMPORARY so that Genius v1 can be upgraded to v2.
interface ItemporaryCollateralVault {
    function totalClearedGenitos() external view returns(uint256);
}

// TODO: Remove all of these interfaces -- they will be converted to the latest interfaces to be used
// by Genius.  Remove until the line "END REMOVE", below.
interface IPenalty {
    function setMinersContract(address _minersAddress) external;
    function increasePenaltyCounter(uint256 principal) external;
    function redistribution(bool minerPolicy, uint256 principalPenalties, uint256 rewardPenalties) external
        returns (uint256 oaReceivingAmount, uint256 redistributedPenalties);
    function decMinerPopulation(uint256 genitos) external;
    function incMinerPopulation(uint256 genitos) external;
    function getMaxOrder() external view returns (uint256 maxOrder);
    function counter() external view returns (uint256);
    function calcLemClaimed(GeniusLib.LegacyMiner memory miner) external view returns(uint256);
    function endMinerPenalties(GeniusLib.LegacyMiner calldata miner, uint256 servedDays,
        uint256 cgd, uint256 rewards) external
        returns (Genius.PenaltyData memory ptData);
    function minerWeight(uint256 weight) external view returns (uint256);
}

interface IGeniusAuction {
    struct AuctionCache {
        uint256 totalBids;
        uint256 firstBid;
        address highestBidder;
        uint256 minerIndex;
        uint256 highestBid;
        address owner;
        bool active;
        uint256 end;
    }

    function getGeniusAuctionState(address owner, uint256 minerIndex)
        external
        returns (AuctionCache memory);

    function cancelAuction(address owner, uint256 minerIndex) external;

    function verifyAuctionNoBid(address owner, uint256 minerIndex)
        external
        returns (bool);

    function setPenaltyAddress(address panlty) external;

    function setMinersContract(address _minersAddress) external;

    function setCalendarContract(address _calendarAddress) external;

    function setGnftContract(address _gnftAddress) external;

}

interface IStabilityPool {

    struct CollateralMiner {
        address collateralToken;
    }

    function getMinerColAddress(address owner, uint256 minerIndex) external returns (address);

    function clearGeniusDebt(
        GeniusLib.LegacyMiner calldata miner,
        address minerOwner,
        uint256 minerIndex,
        address beneficiary,
        uint256 cgd,
        bool benevolent
    ) external returns (uint256);

    function settleGeniusDebt(address beneficiary, address token,
        uint256 amount, uint256 settlementFeeDays, bool mintNft) external returns (uint256);

// TODO: deprecated
//    function setOaGrantor(address grantor) external;
//
//    function setOaBeneficiary(address beneficiary) external;

    function genitosRequiredToClear(address collateralAddress, uint256 principal) external returns (uint256);

    function setPenaltyContract(address penaltyContract) external;

    function setMinersContract(address minersContract) external;

    function setGnftContract(address _gnftAddress) external;

    function setAuctionContract(address auctionAddress) external;

// TODO V2: necessary for some new Genius functionality
    function totalIssuedGenitos() external view returns (uint256);

    function totalSettledGenitos() external view returns (uint256);

//    function totalClearedGenitos() external view returns (uint256);
// ^-- TODO V2: end code
}

interface IGeniusCalendar {
    struct GeniusDaySummaryStore {
        uint256 newInflation;
        uint256 redistribution;
        uint256 basicShares;
        uint256 advShares;
    }

    function getDaySummary(uint256 localGeniusDay)
        external
        view
        returns (GeniusDaySummaryStore memory summary);

    function makeGeniusDaySummary(uint256 _summarizeLimit) external;

    function decreaseBurnedSupply(uint256 _amount) external;

    function increaseBurnedSupply(uint256 _amount) external;

    function burnedSupply() external view returns (uint256);

    function calcDayBasicPayout(uint256 _geniusDay)
        external
        view
        returns (uint256);

    function calcDayAdvPayout(uint256 _geniusDay, uint256 _basicPayout)
        external
        view
        returns (uint256);

    function decAdvShares(uint256 _amount) external;

    function decBasicShares(uint256 _amount) external;

    function shareRate() external view returns (uint256);

    function localSummarizeGeniusDay(
        uint256 _summarizeLimit,
        address _summarizer,
        bool mintNft
    ) external returns(uint256 itCount);

    function local10daySummary(uint256 _summarizeLimit, address _summarizer, bool mintNft) external returns(uint256 itCount);

    function local100daySummary(uint256 _summarizeLimit, address _summarizer, bool mintNft) external returns(uint256 itCount);

    function local1000daySummary(uint256 _summarizeLimit, address _summarizer, bool mintNft) external returns(uint256 itCount);

    function incAdvSharesNext(uint256 _amount) external;

    function incBasicSharesNext(uint256 _amount) external;

    function geniusDay() external view returns (uint256);

    function setShareRate(uint256 _shareRate) external;

    function minerTotalPps(uint256 startDay, uint256 lastServedDay, bool minerPolicy) external view returns(uint256);

    function setPenaltyContract(address _penaltyAddress) external;

    function setMinersContract(address _minersAddress) external;

    function setHexodusContract(address _hexodus) external;

    function incDailyPenalties(uint256 _amount) external;

    function setGnftContract(address _gnftAddress) external;

    function summarizeServedDays(address beneficiary, uint256 startDay,
        uint256 promiseDays, bool mintNft) external;
}

interface IMiners {
    function minerStore(address owner, uint256 minerIndex) external view returns(GeniusLib.LegacyMiner memory miner);
    function minerStoreLength(address owner) external view returns (uint256 length);
    function getMiners(address owner) external view returns(GeniusLib.LegacyMiner[] memory miners);
    function setMinerEnded(address owner, uint256 minerIndex, uint256 ended) external;
    function setMinerStoreLemClaimDay(address owner, uint256 minerIndex, uint256 lemClaimDay) external;
    function setHexodusContract(address _hexodus) external;
    function setGnftContract(address _gnftAddress) external;
    function checkMinerForEnd(
        GeniusLib.LegacyMiner memory miner,
        address owner,
        uint256 minerIndex,
        uint256 currentDay,
        uint256 servedDays
    ) external;
}

interface IGnft {
    function mintNft(address to, uint256 nextSalt) external;
}
// END REMOVE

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

contract Genius is GeniusCore, ERC1618 {
    // TODO V2: have a "whitelist" so that people never have to permit or pay
    // gas to do anything within the GENI ecosystem @.@  This would render all
    // core contracts within this directory, as well as the nft/Controller.sol
    // contract, to be white-listed.
    //
    // Requirements:
    //      * The "set" functions must register the address to be white listed.
    //      * The whitelist functionality must only allow certain contracts to
    //        set white-listed addresses.
    //      * Consider the extra cost for gas!

    constructor(
        address _grantor,
        address _treasury
    ) ERC1618("Genius", "GENI") { // TODO: ERC20Permit("Genius") {
        if (_grantor == address(0) || _treasury == address(0)) {
            revert ErrorNullAddress();
        }
        grantor = _grantor;
        treasury = _treasury;

        // TODO V2: migration should grab this value from the official GENI
        // contract's "GENI Balance" AFTER copying the mapping of all people
        // who have claimed?  Then again, these people could try to game the
        // system to receive double the coins... >[
        _mint(address(this), 240000000000000000000);

        // STEP 1: Migrate Pertinent Genius accounting

// TODO: this source code will be PUBLIC.  Remove instances of V1/V2 throughout the entire source.
        v1genius = IGeniusV1(V1_GENIUS_CONTRACT_TOKEN);
        v2cv = ICollateralVaultPublic(GENIUS_CONTRACT_COLLATERAL_VAULT);
        v2auction = IAuctionPublic(GENIUS_CONTRACT_AUCTION);
// TODO: we will likely need the following contracts, too:
//      - v2cAuction (collateral auction)
//      - v2rewards
        v2calendar = ICalendarPublic(GENIUS_CONTRACT_CALENDAR);
        v2premium = IPremiumPublic(GENIUS_CONTRACT_PREMIUM);
        v2miners = IMinersPublic(GENIUS_CONTRACT_MINERS);
        v2nftController = IGenftControllerPublic(GENIUS_CONTRACT_NFT_CONTROLLER);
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
//        if (_auction == address(0)) revert ErrorNullAddress();
//        if (address(v2auction) != address(0)) revert ErrorUnauthorized();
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
//        if (_stabilityPool == address(0)) revert ErrorNullAddress();
//        if (address(v2cv) != address(0)) revert ErrorUnauthorized();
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
//        if (_calendar == address(0)) revert ErrorNullAddress();
//        if (address(v2calendar) != address(0)) revert ErrorUnauthorized();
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
//        if (_pcAddress == address(0)) revert ErrorNullAddress();
//        if (address(v2premium) != address(0)) revert ErrorUnauthorized();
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
//        if (_minersAddress == address(0)) revert ErrorNullAddress();
//        if (address(v2miners) != address(0)) revert ErrorUnauthorized();
//        address(v2miners) = _minersAddress;
//        v2miners = IMiners(_minersAddress);
//        v2auction.setMinersContract(_minersAddress);
//        v2calendar.setMinersContract(_minersAddress);
//        v2cv.setMinersContract(_minersAddress);
//        v2premium.setMinersContract(_minersAddress);
//    }

// TODO: remove setHexodusContract.  New constants will likely resolve the need for this.
//    function setHexodusContract(address _hexodus) external {
//        if (_hexodus == address(0)) revert ErrorNullAddress();
//        if (msg.sender != oaGrantor || hexodusAddress != address(0)) {
//            revert ErrorUnauthorized();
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
//        if (_gnftAddress == address(0)) revert ErrorNullAddress();
//        if (msg.sender != oaGrantor || address(v2nftController) != address(0)) {
//            revert ErrorUnauthorized();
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

// TODO: everything within this file will be PUBLIC.  So be public about things :)

    // Genius v1 -- it is mandatory for these members to be internal.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    IGeniusV1 public immutable v1genius;

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
// TODO: Only during development will these contracts remain as public.  After
// the QA phrase is complete, these contracts will become internal again.
    ICollateralVaultPublic public immutable v2cv;
    IAuctionPublic public immutable v2auction;
    ICalendarPublic public immutable v2calendar;
    IPremiumPublic public immutable v2premium;
    IMinersPublic public immutable v2miners;
    IGenftControllerPublic public immutable v2nftController;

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

    event SacrificeClaim(
        address claimant,
        // NOTE: this is the "helper"
        uint64 amount
    );

    event LemRewardsClaim(
        address indexed executorRewardAddress,
        address owner,
        uint256 minerIndex,
        uint256 executorReward
    );

    /**
     * @param  owner        the account that owned the miner at the time of end.
     * @param  minerIndex   the account's index for the miner struct.
     * @param  benevolence  whether this "end" action was for community
     *                      benevolence.
     *
     * @param  principalPayout    The amount of Principal that was returned to
     *                            the owner minus principal penalties.
     * @param  totalMinerRewards  The total amount of rewards--will always be
     *                            the Total PPS multiplied by the Shares.
     * @param  rewardsPayout      The actual amount of rewards paid to the owner
     *                            minus penalties on the rewards.
     * @param  penaltyToMiners    From ending, this amount of penalties was
     *                            redistributed to other Advanced Miners.
     */

    // TODO V2: wouldn't it be nice to know the number of days SERVED? :D
    // ...without having to calculate it? :)
    // Also, it's redundant to pass "miner cache" through here.  This is a gas-
    // savings opportunity...
// TODO: EndMiner and ShutdownMiner (here) are deprecated and moved to the Rewards contract.
    event EndMiner(address indexed owner, uint256 minerIndex, bool benevolence,
        uint256 principalPayout, uint256 totalMinerRewards,
        uint256 rewardsPayout, uint256 penaltyToMiners);
    // ^-- TODO V2: implemented

    event ShutdownMiner(address indexed minerAddress, uint256 minerIndex,
        address indexed executorRewardAddress, uint256 executorReward,
        uint256 performanceRewards, uint256 redistributedPenalties,
        uint256 toOa, uint256 burnedForever, GeniusLib.LegacyMiner miner);
// ^-- END deprecated events that will be later removed.

// TODO: Johnathan heads up!  these events were renamed.  Remove TODOs with your name on them
// once you have done them (and have Pull Request)
    event NewGrantor(address account);

// TODO: Johnathan heads up!  these events were renamed.  Remove TODOs with your name on them
// once you have done them (and have Pull Request)
    event NewTreasury(address account);

    /***************************************************************************
     *
     * LEGACY
     * GENIUS V1 STATE DATA
     * --> These will all be deprecated
     *
     * TODO: delete this line after reading this: if there is no Genius v1 state
     * data, such as with brand new contracts or Genius v2-only contracts, then
     * this comment block is useless and should be removed entirely.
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

    // contracts to deprecate
//    address public stabilityPoolAddress;
//    IStabilityPool stabilityPoolContract;
//    address public auctionAddress;
//    IGeniusAuction auctionHouse;
//    address public calendarAddress;
//    IGeniusCalendar calendar;
//    address public penaltyAddress;
//    IPenalty penaltyContract;
//    address public minersAddress;
//    IMiners minersContract;

// TODO: 'hexodus' is being hexodused xD
//    address public hexodusAddress;

// TODO: turns out we don't use the address...
//    address public gnftAddress;
//    IGnft _gnftContract;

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

    // Genius v1
// TODO: remove OAG/OAB once the new state variables are used.
//    address public oaGrantor;
//    address public oaBeneficiary;

    // Genius v2
    // Renamed from oaGrantor and oaBeneficiary (respectively)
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
     * Cache Data Structs
     *
     *
     **************************************************************************/

// TODO: remove these until you see "END REMOVE".  These are only to help the code "compile" quicker while the v2 upgrade is
// implemented.
    struct PenaltyData {
        uint256 eemRewardFee;
        uint256 eemPrincipalFee;
        uint256 eemPenalty;
        uint256 lemRewardFee;
        uint256 lemPrincipalFee;
        uint256 lemPenalty;
    }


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

    struct ShutdownDataCache {
        uint256 principalToRedistribute;
        uint256 rewardsToRedistribute;
        uint256 txPrincipalRewards;
        uint256 txPerformanceRewards;
    }
// END REMOVE

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev Receives a Genius Exodus, thereby minting the upgraded token.
     */
    function exodus(address account, uint256 amount) external nonReentrant {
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

    // TODO V2: Account Subscription Cost -- consider there to be an "account"
    // cost for maintaining Genius.  This cost always ensures that at least
    // 1 Genito remains in the account at all times.  This will increase the
    // number of 'holders' on the blockchain, and the 'holders' will refer more
    // to the value of the COMBINED holders throughout all of history :)
    //
    // To do this, the ERC20 needs to be overridden to always consider--only
    // during transactional computation--the account to hold 1 Genito less.

    /**
     * @dev only callable by Grantor, set oaBeneficiary address
     */
// TODO: Johnathan abi change
    function changeTreasury(address _treasury) external {
// TODO V2: perhaps all of the beneficiary and things should be part of a
// "Dao Controller" contract? instead of nft/Controller.sol, it will be:
//      an/VoteController.sol
//
// TODO V2: rename to Treasury?
// DAO should have President / Vice President, Treasury, and Technologist
//  -> technologist is expected to be the one to deploy contracts to extend
//  -> the Genius DAO?  These contracts can be the things that people vote
//  -> upon... cool :)

// TODO V2: this should only be changed if the beneficiary account is able to
// accept the change.  Therefore, this proves that the account is actually a
// real account.  I think in order for this to happen, there has to be proof
// that 1) it is an EOA, or 2) it is a contract with the proper functionality
// to spend native tokens, ERC20s, and ERC-1155's (GENFTs).
        if (_treasury == address(0)) revert ErrorNullAddress();
        if (msg.sender != grantor) revert ErrorUnauthorized();
        treasury = _treasury;
// TODO: deprecated -- CV will cache and load oaBene (if supplied by user)
//        v2cv.setOaBeneficiary(_treasury);
        emit NewTreasury(_treasury);
    }

    /**
     * @dev only callable by Grantor, change Grantor
     */
// TODO: Johnathan abi change
    function changeGrantor(address _newGrantor) external {
        if (_newGrantor == address(0)) revert ErrorNullAddress();
        if (msg.sender != grantor) revert ErrorUnauthorized();
        grantor = _newGrantor;
// TODO: deprecated -- CV will cache and load oaBene (if supplied by user)
//        v2cv.setOaGrantor(_newGrantor);
        emit NewGrantor(_newGrantor);
    }

    /**
     * @dev only callable by auction contract.  Mints Genius token.
     */
    function mint(address owner, uint256 amount) external {
        if (msg.sender != address(v2auction)) revert ErrorUnauthorized();
        _mint(owner, amount);
    }

    /**
     * @dev only callable by stability pool, auction, miners, or hexodus.
     *      Burns Genius token.
     */
    function burn(address owner, uint256 amount) external {
        if (
            msg.sender != address(v2cv) &&
            msg.sender != address(v2auction) &&
            msg.sender != address(v2miners)
// &&
//            msg.sender != hexodusAddress
        ) {
            revert ErrorUnauthorized();
        }
        // TODO V2: so eh, this "burn" will reduce the totalSupply(); make sure
        // that the burnedSupply is increased for every function that calls the
        // Genius#burn functionality :)
        _burn(owner, amount);
    }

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
        return v2cv.totalIssuedGenitos()
            + ItemporaryCollateralVault(address(v2cv)).totalClearedGenitos();
    }

//    /**
//     * @dev PUBLIC FACING VIEW, view function that returns the total reserved supply accounting
//     */
//// TODO V2: can this be renamed to the "entire supply"?  Many functions that
//// depend on this value will need to update to use the new function name.
//    function reserveSupply() external view returns (uint256) {
////        console.log("total supply:");
////        console.log(Strings.toString(totalSupply()));
////        console.log("burned supply:");
////        console.log(Strings.toString(v2calendar.burnedSupply()));
////        console.log("advLocked supply:");
////        console.log(Strings.toString(advLockedSupply));
////        console.log("basicLocked supply:");
////        console.log(Strings.toString(basicLockedSupply));
//
//        // NOTE: this includes all Genius Credit that is locked up with miners
//        unchecked {
//            return totalSupply() + v2calendar.burnedSupply() + advLockedSupply + basicLockedSupply;
//        }
//    }
//// TODO V2: have a function to grab the Stability Pool's total issued - total settled.

// TODO V2: a view that gives us the "raw supply".  The Raw Supply is the amount
// of GENI accounted for in the entire system.
//    /**
//     * @dev gives the raw GENI supply, which does not include Genius Credit
//     */
//    function rawSupply() external view returns (uint256) {
//        unchecked {
//        return totalSupply() + v2calendar.burnedSupply() + advLockedSupply +
//            basicLockedSupply - v2cv.totalIssuedGenitos() +
//            v2cv.totalClearedGenitos();
//        }
//    }
// ^-- TODO V2: end code

// TODO V2: phase3 boolean function -- tells end user if we're in Phase 3 or not.
    /**
     * @dev  let's the world know if we are in "phase 3" or not.
     */
    function phase3() external view returns (bool) {
        // Genius is in Phase 3 if the circulating supply is less than the CV's

        // TODO V2:
        // While the miners contract may contain the balance of GENI that is
        // committed for Mining, it's safer for us to use the reserve supply
        // variables.

        // NOTE: this depends on tokens locked up being sent to the Miners contract,
        // and then the ending of all non-CV miners then returning those tokens to
        // the end user.  To be frank, the burning / minting is better... perhaps
        // INSTEAD OF DOING AN ERC-20 TRANSFER, we do a mint/burn instead?

        // miner balance = basicLockedSupply + advLockedSupply - unclearedGenitos
        // unclearedGenitos = total issued - total cleared
//        return totalSupply() - v2miners.balanceOf(address(this)) <
//        return totalSupply() - basicLockedSupply - (advLockedSupply - unsettled debt)  <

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

        // TODO V2: update the calculation based on V2 "Supply Accounting"
        // IMPORTANT: if this calculation does 2 contract calls (extra gas!) then simplify
        // this function to simply call stabilityPool.phase3() and pass the total supply.
// TODO V2: OR!!! you could also do this: have a view in the CV to return the total amount
// of GENI that is "unsettled".  Then you can keep the phase3 function here... and it's much
// better to keep that function here :)
        return totalSupply() <
            v2cv.totalIssuedGenitos() -
            v2cv.totalSettledGenitos();
    }
// ^-- TODO V2: end code

    /**
     * @dev Claims for initial GENI distribution
     * @param destination is the claimant, based on off chain data
     * @param amount claimant's amount of GENI to distribute
     * @param merkleProof array of hashes up the merkleTree
     * @param mintNft  The EOA's preference of whether or not to spend gas for
     *                 the chance of minting an NFT.
     */
    function claimGenius(
        address destination,
        uint256 amount,
        bytes32[] calldata merkleProof,
        bool mintNft
    ) external nonReentrant {
        // TODO V2: in version 2, we can likely remove all "claim" functionality
        // if all coins have already been claimed, which they can!  Ultimately,
        // the community can group together to claim all unclaimed coins on the
        // behalf of the account that will receive the claim.
//        require(canClaim(destination, amount, merkleProof), "I");
        if (!canClaim(destination, amount, merkleProof)) {
            revert NoClaimExists();
        }

        claimed[destination] = true;

        if (destination == msg.sender || currentGeniusDay() < 181) {
            ERC20(address(this)).transfer(destination, amount);
            if (mintNft) {
                v2nftController.mintNft(destination, 1);
            }
            emit GeniusLib.ClaimGenius(destination, uint64(amount));
            return;
        }

        // Sender may get an NFT if they opted-into minting :)
// TODO: need to update all _probability and _random functions (if any) to fetch the miner weight and
// pass that as a parameter to _probability.
        if (mintNft && probability(msg.sender, PHI_NPOW_2, PHI_PRECISION, 0, 1)) {
            v2nftController.mintNft(msg.sender, 1);
        }

        // the msg.sender will receive 100 GENI, and the remainder goes to the
        // lazy owner of the claim :)
        ERC20(address(this)).transfer(msg.sender, 100000000000);
        unchecked {
            ERC20(address(this)).transfer(destination, amount - 100000000000);
        }

        emit GeniusLib.ClaimGenius(destination, uint64(amount));
    }

    /**
     * @dev handle miner end functionalities
     * @param  minerIndex   index of the miner
     * @param  benevolence  is the miner benevolenced?
     * @param  mintNft      end user opt-in to spend gas and possibly get an NFT
     */
    function endMiner(
        uint256 minerIndex,
        bool benevolence,
        bool mintNft
    ) external nonReentrant {
        // TODO V2: when *ANY* miner ends, make sure the Gross principal and
        // gross rewards are used to figure out the new Share rate :)
        //      -> NOTE: I'm pretty sure this is already happening...

        // TODO V2: unfortunately, it is possible for an end-user to receive
        // 0 ERC-20 tokens.  This is a problem on gas :(  and therefore, there
        // should be a logical check for moments where the 'already paid' debt
        // is 100%.  When the Genius debt is completely paid off for all
        // Collateral Miners, then no extra transfer of 0 tokens shall happen.
        // Reference: https://snowtrace.io/tx/0x4e55d9992ebde659c66d35a23f95db35aaa11ee2e856f6a1e492fd91201bf260
        GeniusLib.LegacyMiner memory miner = v2miners.minerStore(msg.sender, minerIndex);
        unchecked {
            uint256 cgd = currentGeniusDay();

            // Promise End Day = miner.startDay + miner.promiseDays
            // Served Days = MIN(Current Genius Day, Promise End Day) - miner.startDay
            // NOTE: if the miner index is invalid, then the "servedDays" value will
            // result in 0.
            uint256 servedDays = (
                cgd < (miner.startDay + miner.promiseDays)
                    ? cgd
                    : (miner.startDay + miner.promiseDays)
            ) - miner.startDay;

            // Start EM_01
            v2miners.checkMinerForEnd(
                miner,
                msg.sender,
                minerIndex,
                cgd,
                servedDays
            );

            // Start Phase EM_02 Summarize Served Days
            //uint256 lastServedDay = miner.startDay + servedDays - 1;
            uint256 lastSummarizedDay = v2calendar.geniusDay() - 1;

            // if the miner is ending early OR the miner is ending beyond the grace period...
            if (servedDays < miner.promiseDays || miner.startDay + miner.promiseDays + 7 <= cgd) {
                //v2calendar.localSummarizeGeniusDay(currentGeniusDay() - lastServedDay, msg.sender);
                //v2calendar.localSummarizeGeniusDay(currentGeniusDay() - (miner.startDay + servedDays - 1), msg.sender);

// TODO V2: we seriously need to calculate if this is even necessary... hopefully we can!
// Idea: all of these "days" could be loaded from the contract once, then the logic done here =X
                v2calendar.localSummarizeGeniusDay(0, msg.sender, mintNft);
                v2calendar.local10daySummary(0, msg.sender, mintNft);
                v2calendar.local100daySummary(0, msg.sender, mintNft);
                v2calendar.local1000daySummary(0, msg.sender, mintNft);
            }
            else {
                // NOTE: when the miner ends "on-time", we won't catch-up and
                // summarize every single day, 10-day, 100-day, and 1,000-day
                // period summary.  Instead, since the owner of the miner was a
                // "good end user" and did the "good thing" by ending on-time, we
                // will only summarize the days and periods that enclose the days
                // served.
                //
                // Therefore, we must do this before we calculate the Total PPS and
                // rewards:
                //
                // 1) summarize all single-day summaries: only summarize the served
                //    days that have not yet been summarized.
                //if (lastServedDay > lastSummarizedDay) {
                uint256 lastServedDay = miner.startDay + servedDays - 1;
                if (lastServedDay > lastSummarizedDay) {
                    //v2calendar.localSummarizeGeniusDay(lastServedDay - lastSummarizedDay, msg.sender);
// TODO V2: we can specify 0 as the first parameter to calculate this, right?
// or will that cost more gas to re-do the calculations (and fetch the data) on the local summarize function?
                    v2calendar.localSummarizeGeniusDay(
                        lastServedDay - lastSummarizedDay,
                        msg.sender,
                        mintNft
                    );
                }

// TODO V2: conditionally call these summarizing functions if possible :(
// For example, if we do the divide thing for the first parameter, doesn't this mean
// (when the value is zero) that we do not need to do these calculations and we can
// just ignore doing the function call to the calendar?
//
// Also, the above condition can be used here since the miner wasn't late or ending
// early.

                // 2) Summarize all full 10-day periods within the SERVED DAYS.
                //    Therefore, if the miner served all days (including) 100-415
                //    and we realize that the only 10-day summaries that exist are
                //    for all days prior to 390, then we must create the 10-day
                //    summary for 390-399 (index 39) and 400-409 (index 40).
                //    Summary 410-419 (index 41) WILL NOT BE CREATED because the
                //    miner did not serve the entire period of days 410-419; that
                //    miner only served days 410-415.  We also won't summarize the
                //    index 41 to save the end user gas :)  And because the end user
                //    does not need index 41 to calculate their Total PPS.
                    // Dai Proving the calculation of index and full period
                    // Summaring example and index and period change
                    // startDay = 0, servedDays = 10, lastServedDay = 9 =>
                    //      10summary index 0, period 1
                    //      100summary index 0, period 1
                    //      1000summary index 0, period 1
                    // startDay = 0, servedDays = 100, lastServedDay = 99 =>
                    //      10summary index 9, period 10
                    //      100summary index 9, period 0
                    //      1000summary index 9, period 0
                    // ... ...
                    // start day = 100, servedDays = 316 lastServedDay = startDay + servedDays - 1 = 415 =>
                    //      10summary index 41, period 42
                    //      100summary index 4, period 5
                    //      1000summary index 0, period 0
                    // Generalizing....
                    // maxXIndex = (miner.startDay +servedDays - 1) / X-days;
                    // maxXPeriod = max10Index + 1 = (miner.startDay +servedDays - 1) / X-days + 1;
                    // actualXPeriod = maxXPeriod - 1 = (miner.startDay +servedDays - 1) / X-days + 1 - 1 = (miner.startDay +servedDays - 1) / X-days
                    v2calendar.local10daySummary(lastServedDay / 10, msg.sender, mintNft);

                // 3) Just like with the 10-day periods, we must summarize all
                //    100-day periods that the miner needs to calculate the Total
                //    PPS / rewards, properly.
                    v2calendar.local100daySummary(lastServedDay / 100, msg.sender, mintNft);

                // 4) And then, finally, we must make sure that all 1,000-day
                //    periods within the SERVED DAYS are summarized.
                    v2calendar.local1000daySummary(lastServedDay / 1000, msg.sender, mintNft);
            }

            //v2calendar.minerTotalPps(miner.startDay, lastServedDay, miner.policy)
            uint256 totalMinerPps = v2calendar.minerTotalPps(miner.startDay, (miner.startDay + servedDays - 1), miner.policy);
            uint256 rewards = miner.rewardShares * totalMinerPps / SHARE_PRECISION;

            // End Phase EM_02
            (
                uint256 netPrincipalPayout,
                uint256 netRewardsPayout,
                uint256 penaltyToMiners
            )
            = _endMinerDeep(msg.sender, minerIndex, rewards, benevolence, mintNft);
//            GeniusLib.LegacyMiner memory miner2 = miner;
            // TODO V2: we should not emit the entire miner2 information...it is
            // just not all necessary.  ALSO: there's a problem!  The miner.end
            // timestamp that gets emitted is 0 for basic miners :(  And it is
            // possibly always 0...
            //
            // Re-work the End Miner struct!
            emit EndMiner(msg.sender, minerIndex, benevolence,
                netPrincipalPayout, rewards, netRewardsPayout, penaltyToMiners);
        }
    }

    /**
     * @dev PUBLIC FACING, executes releaseShares core functionality (releases shares from pool)
     * @param  owner    owner of the miner that has the shares to be released.
     * @param  minerId  the INDEX of the owner's miner
     * @param  mintNft  end user opt-in to spend gas and possibly get an NFT
     */
// TODO V2: require user burns a GENFT to get the LEM Reward? =X
// if no GENFT, how about just set the LEM Day so the principal is burned or
// the collateral remains in the CV?  If this happens, there will be no chance
// to mint a GENFT.
    function releaseShares(address owner, uint256 minerId, bool mintNft) external nonReentrant {
        /*
            Inspect the lucid chart spec carefully, and be sure to update the flow and implementation of the RED TEXT AREAS.
            https://lucid.app/lucidchart/f1a1439e-e956-4a2c-be2f-e5dba66cc6a5/edit?view_items=0ccNMa7ilC91&invitationId=inv_5b23c2b2-e19b-434c-b6a4-9fcc5f90496c#

            For accounting references, check out the "Release Shares Burning Principal" sub-sheet.
            https://docs.google.com/spreadsheets/d/16JXDzM2PwEOQD-324uwTPVYQbhWbUWnavtKcusaWjzs/edit?usp=sharing
         */
        // Require: Miner Ended is False
        GeniusLib.LegacyMiner memory miner = v2miners.minerStore(owner, minerId);
        unchecked {
    // NOTE: combining the 3 requires below saves 0.078 KB.
    //        require(miner.ended == 0, "f");

            // Require: Miner LEM Claim Day == 0
    //        require(miner.lemClaimDay == 0, "L");

            uint256 promiseEndDay = miner.startDay + miner.promiseDays;
            uint256 cgd = currentGeniusDay();

            // Require: CGD >= Promise End Day
    //        require(cgd >= promiseEndDay, "E");
            if (miner.auctioned && miner.nonTransferable) {
                revert ErrorCannotReleaseAuctionedShares();
            }
            if (
                miner.ended > 0 ||
                miner.lemClaimDay > 0 ||
                cgd < promiseEndDay ||
                miner.promiseDays == 0
            ) {
                revert ErrorCannotReleaseShares();
            }

            // Set the Miner LEM Claim Day to CGD
            v2miners.setMinerStoreLemClaimDay(owner, minerId, cgd);

            // Calculate Daily Late Fee
            uint256 ceil;
            if (miner.policy) {
                // Need to consider PHI precision
                ceil = _ceil(miner.genius * PHI_POW_2 / 7 / 100, PHI_PRECISION) / PHI_PRECISION;
            } else {
                // Need to consider PHI precision
                ceil = _ceil(miner.genius * PHI / 7 / 100, PHI_PRECISION) / PHI_PRECISION;
            }

            // Calculate the LEM Release Reward

            // lemReleaseReward = MIN(principal, lateDayCount * dailyLateFee)
            // NOTE: dailyLateFee = MIN(principal, CEILING(calculation here))
            uint256 lemReleaseReward = _min(miner.genius, (cgd > promiseEndDay + 7 ? cgd - promiseEndDay - 7 : 0)
                * _min(miner.genius, ceil));

            // Check if the miner is under auction and the auction has zero bids.
            if (miner.auctioned) {
                if (v2auction.verifyAuctionNoBid(owner, minerId)) {
                    v2auction.cancelAuction(owner, minerId);
                }
            }

            // Enforce that at least the first day of the miner was summarized.
            // This prevents a possible underflow when removing the shares from the
            // calendar's share pool.
            uint256 gDay = v2calendar.geniusDay();
            if (gDay < miner.startDay + 1) {
                v2calendar.localSummarizeGeniusDay(miner.startDay + 1 - gDay, msg.sender, mintNft);
            }

            if (miner.policy) {
// TODO: locked -> ?
                advLockedSupply -= miner.genius;
                v2calendar.decAdvShares(miner.rewardShares);
            } else {
// TODO: locked -> ?
                basicLockedSupply -= miner.genius;
                v2calendar.decBasicShares(miner.rewardShares);
            }

            uint256 minerSettlementAmount;
            if (miner.creditIssueRate > 0) {
                if (lemReleaseReward > 0) {
                    address colToken = v2cv.getMinerColAddress(owner, minerId);
                    minerSettlementAmount =
                        v2cv.settleGeniusDebt(msg.sender, colToken, lemReleaseReward, cgd - miner.startDay, false);
                    // NOTE: the full reward may not be available -- the amount
                    // of reward available ALSO depends on how much Credit can
                    // be settled.
                    lemReleaseReward = _min(minerSettlementAmount, lemReleaseReward);
                }
// TODO:
// OK so if this is a credit miner, the principal is moved:
// locked -> NO WHERE.  This makes sense, but, does it just become "unaccounted" for?
//
// ...better at least make sure the following does NOT happen for a Credit Miner (which has no more shares).
//      1. 'burned supply' (based on miner's genius amount) does not change!!!
//      2. 'adv locked supply' does not change!!!
//      ++ OK CHECKED!  Looks good...works good...no bugs :)
//
// ...non-credit miners BETTER:
//      1. 'adv locked supply' does not change!!!
//      1. 'burned supply' decreases :)  to get that principal out of there...
//
// Consequences:
// =============
//      --> Shouldn't the Genius Credit now become Genius ?  No, because then the user gets their collateral even
//          thought they have not ended their miner >.<
//
// Think about this -- this was originally written for the non-credit miners, but then I realized that this was wrong
// for credit miners, but  maybe it is correct for regular miners?  This is what is to be thought about:
//
// Therefore, as each new Genius day moves forward, the inflated supply moves higher than expected =X
// This should not happen... even though it's good because the inflated supply increases the Exiled amount...
// (and thus allowing more GENI Credit to be issued, but also giving the Miners more PPS than expected!!!)

            }
            else {

// TODO:
// OK so if THIS IS NOT A CREDIT MINER, the principal is moved:
// locked ->
//      -> unminted + (Genius - LEM Release Reward)
//      -> total + (LEM Release Reward)
//
// Consequences:
// =============
// None.  The inflation supply continues as normal :D
                v2calendar.increaseBurnedSupply(miner.genius > lemReleaseReward ? miner.genius - lemReleaseReward : 0);
                if (lemReleaseReward > 0) {
                    _mint(msg.sender, lemReleaseReward);
                }
            }

            if (mintNft && probability(msg.sender, PHI_NPOW_3, PHI_PRECISION, 0, 0)) {
                v2nftController.mintNft(msg.sender, 1);
            }

            // By checking the event param, we can have people know that if there is no debt to settle, they actually get no reward.
            emit LemRewardsClaim(msg.sender, owner, minerId, lemReleaseReward);
        }
    }

    /**
     * @dev PUBLIC FACING, executes shutdownMiner core functionality
     * @param owner owner of the miner
     * @param minerId ID(index) of the miner
     */
// TODO V2: require that a GENFT is burned?  Will have to remove mintNft param.
    function shutdownMiner(address owner, uint256 minerId, bool mintNft)
        external nonReentrant
    {
        GeniusLib.LegacyMiner memory miner = v2miners.minerStore(owner, minerId);
        unchecked {
            // First Late Day = Start Day + Promise Days + 7
            uint256 forcedShutdownDay = miner.policy ?
                miner.startDay + miner.promiseDays + 275 :
                miner.startDay + miner.promiseDays + 440;

            if (
                currentGeniusDay() < forcedShutdownDay ||
                miner.ended > 0 ||
                miner.auctioned ||
                // TODO V2: Remember, this is how we tell whether or not the miner existed
                // But then again, so what if we allow them to shutdown a non-existent miner?
                // They won't receive any principal or anything...
                miner.promiseDays == 0
            ) {
                revert CannotShutdown();
            }

            ShutdownDataCache memory shutdownData =
                _shutdownMiner(miner, owner, minerId, mintNft);

            if (mintNft && probability(msg.sender, PHI_NPOW_3, PHI_PRECISION, 0, 0)) {
                v2nftController.mintNft(msg.sender, 1);
            }

            _mintTokenToOa(owner, minerId, shutdownData.principalToRedistribute,
                shutdownData.rewardsToRedistribute, shutdownData.txPrincipalRewards,
                shutdownData.txPerformanceRewards, miner);
        }
    }

    /**
     * @dev only callable by calendar, mint summary rewards calculated by
     * summarize functions in calendar.
     */
// TODO: instead, have users call this function from here.
// This way, the address(v2calendar) gate doesn't freak people out :)
    function mintSummaryReward(address _to, uint256 _amount) external {
        if (msg.sender != address(v2calendar)) {
            revert ErrorUnauthorized();
        }
        _mint(_to, _amount);
    }

    /**
     * @dev only callable by Penalty contract, advLockedSupply accounting.
     */
    function decAdvLockedSupply(uint256 _amount) external {
// TODO: wait, why is this function decreasing the locked supply?  see what that function's intentions
// are.  Likely there is a different accounting operation that needs to be done.
        if (msg.sender != address(v2premium)) revert ErrorUnauthorized();
// TODO: locked -> ?
        unchecked { advLockedSupply -= _amount; }
    }

    /**
     * @dev only callable by Penalty contract, basicLockedSupply accounting.
     */
    function decBasicLockedSupply(uint256 _amount) external {
        if (msg.sender != address(v2premium)) revert ErrorUnauthorized();
// TODO: locked -> ?
        unchecked { basicLockedSupply -= _amount; }
    }

    /**
     * @dev only callable by Miners contract, advLockedSupply accounting.
     */
    function incAdvLockedSupply(uint256 _amount) external {
        if (msg.sender != address(v2miners)) revert ErrorUnauthorized();
// TODO: ? -> locked
        unchecked { advLockedSupply += _amount; }
    }

    /**
     * @dev only callable by Miners contract, basicLockedSupply accounting.
     */
    function incBasicLockedSupply(uint256 _amount) external {
        if (msg.sender != address(v2miners)) revert ErrorUnauthorized();
// TODO: ? -> locked
        unchecked { basicLockedSupply += _amount; }
    }

// TODO V2: required to support Miners contract ability to upgrade a miner

    /**
     * @dev  only callable by Miners contract; moves basic locked supply to adv
     */
    function moveBasicToAdvancedSupply(uint256 _amount) external {
        if (msg.sender != address(v2miners)) revert ErrorUnauthorized();
        unchecked {
// TODO: locked supply does not change.  only the Miner's accounting changes.  so yay,
// this can probably continue to live on the Miners contract ;D
            basicLockedSupply -= _amount;
            advLockedSupply += _amount;
        }
    }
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
        address destination,
        uint256 amount,
        bytes32[] calldata merkleProof
    ) public view returns (bool) {
        bytes32 node = keccak256(abi.encodePacked(destination, amount));
        return
            !claimed[destination] &&
            MerkleProof.verify(merkleProof, MERKLE_ROOT, node);
    }

    /***************************************************************************
     *
     *
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev INTERNAL, calculates new share rate based on eem payout
     */
    function _newShareRate(GeniusLib.LegacyMiner memory miner, uint256 neemPayout)
        internal pure returns(uint256 newShareRate)
    {
        unchecked {
        newShareRate = (neemPayout * PHI_PRECISION +
            _min(
                neemPayout * PHI_POW_PHI,
                (neemPayout *
                    _min(
                        4444 * PHI_PRECISION,
                        _ceil(
                            miner.promiseDays *
                                (PHI_PRECISION + PHI_NPOW_3),
                            PHI_PRECISION
                        ) - PHI_PRECISION
                    )) /
                    1456
            ) +
            neemPayout * _min(neemPayout * PHI_PRECISION, PHI * 10**17) / 10**18) /
            miner.rewardShares /
            PHI_PRECISION;
        return newShareRate;
        }
    }

    /**
     * @dev manage share rate calculations for end miner functionality
     */
    function _manageSystemShares(
        GeniusLib.LegacyMiner memory miner,
// TODO V2: no need for this parameter since this is now stored in currentGeniusDay() :)
        uint256 cgd,
        uint256 eemPenalty,
// TODO: remove. unused.
//        uint256 lemPenalty,
        uint256 rewards
    ) internal {
        if (miner.lemClaimDay == 0) {
            if (!miner.policy) {
                v2calendar.decBasicShares(miner.rewardShares);
            } else {
                v2calendar.decAdvShares(miner.rewardShares);
            }
        }
        unchecked {
            uint256 neemPayout = miner.genius + rewards -
                (cgd < miner.startDay + miner.promiseDays ? eemPenalty : 0);
    //        uint256 neemPayout = _neemPayout(
    //            miner.genius,
    //            rewards,
    //            cgd,
    //            miner.startDay + miner.promiseDays,
    //            eemPenalty
    //        ); // NEEMP - Non-Early End Mining Payout

            if (neemPayout >= miner.genius) {
                // calculate new Share Rate
                v2calendar.setShareRate(_newShareRate(miner, neemPayout));
            }
        }
    }

    /**
     * @dev send collateral miner payouts for ended miners
     */
    function _manageCollateralMinerPayouts(
        address owner,
        uint256 netPrincipalPayout,
        uint256 netRewardsPayout,
        bool benevolence
    ) internal {
        if (!benevolence) {
            // if net genius payout > 0:
            //      mint ( genius + rewards )
            if (netPrincipalPayout > 0) {
                // TODO V2:
                // Here, no "settlement fee" is being applied to the GENI
                // principal that is paid out to the owner of the miner.  They
                // will also pay the fee according to the tokenomics improvement
                // proposals.  Therefore, only mint 1 - fee of the net principal
                // payout.  For simplicity, will the GENI fee always be the min
                // fee?  (Was: PHI^1.275.  Now: PHI^2)  Or will the end user
                // ultimately pay extra gas to do the proper settlement fee
                // considering the number of days they held the Genius Credit?
                //
                // IMPORTANT: only apply the fee to the NET PRINCIPAL PAYOUT.
                // The rewards will be un-taxed :D  That is the other discount
                // benefit to Genius Credit.  In exchange for Collateral and
                // allowing Unsettled Debt to be greater than the Liquid supply,
                // the owner benefits with a potential discount and un-taxed
                // rewards.
                //
                // NOTE: for all GENI that is redeemed--used for settling debt
                // and receiving collateral from the Collateral Vault--both the
                // redeemer and the Collateral Depositor pay a fee to the Genius
                // economy for the benefit of having Genius Credit.
                unchecked {
// TODO V2:  POSSIBLE BUG??
// WAIT!  If lem != 0, we need to decrease the Exiled supply, right?



// TODO: Accounting: unminted -> total  (for rewards)
// Since this is a Credit Miner, we _mint to the TOTAL supply.
// Accounting: NULL -> Total Supply (if LEM Claim Day > 0)
// If LEM Claim Day == 0, then what ended up happening is:
//      Locked -= Miner.Genius
//      Total += Net Principal Payout (+ Net Rewards)
                    _mint(owner, netPrincipalPayout + netRewardsPayout);
// TODO: ^-- yea but what if netRewardsPayout > 0 and netPrincipalPayout == 0?
// Does the netRewardsPayout never get paid?
                    //_remint(owner, netPrincipalPayout + netRewardsPayout);
                }
            }

            // if net rewards payout > 0:
            //      decrease burned supply ( net rewards payout )
            if (netRewardsPayout > 0) {
                // TODO V2: move 'burned supply' decrease / increase
                // to the contract that manages ending a miner?
                // remember, we want that function to cost as little
                // as possible..
// TODO: Accounting: unminted -> total
                v2calendar.decreaseBurnedSupply(netRewardsPayout);
            }
        }
    }

    /**
     * @dev send miner payouts foe ended miners
     */
    function _manageMinerPayouts(
        GeniusLib.LegacyMiner memory miner,
        address owner,
        uint256 eemPrincipalFee,
        uint256 lemPrincipalFee,
        uint256 eemRewardFee,
        uint256 lemRewardFee,
        uint256 rewards,
        bool benevolence
    ) internal returns (uint256 netPrincipalPayout, uint256 netRewardsPayout) {
        unchecked {
// TODO V2: we only need to check this information if the miner ended early or late...right?
// Correct, this only needs to be re-calculated if the miner is late.  Currently, _manageMinerPayouts
// is being called simply because it's not a Credit Miner.
            uint256 principalPenalties = _max(eemPrincipalFee, lemPrincipalFee + v2premium.calcLemClaimed(miner));
            uint256 rewardPenalties = _max(eemRewardFee, lemRewardFee);
            netPrincipalPayout = miner.genius > principalPenalties ? miner.genius - principalPenalties : 0;
            netRewardsPayout = rewards > rewardPenalties ? rewards - rewardPenalties : 0;

            if (miner.lemClaimDay == 0) {
                // NOTE: the Release Shares function is responsible for moving the
                // entire principal out of the Locked Supply--because that principal
                // is no-longer "locked".  However, when LEM Claim Day is not set,
                // then the Release Shares function was not called, and the miner's
                // principal must be completely removed from the locked supply.

                if (miner.policy) {
                    // NOTE: the Principal Penalties will STILL be removed from
                    // the locked supply.  In other words, the entire principal
                    // must be removed.  The Lucid Chart specs were wrong;
                    // remove the entire supply.
// TODO: locked -> ?
                    advLockedSupply -= miner.genius;
                } else {
                    // NOTE: the entire principal should be removed from any of
                    // the Locked supplies because the principal is no-longer
                    // "locked".  Of course, any principal that does not get
                    // "minted" to the EOA or OA will need to be added to the
                    // Burned Supply.
// TODO: locked -> ?
                    basicLockedSupply -= miner.genius;
                }

                if (netRewardsPayout > 0 && !benevolence) {
                    v2calendar.decreaseBurnedSupply(netRewardsPayout);
                }

                // NOTE: if this is Benevolence, then is the entire principal must
                // be moved over to the Burned Supply.
                if (benevolence) {
// TODO: ? -> unminted
                    v2calendar.increaseBurnedSupply(miner.genius);
                }
                else {
                    // But when the miner was not ended benevolently, then we will
                    // increase the burned supply by only the principal penalties,
                    // which *will not* include the LEM Claim Reward.  That reward
                    // will not be included in the 'principalPenalties' calculation
                    // because the lemClaimDay property is 0 :)
// TODO: ? -> unminted
                    v2calendar.increaseBurnedSupply(principalPenalties);
                }
            } else {
                // WARNING: in this scope, the shares were released by the Release
                // Shares function, and therefore, all principal (minus the LEM
                // Claim Reward) was already moved over to the Burned Supply.

                // THEREFORE: we will not increase the Burned Supply here.  We will
                // only decrease the burned supply by the amount of principal and
                // rewards that get removed from the Burned Supply.

                // NOTE: When a non-collateral miner ends, if the shares were
                // released, like in this conditional scope, then the entire
                // principal was already unlocked and moved over to the burned
                // supply.  Therefore, we need to remove any principal (and rewards)
                // that will be minted out of the Burned Supply.
                v2calendar.decreaseBurnedSupply(netPrincipalPayout + netRewardsPayout);
// TODO: ? -> total
            }

            // NOTE: all "penalized principal" must move over to the Burned Supply,
            // except for the LEM Claim Reward, because that was given to the EOA
            // that called the Release Shares function.  Furthermore, the payout
            // accounting is handled automatically by _mint -- Total Supply will be
            // increased, and the amount increased was already removed, or not added
            // to, the Burned Supply in the scope, above.

            if (!benevolence && netPrincipalPayout + netRewardsPayout > 0) {
                _mint(owner, netPrincipalPayout + netRewardsPayout);
// TODO: ? -> total
            }
        }
    }

    /**
     * @dev extended logic for endMiner() function
     * @param  owner  the owner of the miner -- it is the responsibility of the
     *                external functions that call this function to provide end
     *                user security.  Only the msg sender can end a miner.
     * @param  minerIndex   miner index
     * @param  rewards      all performance rewards earned during this miner's
     *                      serving period.
     * @param  benevolence  is this miner ending for the sake of benevolence?
     *                      then anything minted will be burned.
     * @param  mintNft      end user opt-in to spend gas and possibly get an NFT
     */
    function _endMinerDeep(address owner, uint256 minerIndex, uint256 rewards, bool benevolence, bool mintNft) internal
        returns (
            uint256 netPrincipalPayout, uint256 netRewardsPayout, uint256 penaltyToMiners
        ) {

// TODO V2: hmmm, the miner was already loaded from storage previously.  We may not
// need to load this again.  For example, would it cost less to pass the miner as a
// callback or memory parameter?
        GeniusLib.LegacyMiner memory miner = v2miners.minerStore(owner, minerIndex);
        unchecked {
            uint256 cgd = currentGeniusDay();
            uint256 servedDays = (
                cgd < (miner.startDay + miner.promiseDays)
                    ? cgd
                    : (miner.startDay + miner.promiseDays)
                ) - miner.startDay;

            // EM_03
            // TODO V2: we only need to call this if servedDays != promiseDays, right?
            PenaltyData memory ptData = v2premium.endMinerPenalties(miner, servedDays, cgd, rewards);

            // EM_04
            if (servedDays < miner.promiseDays) {
                // @dev miner is ending early.
                penaltyToMiners = _redistribution(miner, rewards, ptData.eemPrincipalFee, ptData.eemRewardFee);

                if (mintNft) {
                    if (probability(owner, PHI / (miner.policy ? 10 : 100),
                        PHI_PRECISION, miner.genius, 0))
                    {
                        v2nftController.mintNft(owner, 1);
                    }
                    else if (benevolence &&
                        probability(owner, PHI_PRECISION, PHI_PRECISION, miner.genius, 2))
                    {
                        v2nftController.mintNft(owner, 1);
                    }
                }
            } else {
                if (cgd > miner.startDay + miner.promiseDays + 7) {
                    // @dev miner ended late and will serve late penalties.
                    penaltyToMiners = _redistribution(miner, rewards, ptData.lemPrincipalFee, ptData.lemRewardFee);

                    if (mintNft) {
                        bool minted = false;
                        if (benevolence) {
                            if (probability(owner, PHI / 10, PHI_PRECISION, miner.genius, 10)) {
                                v2nftController.mintNft(owner, 11);
                                minted = true;
                            }
                        }

                        if (!minted) {
                            if (probability(owner, PHI / (miner.policy ? 10 : 100),
                                PHI_PRECISION, miner.genius, 0))
                            {
                                v2nftController.mintNft(owner, 1);
                            }
                        }
                    }
                } else {
                    // @dev miner ended on time, as promised by the EOA.

                    // if the EOA opted-in to mint an NFT...
                    if (mintNft) {
                        // if this miner had 90 or more promise days...
                        if (miner.promiseDays > 89) {
                            // NOTE: if someone created a BASIC miner w/ 89 Promise
                            // Days on Day 0, then they get a free day and free NFT
                            // ...lucky!! :D
                            if (probability(owner, PHI_PRECISION, PHI_PRECISION,
                                miner.genius, 0))
                            {
                                v2nftController.mintNft(owner, 1);
                            }

                            // ALSO NOTE: if this end is a result of benevolence,
                            // then there will be another round of chance.
                            if (benevolence) {
                                if (probability(owner, PHI_PRECISION, PHI_PRECISION,
                                    miner.genius, 3))
                                {
                                    v2nftController.mintNft(owner, 4);
                                }
                            }
                        }
                        else if (probability(owner, PHI / 100, PHI_PRECISION,
                            miner.genius, 0))
                        {
                            // Promise days will be < 90, and therefore this must be a
                            // Basic Miner.
                            v2nftController.mintNft(owner, 1);
                        }
                        else if (benevolence && probability(
                            owner, PHI_PRECISION, PHI_PRECISION, miner.genius, 20))
                        {
                            // if this condition is met, then this is a basic miner
                            // that was Proof Of Benevolence'd.
                            v2nftController.mintNft(owner, 1);
                        }
                    }
                }
            }

            // EM_05 Manage System Shares
            _manageSystemShares(
                miner,
                cgd,
                ptData.eemPenalty,
//                ptData.lemPenalty,
                rewards
            );

// TODO: or creditIssueRate == 0 ...
            if (miner.creditIssueRate > 0) {
                // EM_06B Manage Collateral Payouts
// TODO: note that when we are BENEVOLENCING, the Net Genius Credit (GENI that gets minted due to
// the Credit already being settled), MUST go to the Exiled supply.  More pumpz :)
// Right?  Think abt it =X
                (netPrincipalPayout, netRewardsPayout) = _manageCollateralPayouts(
                    miner, owner, minerIndex, rewards,
                    ptData.lemPrincipalFee, ptData.lemRewardFee, benevolence);
            } else {
                // EM_06A Manage Payouts
                // uint256 principalPenalties = _max(eemPrincipalFee, lemPrincipalFee + lemClaimed);
                // address localOwner = owner;
                uint256 _rewards = rewards;
                bool _benev = benevolence;
                (netPrincipalPayout, netRewardsPayout) = _manageMinerPayouts(
                    miner,
                    owner,
                    ptData.eemPrincipalFee,
                    ptData.lemPrincipalFee,
                    ptData.eemRewardFee,
                    ptData.lemRewardFee,
                    _rewards,
                    _benev
                );
            }
        }
    }

    function _manageCollateralPayouts(
        GeniusLib.LegacyMiner memory _miner,
        address _owner,
        uint256 _minerIndex,
        uint256 _rewards,
        uint256 _principalPenalties,
        uint256 _rewardPenalties,
        bool _benevolence
    ) internal returns (uint256 netPrincipalPayout, uint256 netRewardsPayout) {

        unchecked {
            uint256 rewardPenalties = _min(_rewards, _principalPenalties + _rewardPenalties);
            uint256 cgd = currentGeniusDay();

            // EM_06B
            if (_miner.lemClaimDay == 0) {
// TODO: locked -> ?
                advLockedSupply -= _miner.genius;
            }

            /*
                GeniusLib.LegacyMiner calldata miner,
                address minerOwner,
                uint256 minerIndex,
                address beneficiary,
                uint256 cgd,
                bool benevolent
            */
            address owner = _owner;
// TODO: to minimize cross-contract calls, consider simplifying the Miner struct to be
// prepared ("simplified") for the CV contract to receive.
            uint256 minerSettlementAmount = v2cv.clearGeniusDebt(
                _miner, owner, _minerIndex, owner,
                cgd, _benevolence);
    //        netPrincipalPayout = availablePrincipal > minerSettlementAmount ? availablePrincipal - minerSettlementAmount : 0;
            netPrincipalPayout = _miner.genius > minerSettlementAmount ?
                _miner.genius - minerSettlementAmount : 0;

            // TODO V2:
            // if the net principal payout is > 0, then let's subtract the
            // settlement fee.  Look at v2cv.clearGeniusDebt on
            // how to calculate the settlement fee,  The settlement fee will be
            // moved from the "locked supply" to the burned supply.  However,
            // RESEARCH THIS: if shares were already released, then we will do
            // no operations so that the settlement fee is kept in the Burned
            // Supply, right?

            // NOTE: _rewardPenalties is what was passed as a parameter, it is NOT
            // the recalculated local variable.  Use the local variable that was a
            // recalculation of the Reward Penalties.
            netRewardsPayout = _rewards - rewardPenalties;
            _manageCollateralMinerPayouts(owner, netPrincipalPayout, netRewardsPayout, _benevolence);
        }
    }

    /**
     * @dev calculates late end mining penalties
     */
    function _penaltiesLem(
        uint256 geniusDay,
        uint256 promiseEndDay,
        uint256 principal,
        uint256 penalties,
        bool policy
    ) internal pure returns (uint256) {
        unchecked {
            uint256 lateDays = geniusDay - promiseEndDay - 7;
            uint256 min;

            if (!policy) {
                uint256 ceil = (principal * PHI * 100) / (7 * PHI_PRECISION);
                ceil =
                    ((ceil + GENIUS_PRECISION) - GENIUS_PRECISION) *
                    GENIUS_PRECISION;
                min = ceil > principal ? principal : ceil;
            } else {
                uint256 ceil = (principal * PHI_POW_2 * 100) / (7 * PHI_PRECISION);
                ceil =
                    ((ceil + GENIUS_PRECISION) - GENIUS_PRECISION) *
                    GENIUS_PRECISION;
                min = ceil > principal ? principal : ceil;
            }
            return (penalties / 1000) - (lateDays * min);
        }
    }

    function _shutdownMiner(
        GeniusLib.LegacyMiner memory miner,
        address owner,
        uint256 minerId,
// TODO: remove. unused
//        uint256 forcedShutdownDay,
        bool mintNft
    ) private returns (ShutdownDataCache memory shutdownData) {
        // Set Miner "ended" to the current time
        v2miners.setMinerEnded(owner, minerId, block.timestamp);
        miner.ended = block.timestamp;
        v2premium.decMinerPopulation(miner.genius);
        uint256 lemClaimed = v2premium.calcLemClaimed(miner);

        // Before we calculate the rewards, we need to be sure that all
        // SERVED DAYS are Summarized.
        //
        // Then we must make sure all 10-day periods within the SERVED DAYS
        // are also summarized.
        //
        // Then we must make sure all 100-day periods within the SERVED DAYS
        // are summarized.
        //
        // And then, finally, we must make sure that all 1,000-day periods
        // within the SERVED DAYS are summarized.

// TODO V2: BUG FIX!!
// This 'summarizeServedDays' function does not summarize the single days! :O

        v2calendar.summarizeServedDays(msg.sender, miner.startDay,
            miner.promiseDays, mintNft);
        unchecked {
            uint256 netPrincipal = miner.genius > lemClaimed ? miner.genius - lemClaimed : 0;
            uint256 rewards = miner.rewardShares *
                v2calendar.minerTotalPps(miner.startDay, miner.startDay + miner.promiseDays - 1, miner.policy)
                / SHARE_PRECISION;
            uint256 netPayout = netPrincipal + rewards;

            // Start Phase EM_04
            _manageShutdownMinerShares(miner, rewards);
            // End Phase EM_04

            uint256 maxTxRewards = netPayout * PHI_NPOW_3 / PHI_PRECISION;
            shutdownData.txPrincipalRewards = _min(netPrincipal, maxTxRewards);

            if (miner.creditIssueRate > 0) {
                /*
                    GeniusLib.LegacyMiner calldata miner,
                    address minerOwner,
                    uint256 minerIndex,
                    address beneficiary,
                    uint256 cgd,
                    bool benevolent
                */

                GeniusLib.LegacyMiner memory miner2  = miner;
                bool mintNft2 = mintNft;
                address owner2 = owner;
                uint256 minerId2 = minerId;

                uint256 txSettledRewards = v2cv.settleGeniusDebt(
                    msg.sender,
                    v2cv.getMinerColAddress(owner2, minerId2),
                    shutdownData.txPrincipalRewards,
                    currentGeniusDay() - miner2.startDay,
                    mintNft2
                );

                // TODO V2: inspect this.  Will any Genius Debt be cleared?  And
                // if so, who receives that?  I see that it is done benevolently
                // and keeps the collateral tokens within the contract...
                //
                // ah yes, benevolent=true
                uint256 minerDebtCleared = v2cv.clearGeniusDebt(
                    miner2, owner2, minerId2, address(0),
                    currentGeniusDay(), true);

                shutdownData.txPerformanceRewards = maxTxRewards > txSettledRewards ? maxTxRewards - txSettledRewards : 0;
                shutdownData.txPrincipalRewards -= txSettledRewards;
                // shutdownData.principalToRedistribute = netPrincipal - txSettledRewards - minerDebtCleared - 
                // (shutdownData.txPrincipalRewards - txSettledRewards)
                // = netPrincipal - minerDebtCleared - shutdownData.txPrincipalRewards
                // it might be underflow
                uint256 totalSub = txSettledRewards + minerDebtCleared + shutdownData.txPrincipalRewards;
                if (netPrincipal > totalSub) {
                    shutdownData.principalToRedistribute = netPrincipal - totalSub;
                    v2calendar.increaseBurnedSupply(shutdownData.principalToRedistribute);
                } else {
                    shutdownData.principalToRedistribute = 0;
                }
                shutdownData.rewardsToRedistribute = rewards > shutdownData.txPerformanceRewards ? rewards - shutdownData.txPerformanceRewards : 0;

                if (miner2.lemClaimDay == 0) {
                    if (miner2.policy) {
// TODO: locked -> ?
                        advLockedSupply -= miner2.genius;
                    } else {
// TODO: locked -> ?
                        basicLockedSupply -= miner2.genius;
                    }
                }
            } else { // Debt Issue Rate == 0
                shutdownData.txPerformanceRewards = maxTxRewards > netPrincipal ? maxTxRewards - netPrincipal : 0;
                shutdownData.principalToRedistribute = netPrincipal > shutdownData.txPrincipalRewards ? netPrincipal - shutdownData.txPrincipalRewards : 0;
                shutdownData.rewardsToRedistribute = rewards > shutdownData.txPerformanceRewards ? rewards - shutdownData.txPerformanceRewards : 0;

                if (miner.lemClaimDay == 0)  {
                    v2calendar.increaseBurnedSupply(miner.genius);
                    if (miner.policy) {
// TODO: locked -> ?
                        advLockedSupply -= miner.genius;
                    } else {
// TODO: locked -> ?
                        basicLockedSupply -= miner.genius;
                    }
                }
            }
        }

    }

    function _mintTokenToOa(
        address owner,
        uint256 minerId,
        uint256 principalToRedistribute,
        uint256 rewardsToRedistribute,
        uint256 txPrincipalRewards,
        uint256 txPerformanceRewards,
        GeniusLib.LegacyMiner memory miner
    ) private {
        unchecked {
            uint256 totalPenalties = principalToRedistribute + rewardsToRedistribute;
            uint256 redistributedPenalties = totalPenalties * PHI_PRECISION / PHI;
            v2calendar.incDailyPenalties(redistributedPenalties);
            uint256 toOa = totalPenalties - redistributedPenalties - (totalPenalties * PHI_NPOW_3 / PHI_PRECISION);
            uint256 resurrection = toOa + txPrincipalRewards + txPerformanceRewards;

            if (resurrection > 0) {
                v2calendar.decreaseBurnedSupply(resurrection);
            }

            if (toOa > 0) {
                _mint(treasury, toOa);
            }

            // we will not check if txPerf + txPrinc is > 0 because if this is the
            // case, then the miner was likely a stale, "dust" miner with not much
            // principal and likely zero earnings.
            _mint(msg.sender, txPerformanceRewards + txPrincipalRewards);

            emit ShutdownMiner(owner, minerId, msg.sender,
                txPrincipalRewards, txPerformanceRewards,
                redistributedPenalties, toOa, (totalPenalties * PHI_NPOW_3 / PHI_PRECISION),
                miner
            );
        }
    }

    /**
     * @dev INTERNAL, helper function used in shutdownMiner()
     */
    function _manageShutdownMinerShares(
// TODO: remove.  `forcedShutdownDay` wasn't used... wtf -.-
//        GeniusLib.LegacyMiner memory miner, uint256 forcedShutdownDay, uint256 rewards
        GeniusLib.LegacyMiner memory miner, uint256 rewards
    ) internal {
        if (miner.lemClaimDay == 0) {
            if (!miner.policy) {
                v2calendar.decBasicShares(miner.rewardShares);
            } else {
                v2calendar.decAdvShares(miner.rewardShares);
            }
        }
        unchecked {
            v2calendar.setShareRate(_newShareRate(miner, miner.genius + rewards));
        }
    }

    /**
     * @dev only called by the End Miner functionality; this redistributes
     * fees incurrred for ending the miner.
     * @param rewards the performance earnings of the miner.
     * @param principalPenalties penalties applied to the principal.
     * @param rewardPenalties penalties applied to the rewards.
     * @return redistributedPenalties the amount of penalties that will be
     * redistributed to Advanced Miners that are currently active.
     */
    function _redistribution(
        GeniusLib.LegacyMiner memory miner,
        uint256 rewards,
        uint256 principalPenalties,
        uint256 rewardPenalties
    ) internal returns (uint256 redistributedPenalties) {
        unchecked {
            uint256 totalPenalties;
            if (miner.creditIssueRate > 0) {
                totalPenalties = _min(rewards, principalPenalties + rewardPenalties);
                rewardPenalties = totalPenalties;
                principalPenalties = 0;
            } else {
                if (miner.lemClaimDay == 0) {
//                    if (miner.policy) {
//// TODO: locked -> unminted
//                        advLockedSupply -= principalPenalties;
//                    } else {
//// TODO: locked -> unminted
//                        basicLockedSupply -= principalPenalties;
//                    }
//                    v2calendar.increaseBurnedSupply(principalPenalties);

                    // locked -> unminted
// TODO: does this need to emit a log?  Or log 'SupplyUnlocked' instead?
                    _lockUnmint(principalPenalties);
                }

                totalPenalties = principalPenalties + rewardPenalties;
            }

            redistributedPenalties = totalPenalties * PHI_PRECISION / PHI;
            v2calendar.incDailyPenalties(redistributedPenalties);
            uint256 oaReceivingAmount = totalPenalties - redistributedPenalties
                - totalPenalties * PHI_NPOW_3 / PHI_PRECISION;

// TODO: unminted -> total
//            _mint(treasury, oaReceivingAmount);
//            v2calendar.decreaseBurnedSupply(oaReceivingAmount);
            _remint(treasury, oaReceivingAmount);
        }
    }
}
