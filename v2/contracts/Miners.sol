// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/extensions/draft-IERC20Permit.sol";


error ErrorNullAddress();
error ErrorUnauthorized();
error ErrorNotServed();
error ErrorAlreadyAuctioned();
error ErrorAlreadyExodused();
error ErrorAlreadyEnded();
error ErrorServedDaysNotMatched();
error ErrorBlackoutDays();
error ErrorDaysLate();
error ErrorPromiseDays();
error ErrorNewGeniusMiner();
error ErrorMintGeniusMiner();
error ErrorHexodusReserveDepleted();
error ErrorRewardSharesInvalid();
error ErrorShutdownRequired();
error ImproperExodusContract();
error ImproperBenevolenceContract();

// Extended GENFT functionality errors
error ErrorAuctionsNotAllowed();
error ErrorMinerAlreadyStarted();
error ExtendingBasicPolicyNotAllowed();
error CannotCancelExodusNonTransferable();

interface IPenalty {
    function incMinerPopulation(uint256 genitos) external;
    function counter() external view returns (uint256);
    function minerWeight(uint256 weight) external view returns (uint256);
    function decMinerPopulation(uint256 principal) external;
    function multiplier(uint256 penaltyDelta, bool policy) external view returns (uint256);
}

interface ICalendar {
    function getCurrentGeniusDay() external view returns (uint256);
    function shareRate() external view returns (uint256);

    function localSummarizeGeniusDay(
        uint256 _summarizeLimit,
        address _summarizer,
        bool _mintNft
    ) external;

    function incAdvSharesNext(uint256 _amount) external;

    function incBasicSharesNext(uint256 _amount) external;
    function increaseBurnedSupply(uint256 _amount) external;
    function incDailyPenalties(uint256 _amount) external;
// TODO V2: needed for 'upgrade to basic' functionality
    function moveBasicToAdvancedShares(uint256 _amount) external;
}

interface IGenius {
    function oaBeneficiary() external view returns(address);
    function burn(address owner, uint256 amount) external;
    function incBasicLockedSupply(uint256 amount) external;
    function incAdvLockedSupply(uint256 amount) external;
// TODO V2: not necessary since LGENI phased out.
//    function incOaMintableBalance(uint256 bonusLostForever) external;
    function balanceOf(address owner) external view returns (uint256);
    function permit(address owner, address spender, uint256 value, uint256 deadline, uint8 v, bytes32 r, bytes32 s) external;
// TODO V2: needed for 'upgrade to basic' functionality
    function LAUNCH_TIMESTAMP() external view returns(uint256);
    function moveBasicToAdvancedSupply(uint256 _amount) external;
// ^-- TODO V2: end code
}

// TODO V2: use this damn interface!!! :)  Will need to update the exodus and
// benevolence definitions to support callback parameters.
//
// IF this interface is still unused, remove it.
interface IGeneral {
    /*
     * @param address  communicates the msg.sender so the receiving contract
     *                 knows who originated this function and is the beneficiary
     *                 for anything that results in the contract's exodus
     *                 function.
     * @param uint256  the amount of Genitos that were burned.
     * @param calldata array of all of the owner's (beneficiary's) miners
     *                 that were exodused, and thus, have exodus=true set.
     */
    function exodus(address beneficiary, uint256 amountGenitos,
        Miners.Miner[] calldata miners) external;

    /*
     * @param account  communicates the msg.sender so the receiving contract
     *                 knows who originated this function and is the beneficiary
     *                 for anything that results in the contract's benevolence
     *                 function.
     * @param settleCollateral address of settlement collateral token
     * @param tokenAmount token amount for benevolence
     * @param principalWeight weight of principal
     */
    function benevolence(
        address account,
        address settleCollateral,
        uint256 tokenAmount,
        uint256 principalWeight
    ) external;
}

interface IStabilityPool {
    function newMinerCollateralToken(address owner, address token, uint256 minerIndex) external;
    function pobSettleGeniusDebt(address colToken, uint256 settleAmount) external returns (uint256);
    function existingCollaterals(address colToken) external view returns (bool);
}

interface IHexodus {
    struct HexodusRequestCache {
        int256 status;
        uint256 requestDate;
        uint256 requestId;
        address requestor;
        uint256 stakeId;
        uint256 stakedHearts;
        uint256 payout;
        uint256 totalHexNuked;
        bytes32 txId;
    }

    function getRequest(address requestor, uint256 requestIndex)
        external view returns(IHexodus.HexodusRequestCache memory request);
    function setRequestMinted(address requestor, uint256 requestIndex,
        uint256 _geniPrincipal) external;
}

// TODO V2: renamed to IGenftController so that it is more clear what this
// interface is all about.
interface IGenftController {
    function mintNft(address recipient, uint256 nextSalt) external;

    // TODO V2: added public member declaration so we can retrieve its value:)
//    struct EditionCache {
//        address editionAddress;
//        uint256 id;
//        uint256 startTime;
//    }
//
//    function currentEdition() external view returns
//        (IGenftController.EditionCache memory);

    function currentEditionAddress() external view returns (address);
// ^-- TODO V2: end code
}

interface IGenftAbstract {//IERC1155 {
//    function safeTransferFrom(
//        address from,
//        address to,
//        uint256 id,
//        uint256 amount,
//        bytes calldata data
//    ) external;

    function burn(address account, uint256 id, uint256 amount) external;
}


contract Miners is ReentrancyGuard {
    // TODO V2: the events had the "miner" parameter stripped out.
    event NewGeniusMiner(address owner);//, Miner miner);
    event MintGeniusMiner(address owner);//, Miner miner);
    // TODO V2: removed
//    event MintSummaryRecord(MintSummary mintSummary, uint256 bonusLostForever);
    event MintDebtMiner(address owner);//, Miner miner);
    event MintHexodusMiner(address owner);//, Miner miner);
// TODO V2: removed 'address settledCollateral' from 2nd parameter
    event ProofOfBenevolence(address owner, uint256 tokenAmount);
    event ProofOfExodus(address callbackContract,
        address beneficiary, uint256 amountGenitos, uint256 totalMiners);

    /* ~ CONSTANTS ~ */

// TODO V2: move these constants to a "numbers" file.  These take up a lot of
// contract space!!  But of course, keep "PHI" because it is a way to signal
// that this contract is part of the Genius ecosystem :)

    // PHI = 1.618033988749894848205
    uint256 public constant PHI = 1618033988749894848204586834;
    // PHI^-1 = 0.61803398874989484820458683436563811772030917980576
    uint256 internal constant PHI_NPOW_1 = 618033988749894848204586834;
    // PHI^PHI = 2.1784575679375991473725457028712458518070433016933
    uint256 internal constant PHI_POW_PHI = 2178457567937599147372545702;
    // PHI^-2 = 0.38196601125010515179541316563436188227969082019424
    uint256 internal constant PHI_NPOW_2 = 381966011250105151795413165;
    // PHI^-3 = 0.23606797749978969640917366873127623544061835961153
    uint256 internal constant PHI_NPOW_3 = 236067977499789696409173668;
    // PHI^-3.5 = 0.18558516575586807029616916594610619486184991016702
    uint256 internal constant PHI_NPOW_35 = 185585165755868070296169165;
    uint256 internal constant PHI_PRECISION = 1000000000000000000000000000;

    uint256 internal constant LGENI_GENI_DIFF_PRECISION = 1000000000;
    // 10 ** 18
    uint256 internal constant SHARE_PRECISION = 1000000000000000000;

    // 4.444 Billion GENI
    uint256 internal constant MAX_GENITO_PRINCIPAL = 4444000000000000001;

    // 4.444 Million LGENI (10^18 precision)
    uint256 internal constant MAX_LGENI_PRINCIPAL = 4444000000000000000000001;
    int256 internal constant HEXODUS_STATUS_GRANTED = 1;
    // Penalty Counter Precision: 10 ** 12
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;
    uint256 deadline = 0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;


// TODO V2: consider having a Legacy Miner struct that is conditionally used.
// I believe it would only be used for the Royalty Receiver contract.
//    struct LegacyMiner {
//        // slot 1: 256
//        bool policy;
//        bool auctioned;
//        bool exodus;
//        uint16 startDay;
//        uint16 promiseDays;
//        uint16 lemClaimDay;
//        uint88 rewardShares;
//        uint96 penaltyDelta;
//
//        // slot 2: 208
//        bool nonTransferable;
//        uint40 ended;
//        uint64 principal; // in genitos (10^9)
//        uint96 debtIssueRate;
//    }
//
// Idea for new Miner struct:
//

    // TODO: this won't actually be the name of the new miner struct :)
    struct MinerV2 {
        // Slot 1: 232 -- DAMN!  if we can get this down to 192, then a miner can be only 256-bits :)
        // sooo, is there anywhere we can shave 40 bits??? :)

        // OLD DATA STORAGE.  These will be packed into the following variables:
        // bool policy;     // bit 63 of 'principal' -- also, we could store this in 'promiseDays'
        // bool auctioned;  // bit 64 of 'principal' -- also, we could store this in 'promiseDays'
        // bool exodus;     // bit 3 of 'state'

        // Slot 1: 8 of 256
        uint8 state;        // < 8: the miner is considered active or will be active within 1 day :)
            //  -> 1        // Rewards are being scraped early; therefore, cannot end early!
            //  -> 2        // Exodus?
            //  -> 3        // The miner ended early -- NOTE: if bit 5 and 6 are both true, then the
            //  -> 4        // The miner ended late     miner ended early + late = ON TIME! :)
            //  -> 5        // Shutdown?
            //  -> 6        // Under Auction
            //  -> 7        // Transferred to another owner (basically, this is 'disabled' now)
            //  -> 8        // Reserved: CANNOT END EARLY OR BE TRANSFERRED.  This is a forced commitment.
                            // Will be useful for voting / autonomous nations items.  Once this value is
                            // set by the user or another contract, it cannot be unset.

        // MOVING TO rewardShares as a flag.
            //  -> 1        // Collateral Must be cleared before the miner ends!  Therefore, the end
                            // mining function will clear the collateral.  Oh SHAITH ... this is going
                            // to become a problem for the Royalty Receiver Contract... =X
                            //
                            // ^-- wait, this could allow the debt to be cleared any time... REQUIRE
                            //           GENFT TO BE BURNED???
                            //
            //  -> 7        // Shares Released  (the LEM Day will be stored in the End Mining details)

            // NOTE: this idea should really be saved for the txFlags :)
            //  -> 128      // Reserved: another contract manages the end state of this miner, and
                            // therefore, the owner (and co-owner) are unable to end the miner. This
                            // Miner is considered to be Managed -- another contract manages the end
                            // state of this miner.
                            // ...if we do not save the contract address, then only that contract
                            // will know!

        // OLD DATA STORAGE.  These will be packed into another variable or moved to another place of
        // contract storage.
        // uint16 startDay;         // Stored in the LOG, but retrieved from the "extra miner" information.
        // uint16 promiseDays;      // Will remain in the struct.
        // uint16 lemClaimDay;      // Will remain in the Genius contract for "End Miner" data?  MUST BE uint24 !!
        // uint88 rewardShares;     // Will remain in this struct?
        // uint96 penaltyDelta;     // Will remain in the Genius contract for "End Miner" data?

        // ^--
        // TODO: Ask Johnathan, "Can we just hash all of the LOG variables with the primary owner account
        // being used as the salt?  Then, we could just accept the variables as a function's input as long
        // as the hash matches.  However, this will require additional solutions when the miner is auctioned
        // or transferred in some way :(

        // OLD DATA STORAGE.  These will be packed into another variable or moved to another place of
        // contract storage.
        // bool nonTransferable;    // became uint8 txFlags
        // uint40 ended;            // now stored in the 'state' variable bit 4
        // uint64 principal;        // this will stay :) but more data will be packed into it.
        // uint96 debtIssueRate;    // will be stored in the Stability Pool (CV) Contract

        // Slot 1: 72 of 256
        uint64 principal;   // The highest 2 bits will be available to flag the following:
            //  ->   1      // Bits 1-62 store the mining principal (max number is 4.6 Billion GENI)
            //  ->   2^63   // Is this the basic (0) or advanced (1) mining policy?
            //  ->   2^64   // Is this miner being auctioned or was transferred by auction?

        // TODO: Ask Johnathan, "Can the start day be stored in a log and then saved to the Miner's
        // contract?"  Also, what other information is pertinent for the UI?
        //
        // Emit: NewMiner(
        //      1-160: index address,          // The miner's primary owner
        //      161-184: uint24 index(?) minerIndex,    // Do we really need this to use the solidity 'index'
                                                // keyword?  uint24 supports >16 million miners per account.
                                                // But eh, could this one day be a problem for the Royalty
                                                // Receiver contract?  If it does, then maybe another Genius
                                                // Edition contract could use a new RRC?  Get answers...
        //      185-192: uint8 state,           // Remember: the state can change, so only rely on whether/not
                                                // this is a Credit Miner.
        //      193-200: bool policy,           // Is this an Advanced Policy?
        //      201-224: uint24 startDay,       // uint24 because ... 45,934 years into the future should not
                                                // have Genius :)

        //      EXTRA: 32 bits -- what can we use this for?  I think the "timestamp" values should be relative
        //      to the LAUNCH_TIME of Genius...
        // );

// This will be stored in the LOG, as well as the End Miner data.
//        uint16 startDay;            // The start day can be <179.4 years from the first Genius day,
//                                    // or around late April of 2202.
//                                    // IDEA: we can store this in the "end state" and save 16 bits?

        // Slot 1: 88 of 256
        uint16 promiseDays;         // We only need 13 bits to store a maximum of 4,444 Promise Days, so this
                                    // means that we have an extra 3 bits to store shit!!
//        uint16 lemClaimDay;         // this could be stored in a mapping!  This mapping is only
//                                    // necessary once the miner is late :)

    //

        // Slot 1: 176 of 256
        uint88 rewardShares;        // IDEA: as time goes on, this number gets smaller and smaller,
                                    // probably better to store it elsewhere and not in the struct:)

        // Store this information for pertinent "End Miner" data (within the Genius contract?)
//        uint96 penaltyDelta;        // does this REALLY need to be 96 bits? Maybe shaving some for
//                                    // accuracy will be acceptable... :)

        // Slot 1: 184 of 256
        // 72 bits remaining...
        uint8 txFlags;              // I do not believe we even need this any more...

        // TODO: Ask Johnathan, "Is it better to store the End Miners?"
        // Emit: EndMiner(
        //      1-160: index address,          // The miner's primary owner
        //      uint16 days served

        //      161-184: uint24 index(?) minerIndex,    // Do we really need this to use the solidity 'index'
                                                // keyword?  uint24 supports >16 million miners per account.
                                                // But eh, could this one day be a problem for the Royalty
                                                // Receiver contract?  If it does, then maybe another Genius
                                                // Edition contract could use a new RRC?  Get answers...
        //      185-192: uint8 state,           // Remember: the state can change, so only rely on whether/not
                                                // this is a Credit Miner.
        //      193-200: bool policy,           // Is this an Advanced Policy?
        //      201-224: uint24 startDay,        // uint24 because ... 45,934 years into the future should not have Genius :)
        //      rewardShares,           // true
        //      penaltyDelta,
        //      txFlags
        // );


//        // uint16 endDay;   // we could do uint16 instead.
//        uint40 ended;       // Btw, this goes into the year 36,812...
//                            // HOW ABOUT, 'ended' is just the day the miner ended?  Really, we don't need
//                            // to know the date that it ended... we can just emit that information...?
//                            // SOLUTION: this will be stored in the 'state' flags.
        // remove this
        //uint96 debtIssueRate;


        // IDEA: Miner Cached will be the unpacked version...also the version
        // that loads other blockchain information such as debt issue rate,
        // ERC20 collateral contract, etc.
    }


// TODO V2: Miner Struct.  Consider repacking it.

// TODO V2: shouldn't these all be inside of include files...?  Because that
// would really save a lot of programming space... :)
    struct Miner {
        // slot 1: 256
        bool policy;
        bool auctioned;
        bool exodus;
// TODO V2: do not use "Start Day" as a way to keep track of scraped interest!
// Do not do this because so much of the code relies on the value of Start Day.
        uint16 startDay;
        uint16 promiseDays;
        uint16 lemClaimDay;
        uint88 rewardShares;
        uint96 penaltyDelta;

        // slot 2: 208
// TODO V2: nonTransferable miners will have a "mapping" that says where the
// interest (if any) will be sent to.  If there is no record in the mapping,
// then the end user receives all of their interest.
//
// mapping(address => Embassy) public interestTransfers
// Where Embassy is a struct copy from the DAO.  Perhaps "Embassy" can just be
// the Embassy's account address or Array Index.  Embassies should have 3
// accounts that handle changes to the DAO:
//      1 of 3 -> President (can be removed at any time)
//          -> Vice President (cannot vote differently than the President)
//      2 of 3 -> Congressional Representative (can be removed at any time)
//      3 of 3 -> Treasurer
//
// NOTE: there is no "judicial" or "justification" representative.  Users of the
// contract may not enforce judgement or anything beyond someone's will.
//
// This will allow GENFTs to specify an owner of the miner's interest.  For
// example, let's say someone transfers their miner to a GENFT, or they create a
// miner from the GENFT contract (e.g. the DAO).  If the GENFT holds onto the
// miner, then chances are that miner.nonTransferable = true and interestMapping
// will say that the USER account (or the GENFT) gets the interest.
        bool nonTransferable;

// TODO V2: Ideas for nonTransferable flags -- will be renamed to transferFlags
//
//      1 - Disables transferring miners across all systems.
//          * Auction pool will not accept this miner
//      2 - User opted to NOT allow the miner to ever be transferable
//      3 - 
//      4 - 
//      5 - 
//      6 - 
//      7 - 
//      8 - 
//

        uint40 ended;
        uint64 principal; // in genitos (10^9)
// TODO V2: REMEMBER!  Debt Issue Rate could climb to infinity in Phase 3 =X
// Sooooo...we may want to figure this out.
// TODO V2: we may need a RRC that supports these new changes to the Miner
// Struct, unfortunately... >.<
        uint96 debtIssueRate;

// TODO V2: planning
        // Total bits: 464
        // If the 4 booleans were compressed into 1 uint8: 440 bits total
        // NOTE: it will likely only be possible to compress 3 of the bools.
        // How about we have another flag that let's us know how the miner
        // was ended?
        //      - Benevolenced
        //      - Forced Shutdown
        //      - NEM
        //      - LEM
        //      - EEM ...

// TODO V2: there are 48 bits available to use!
// WAIT!!! Is there?  Can we use more bits?  There's only one way to find out:
// add more variables and see if the RRC is able to "End Miner".
        // scrapeStartDay: defaults to 0, meaning that the end user has not
        // scraped any interest.
        //uint16 scrapeStartDay
    }

    struct MinerCache {
        bool policy;
        bool auctioned;
        bool exodus;
        uint256 startDay;
        uint256 promiseDays;
        uint256 lemClaimDay;
        uint256 rewardShares;
        uint256 penaltyDelta;
        bool nonTransferable;
        uint256 ended;
        uint256 principal; // in genitos (10^9)
        uint256 debtIssueRate;
    }

    // TODO V2: removed
//    struct MintSummary {
//        uint8 periodStart;
//        uint8 periodEnd;
//        uint16 bonusMultiplier;
//        uint72 bonusLostForever;
//        uint88 maxBurnableLegacy;
//        uint88 actualBurned;
//    }
//
//    struct MintSummaryCache {
//        uint256 periodStart;
//        uint256 periodEnd;
//        uint256 bonusMultiplier;
//        uint256 bonusLostForever;
//        uint256 maxBurnableLegacy;
//        uint256 actualBurned;
//    }

    address public geniAddress;
    address public penaltyAddress;
    address public calendarAddress;
    address public auctionAddress;
    address public stabilityPoolAddress;

    IGenius public geniContract;
    IPenalty public penaltyContract;
    ICalendar public calendarContract;
    IStabilityPool public stabilityPoolContract;
    IHexodus public hexodusContract;
    // TODO V2: all instances of _gnftContract were renamed to the following.
    IGenftController internal _genftController;

    IERC20 public legacyGeni;

    // HexodusReserve is 1.2 Billioni GENI (1.2 Billion * 10^9 units / Genitos)
    // this is AT MOST 0.5% of the Genius total supply.
    uint256 public hexodusReserve = 1200000000000000000;

    mapping(address => Miner[]) _minerStore;

    // TODO V2: removed
//    MintSummary public mintSummary =
//        MintSummary({
//            periodStart: 0,
//            periodEnd: 3,
//            maxBurnableLegacy: 35000000000000000000000000, // 35,000,000 * 10**18
//            bonusMultiplier: 10000,
//            actualBurned: 0,
//            bonusLostForever: 0
//        });

    constructor(
        address _geniAddress,
        address _penaltyAddress,
        address _calendarAddress,
        address _stabilityPoolAddress,
        address _auctionAddress,
        address _legacyGeni
    ) {
        if (
            _geniAddress == address(0) ||
            _penaltyAddress == address(0) ||
            _calendarAddress == address(0) ||
            _stabilityPoolAddress == address(0) ||
            _legacyGeni == address(0)
        ) {
            revert ErrorNullAddress();
        }

        geniAddress = _geniAddress;
        penaltyAddress = _penaltyAddress;
        calendarAddress = _calendarAddress;

        geniContract = IGenius(_geniAddress);
        penaltyContract = IPenalty(_penaltyAddress);
        calendarContract = ICalendar(_calendarAddress);

        stabilityPoolAddress = _stabilityPoolAddress;
        stabilityPoolContract = IStabilityPool(_stabilityPoolAddress);

        auctionAddress = _auctionAddress;

        legacyGeni = IERC20(_legacyGeni);
    }

    function setHexodusContract(address _hexodus) external {
        if (msg.sender != geniAddress) revert ErrorUnauthorized();
        hexodusContract = IHexodus(_hexodus);
    }

    /**
     * @notice set up Genius NFT controller to Stability Pool
     * @dev allowed only by Genius
     * @param _gnftAddress address of genius NFT controller
     */
    function setGnftContract(address _gnftAddress) external {
        // ^-- TODO V2: this function will not be renamed so that the deploy
        // scripts and styles will still work as documented and expected.
        if (msg.sender != geniAddress) revert ErrorUnauthorized();
        _genftController = IGenftController(_gnftAddress);
    }

    /**
     * @dev Initiates a new genius miner
     * @param  _geniPrincipal    amount of GENI allocated to this miner
     * @param  _miningPolicy     0 = basic, 1 = advanced
     * @param  _promiseDays      amount of time pledged to mine
     * @param  _mintNft          spend extra gas to possibly mint an NFT.
     */
    function newGeniusMiner(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays,
        bool _mintNft
    ) external nonReentrant {
// TODO V2: allow the user to say who the owner is.  Therefore, this function
// will need to be updated.  Look at the "nonTransferable" property for the
// Miner struct for more information on the nonTransferable rules.
        _newGeniusMiner(_geniPrincipal, _miningPolicy, _promiseDays,// false,
            _mintNft);
    }

    /**
     * @dev Permits token approval and initiates a new genius miner
     * @param  _geniPrincipal    amount of GENI allocated to this miner
     * @param  _miningPolicy     0 = basic, 1 = advanced
     * @param  _promiseDays      amount of time pledged to mine
     * @param  _mintNft          spend extra gas to possibly mint an NFT.
     * @param  _approvalAmount   amount of GENI to approve
     * @param  v  signature value
     * @param  r  signature value
     * @param  s  signature value
     */
    function newGeniusMinerWithPermit(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays,
        bool _mintNft,
        uint256 _approvalAmount,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant {
        geniContract.permit(msg.sender, address(this), _approvalAmount,
            deadline, v, r, s);
        _newGeniusMiner(_geniPrincipal, _miningPolicy, _promiseDays,// false,
            _mintNft);
    }

    // TODO V2: function to EXTEND a miner.
    //
    // Implementation thoughts: Consider implementing this into GENFT First
    // Edition v2.  Here are the pros and cons to doing that:
    //
    // PROS:
    //      1. No need to implement burning access
    //      2. The Web3 DAPP has more "intuitive" access to the smart contract?
    //         "Intuitive" meaning that it makes sense to call the function
    //         directly from the GENFT ERC1155 instead of calling it from the
    //         Miner UI...but wait, end users will want to call it from the
    //         Miner UI anyways, right?
    //
    // CONS:
    //      1. Need to implement GENFT access -- maybe implement access from the
    //         GENFT Controller?  This could be easier since the Controller has
    //         direct access to the array of all approved GENFT editions... and
    //         it can be implemented to count backwards to save gas...?  Or use
    //         a mapping to see if it were an edition?
    //      2. Every future edition of GENFTs must have the same implementation
    //
    //
    // There should be a cost to do this.  Considerations...
    //      1. Burn a GENFT?
    //          (use Controller.getEditionByAddress, catch ErrorEditionIndex
    //      2. Burn an amount of GENI equal to phi/100 of the miner's
    //          revenue?  Rule: length can only be extended by 1 year.
    //
    // Another rule:
    //      * Can only extend UP TO 4,444 days!!
    //      * For example, if miner is 500 days, extension can only be a maximum
    //        of +3,944 days.
    //      * When they extend, the "promise days" property changes.
    //      * Be weary of miners with 4,445 promise days.  we don't want a weird
    //        bug or security issue... :)
    //      * The Miner's Shares MUST BE IN-TACT, i.e. if the shares were
    //        previously released using the ReleaseShares function, then the
    //        miner is ineligible :(
    //      * Extending must have a minimum number of days.  Maybe 90?  Or 30?
    //        Maybe any minimum is fine since this is ultimately good for every-
    //        one in the ecosystem and there are no negative consequences.
    //
    // Extra Gotcha:
    //      * If someone wants to extend an EXODUSed miner's promise, then go
    //        ahead!  Not much benefit in that, but ok...

    /**
     * @dev  increases the promise days of the Miner
     * @param  minerIndex  the user's miner
     * @param  extraDays  the number of days to extend the promise, must be
     *                    at least 360 days.
     * @param  genftId  the GENFT necessary for "extra functionality"
     */
    function extendMinerPromise(
        uint256 minerIndex,
        uint256 extraDays,
        uint256 genftId
    ) external {
        // How about having a callback and params? a GENFT project could call
        // this and have some cool things happen...

        if (extraDays < 30) {
            // ^-- TODO V2: we won't need the || extraDays > 4444 if overflow
            // not possible.
            revert ErrorPromiseDays();
            // TODO: instead of failing, how about just like, set the days to
            // the minimum? (30)
        }

        // TODO: Is this the most gas efficient way?
        // STEP 1: load the miner
        Miner memory m = _minerStore[msg.sender][minerIndex];

        // STEP 2:
        //
        // - Miner cannot be in the auction pool.  This way, people who are
        //   bidding on the auction do not get any surprises, such as a longer
        //   Promise Period than they have expected!
        //
        // - Policy must be Advanced!  Basic miners may try to "game" their
        //   Promise Period so that they can get their miner outside of the
        //   Blackout Period, which prevents them from ending early.
        if (m.auctioned) revert ErrorAuctionsNotAllowed();
        if (m.policy == false) revert ExtendingBasicPolicyNotAllowed();

        // STEP 3: "burn" the user's latest edition GENFT.  Since that cannot
        // even happen here, transfer the GENFT to the Miners contract?
        // Alternatively, GENFTs can "gate" a public "burn" function for the
        // Miners Contract and as well any other Genius contracts that will work
        // with GENFT burning...
        IGenftAbstract(_genftController.currentEditionAddress())
            .burn(msg.sender, genftId, 1);

        // STEP 4: ensure that the miner still has its shares!  And hopefully
        // the miner has not already ended, else the end user is going to have
        // extended this miner for nothin'!

        // TODO !!!!
        // Checklist of things to be sure this remains compatible...
//        //  -> Exodus
//        //  -> Non Transferable
//        //  -> Policy?
//        //  -> Auctioned?
//        //  -> startDay?
//        //  -> promiseDays?
//        //  -> lemClaimDay?
//        //  -> rewardShares?
//        //  -> penaltyDelta?
//        //  -> ended?
//        //  -> principal?
//        //  -> debtIssueRate?

        // NOTE: If the miner ended, then it also does not have its Shares.
        // Technically, people will be able to extend their Miners to prevent a
        // "forced shutdown" as long as someone hasn't released its shares.
        if (m.lemClaimDay != 0 || m.ended != 0) {
            // Users can only extend a miner that still has its reward shares.
            revert ErrorRewardSharesInvalid();
        }

        // TODO: test case for both of these should yield no problems.  Remember
        // that promiseDays is uint16.
        // STEP 5: change the number of days.  NOTE: end users will waste gas if
        // they run this function on a miner that is already at the maximum of
        // 4,444 days.
        if (m.promiseDays + extraDays > 4444) {
            // ^-- TODO V2: ensure that setting extraDays to 2^256-1 will fail:)
            // Follow-up: well, if it fails, then the person needs to not input
            // weird shit...

            // NOTE: if the miner was created on the very first day for 4,444
            // promise days, then this will switch their 4,445 days to 4,444.
            // They may not want to use this function if they already have the
            // max days!
            _minerStore[msg.sender][minerIndex].promiseDays = 4444;
        }
        else {
            unchecked {
                _minerStore[msg.sender][minerIndex].promiseDays = m.promiseDays
                    + uint16(extraDays);
            }
        }

        // TODO: discussion.  Should the miner NOT be allowed to be transfered
        // after this?  Auctions may be a little misleading...  For example,
        // someone could try to make their Miner seem more valuable since it has
        // been running for so long... maybe that's not a problem.  The idea is:
        // do we disable the miner's ability to be transferable after someone
        // extends the promise?
//        if (!m.nonTransferable) {
//            _minerStore[msg.sender][minerIndex].nonTransferable = true;
//        }
    }
// ^-- TODO V2: code end


// TODO V2: cancel Miner:)
//
// NEEDS TO BE IMPLEMENTED NEXT:
// TODO V2: if this were a Credit Miner, than the credit must be canceled.  So eh.  Unfortunately,
// when someone does this, there are serious issues...
//
// WELP!  Looks like it's settled: Collateral Miners cannot be canceled.
    /**
     * @dev  Cancel Miner (if user made a mistake) -- requires burning 2 GENFTs
     * @param  minerIndex  Account's Miner ID
     * @param  genftId1  The first GENFT to be burned.
     * @param  genftId2  The second GENFT to be burned.
     */
    function cancelMiner(
        uint256 minerIndex,
        uint256 genftId1,
        uint256 genftId2
    ) external {
        // STEP 1: load the miner
        Miner memory m = _minerStore[msg.sender][minerIndex];

        // STEP 2: require that the current Genius Day is before the start day
        unchecked {
// TODO V2: why not make these common things a library function?
// It'd be nice to have a .sol Library function for everyone else to work with :)
        uint256 cgd = (block.timestamp - geniContract.LAUNCH_TIMESTAMP())
            / 1 days;
        if (cgd >= m.startDay) {
            revert ErrorMinerAlreadyStarted();
        }
        } // end unchecked

        // TODO !!!!
        // Checklist of things to be sure this remains compatible...
//        //  -> Exodus
//        //  -> Non Transferable
//        //  -> Policy?
//        //  -> Auctioned?
//        //  -> startDay?
//        //  -> promiseDays?
//        //  -> lemClaimDay?
//        //  -> rewardShares?
//        //  -> penaltyDelta?
//        //  -> ended?
//        //  -> principal?
//        //  -> debtIssueRate?

        // Miner cannot be in the auction pool!
        if (m.auctioned) revert ErrorAuctionsNotAllowed();

        // Miner cannot be Non-Transferable and it also cannot have already been
        // Exodused to another contract...
        if (m.exodus || m.nonTransferable) {
            revert CannotCancelExodusNonTransferable();
        }

        // STEP 3: burn both GENFTs
        if (genftId1 == genftId2) {
            // save some gas :)
            IGenftAbstract(_genftController.currentEditionAddress())
                .burn(msg.sender, genftId1, 2);
        }
        else {
            IGenftAbstract(_genftController.currentEditionAddress())
                .burn(msg.sender, genftId1, 1);
            IGenftAbstract(_genftController.currentEditionAddress())
                .burn(msg.sender, genftId2, 1);
        }

        // STEP 4: delete the miner
        // TODO: is there a more efficient way to do this with gas?  The concern
        // is that the '.length' will be too costly...
        uint256 numMiners = _minerStore[msg.sender].length;
        if (minerIndex < numMiners - 1) {
            _minerStore[msg.sender][minerIndex] =
                _minerStore[msg.sender][numMiners - 1];
        }
        // TODO: is this the proper way to delete the miner? :D
        _minerStore[msg.sender].pop();
    }
// ^-- TODO V2: code end

// TODO V2:
    /**
     * GENFT upgrade idea: co-owner?
     *
     * This function allows another account to be the "co-owner" of a miner.
     * Therefore, that account is allowed to do things with the miner (extend,
     * end, POB, etc.) as if they are the owner.  They receive the Genius token
     * principal and interest.  They do not receive the interest if there is an
     * Interest Beneficiary specified.
     */

// TODO V2: upgrade to an advanced miner.
    /**
     * @dev  Upgrades a Basic Miner to an Advanced Miner
     * @param  minerIndex  the user's miner
     * @param  genftId  the GENFT necessary for "extra functionality"
     */
    function upgradeToAdvanced(
        uint256 minerIndex,
        uint256 genftId
    ) external {
        // TODO V2: should this be non-reentrant? o.O
        // my guess is YES because supply accounting is adjusted here...

        // TODO: Is this the most gas efficient way?

        // STEP 1: load the miner
        Miner memory m = _minerStore[msg.sender][minerIndex];

        // STEP 2: "burn" the user's latest edition GENFT.  Since that cannot
        // even happen here, transfer the GENFT to the Miners contract?
        IGenftAbstract(_genftController.currentEditionAddress())
            .burn(msg.sender, genftId, 1);

        // STEP 3: user can only upgrade before the miner starts!
        unchecked {
        uint256 cgd = (block.timestamp - geniContract.LAUNCH_TIMESTAMP())
            / 1 days;
        if (cgd >= m.startDay) {
            revert ErrorMinerAlreadyStarted();
        }
        } // end unchecked

        // Auctions are not allowed...
        if (m.auctioned) {
            revert ErrorAuctionsNotAllowed();
        }

        // TODO !!!!
        // Checklist of things to be sure this remains compatible...
//        //  -> Exodus
//        //  -> Non Transferable
//        //  -> Policy?
//        //  -> Auctioned?
//        //  -> startDay?
//        //  -> promiseDays?
//        //  -> lemClaimDay? -- -- -- not possible for lemClaimDay to be set!
//        //  -> rewardShares?
//        //  -> penaltyDelta?
//        //  -> ended? -- -- -- not possible for 'ended' to be set!
//        //  -> principal?
//        //  -> debtIssueRate?

        // STEP 4: the miner MUST BE A BASIC MINER, else the accounting will
        // get messed up :(
        if (m.policy) {
            // These are "Advanced Shares", Basic Shares are  required :(
            revert ErrorRewardSharesInvalid();
        }

        // STEP 6: update miner
        _minerStore[msg.sender][minerIndex].policy = true;
        // If promise Days is less than 90 days, then the promise days will be
        // set to 90 days.
        if (m.promiseDays < 90) {
            _minerStore[msg.sender][minerIndex].promiseDays = 90;
        }

        // STEP 7: adjust accounting accordingly!
        // TODO V2: this is pretty dangerous... needs to be researched!!!
        geniContract.moveBasicToAdvancedSupply(m.principal);
        calendarContract.moveBasicToAdvancedShares(m.rewardShares);
    }
// ^-- TODO V2: code end

    // TODO V2:
    // External function that will allow a user to set their miner as
    // "non-transferable".  Note: there will be NO WAY for the user to set
    // the miner back to being transferable!  This is a 1-way function that is
    // used to make an "existing" miner nonTransferable for special future
    // purposes...such as Project Autonomous Nations (PAN).
    //
    // Non Transferable Miner?  Sure, you're wasting gas tho...
    // Exodus?  Sure, you're wasting gas tho...

    /**
     * @dev  Sets the Miner nonTransferable attribute to True.
     * @param  minerIndex  the end user's miner ID.
     */
    function setNonTransferable(uint256 minerIndex, uint256 genftId) external {
        // STEP 1: load the miner
//        Miner memory m = _minerStore[msg.sender][minerIndex];

// TODO V2: DO WE NEED TO MAKE SURE MINER INDEX IS NOT OUT OF BOUNDS for these
// new GENFT extension functions???

        // Auctioned Miners are not allowed...
//        if (m.auctioned) {
        if (_minerStore[msg.sender][minerIndex].auctioned) {
            revert ErrorAuctionsNotAllowed();
        }

        // TODO V2:
        // Check a flag to make sure the end user is even allowed to set the
        // nonTransferable flags.

        // STEP 2: "burn" the user's latest edition GENFT.  Since that cannot
        // even happen here, transfer the GENFT to the Miners contract?
        IGenftAbstract(_genftController.currentEditionAddress())
            .burn(msg.sender, genftId, 1);

        // TODO !!!!
        // Checklist of things to be sure this remains compatible...
//        //  -> Exodus
//        //  -> Non Transferable
//        //  -> Policy?
//        //  -> Auctioned?
//        //  -> startDay?
//        //  -> promiseDays?
//        //  -> lemClaimDay? -- -- -- not possible for lemClaimDay to be set!
//        //  -> rewardShares?
//        //  -> penaltyDelta?
//        //  -> ended? -- -- -- not possible for 'ended' to be set!
//        //  -> principal?
//        //  -> debtIssueRate?


        // TODO V2: BUT, shouldn't this function cost something...?
        // Such as a Genius NFT?  Maybe the whole idea of "GENFTs" is that you
        // can "use it as a pass to do things that you normally are not allowed
        // to do in the Genius world."  That would be pretty cool :)
        //
        // Probably better for there to be a cost, but what's the cost?  Maybe
        // the "nonTransferable" cost can be passed as a parameter...? o.O
        // Another contract can read that nonTransferable cost from a mapping
        // that they add to their own contract, and then they can know that
        // the cost was paid.  But where does the cost go to?
        //
        // Pass on this for now...
        //
        // How about having a callback and params? a GENFT project could call
        // this and have some cool things happen...

        // What happens if the miner index is wrong?  Does the end user risk
        // creating a miner (in the future) that will become nonTransferable?
        // or will a revert error happen?
        _minerStore[msg.sender][minerIndex].nonTransferable = true;
        // TODO V2: ^-- this must change because setting nonTransferable is
        // going to become a native Genius thing =X
    }
// ^-- TODO V2: end code

// TODO V2: can we have a contract's "set non-transferable"?  This will not use
// msg.sender, and it will directly affect an account *OR* contract's miner.
//
// In this case, there needs to be a flag where someone MAY NOT set the transfer
// stuff.


// TODO V2: Consider removing the code to make a nonTransferable miner.
// -- WHY??? because it's making the Miners contract way too big...

//    /**
//     * @dev Initiates a new non-transferable Genius miner
//     * @param  _geniPrincipal  amount of GENI allocated to this miner
//     * @param  _miningPolicy   false = basic, true = advanced
//     * @param  _promiseDays    amount of time pledged to mine
//     * @param  _mintNft        spend extra gas to possibly mint an NFT.
//     */
//    function nonTransferableMiner(
//        uint256 _geniPrincipal,
//        bool _miningPolicy,
//        uint256 _promiseDays,
//        bool _mintNft
//    ) external nonReentrant {
//        _newGeniusMiner(_geniPrincipal, _miningPolicy, _promiseDays, true,
//            _mintNft);
//    }
//
//    /**
//     * @dev Permits token approval and initiates a new non-transferrable genius miner
//     * @param _geniPrincipal amount of GENI allocated to this miner
//     * @param _miningPolicy 0 = basic, 1 = advanced
//     * @param _promiseDays amount of time pledged to mine
//     * @param _mintNft          spend extra gas to possibly mint an NFT.
//     * @param _approvalAmount amount of GENI to approve
//     * @param v signature value
//     * @param r signature value
//     * @param s signature value
//     */
//    function nonTransferableMinerWithPermit(
//        uint256 _geniPrincipal,
//        bool _miningPolicy,
//        uint256 _promiseDays,
//        bool _mintNft,
//        uint256 _approvalAmount,
//        uint8 v,
//        bytes32 r,
//        bytes32 s
//    ) external nonReentrant {
//        geniContract.permit(msg.sender, address(this), _approvalAmount, deadline, v, r, s);
//        _newGeniusMiner(_geniPrincipal, _miningPolicy, _promiseDays, true,
//            _mintNft);
//    }

// TODO V2: removing the 'nonTransferable' functionality.  Why?  Because non-
// transferable miners are bloating this contract and making it larger than
// allowed by Solidity's limitations.
//
// To set it as nonTransferable, a user has to use a special contract to do this
// or they have to purposely set it as nonTransferable.
//
// SHEIT!!! the "non-transferable" upgrade for RRC must change :(  because this
// can be a major problem...
//     * @param _nonTransferable  if it's transferable or not
    /**
     * @dev Initiates a new genius miner
     * @param _geniPrincipal    amount of GENI allocated to this miner
     * @param _miningPolicy     false = basic, true = advanced
     * @param _promiseDays      amount of time pledged to mine
     * @param _mintNft          spend extra gas to possibly mint an NFT.
     */
    function _newGeniusMiner(
        uint256 _geniPrincipal,
        bool _miningPolicy,
        uint256 _promiseDays,
//        bool _nonTransferable,
        bool _mintNft
    ) internal {
        if (_promiseDays > 4444 || _promiseDays == 0) {
            revert ErrorPromiseDays();
        }

        // TODO V2: what if it is eventually impossible to own 1 Share of
        // Genius?  I guess it only makes sense that no one does Genius mining!
        // So then what do people do?  We need to allow miners to be created
        // even if they yield 0 Shares.  This allows people to still use the
        // Collateral Vault to potentially get GENI for "under market rate".
        //
        // Let's figure out "how far into the future" it will take GENI to get
        // to this point.  Then what do we want to do, then?  We may want to
        // increase the precision of Genius Shares.
        //
        // Proposal: if someone wants to create a 0-share miner that has not
        // deposited liquidity (i.e. this is a regular basic or advanced miner)
        // then require a GENFT to be burned!

        if (_miningPolicy && _promiseDays < 90) revert ErrorPromiseDays();

        calendarContract.localSummarizeGeniusDay(0, msg.sender, _mintNft);

        unchecked {
        uint256 rewardShares = _calculateRewardShares(
            _geniPrincipal,
            _promiseDays
        );

        // TODO V2: we should find a way to resolve an issue where there are
        // reward shares.  We should still allow users to lock up their tokens,
        // right?  I mean, why not?
        if (_geniPrincipal == 0 || _geniPrincipal >= MAX_GENITO_PRINCIPAL
            || rewardShares == 0) {
                revert ErrorNewGeniusMiner();
            }

        if (_mintNft) {
            if (_miningPolicy) {
                if (_probability(msg.sender, _promiseDays == 4444 ? PHI_NPOW_1 : PHI / 10,
                    PHI_PRECISION, _geniPrincipal, 0))
                {
                    _genftController.mintNft(msg.sender, 1);
                }
            }
            else {
                if (_probability(msg.sender, PHI / (_promiseDays == 4444 ? 10 : 100),
                    PHI_PRECISION, _geniPrincipal, 0))
                {
                    _genftController.mintNft(msg.sender, 1);
                }
            }
        }

        // TODO V2: GAS SAVINGS FOR STARTING / ENDING MINERS!
        // What can be done to save gas?

        // TODO V2: FOR ALL INSTANCES OF THIS CALL -- use copyo/paste
        // calculation instead, like from the upgradeToAdvanced function
        // above.  This will likely save a HUGE chunk of gas!
        uint256 start = calendarContract.getCurrentGeniusDay() + 1;
        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: _miningPolicy,
            principal: uint64(_geniPrincipal),
            promiseDays: uint16(start == 1 ? _promiseDays + 1 : _promiseDays),
            startDay: uint16(start == 1 ? 0 : start),
            penaltyDelta: uint96(penaltyContract.counter()),
            rewardShares: uint88(rewardShares),
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: 0,
            nonTransferable: false//_nonTransferable
        });
        _minerStore[msg.sender].push(miner);

        if (_miningPolicy) {
            calendarContract.incAdvSharesNext(rewardShares);
            geniContract.incAdvLockedSupply(_geniPrincipal);
        } else {
            calendarContract.incBasicSharesNext(rewardShares);
            geniContract.incBasicLockedSupply(_geniPrincipal);
        }
        penaltyContract.incMinerPopulation(_geniPrincipal);
        geniContract.burn(msg.sender, _geniPrincipal);
        emit NewGeniusMiner(msg.sender);//, miner);
        } // end unchecked
    }

    /**
     * @dev creates a new genius miner with legacy tokens
     * @param  _legacyGeni       amount of the Legacy GENI tokens to burn.
     * @param  _promiseDays      amount of time pledged to mine
     * @param  _mintNft          spend extra gas to possibly mint an NFT.
     */
    function mintGeniusMiner(
        uint256 _legacyGeni,
        uint256 _promiseDays,
        bool _mintNft
    ) external nonReentrant {
        if (_promiseDays > 4444 || _promiseDays < 90) {
            revert ErrorPromiseDays();
        }

        calendarContract.localSummarizeGeniusDay(0, msg.sender, _mintNft);

        unchecked {
        uint256 geniusDay = calendarContract.getCurrentGeniusDay();
// TODO V2: the genius Total will be 16.9x per LGENI.  1 LGENI = 16.9 GENI
//        uint256 geniusTotal = (
//            _updateMintSummary(geniusDay, _legacyGeni)
//        ) / 10;
        uint256 geniusTotal = _legacyGeni * 169 / LGENI_GENI_DIFF_PRECISION / 10;
// ^-- TODO V2: end code changes

        uint256 rewardShares = _calculateRewardShares(
            geniusTotal,
            _promiseDays
        );

        if (
            _legacyGeni >= MAX_LGENI_PRINCIPAL ||
            geniusTotal == 0 ||
            rewardShares == 0
        ) {
            revert ErrorMintGeniusMiner();
        }

        uint256 start = geniusDay + 1;

// TODO V2: all Miner data creation code does NOT need the "start == 1" check
// anymore.  Consider cleaning all of this up.
        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: uint64(geniusTotal),
            promiseDays: uint16(start == 1 ? _promiseDays + 1 : _promiseDays),
            startDay: uint16(start == 1 ? 0 : start),
            penaltyDelta: uint96(penaltyContract.counter()),
            rewardShares: uint88(rewardShares),
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: 0,
            nonTransferable: false
        });
        _minerStore[msg.sender].push(miner);

        if (_mintNft && _probability(msg.sender, _promiseDays == 4444 ? PHI_NPOW_1 : PHI / 10,
            PHI_PRECISION, geniusTotal, 0))
        {
            _genftController.mintNft(msg.sender, 1);
        }

        calendarContract.incAdvSharesNext(rewardShares);
        geniContract.incAdvLockedSupply(geniusTotal);
        penaltyContract.incMinerPopulation(geniusTotal);

        legacyGeni.transferFrom(msg.sender, address(0), _legacyGeni);
        emit MintGeniusMiner(msg.sender);//, miner);
        } // end unchecked
    }

    /**
     * @dev only allowed to be called by stability pool contract, mints a debt miner
     * @param owner owner of the new miner
     * @param promiseDays promise days
     * @param issueRate the rate at which genitos get issued per collateral
     * @param collateralToken address of the collateral token
     */
    function mintDebtMiner(
        address owner,
        uint256 principal,
        uint256 promiseDays,
        uint256 issueRate,
        address collateralToken,
// TODO V2: if we have 'nonTransferable', then we should consider: who will
// benefit from the interest?  Should it be some pool that DAO Embassies receive
// their share of GENI from?
        bool _nonTransferable,
        bool _mintNft
    ) external nonReentrant {
        if (msg.sender != stabilityPoolAddress) revert ErrorUnauthorized();

        // NOTE: this requirement is performed in the Stability Pool
        //require(principal > 0, "T");

        // NOTE: this requirement is performed in the Stability Pool
        //require(promiseDays <= 4444 && promiseDays >= 90, "d");

// TODO V2: compare the current day with the last summarized day.  This way we save gas
// and don't call these contract functions!
//
// TODO V2: Optimization for all contracts!  Do not call external contracts unless we
// have to.  Check those things.  Also, for global variables, use a struct instead!!!
// And pack the structs based on when they are accessed.
        calendarContract.localSummarizeGeniusDay(0, owner, _mintNft);

        uint256 rewardShares = _calculateRewardShares(principal, promiseDays);

        if (rewardShares == 0) revert ErrorRewardSharesInvalid();

        unchecked {
// TODO V2: bruh! calculate it instead!
        uint256 start = calendarContract.getCurrentGeniusDay() + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: uint64(principal),
            promiseDays: uint16(start == 1 ? promiseDays + 1 : promiseDays),
            startDay: uint16(start == 1 ? 0 : start),
            penaltyDelta: uint96(penaltyContract.counter()),
            rewardShares: uint88(rewardShares),
            debtIssueRate: uint96(issueRate),
            auctioned: false,
            exodus: false,
            ended: 0,
            nonTransferable: _nonTransferable
        });
        _minerStore[owner].push(miner);

        // Does the EOA want an NFT?
        if (_mintNft &&
            _probability(owner, promiseDays == 4444 ? PHI_PRECISION : PHI_NPOW_1,
                PHI_PRECISION, principal, 0))
        {
            _genftController.mintNft(owner, 1);
        }

        // TODO V2: anywhere we use 'length', in regards to the account's number
        // of miners, can get pretty crazy expensive...right?  May want to
        // consider refactoring this OR having a recommended number of miners.
        // For example, WITH THE ROYALTY RECEIVER CONTRACT, this will become
        // more and more expensive for the royalty receiver.
        uint256 minerIndex = _minerStore[owner].length - 1;

        // TODO V2: why not just set this information from within the Stability
        // Pool contract anyways?  Since the Stability Pool *is* calling this
        // function... saves on gas, right? :)
        stabilityPoolContract.newMinerCollateralToken(owner, collateralToken, minerIndex);
        calendarContract.incAdvSharesNext(rewardShares);
        geniContract.incAdvLockedSupply(principal);
        penaltyContract.incMinerPopulation(principal);

        emit MintDebtMiner(owner);//, miner);
        } // end unchecked
    }

    /**
     * @dev unlike the other methods of creating a mienr, this one requires a
     *      Hexodus request that has been granted (accepted) by the OA Grantor.
     *
     * @param requestIndex  identifier for the Hexodus request.
     * @param _promiseDays promise days
     */
    function mintHexodusMiner(
        uint256 requestIndex,
        uint256 _promiseDays,
        bool _mintNft
    ) external nonReentrant {
        // STEP 1: calculate the new Genius principal
        IHexodus.HexodusRequestCache memory req = hexodusContract.getRequest(
            msg.sender, requestIndex);

        if (req.status != HEXODUS_STATUS_GRANTED) revert ErrorUnauthorized();
        if (_promiseDays > 4444 || _promiseDays < 90) revert ErrorPromiseDays();
        if (hexodusReserve == 0) revert ErrorHexodusReserveDepleted();

        unchecked {
        // multiply by 10 to convert HEX precision to GENI precision.
        uint256 _geniPrincipal = req.totalHexNuked * PHI * 10 / PHI_PRECISION;

        // NOTE: OA Grantor will be trusted *NOT* to allow minting of 0 GENI
        // miners from Hexodus requests -- to save the end user on gas.
        if (_geniPrincipal >= MAX_GENITO_PRINCIPAL) {
            _geniPrincipal = MAX_GENITO_PRINCIPAL - 1;
        }

        if (_geniPrincipal < hexodusReserve) {
            hexodusReserve -= _geniPrincipal;
        } else {
            _geniPrincipal = hexodusReserve;
            hexodusReserve = 0;
        }

        calendarContract.localSummarizeGeniusDay(0, msg.sender, _mintNft);

        uint256 rewardShares = _calculateRewardShares(
            _geniPrincipal,
            _promiseDays
        );
        // Hexodus miners will be pardoned for 0 rewardshare yielding miners.
        // This allows Hexicans to still receive Genius tokens.

        uint256 start = calendarContract.getCurrentGeniusDay() + 1;

        Miner memory miner = Miner({
            lemClaimDay: 0,
            policy: true,
            principal: uint64(_geniPrincipal),
            promiseDays: uint16(start == 1 ? _promiseDays + 1 : _promiseDays),
            startDay: uint16(start == 1 ? 0 : start),
            penaltyDelta: uint96(penaltyContract.counter()),
            rewardShares: uint88(rewardShares),
            debtIssueRate: 0,
            auctioned: false,
            exodus: false,
            ended: 0,
            nonTransferable: false
        });
        _minerStore[msg.sender].push(miner);

        // Does the EOA want an NFT?
        if (_mintNft &&
            _probability(msg.sender, PHI_PRECISION, PHI_PRECISION, _geniPrincipal, 0))
        {
            _genftController.mintNft(msg.sender, 1);
        }

        calendarContract.incAdvSharesNext(rewardShares);
        geniContract.incAdvLockedSupply(_geniPrincipal);
        penaltyContract.incMinerPopulation(_geniPrincipal);

        hexodusContract.setRequestMinted(msg.sender, requestIndex, _geniPrincipal);
        emit MintHexodusMiner(msg.sender);//, miner);
        } // end unchecked
    }

    /**
     * @return rewardShares (geniusPrincipal + PromiseDaysBonus(_geniPrincipal, _promiseDays) + geniusSizeBonus(_geniPrincipal)) / shareRate
     */
    function _calculateRewardShares(
        uint256 _genitoPrincipal,
        uint256 _promiseDays
    ) public view returns (uint256 rewardShares) {
        unchecked {
        // @notice genitoPrincipal, promiseDayBonus, genitoSizebonus, AND shareRate are all in genitos precision WHILE share precision is 12.
        rewardShares =
            ((_genitoPrincipal +
                _promiseDayBonus(_genitoPrincipal, _promiseDays) +
                _genitoSizeBonus(_genitoPrincipal)) * SHARE_PRECISION) /
            (calendarContract.shareRate());
        } // end unchecked
    }

// TODO V2: not necessary since LGENI phased out.
//    /**
//     *  @notice this is an internal helper function to update the current mint summary
//     */
//    function _updateMintSummary(
//        uint256 _currentDay,
//        uint256 _legacyGenius
//    ) internal returns (uint256) {
//        MintSummaryCache memory summary = MintSummaryCache({
//            periodStart: mintSummary.periodStart,
//            periodEnd: mintSummary.periodEnd,
//            maxBurnableLegacy: mintSummary.maxBurnableLegacy,
//            actualBurned: mintSummary.actualBurned,
//            bonusLostForever: mintSummary.bonusLostForever,
//            bonusMultiplier: mintSummary.bonusMultiplier
//        });
//
//        unchecked {
//        // check max burnable out of bounds condition
//        uint256 legacyGenius = _legacyGenius;
//        if (_legacyGenius + summary.actualBurned > summary.maxBurnableLegacy) {
//            // threshold exceeded, take the difference and set the above values
//            legacyGenius = _legacyGenius + summary.actualBurned - summary.maxBurnableLegacy;
//        }
//
//        // at this point, the current day falls outside of the current periods range, so the mint summary store must be updated.
//        uint256 nextMultiplier = _geniusBonusMultiplier(_currentDay);
//        /**
//         *  @notice bonusLostForever = oaMintableBalance for this period
//         *  @dev bonusLostForever = Bonus Multiplier - Next Multiplier) * (Max Burnable - Actual Burned) / 10^9
//         */
//        uint256 bonusLostForever = ((summary.bonusMultiplier - nextMultiplier) *
//            (summary.maxBurnableLegacy - summary.actualBurned)) /
//            (LGENI_GENI_DIFF_PRECISION * 10);
//
//// TODO V2: not necessary since LGENI phased out.
////        geniContract.incOaMintableBalance(bonusLostForever);
//
//        /**
//         *  @dev construct new summary and set it to the current mint summary
//         *       and update values
//         */
//        mintSummary = MintSummary({
//            periodStart: uint8(summary.periodEnd + 1),
//            periodEnd: uint8(summary.periodEnd + 4),
//            maxBurnableLegacy: uint88(summary.maxBurnableLegacy - summary.actualBurned),
//            bonusMultiplier: uint16(nextMultiplier),
//            actualBurned: uint88(legacyGenius),
//            bonusLostForever: uint72(bonusLostForever)
//        });
//
//        /**
//         *  @notice emit the latest record of our mint summaries
//         */
//        emit MintSummaryRecord(mintSummary, bonusLostForever);
//
//        return legacyGenius * nextMultiplier / LGENI_GENI_DIFF_PRECISION;
//        } // end unchecked
//    }
// ^-- TODO V2: end code

// TODO V2: not needed any more :)
//    /**
//     * @notice internal function that calculates the bonus multiplier for the beginning period of Genius
//     */
//    function _geniusBonusMultiplier(uint256 _currentDay)
//        internal
//        pure
//        returns (uint256 multiplier)
//    {
//        unchecked {
//        uint256 floor = _currentDay / 4;
//        multiplier = 10000 * (295 - _min(floor * 4 * 10, 290)) / 295;
//        } // end unchecked
//    }

// TODO V2: shouldn't pure functions just be inside of an include?  Why not?
// What would be wrong with doing that?  This could save significant contract
// space :)

    /**
     *  @notice MIN(Genitos * φ^φ, Genitos * (Promise Days - 1) / 1456)
     */
    function _promiseDayBonus(uint256 _genitoPrincipal, uint256 _promiseDays)
        internal
        pure
        returns (uint256 cappedPromiseDayBonus)
    {
        unchecked {
        uint256 genitosPhi = (_genitoPrincipal * PHI_POW_PHI) / (PHI_PRECISION);

        uint256 genitosDays = (_genitoPrincipal * (_promiseDays - 1)) / (1456);

        cappedPromiseDayBonus = genitosPhi <= genitosDays
            ? genitosPhi
            : genitosDays;
        } // end unchecked
    }

    /** 
     *  @notice Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18
     */
    function _genitoSizeBonus(uint256 _genitoPrincipal)
        internal
        pure
        returns (uint256 cappedSizeBonus)
    {
        // we are upscaling genito principal to compare accurately with the raw PHI number
        // MIN(Genitos, φ/10 * 10^18)
        // genitoSizeBonus = Genitos * MIN(Genitos, φ/10 * 10^18) / 10^18 / PHI_PRECISION (from previous upscaling)
        unchecked {
        cappedSizeBonus = _genitoPrincipal * _min(_genitoPrincipal * PHI_PRECISION, PHI * 10**17) / 10**18 / PHI_PRECISION;
        } // end unchecked
    }


// TODO V2: do the min/max functions HAVE to be inside the class?  Isn't it
// better that these are part of an include file containing "helper" functions?
//
// Consider this for min, max, and ceiling functions throughout the entire
// project space...

    /**
     * @dev compare two numbers and return smaller one.
     * @param a number a
     * @param b number b
     * @return smaller value
     */
    function _min(uint256 a, uint256 b) internal pure returns (uint256) {
        return a < b ? a : b;
    }

    /**
     * @dev compare two numbers and return greater one.
     * @param a number a
     * @param b number b
     * @return greater value
     */
    function _max(uint256 a, uint256 b) internal pure returns (uint256) {
        return a > b ? a : b;
    }

    /**
     * @notice only callable by genius and auction contracts, set auctioned status of a miner
     */
    function setMinerStoreAuctioned(address owner, uint256 minerIndex, bool auctioned) external {
        if (msg.sender != auctionAddress) revert ErrorUnauthorized();
        _minerStore[owner][minerIndex].auctioned = auctioned;
    }

    /**
     * @notice only callable by genius contract, set transferred status of a miner
     * 
     * When a miner is auctioned and then transferred to a new owner, the prior
     * owner keeps a copy of their miner data.  To prevent them from auctioning
     * the miner again -- or from ending or shutting down a miner that they have
     * auctioned, we prevent this from happening by making the Miner "Non-
     * Transferable".
     */
    function setMinerStoreTransferred(address owner, uint256 minerIndex, bool transferred) external {
        if (msg.sender != auctionAddress) revert ErrorUnauthorized();
        _minerStore[owner][minerIndex].nonTransferable = transferred;
    }

    /**
     * @notice only callable by genius contract, set ended status of a miner
     */
    function setMinerEnded(address owner, uint256 minerIndex, uint256 ended) external {
        if (msg.sender != geniAddress) revert ErrorUnauthorized();
        _minerStore[owner][minerIndex].ended = uint40(ended);
    }

    /**
     * @notice only callable by genius contract, set lemClaimDay value of a miner
     */
    function setMinerStoreLemClaimDay(address owner, uint256 minerIndex, uint256 lemClaimDay) external {
        if (msg.sender != geniAddress) revert ErrorUnauthorized();
        _minerStore[owner][minerIndex].lemClaimDay = uint16(lemClaimDay);
    }

    /**
     * @notice only callable by Auctions contract, push a new miner to array
     */
    function addMiner(address newOwner, MinerCache calldata miner) external {
        if (msg.sender != auctionAddress) revert ErrorUnauthorized();

        _minerStore[newOwner].push(
            Miner({
                    lemClaimDay: uint16(miner.lemClaimDay),
                    principal: uint64(miner.principal),
                    promiseDays: uint16(miner.promiseDays),
                    startDay: uint16(miner.startDay),
                    penaltyDelta: uint96(miner.penaltyDelta),
                    rewardShares: uint88(miner.rewardShares),
                    debtIssueRate: uint96(miner.debtIssueRate),
                    policy: miner.policy,
                    auctioned: miner.auctioned,
                    exodus: miner.exodus,
                    ended: uint40(miner.ended),
                    nonTransferable: miner.nonTransferable
                })
            );
    }

    /**
     * @notice public facing view, return miner specified by param of owner and minerIndex
     */
    function minerStore(address owner, uint256 minerIndex) external view returns(MinerCache memory miner) {
        Miner memory m = _minerStore[owner][minerIndex];
        return MinerCache({
            lemClaimDay: m.lemClaimDay,
            principal: m.principal,
            promiseDays: m.promiseDays,
            startDay: m.startDay,
            penaltyDelta: m.penaltyDelta,
            rewardShares: m.rewardShares,
            debtIssueRate: m.debtIssueRate,
            policy: m.policy,
            auctioned: m.auctioned,
            exodus: m.exodus,
            ended: m.ended,
            nonTransferable: m.nonTransferable
        });
    }

    /**
     * @notice public facing view, length of miner store array
     */
    function minerStoreLength(address owner) external view returns (uint256 length) {
        return _minerStore[owner].length;
    }

    /**
     * @notice public facing view, get all miners of a specified owner
     */
    function getMiners(address owner) external view returns(Miner[] memory miners) {
        return _minerStore[owner];
    }

// TODO V2:
// Allow miners to be transferred to contracts that are managed and approved by
// the Grantor.  Is this a good idea...?  What are the security issues?
//
// RULE: people can transfer--at any time--Miners to the following...
//      1. Any prior or current GENFT.
//       a. If the GENFT contract has a "transfer tax", then that amount or
//          percentage must be accounted for during the transfer.  The GENFT
//          itself will hold the balance.  Who can grab that balance?  Is it
//          simply burnt or POB'd?  At this point, should we allow the POB
//          contract to accept giving the "extra revenue accounting" to these
//          contracts?  Probably not, because then Genius's security WILL ALWAYS
//          DEPEND on the security of new contracts... that's not a good idea...
//       b. The GENFT contract pay specify a GENFT tax -- where the end user
//          must provide X number of their own GENFTs to be burnt from the
//          contract's own edition.
//      2. The Beneficiary -- if the bene is a contract with a hook function,
//          then call that function.
//      3. The Grantor -- if the grantor is a contract with a hook function,
//          then call that function.
//
// We are trusting that miners are going to be managed properly...
//
// IDEA: allow users to transfer their miners to be managed by GENFTS *IF*...
//      1. They pay a "tax" of PHI/100 percent of the principal in GENI.
//      2. They burn a GENFT.
//      3. The "Bene" can pre-fund this contract (and withdraw at any time)
//         to provide a service to allow people to withdraw funds early.
//
// IDEA: a contract can "send GENI" to allow miners to end early.  And in return
// they get more GENI?  Eh, it may not be as great of an idea as just making a
// miner, lawlz.


    /**
     * @dev    public facing, sets all miners owned by the sender as exodus
     *         status and does the necessary accounting
     * @param  callbackContract the contract with the 'exodus' function implemented that will be
     *         invoked as a result of proofOfExodus' success.
     * @param  mintNft  If true, the end user has a chance of minting an NFT.
     */
    function proofOfExodus(address callbackContract, bool mintNft)
        external nonReentrant
    {
        uint256 balance = geniContract.balanceOf(msg.sender);
        if (balance > 0) {
            geniContract.burn(msg.sender, balance);
            calendarContract.increaseBurnedSupply(balance);
        }

        // NOTE: Load state mapping array variable _minerStore into local memory
        // array miners before exoduses are processed. Good for gas optimization
        Miner[] memory miners = _minerStore[msg.sender];
        uint256 length = miners.length;
        uint256 day = calendarContract.getCurrentGeniusDay();
        Miner[] memory exodusMiners = new Miner[](length);
        uint256 counter = 0;

        unchecked {
        for (uint256 i = 0; i < length; i++) {
            Miner memory miner = miners[i];
            // cannot exodus a miner that has already been exodused,
            // is currently being (or was) auctioned, or has ended.
            if (miner.exodus || miner.auctioned || miner.ended > 0) {
                continue;
            }

            // TODO V2: why 100% chance for exodus tho?  If someone is doing an
            // exodus, then the idea is that they're moving onto another eco-
            // system.  It is likely that this ecosystem is a Genius upgrade,
            // too.  So, shouldn't the incentive be carried out on the next
            // contract?
            //
            // Idea: do not give a 100% chance of minting a GENFT.  Instead,
            // remove this code entirely so that the gas fees are less.  There
            // is a lot of room for gas optimization within Genius!
            //
            // WHY NOT MINT A GENFT?  Because ANYONE can create an Exodus
            // Receiver contract!  And then anyone can get GENFTs for free.
            // BUT, at the same time... the GENFT is gone...
            //
            // How about mint an ERC-721 that "marks" the account as being
            // Exodus'd?  What's interesting is that ERC-721s could be "fines"
            // that the account can only remove by paying the contract that is
            // able to burn the fine NFT...

            // Another idea...
            // CREATE AN EXODUS RECEIVER CONTRACT!!!  This can be a way to allow
            // us to upgrade tokens and miners within the same contract, eh? :D
            // no? :D  ok nevermind...

            // 100% chance of minting an NFT if miner is not late. This
            // 100% chance is modified by the weight.
            // NOTE: "<= ... + 7" is now "< ... + 8" for better gas cost.
            // TODO V2: BTW!  if the miner isn't late, then the actual logic is
            // day < miner.startDay + miner.promiseDays + 7
            if (day < miner.startDay + miner.promiseDays + 8) {
                // TODO V2: WAIT, if there is a 100% chance, then why do we call
                // the _probability function?  The only reason I can think of is
                // so that the function gives a higher chance of giving a mythic
                // or something like that.  End users can game this system, so
                // therefore, we should also discuss removing the GENFT ability.
                //
                // Alternative idea: maybe give a special "exodus" token? xD
                if (mintNft && _probability(msg.sender, PHI_PRECISION, PHI_PRECISION,
                    miner.principal, i))
                {
                    _genftController.mintNft(msg.sender, 200000 + i);
                }
            }
            else if (mintNft && _probability(msg.sender, PHI / 10, PHI_PRECISION,
                miner.principal, i))
            {
                _genftController.mintNft(msg.sender, 200000 + i);
            }

            miner.exodus = true;
            _minerStore[msg.sender][i].exodus = true;
            exodusMiners[counter] = miner;
            counter++;
        }
        } // end unchecked

        // TODO V2:
        // There will be some "blank" miners due to exodus, auctioning, ending,
        // etc.  Here are items that need to be discussed:
        //      1: Should we just exodus these anyways...?  Probably not...
        //         they are likely to not serve new utility in an ended state.
        //      2: The Exodus receiver needs to be aware that some miner structs
        //         COULD BE BLANK and should be disregarded.
        //      3: Or, do we remove the blank entries?  They should be removed
        //         if their removal will ultimately save the end user on gas.

        // TODO V2:
        // the spaces need to be removed, because this "callback" contract is
        // unable to be executed.
        (bool success,) = callbackContract.call(
            abi.encodeWithSignature(
                // TODO V2: Spaces removed after the commas
                "exodus(address,uint256,Miners.Miner[])",
                msg.sender, balance, exodusMiners
            )
        );
        if (!success) {
            revert ImproperExodusContract();
        }
        // TODO V2: instead of using '.length', just create a counter?
        emit ProofOfExodus(callbackContract, msg.sender, balance, exodusMiners.length);
    }

// TODO V2: removed 'settleCollateral' parameter, and this will only be added
// back if it is determined necessary for potential future features.  At the
// worst case scenario, a settleCollateral address can be packed into the params
// parameter for the callback contract.
//   * @param  settleCollateral  the token in the stability pool to settle debt.

    /**
     * @dev    External facing, burns supply specified by sender.
     * @param  tokenAmount  the amount of tokens from the user's wallet that
     *         will be used benevolently.
     * @param  callbackContract callback contract, pass address(0) if there is
     *         no callback.
     * @param  params  extra parameters that the caller wants to send to the
     *         callback contract--the receiver.
     * @param  mintNft  If true, the end user has a chance of minting an NFT.
     */
    function proofOfBenevolence(
        uint256 tokenAmount,
// TODO V2: removed
//        address settleCollateral,
        address callbackContract,
        uint256 params,
        bool mintNft
    ) external nonReentrant {
// TODO V2: removed settleCollateral
        _proofOfBenevolence(tokenAmount, mintNft);//settleCollateral, mintNft);
        if (callbackContract == address(0)) {
            return;
        }

        // TODO V2:
        // the spaces need to be removed, because this "callback" contract is
        // unable to be executed.
        (bool success,) = callbackContract.call(
// TODO V2: all of these bytes and characters make this pretty expensive... how
// about we just make and call the interface? -.-
            abi.encodeWithSignature(
                // TODO V2: Spaces removed after the commas
                "benevolence(address,uint256,uint256,uint256)",
                msg.sender, tokenAmount,
                penaltyContract.minerWeight(tokenAmount), params
                // TODO V2: here's a copy of the old parameters
                //"benevolence(address, address, uint256, uint256)",
                //msg.sender, settleCollateral, tokenAmount, penaltyContract.minerWeight(tokenAmount)
                // TODO V2: do we still want to specify the 'settleCollateral'?
                // Can the POB also be a way to send collateral to the receiver?
            )
        );
        if (!success) {
            revert ImproperBenevolenceContract();
        }
    }

// TODO V2: update this implementation (and the above implementation) to use an
// internal function that handles calling the Benevolence Callback contract.

    /**
     * @dev  proof of benevolence with permit.
     * @param  tokenAmount  the amount of tokens from the user's wallet that
     *         will be used benevolently.
     * @param  callbackContract  callback contract, pass address(0) if there is
     *         no callback.
     * @param  params  extra parameters that the caller wants to send to the
     *         callback contract--the receiver.
     * @param  mintNft  If true, the end user has a chance of minting an NFT.
     */
    function proofOfBenevolenceWithPermit(
        uint256 tokenAmount,
// TODO V2: removed settleCollateral
        //address settleCollateral,
        address callbackContract,
        uint256 params,
        bool mintNft,
        uint8 v,
        bytes32 r,
        bytes32 s
    ) external nonReentrant {
        IERC20Permit(geniAddress).permit(msg.sender, address(this), tokenAmount, deadline, v, r, s);
// TODO V2: removed settleCollateral
        _proofOfBenevolence(tokenAmount, mintNft);//settleCollateral, mintNft);
        if (callbackContract == address(0)) {
            return;
        }

        // TODO V2: the implementation will be changed to the above contract.
        // See the TODO note above this function's declaration.
        (bool success,) = callbackContract.call(
            abi.encodeWithSignature(
// TODO V2: removed settleCollateral (address) and inserted params
                "benevolence(address,uint256,uint256,uint256)",
// TODO V2: removed settleCollateral
                msg.sender, tokenAmount,
                penaltyContract.minerWeight(tokenAmount), params
            )
        );
        if (!success) {
            revert ImproperBenevolenceContract();
        }
    }

    /**
     * @dev  Internal function for the proof of benevolence, burns supply
     * specified by sender.
     * @param  tokenAmount  the amount of tokens from the user's wallet that
     * will be used benevolently.
     * @param  mintNft  If true, the end user has a chance of minting an NFT.
     */
    function _proofOfBenevolence(
        uint256 tokenAmount,
// TODO V2: removed settleCollateral
        //address settleCollateral,
        bool mintNft
    ) internal {
        if (mintNft && _probability(msg.sender, PHI / 100, PHI_PRECISION, tokenAmount,
            123000))
        {
            _genftController.mintNft(msg.sender, 123444);
        }

        unchecked {
        // distribute the tokens benevolently
        uint256 toAdv = tokenAmount * PHI_PRECISION / PHI;
        uint256 burnedIndefinitely = tokenAmount * PHI_NPOW_3 / PHI_PRECISION;
        uint256 toOa = tokenAmount - toAdv - burnedIndefinitely;

        // NOTE: if the settle collateral is the GENI token itself, then POB
        // will not settle Stability Pool debt.  Instead, it will redistribute
        // and burn the EOA's tokens according to the same tokenomics of
        // redistributing mining penalties.
        //
        // OR: if the settle collateral is not a collateral in the stability
        // pool that can be settled, then also do not attempt to settle.
// TODO V2: removed settleCollateral ability for now
//        if (settleCollateral == geniAddress ||
//            !stabilityPoolContract.existingCollaterals(settleCollateral))
//        {
            // STEP 1: Increase Daily Penalties so that Advanced Miners will
            // receive the burned tokens.
            calendarContract.incDailyPenalties(toAdv);
//        }
//        else {
//            // STEP 0: settle as much debt with toAdv as possible.  Record the
//            // amount that didn't get settled, because we will distribute that
//            // amount back to the advanced miners.
//
//            // TODO V2: I believe this will only work for the native token;
//            // however, the native token will be burned instead of remaining in
//            // the collateral pool.  This is an inefficiency, and therefore it
//            // is a missed opportunity for better tokenomics.  The native token
//            // needs to remain in the collateral pool.  Check out the notes in
//            // the comments of the pobSettleGeniusDebt function.
//            //
//            // For other ERC20s, another contract must receive the ERC20 and
//            // then forward the ERC20 to the Stability Pool contract so that the
//            // collateral released pumps the Public Settlement Rate.
//            uint256 unsettled = toAdv - stabilityPoolContract.pobSettleGeniusDebt(
//                settleCollateral, toAdv);
//
//            // NOTE: the Settle Genius Debt functionality will not burn the
//            // Genius that is used for settlement because the Settle function
//            // does not burn Genius when it is called by Genius or Miners--this
//            // contract.
//
//            // STEP 1: For the amount that did not get settled, distribute that
//            // to advanced miners.
//            calendarContract.incDailyPenalties(unsettled);
//        }

        // STEP 2: Burn toAdv and burnedIndefinitely amount.
        geniContract.burn(msg.sender, toAdv + burnedIndefinitely);
        calendarContract.increaseBurnedSupply(toAdv + burnedIndefinitely);

        // FINALLY: Send the OA Beneficiary their portion.
        IERC20(geniAddress).transferFrom(msg.sender,
            geniContract.oaBeneficiary(), toOa);
// TODO V2: removed settleCollateral
        //emit ProofOfBenevolence(msg.sender, settleCollateral, tokenAmount);
        emit ProofOfBenevolence(msg.sender, tokenAmount);
        } // end unchecked
    }

    /** This function checks all miner config requirements, enforces calendar rules, and basic miner blackout days */
    function checkMinerForEnd(
        MinerCache memory miner,
        address owner,
        uint256 minerIndex,
        uint256 currentDay,
        uint256 servedDays
    ) external {
        if (msg.sender != geniAddress) {
            revert ErrorUnauthorized();
        }
        if (servedDays == 0) {
            // it's also possible that this was an invalid miner index with
            // startDay = 0 and promiseDays = 0.
            revert ErrorNotServed();
        }
        if (miner.auctioned) {
            revert ErrorAlreadyAuctioned();
        }
        if (miner.exodus) {
            revert ErrorAlreadyExodused();
        }
        if (miner.ended > 0) {
            revert ErrorAlreadyEnded();
        }
        unchecked {
        uint256 forcedEndDay = miner.policy ?
            miner.startDay + miner.promiseDays + 274 :
            miner.startDay + miner.promiseDays + 439;
        if (currentDay > forcedEndDay) {
            revert ErrorShutdownRequired();
        }

        // NOTE: if miner.debtIssueRate > 0, then miner.policy will always be TRUE.
        if (miner.debtIssueRate > 0) {
            /** This is a debt miner */
            if (servedDays != miner.promiseDays) {
                revert ErrorServedDaysNotMatched();
            }

        } else {
            if (!miner.policy) {
                /** This is a basic miner */
                // TODO V2: we only need to check this if the basic miner is ending early, right??
                uint256 penaltyMultiplier = penaltyContract.multiplier(miner.penaltyDelta, false);
                uint256 phi_0_1 = PHI_PRECISION / 10;

                // Strict calculation
                // uint256 min = _min(
                //     PHI_NPOW_2 / PHI_PRECISION,
                //     phi_0_1 * PHI_NPOW_35 * penaltyMultiplier / (PHI_PRECISION * PHI_PRECISION * PENALTY_COUNTER_PRECISION)
                // );
                // uint256 blackoutPeriod = _max(phi_0_1 / PHI_PRECISION, min);
                uint256 min = _min(
                    PHI_NPOW_2 * PHI_PRECISION * PENALTY_COUNTER_PRECISION,
                    phi_0_1 * PHI_NPOW_35 * penaltyMultiplier
                ) / (PHI_PRECISION * PENALTY_COUNTER_PRECISION);
                uint256 blackoutPeriod = _max(phi_0_1, min);
                uint256 blackoutDays = miner.promiseDays * blackoutPeriod / PHI_PRECISION;
                blackoutDays = blackoutDays > 0 ? blackoutDays - 1 : 0;

                if (
                    servedDays != miner.promiseDays && 
                    (blackoutDays > servedDays || servedDays + blackoutDays >= miner.promiseDays)
                ) {
                    revert ErrorBlackoutDays();
                }

                if (
                    currentDay > miner.startDay + miner.promiseDays + 6 + 443
                ) {
                    revert ErrorDaysLate();
                }

            } else {
                /** This is an advanced miner */
                if (servedDays < miner.promiseDays && servedDays < 180) {
                    revert ErrorServedDaysNotMatched();
                }
                if (currentDay > (miner.startDay + miner.promiseDays + 6 + 268)) {
                    revert ErrorDaysLate();
                }
            }
        }

        _minerStore[owner][minerIndex].ended = uint40(block.timestamp);
        // TODO V2: updating this parameter's value does not update the miner struct that was
        // passed as a parameter to this contract, right?  Apparently this value is not recognized
        // by the calling contract, and that is likely because this information does not persist.
        miner.ended = block.timestamp;
        penaltyContract.decMinerPopulation(miner.principal);
        } // end unchecked
    }

// TODO V2: can these functions go to an include file? =X  will that help reduce
// contract size?  Maybe the blockchain variables can be passed as parameters so
// that the function can become pure...

    /**
     * @dev    Calculates a secure-ish random 256-bit number.
     * @param account address used to generate a random number
     * @param salt  when multiple random numbers are necessary, this is used
     *                to add some randomness.  This is important because within
     *                a single transaction, the random number will be exactly
     *                the same without this _salt.
     */
    function _random(address account, uint256 salt) internal view returns (uint256) {
        unchecked {
        return uint256(
            keccak256(
                abi.encodePacked(
                    salt + block.timestamp,
                    blockhash(block.number),
                    account
                )
            )
        );
        } // end unchecked
    }

    /**
     * @dev     You tell the function the "probability" that something will
     *          happen, and this function tells you if it happened :)
     * @param   account address used for the calculation
     * @param   chances How many chances of successes will there be out of the entire...
     * @param   totals ...range of precision totals?
     * @param   weight will the weight be based on?  Use "0" for no weight.
     * @param   nonce "nonce" so that if this function is called multiple times
     *          within a transaction, the random number will be different each
     *          time this function is invoked.
     * @return  Whether the probability test was succcessful :)
     */
    function _probability(address account, uint256 chances, uint256 totals, uint256 weight, uint256 nonce)
        internal view returns (bool)
    {
        unchecked {
        // STEP 1: increase the weight of the chances if necessary.
        if (weight > 0) {
            chances = chances * penaltyContract.minerWeight(weight)
                / PENALTY_COUNTER_PRECISION;
        }

        if (chances >= totals) {
            return true;
        }

        // NOTE: beyond this point, chances < totals, and therefore, it is not
        // possible for chances to be equal to or greater than totals, resulting
        // in an overflow.

        // STEP 2: Find a random number between 0 and the totals.
        uint256 random = _random(account, nonce) % totals;

        // STEP 3: Is the random number within the probability range of chance?
        // The minimum that (totals - chances) will be is 1, so therefore, if
        // the random number is 0, then the return value will be false.  In the
        // situation where this is a "1 in X" chance, "random" must be 0 in
        // order for the logical expression (below) to be true.
        return random >= totals - chances;
        } // end unchecked
    }

}
