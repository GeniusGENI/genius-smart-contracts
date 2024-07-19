// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;
import "../Core.sol";
import "../vendors/solady/ERC721.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";

/*******************************************************************************
 *
 * NFT Controller
 *
 * TODO Description: TBD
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

error EEditionAlreadyExists();
error ENoEditionsAvailable();
error EBlockhashUnknown();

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

uint40 constant NFT_001_EDITION_LAUNCH = 1691900147;

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

// TODO: research
// Why does this need to be a "receiver"?  As far as I am concerned, this NFT
// controller uses no ERC1155 functionality.
//
// TODO: research
// Does this need to be a 'receiver' for anything with ERC721...? o.O  My guess
// is that any "receiver" is merely a contract that receives ERC721s, right?
// And what about implementing the "interface implemented" function?
contract NftController is GeniusCore, ERC721 { //, IERC1155Receiver {
    constructor() {
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);
        _v2auctions = IAuctionsAccess(GENIUS_CONTRACT_AUCTIONS);
        _v2collateralAuctions = ICollateralAuctionsAccess(GENIUS_CONTRACT_COLLATERAL_AUCTIONS);
        _v2trust = ITrustManagerAccess(GENIUS_CONTRACT_TRUST);
        _v2vault = IVaultPublic(GENIUS_CONTRACT_VAULT);

        // Migrate prior Genius NFT editions to this new contract
        editions.push(V1_GENIUS_CONTRACT_NFT_001_EDITION);
        editionStorage[V1_GENIUS_CONTRACT_NFT_001_EDITION] = EditionStorage({
            startTime: NFT_001_EDITION_LAUNCH,
            reserved: 0
        });
    }

    /***************************************************************************
     *
     *
     * ERC-721 Abstract
     *
     *
     **************************************************************************/

    function name() public pure override returns (string memory) {
        return "Genius AI Controller Key";
    }

    function symbol() public pure override returns (string memory) {
// TODO: make it specific that there are keys that can unlock Trust
// Registrations and there are keys that can unlock a GENFT ability :D
        return "GKEY";
    }

    function tokenURI(uint256 id) public pure override returns (string memory) {
// TODO:
    }

    /**
     * @notice Locks to prevent a Genius Trustee from being registered
     * @param _receiver (if not null) will automatically receive the NFT key :)
     */
    function abilityLockRegistration(address _receiver) external {
        // STEP 1: Lock trustee registration!  Call will revert if trustee
        // registration is NOT already open.
//        _v2miners.lockRegistration(msg.sender);
        _v2trust.assignmentLock(LibGenius.MinerOwnerKey({
            owner: msg.sender,
            key: MINER_TRUSTEE_LOCKED,
            reserved: MINER_TRUSTEE_OPEN
        }));

//        // STEP 2: verify that the account is not already locked
//// TODO: cannot we just attempt to mint?  Won't the mint fail if the token ID already exists?
//        if (account.status != MINER_ACCOUNT_LOCKED) {
//            revert EUnauthorized();
//        }

        // STEP 2: mint the Genius AI Key NFT so the user can later unlock!
        //
        // If the `_receiver` is blank, then the account owner receives the key.
        // The account owner is going to want to transfer this to some other
        // account right away!  In the case that their account becomes
        // compromised, they definitely do not want the hacker to have access to
        // this key!
        _mint(
            _receiver == address(0) ? msg.sender : _receiver,
            uint256(uint160(msg.sender))
        );

        // FINALLY: let the world know!
        emit AbilityLockRegistration(msg.sender, _receiver);
    }

    /**
     * @notice Unlocks the ability for Genius Trustees to be registered
     * @param _keyId is the ID of the key (NFT) that unlocks the account
     */
    function abilityUnlockRegistration(uint256 _keyId) external {
        // STEP 1: ensure that this user is the owner of the account key
        if (_ownerOf(_keyId) != msg.sender) {
            revert EUnauthorized();
        }

        // STEP 2: Unlock trustee registration! :)  Call will revert if trustee
        // registration is NOT already locked.
// TODO: gas optimization
// Is it better on gas to simply save _keyId as address owner?  We won't have to
// do this twice: uint256 -> uint160 -> address
//        _v2miners.unlockRegistration(address(uint160(_keyId)));
        _v2trust.assignmentLock(LibGenius.MinerOwnerKey({
            owner: address(uint160(_keyId)),
            key: MINER_TRUSTEE_OPEN,
            reserved: MINER_TRUSTEE_LOCKED
        }));

        // STEP 3: burn the key so it cannot be used again :D
        _burn(_keyId);

        // FINALLY: let the world know!
        emit AbilityUnlockRegistration(address(uint160(_keyId)), msg.sender);
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v2
    ICalendarAccess internal immutable _v2calendar;
    ITrustManagerAccess internal immutable _v2trust;
    IVaultPublic internal immutable _v2vault;
// TODO -- review if correct interface
    IAuctionsAccess internal immutable _v2auctions;
    ICollateralAuctionsAccess internal immutable _v2collateralAuctions;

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

    event NewEdition(address _edition);
    event EditionExpelled(address _edition);

// TODO: gas optimization
// TODO: we may want to remove the 'index' later...because, cannot the ready block
// itself be an index?  Also, in regards to whether to use the Auctions.sol style
// of array storage, why not used the fixed array size?  For example, if we are
// going to check whether the element's index 'exists' (is not 0), then we may
// as well use the Miners.sol style of storage.
//
// TODO: gas optimization
// It'd sure be nice (if we will log the `index`) to lower its size and have a
// cap on how many Claims can be outstanding... ;x
// (what to do with new claims?  just empty them into the void... user will un-
// fortunately be wasting gas... UI should let them know... UI should probably
// remove setting mintNft=True when the Claim capacity has been met...)
    event GenftNewClaim(address indexed account, uint256 index, uint40 readyBlock);
    event GenftClaimed(address indexed account, uint256 genftId);
    // NOTE: no event is emitted if the end user's claim does not yield a GENFT
    event GenftClaimedBatch(address indexed account, uint256[] genftId);

    /***************************************************************************
     *
     *
     * GENFT Ability Events
     *
     * TODO: is it possible to put events into the Genius Library?  This will
     * allow us to publicize all events.  Then again, maybe that's not a good
     * idea for people to use our events...?  Could it mess with our UIs
     *
     **************************************************************************/
// TODO: consider putting this into an NFT Controller interface?  That could be
// passed around as public code...

    event AbilityLockRegistration(address indexed account, address receiver);
    event AbilityUnlockRegistration(address indexed account, address caller);

    event AbilityExtendMiner(
        address indexed powner,
        uint24 minerKey,
        uint16 originalPromise,
        uint16 newPromise
    );

    event AbilityMinerCancel(
        address indexed powner,
        uint24 minerKey,
        uint64 genius,
        uint16 promiseDays,
        uint8 shareFlags,
        uint88 shares
    );

    event AbilityMinerUpgraded(address indexed powner, uint24 minerKey,
        uint64 genius, uint88 shares);

// TODO: we have no event for SetComment; should there be one?
    event AbilitySetTrust(
        address indexed powner,
// TODO: gas optimization
// When indexed, this will take up all 256 bits, right?
// That is the reasining for `minerKey` and `ruAccess` being placed at the end
        // 64 bits unused???
// TODO: consider making all addresses here 'indexed' so that they can be easily
// discovered by the other account!
        address trustee,
        address beneficiary,
        uint24 minerKey,
        uint8 ruAccess
    );

    event AbilityMinerGuaranteed(address indexed powner, uint24 minerKey);
    event AbilityClaimEarlyAuctionLiquidity(
        address indexed owner,
        uint256 auctionIndex
    );
    event AbilityClaimEarlyCollateralAuctionLiquidity(
        address indexed owner,
        uint256 auctionIndex
    );

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/

/**
 * @dev TODO -- HEY ROBERT!  Ask Johnathan!  Where should we store the Packs address?
 *
 * This is going to be pretty important for the future... isn't it?  Won't we need
 * to know?  Will it be stored in the Edition.packsAddress ?
 *
 * We may never need to know the "Packs" address, since the Editions contract is the
 * main source of access.  All UIs will need to know the additional contracts that
 * they need to interract with for the end user.
 *
 * ALSO TODO: move edition abstract and other files from genft-editions to
 * ./v2/contracts/nft -- ok? :D  Maybe StandardMint.sol and such should be there...
 * we have "GeniusAccess", but it should be replaced with LibGenius.sol.
 */

     struct EditionStorage {
// Hmm, actually, we do not need to store the address
//        address addr;
// WAIT!!!
// Maybe we should have the "packs" address?  and we can consider every NFT
// thingy to have it's own "packs" contract that has an abstract for "pack" functionality?
        uint40 startTime;
        uint216 reserved;
// TODO: what about saving the packs address? =X
// Should there be a way to get additional contract addresses from Editions :(
// ADDRESS: what about the PACKS address?  Sheitttt....
     }

// TODO: perhaps this should be in an Genius Edition NFT Abstract? o.O
    struct ClaimStorage {
        // When ready block number is further in history than the number of
        // block hashes saved by the EVM (256 blocks), the claim will expire :(
        // And therefore, we will push the `readyBlock` up to the current block
        // plus the GENFT_READY_BLOCKS amount.
        uint40 readyBlock;

        // Total number of chances out of PHI_PRECISION
        // NOTE: 2^96/10^27 = 79.22.  So technically, the "chances" can be
        // almost 80x higher than expected.  Which the intention will be to mint
        // a GENFT that is ultimately a much higher rarity class.
        //
        // NOTE: `chances` of 0 means that this is an invalid claim storage, as
        // in: the end user already claimed their chance to win an NFT! :)
        //
        // TODO: Research that specifying 2x higher than PHI_PRECISION will end-
        // up giving the user double the chances to receive any of the other
        // non-common rarities.
        //
        // TODO: Also, this will need to be documented for future GENFT authors
        // to understand this part...
        uint96 chances;
        uint32 weight;
        uint40 salt;
// TODO: gas optimization
// Remove this because the fact that it gets updated just makes things more
// expensive :(
//        uint40 claimedOn;

// Remaining slot space...
// TODO: remove this if it remains
//        uint48 unused;

// TODO: implement
// We need a way for "Claim Storage" to also specify the NFT token ID that is
// minted :)  This will allow GENFTs to be "burned" into new prizes...
//
// Alternatively, we could have a claim storage that specifies a contract,
// function, and parameters to call???  This could make a very dynamic GENFT
// setup...
    }

    // When we only have the Miner's Genius amount and we want the Share Weight,
    // the latest day's Share Rate (needed to calculate the amount of Shares) is
    // cached in storage.
    struct DayShare {
        uint24 day;
        uint64 shareRate;
// TODO: remove if not used any more ;(
        uint168 unused;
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

    // Genius v2

    // List of all editions.  These will stop being in order when an edition is
    // expelled for security reasons or because of a serious launch issue -- if
    // either of those events ever happen.
    address[] public editions;

    // Genius NFT Minting regulations:  End users can only mint one Genius NFT
    // per block, and when they "win" a GENFT from transacting, they will have
    // to later claim the GENFT once it is ready -- within 2 blocks.
    mapping(address => ClaimStorage[]) public claimStorage;
    mapping(address => uint256) public lastClaimBlock;

    // All edition information storage (mapping)
    mapping(address => EditionStorage) public editionStorage;

    // Storage for only the current edition information
    address internal _latestEdition;
// TODO: we may want to grab all of the edition information at once, instead of
// situations where we will have to first read _latestEdition and then read the
// mapping to get the reserved data and start time :|  Do we ever even care about
// the start time???
//    EditionStorage

    DayShare internal _dayShare;

    // mapping variable to check if the _recipient received a NFT in current
    // block with the same "salt" for the hash.  The value stored in this
    // mapping is the salt used.
// TODO: discuss the storage strategy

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
     * Cache Data Structs
     *
     *
     **************************************************************************/

    /**
     * @dev This struct is for compatibility with v1 RRC and Editions contracts
     */
    struct StandardEdition {
        address editionAddress;
        uint56 id;
        uint40 startTime;
    }

    /***************************************************************************
     *
     *
     * FUNCTION MODIFIERS
     *
     *
     **************************************************************************/

// TODO: gas optimization
// Do we even need this modifier anymore?  Now that we have a new structure for
// how random numbers are generated, do we really need to limit the user 1 per
// block?  Removing this limitation will save gas with a lot of GENFT stuff...
    modifier oneClaimProcessPerBlock() {
        // Revert if the end user already claimed a single NFT or claimed all
        // NFTs during this block.
        if (block.number <= lastClaimBlock[msg.sender]) {
            revert EOnlyClaimOncePerBlock();
        }

        _;
    }

// TODO: also, instead of using this, can also gate *only* the contracts that
// call these functions -- if contract byte size permits.
    modifier onlyGeniusContracts {
// TODO:
// Other Genius contracts that will likely have access:
//
//      1. Royalty Receiver
//      2. Auctions
//      3. Calendar
//      4. Miners

// TODO: gas optimization
// Put these in order with the highest traffic contracts that will call this
// function.  --or the contract that should have the LEAST gas fee for minting
// new GENFTs ;)

        if (msg.sender == GENIUS_CONTRACT_AUCTIONS ||
            msg.sender == GENIUS_CONTRACT_COLLATERAL_AUCTIONS ||
            msg.sender == GENIUS_CONTRACT_CALENDAR ||
            msg.sender == GENIUS_CONTRACT_MINERS ||
            msg.sender == GENIUS_CONTRACT_VAULT ||
            msg.sender == GENIUS_CONTRACT_TOKEN ||
            msg.sender == GENIUS_CONTRACT_REWARDS
        ) {
            _;
        }
        else {
            revert EUnauthorized();
        }
    }

    /***************************************************************************
     *
     *
     * GRANTOR(S) PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev add a new edition
     * @dev called by only owner, edition id starts from 1
     * @param _newEdition address of a new edition
    */
    function newEdition(address _newEdition, uint256 reserved)
        external onlyGrantor
    {
        if (_newEdition == address(0)) {
            revert ENullAddress();
        }

        // STEP 1: ensure that the edition does not already exist
        if (editionStorage[_newEdition].startTime > 0) {
            revert EEditionAlreadyExists();
        }

//// TODO: before changing the _latestEdition, we must expire the prior edition...
//        address latestEdition = _latestEdition;
//// TODO: what interface do we use? o.O
//        IGenft(latestEdition).setExpired(block.timestamp);
//// TODO: ^-- maybe we don't need to do this anymore? o.O

        // STEP 2: add the new edition to the list of editions
        editions.push(_newEdition);

        // STEP 3: save to storage
        editionStorage[_newEdition] = EditionStorage({
            startTime: uint40(block.timestamp),
            reserved: uint216(reserved)
        });

        // FINALLY: Set the current edition in storage
        _latestEdition = _newEdition;
        emit NewEdition(_newEdition);
    }

     /**
      * @dev Removes an edition from history -- likely due to a security flaw.
      * @dev called by only grantor
      * @param _edition to expel
      */
// TODO: test this
// TODO: when expelling, the edition that will be the "prior" editioni should
// be specified.  Maybe the DAO wants the prior edition to remain as the latest
// or maybe they want it to be a more historic edition?  Not sure.  Or maybe it
// reverts back to the default address(0) edition?  Or GENIUS_CONTRACT_DEFAULT_
// EDITION ?
    function expelEdition(address _edition) external onlyGrantor {
//        if (msg.sender != _v2genius.grantor()) {
//            revert EUnauthorized();
//        }

        // STEP 1: verify that the supplied parameter is a valid edition and
        // that there are even any editions to expel.
        if (_edition == address(0)) {
            revert ENullAddress();
        }

        uint256 numEditions = editions.length;
        // We check if the length is 0 because the Grantor could decide to expel
        // ALL editions for security reasons.
        if (numEditions == 0) {
            return;
        }

        if (editionStorage[_edition].startTime == 0) {
            revert EEditionNotFound();
        }

        // STEP 2: remove the edition from the historical list
        uint256 i;
        do {
            if (editions[i] == _edition) {
                // if we are expelling the latest edition, then our work here is
                // simplified: pop off the most recent historical edition,
                // delete the mapping (at the end of the function), and reset
                // the _latestEdition storage to the null address.
                unchecked {
                    if (i == numEditions - 1) {
                        editions.pop();
                        // We set the latest edition to NULL to accomplish the
                        // following: so that the mint/claim GENFT functionality
                        // will not mint any prior edition GENFTs.  All prior
                        // editions are not allowed to mint new GENFTs once they
                        // have been replaced by a newer edition.  Furthermore,
                        // user's can still mint a "claim"; they just have to
                        // wait until the edition is launched to get freebies :)
                        _latestEdition = address(0);
                        break;
                    }

                    editions[i] = editions[numEditions - 1];
                    editions.pop();
                } // end unchecked
            }
            unchecked { ++i; }
        } while(i < numEditions);

// TODO: make sure all code (within this contract) supports there being NO CURRENT
// EDITION.  If this is the case, then the Genft Controller must NOT mint any GENFTs
// like this, but instead, silently abort and NOT cost the user any gas :)

        // FINALLY: delete the edition's storage
        delete editionStorage[_edition];
        emit EditionExpelled(_edition);
    }

    /**
     * @dev set reserved amount for an edition (id in v1)
     * @dev called by only owner
     * @param _edition address for the edition contract
     * @param _reserved reserved data (max 216 bits)
    */
// TODO: what is 'reserved'?  The Miner's data?
    function setReserved(address _edition, uint256 _reserved)
        external onlyGrantor
    {
// TODO: have the 'new edition' function set reserved data -- for da future :D
// This way, when the Grantor sets a new edition's data, they also are able to
// set the Reserved data at the time that the 'new edition' is create.

        if (editionStorage[_edition].startTime == 0) {
            revert EEditionNotFound();
        }

        editionStorage[_edition].reserved = uint216(_reserved);
    }

    /***************************************************************************
     *
     *
     * ECOSYSTEM CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev Privileged function for Genius contracts that need to burn a GENFT.
     * @param account of the GENFT owner
     * @param id of the LATEST EDITION'S GENFT to burn
     *
     * Burning GENFTs to activate a GENFT's ability is super expensive because
     * there will always be the overhead of calling this Controller contract to
     * read the latest GENFT Edition address from storage.
     */
// TODO: discuss: is there a way to lessen CCCs by having the GENFT Editions contract
// call the Controller directly and activate functionalitie? ;x  Maybe not but, worth
// a chat!
//
// Eureka!  There is a way to avoid calling this Controller contract!  GENFT Editions
// will simply be required to store whether or not they are the "current edition".
// Granted, a contract could always "fake" that it is the current edition, but that
// should result in the contract being denied entry as a Genius NFT.  Here's what
// needs to happen...
//
//      1. When the new edition is set, the Controller tells the GENFT to turn
//          on its 'current edition' status.
//
//      2. When another new edition is set, the current new edition (the one
//          that will soon no-longer be the current edition) is called to turn
//          off its 'current edition' status.
//
//      3. Functions that burn the GENFT will need an additional parameter to
//          receive the address of the edition to burn the GENFT for.
//
//      4. There needs to be a separate function for burning a GENFT called, for
//          example, {activate}(address owner, address tokenId).  This function
//          and its batch equivalent will revert if their 'current edition'
//          status is off, and they must only permit the core Genius contracts
//          to call the function.
//
//      5. {batchActivate}(address owner, address[] tokenIds) then also needs to
//          be created so that 2 or more GENFTs can be burned to activate an
//          ability.
//
// DISCUSS: is there anything else that needs to be set?

// TODO: discuss
// Maybe have a version of this function that allows approved Apps to (batch)
// burn GENFTs?
// TODO: consider renaming to burn()
    function burnGenft(address account, uint256 id) external onlyGeniusContracts
    {
// TODO: does this even need to be non-reentrant?
// TODO: consider renaming interface so that it is less ambiguous between a
// GENFT (Genius Edition NFT) and the Genius Edition NFT Contract.  Wait.  They
// are the same, linguistically, right?
// TODO: gas optimization?  better to cast here?  Probably since the latest
// edition always changes...
        IGenftAccess(_latestEdition).burn(account, id, 1);
    }

    /**
     * @dev Privileged function for Genius contracts that need to burn a GENFT.
     * @param account of the GENFT owner
     * @param ids for all of the LATEST EDITION'S GENFT to burn
     * @param amounts for each id that will be burned
     */
// TODO: consider renaming to burnBatch()
    function burnGenftBatch(
        address account,
        uint256[] calldata ids,
        uint256[] calldata amounts
    ) external onlyGeniusContracts {
// TODO: does this even need to be non-reentrant?
// TODO: GENFTs only need to allow the NFT Controller to have access...ahh :D
        IGenftAccess(_latestEdition).burnBatch(account, ids, amounts);

// TODO: security
// Serious question: if someone "guessed" the vanity private key for any of the
// Genius Contracts, can they execute this function?  That'd be a huge problem!
// I know that EVMs will not allow contracts to execute functions as an EOA,
// which greatly prevents security issues related to private key discovery;
// however, does the gated function also know how to tell whether or not the
// `msg.sender` is an EOA or a contract?
//
// https://www.rareskills.io/post/solidity-code-length
    }

    /***************************************************************************
     *
     *
     * GENIUS EDITION NFT ABILITIES
     *
     * Public Manual:
     *      https://geni.to/nft-guide
     *
     * All abilities have a...
     *      Phrase: the word to "call" to activate the ability.  This is the
     *          function name :)
     *      Effect: the result of calling the Phrase.
     *      Target: the thing that is effected by the Effect.  Base abilities
     *          can only affect the following targets: Royalty Receiver, Token,
     *          and Genius Miner.
     *      Cost: the number of (current edition) NFTs that will be sent to the
     *          incinerator to call the Phrase and reach the desired Effect.
     *
     *
     **************************************************************************/

    /**
     * @notice Extend the Advanced Miner's Promise beyond the blackout period
     * @param param is a struct of the Ability's parameters
     * @param genftId to burn as ability cost
     */
    function abilityExtendMiner(
        LibGenius.PackedAbilityExtendMiner memory param,
        uint256 genftId
    ) external {
// TODO: nonreentrant?
// TODO: also consider these values to be a constant for LibGenius

// TODO: discuss
//
// How about having a callback and params? a GENFT project could call
// this and have some cool things happen...  Soooo how about having any
// GENFT Edition contract be able to implement the function (optionally)
//  extendMinerPromiseResponse ?  We can have a try/catch to prevent
// anything from crashing.
//
// ANOTHER DISCUSSION:
//
// How about for any contract that can be 'upgraded' (GAN / GENFTs) we
// have all of their function calls (from Genius) wrap the function call
// in a try/catch?  This would have allowed everyone to "exodus" their
// Miners even though there was that issue >.<

// TODO: discussion.  Should the miner NOT be allowed to be transfered
// after this?  Auctions may be a little misleading...  For example,
// someone could try to make their Miner seem more valuable since it has
// been running for so long... maybe that's not a problem.  The idea is:
// do we disable the miner's ability to be transferable after someone
// extends the promise?
//
// ANSWER: No, do not make miner non-transferable.
// (keep this answer until end of upgrades.)

        // STEP 1: phrase target and effect
        param.owner = msg.sender;
        (LibGenius.MinerStorage memory miner, uint256 originalPromise)
            = _v2miners.extendMiner(param);

        // STEP 2: Ability Rules
        //
        //  1. Since the blackout period is for the first 180 days of Mining,
        //      and because the minimum extra days cannot be less than 30 days,
        //      the `newDays` amount cannot be less than 180 + 30 (210) days.
        //
        if (param.newDays < 210 || param.newDays < miner.promiseDays + 30 ||
            param.newDays > 4444
        ) {
            revert EPromiseDays();
        }

// TODO: alert the UI devs of this --v
//
// NOTE: if the miner was created on the very first day for 4,444 promise days,
// their Miner was actually coded to have 4,445 days.  This was necessary since
// "Day 0" had no earnings.  Logically, this was a complicated decision for
// implementation; however, it was deemed best.
//
// Therefore, Miners with 4,445 days will be able to end 1 day early (and maybe
// they can be incentivized to do so?  That will be so exciting!) -- but they
// miss the extra day of revenue :(  BUT!  They don't get potentially a massive
// loss penalty for mission out on 1 day xD
//
// Ultimately, the end user needs to be informed!

        //  2. The miner must exist, still have its shares, and have NOT been
        //      Proof of Exodus.
        if (miner.promiseDays == 0 ||
// TODO: gas optimization
// It's less gas to do GT(x, 0) versus NOT(ISZERO), right?  Does the solidity compiler already do this?
// It's hard to tell...
// TODO: ^-- consider adding that to gas policies
            miner.state & MINER_SHARE_RELEASED != 0
// ||
//            miner.state & MINER_STATE_EXODUS != 0
        ) {
// TODO: consider putting ALL ERRORS into LibGenius
// ...in another commit :)  a single commit so the scope is well defined for review.
            revert EMinerNotActive();
        }

        //  3. Miner cannot be in the auction pool.  This way, people who are
        //      bidding on the auction do not get any surprises, such as a
        //      longer Promise Period than they have expected!
        if (miner.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        //  4. Policy must be Advanced!  Basic miners may try to "game" their
        //      Promise Period so that they can get their miner outside of the
        //      Blackout Period, which prevents them from ending early.
        if (miner.share & MINER_SHARE_POLICY == 0) {
            revert EBasicNotEligible();
        }

        // STEP 3: accept the ability cost
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        emit AbilityExtendMiner(
            msg.sender,
            param.key,
// TODO: discuss
// Do we really need the extra gas to know the original promise?  PROBABLY!  Good data
// for others to know...
            uint16(originalPromise),
            miner.promiseDays
        );
    }

    /**
     * @notice Cancels a Miner
     * @param minerKey of the owner's Miner
     * @param genftIds must be <= 2 IDs
     * @param amounts must be a sum of 2
     */
    function abilityCancelMiner(
        uint256 minerKey,
        uint256[] calldata genftIds,
        uint256[] calldata amounts
    ) external {
        // STEP 0: validate the amount of GENFTs being burn
// TODO: test
// Is the case handled where amounts sums to 2 but there are multiple GENFT IDs specified?
// ...and the IDs and amounts arrays are not the same size?  Let's not assume that the
// ERC1155 implementation handles this....let's also test it!
        uint256 i;
        uint256 total;
        do {
            unchecked {
                total += amounts[i];
                ++i;
            }
        } while(i < amounts.length);

        if (total != 2) {
            revert EMustTotal2();
        }

        // STEP 1: phrase target and effect
        LibGenius.MinerStorage memory miner = _v2miners.cancelMiner(
            LibGenius.MinerOwnerKey({
                owner: msg.sender,
                key: uint24(minerKey),
                reserved: 0
            })
        );

        // STEP 2: Ability Rules
        //
        //  1. The miner must exist and have NOT been Proof of Exodus
        //
//        if (miner.state & MINER_STATE_EXODUS != 0 || miner.promiseDays == 0) {
        if (miner.promiseDays == 0) {
            revert EMinerNotActive();
        }

        //  2. Miner cannot be in the auction pool.  This way, people who are
        //      bidding on the auction do not get any surprises, such as having
        //      placed a bid on a Miner that ends up getting canceled!
        //
        if (miner.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        //  3. The Miner's creation (or new state) should not have been Guaranteed
        //      by the owner.  Remember: a guaranteed Miner is GUARANTEED to serve
        //      its promise days, which means that it is guaranteed to not cancel
        //      at any time.
        //
        //  4. The same is true for Credit Miners: Credit Miners cannot be canceled
        //      because their creation involved putting up liquidity for the Genius
        //      token.  It's too complicating to cancel it.  And we don't want to
        //      do all of that programming work.
        //
        if (miner.share & MINER_SHARE_CREDIT != 0 ||
            miner.state & MINER_STATE_GUARANTEED != 0
        ) {
            revert ECancelNotEligible();
        }

        //  5. The Miner has not started yet!
        //
        if (currentGeniusDay() >= miner.startDay) {
            revert EMinerAlreadyStarted();
        }

        // STEP 3: accept the ability cost
        if (amounts[0] == 2) {
            IGenftAccess(_latestEdition).burn(msg.sender, genftIds[0], 2);
        }
        else {
            _burnGenftBatch(msg.sender, genftIds, amounts);
        }

//        if (genftId1 == genftId2) {
//            // save some gas :)
//            IGenftAccess(_latestEdition).burn(msg.sender, genftId1, 2);
//        }
//        else {
//// TODO: CCC policy
//            uint256[] memory ids = new uint256[](2)[genftId1, genftId2
//            uint256[] memory amounts = new uint256[](2)[genftId1, genftId2
//            _burnGenftBatch(msg.sender, [genftId1, genftId2], [1, 1]);
////            _burnGenft(msg.sender, genftId1);
////            _burnGenft(msg.sender, genftId2);
//        }

        // FINALLY: log the ability result
        emit AbilityMinerCancel(
            msg.sender,
            uint24(minerKey),
            uint64(miner.genius),
            uint16(miner.promiseDays),
            unpackShareFlags(miner.share),
            uint88(miner.share & MINER_SHARE_MASK_AMOUNT)
        );
    }

    /**
     * @notice Upgrades the caller's Basic Miner to an Advanced Miner.  Reverts
     * if there is a problem.
     * @param minerKey of the owner's Miner
     * @param genftId to burn
     */
    function abilityUpgradeToAdvanced(uint256 minerKey, uint256 genftId) external {
// TODO !!!!
// Checklist of things to be sure this remains compatible...
//        //  -> Exodus
//        //  -> Non Transferable
//        //  -> Policy?
//        //  -> Auctioned?
//        //  -> startDay?
//        //  -> promiseDays?
//        //  -> rsPremiumDay? -- -- -- not possible for rsPremiumDay to be set!
//        //  -> rewardShares?
//        //  -> penaltyDelta?
//        //  -> ended? -- -- -- not possible for 'ended' to be set!
//        //  -> principal?
//        //  -> debtIssueRate?

        // STEP 1: phrase target and effect
        LibGenius.MinerStorage memory miner = _v2miners.upgradeToAdvanced(
            LibGenius.MinerOwnerKey({
                owner: msg.sender,
                key: uint24(minerKey),
                reserved: 0
            })
        );

        // STEP 2: Ability Rules
        //
        //  1. The Miner must exist
        //
        if (miner.promiseDays == 0) {
            // If they are upgrading an Exodus'd miner, then that's cool!  This
            // will net more benefit to the entire Genius economy.
            revert EMinerNotActive();
        }

        // - Upgrade can only happen before the miner starts!

        //  2. Miner cannot be in the auction pool.  This way, people who are
        //      bidding on the auction do not get any surprises, such as having
        //      placed a bid on a Miner that ends up getting canceled!
        //
        if (miner.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        //  3. Only Basic Miners are allowed!  This is checked within the Miners
        //      contract.
        //
        //  4. Upgrade can only happen before the miner starts!
        //
        if (currentGeniusDay() >= miner.startDay) {
            revert EMinerAlreadyStarted();
        }

        // STEP 3: accept the ability cost
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        emit AbilityMinerUpgraded(
            msg.sender,
            uint24(minerKey),
            uint64(miner.genius),
            uint88(miner.share & MINER_SHARE_MASK_AMOUNT)
        );
    }

    /**
     * @notice Set Miner Comment
     * @param minerKey of the owner's Miner
     * @param genftId to burn as ability cost
     */
    function abilitySetComment(uint256 minerKey, uint256 genftId) external {
        // STEP 1: phrase target and effect
        _v2miners.setComment(
            LibGenius.MinerOwnerKey({
                owner: msg.sender,
                key: uint24(minerKey),
                reserved: 0
            })
        );

        // STEP 2: accept the ability cost
        _burnGenft(msg.sender, genftId);
    }

    /**
     * @notice Allows the user to change their Miner to a Guaranteed Miner
     * @param minerKey of the owner's Miner
     * @param genftId to burn as ability cost
     */
    function abilitySetGuaranteed(uint256 minerKey, uint256 genftId) external {

        // TODO !!!!
        // Checklist of things to be sure this remains compatible...
//        //  -> Exodus
//        //  -> Non Transferable
//        //  -> Policy?
//        //  -> Auctioned?
//        //  -> startDay?
//        //  -> promiseDays?
//        //  -> rsPremiumDay? -- -- -- not possible for rsPremiumDay to be set!
//        //  -> rewardShares?
//        //  -> penaltyDelta?
//        //  -> ended? -- -- -- not possible for 'ended' to be set!
//        //  -> principal?
//        //  -> debtIssueRate?

        // STEP 1: phrase target and effect
        LibGenius.MinerStorage memory miner
            = _v2miners.setGuaranteed(LibGenius.MinerOwnerKey({
                owner: msg.sender,
                key: uint24(minerKey),
                reserved: 0
            }));

        // STEP 2: Ability Rules
        //
        //  1. Miner must exist
        //
        if (miner.promiseDays == 0) {
            revert EMinerNotActive();
        }

        //  2. Miner cannot be in the auction pool.  Auctioned Miners are never
        //      allowed to have any of their properties changed.
        //
        if (miner.state & MINER_STATE_AUCTION != 0) {
            revert EAuctionNotAllowed();
        }

        //  3. Miners with a Registered User or a Co-Owner are disallowed to use
        //      the Guaranteed flag because that will allow them to prevent
        //      transfers.  Guaranteed Miners are guaranteed to remain under the
        //      same account and not end early!
        //
        if (miner.state & MINER_STATE_RUACCESS != 0 ||
            miner.share & MINER_SHARE_COACCESS != 0
        ) {
            revert EOwnerExclusiveRequired();
        }

        // STEP 3: accept the ability cost
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        emit AbilityMinerGuaranteed(msg.sender, uint24(minerKey));
    }

    /**
     * @notice When user opts to wait until later to set a Miner's trustee, the
     * user must use a GENFT to set that information later.
     * @param param with Trustee information
     * @param genftId to burn as ability cost
     */
    function abilitySetTrustee(
        LibGenius.PackedAbilitySetTrust calldata param,
        uint256 genftId
    ) external {
        // NOTE: This Ability is going out of the usual steps by necessity

        // STEP 1: Ability Rules
        //
        //  1. The Message Sender must be the owner
        //
        if (msg.sender == param.owner) {
            //  2. The Trustee and Beneficiary cannot be the owner!
            //
            if (msg.sender == param.trustee || msg.sender == param.beneficiary)
            {
                revert EInvalidTrustee();
            }
        }
        else {
            revert EUnauthorized();
        }

        // STEP 2: phrase target and effect
        _v2miners.setTrustee(param);

        // STEP 3: accept the ability cost
        //
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
// TODO: WAIT!  Isn't the UI going to look for other things to know that a Trust
// is activated?  For example, if someone will be the Beneficiary, they're going
// to want to know.  Also, if someone is going to have Trust access, they want
// to know, too!
        emit AbilitySetTrust(msg.sender, param.trustee, param.beneficiary,
            param.key, param.ruAccess);
    }

    /**
     * @notice Ability Template
     * @param genftId to burn as ability cost
     * @param auctionIndex index of auction to claim early liquidity on
     * @param minerKey of the owner's Miner
     */
// TODO: we are going to have to choose auctions or collateralAuctions, unless they are merged
// TODO: we are likely want to do a confirmation for auction
    function abilityClaimEarlyAuctionLiquidity(
        uint256 genftId,
        uint256 auctionIndex,
        uint256 minerKey
    ) external {
        // STEP 1: phrase target and effect
        _v2auctions.claimEarlyLiquidity(msg.sender, auctionIndex, minerKey);

        // STEP 2: Ability Rules
        //
        //  1. Rules will be handled by claimEarlyLiquidity

        // STEP 3: accept the ability cost
         _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        emit AbilityClaimEarlyAuctionLiquidity(msg.sender, auctionIndex);
    }


    /**
     * @notice Ability Template
     * @param minerKey of the owner's Miner
     * @param genftId to burn as ability cost
     * @param auctionIndex index of auction to claim early liquidity on
     */
// TODO: we are going to have to choose auctions or collateralAuctions, unless they are merged
// TODO: we are likely want to do a confirmation for auction
    function abilityClaimEarlyCollateralAuctionLiquidity(
        uint256 minerKey,
        uint256 genftId,
        uint256 auctionIndex
    ) external {
        // STEP 1: phrase target and effect
        _v2collateralAuctions.claimEarlyLiquidity(msg.sender, auctionIndex, minerKey);

        // STEP 2: Ability Rules
        //
        //  1. Rules will be handled by claimEarlyLiquidity

        // STEP 3: accept the ability cost
         _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        emit AbilityClaimEarlyCollateralAuctionLiquidity(
            msg.sender, auctionIndex);
    }


    /**
     * @notice Ability Template
     * @param minerKey of the owner's Miner
     * @param genftId to burn as ability cost
     */
// TODO: REMOVE THIS FUNCTION before deployment
    function abilityTemplate(uint256 minerKey, uint256 genftId) external {
        // STEP 1: phrase target and effect
        // e.g. _v2miners.function();

        // STEP 2: Ability Rules
        //
        //  1.
        //
        // e.g. if (miner.state & FLAG == 0) {

        // STEP 3: accept the ability cost
        // e.g. _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
        // e.g. emit Ability...
    }

    /**
     * @notice Summarize Genius Day for the reward payment
     * @param genftId to burn as ability cost
     */
    function abilitySummarizeDay(uint256 genftId) external {
        // STEP 1: phrase target and effect
        _v2calendar.makeGeniusSummary(
            LibGenius.PackedCalendarSummarize({
                mintNft: 0,
                summarizer: msg.sender,
                // Set to zero to grab the supply automatically (1 CCC)
                miningSupply: 0,
                // Set to zero to do all of the work possible.  So the more work
                // there is, the less GENFTs it will cost the user.  It only
                // costs 1 GENFT to do alllll of the work :)
                maxWork: 0,
// TODO: `period` will be deprecated
                period: 1,
                // Set to zero to grab the supply automatically (1 CCC)
                reserveSupply: 0
            })
        );

        // STEP 2: accept the ability cost
        _burnGenft(msg.sender, genftId);

        // FINALLY: log the ability result
// TODO: Johnathan
// Do we want an event?  I think we'd only want an event if we wanted to count
// the number of GENFTs burned in attempt to summarize the day... >)
    }

    /***************************************************************************
     *
     *
     * LATEST EDITION ONLY FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @notice Allows the latest GENFT to remove Claims to get gas rebates.
     * This will be very useful for expensive functions like minting from packs.
     * @dev Developer will need to consider the extra costs of the CCC.  DO NOT
     * WASTE GAS by passing an empty calldata array!
     * @param _account that owns the claims to be used for the gas rebate
     * @param _deadClaims that will be deleted for the gas rebate
     */
    function gasRebateLatestEdition(
        address _account,
        uint256[] calldata _deadClaims
    ) external {
// TODO: if the contract has extra byte size remaining, then how about copy/
// paste {_deleteClaims} instead of having that internal function?  Sure, the
// code will be less dry, but ONLY CONSIDER DOING THIS if it will actually have
// an useful impact on gas fees.
        if (msg.sender == _latestEdition) {
            _deleteClaims(_account, _deadClaims);
        }
        else {
            // The developer should use {gasRebatePriorEdition}
            revert EUnauthorized();
        }
    }

// TODO: research
// What's the difference between the two?  (The function above and below.)  And
// should the function below (and above) have a modifier to gate it?

    /**
     * @notice Allows a PRIOR GENFT contract to remove Claims to get gas
     * rebates.  This will be very useful for expensive functions like minting
     * from packs.
     * @dev Developer will need to consider the extra costs of the CCC.  DO NOT
     * WASTE GAS by passing an empty calldata array!
     * @param _account that owns the claims to be used for the gas rebate
     * @param _deadClaims that will be deleted for the gas rebate
     */
    function gasRebatePriorEdition(
        address _account,
        uint256[] calldata _deadClaims
    ) external {
// TODO: if the contract has extra byte size remaining, then how about copy/
// paste {_deleteClaims} instead of having that internal function?  Sure, the
// code will be less dry, but ONLY CONSIDER DOING THIS if it will actually have
// an useful impact on gas fees.
        if (editionStorage[msg.sender].startTime == 0) {
            // Caller is not a prior edition contract
            revert EUnauthorized();
        }

        _deleteClaims(_account, _deadClaims);
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
     * @dev Mint's a Genius NFT that can later be claimed.  If the latest
     * edition is the NULL address, then this function is still permitted to add
     * Claims to the user's storage for a future time when there is a new and
     * active edition :)
     * @param _packed packed data
     * @return claim data about when their GENFT will be ready
     */
// TODO: rename this to something that makes more sense -.-
// Like... mintClaim ?  newClaim?
    function mintNft(PackedMintNft calldata _packed)
        external nonReentrant onlyGeniusContracts
        returns(ClaimStorage memory claim)
    {
// TODO: does this need to be nonReentrant?
        /**
        @dev we should order these by the most likely contract to call this function first for short circuiting.
        @dev alternatively having a router contract that handles the logic of which contract to call this function.
         */

        // ^-- I completely agree with this.

// TODO: gas optimization
// Is it faster to have a bool memory array and do if (!authorized[CONTRACT]) revert EUnauthorized(); ?
// TODO: isn't there an "only Genius contracts" function?  we should use an OR
// modifier that doesn't check every condition (but stops once the first
// condition is satisfied), executes the code, else reverts due to the error
// EUnauthorized().
//        if (
//// TODO: verify that ONLY the addresses that call mintNft are within this condition
//            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
//            msg.sender != GENIUS_CONTRACT_CALENDAR &&
//            msg.sender != GENIUS_CONTRACT_MINERS &&
//            msg.sender != GENIUS_CONTRACT_VAULT &&
//            msg.sender != GENIUS_CONTRACT_TOKEN &&
//            msg.sender != GENIUS_CONTRACT_REWARDS
//        ) {
//            revert EUnauthorized();
//        }

        if (_packed.salt == 0 || _packed.chances == 0) {
// TODO: another issue
// If weight is PRE_CALC and weight is > type(uint32).max, then the weight
// will be processed in a manner that the developer probably unintended.  We
// should make the Developer aware of this, and also find a way to remove
// this check...
            revert DevInvalidMint();
        }

        // STEP 1: calculate the weight if necessary
// TODO: may be better to specify weight as uint32 from the start.  Research
// this and put code with the more economic gas.
        uint256 weight;
// TODO: discuss
// I believe this logic needs to be updated because many functions DO specify
// an initial weight with MODE_GENIUS and MODE_SHARES, right?  Or would that
// not be useful for the developer?

        // NOTE: weight may be 0 to disable modifying the mint chances by Genius
        // or Shares weight.
        if (_packed.weight != 0) {
            if (_packed.mode == MODE_GENIUS) {
//                // Step 1: Get the Share Rate (cached)
// TODO: research
// I DO NOT BELIEVE THIS IS NECESSARY!  Remove it if that is the case :)
//                DayShare memory ds = _dayShare;
//                if (currentGeniusDay() > ds.day) {
//                    ds.day = uint24(currentGeniusDay());
//                    ds.shareRate = _v2miners.shareRate();
//                    _dayShare = ds;
//                }

                // Step 2: Convert the Genius amount to Shares.  Of course, this
                // is merely an estimate, and that is OK.  The Shares amount
                // is passed to the Calendar's Weighting system to get the
                // latest weight by Shares.
// TODO: inspect CCC policy for this...
                // OR 1 prevents the `weight` from having 0, meaning that
                // the weight will not affect the chances.  A `weight` of 1
                // will successfully drag the weight down majorly.
// TODO: research
// Is it even possible for the weight to ever be 1?  I believe the lowest weight
// is like 15 or something.
                weight = _v2vault.geniusWeight(_packed.weight) | 1;
            }
            else if (_packed.mode == MODE_SHARES) {
// TODO: inspect CCC policy for this... consider using {weight} since I believe that is
// the name of the function anyways =X
                // OR 1 prevents the `weight` from having 0, meaning that
                // the weight will not affect the chances.  A `weight` of 1
                // will successfully drag the weight down majorly.
// TODO: research
// Is it even possible for the weight to ever be 1?  I believe the lowest weight
// is like 15 or something.
                weight = _v2calendar.shareWeight(_packed.weight) | 1;
            }
// TODO: research
// Will this condition ever even happen?
            else {
                // For any other mode, we will just assume that the weight was
                // pre-calculated :)
                weight = _packed.weight;
            }
        }
        // Else: weight is already set to 0

        // STEP 2: create the claim
        unchecked {
            claim = ClaimStorage({
                // This claim will be ready in ~30 seconds (2 blocks from now)
                // for Ethereum.  For different chains that have shorter/longer
                // block target times, this time will of course be different :)
                readyBlock: uint40(block.number + GENFT_READY_BLOCKS),
                chances: _packed.chances,
                weight: uint32(weight),
                salt: _packed.salt
            });

            claimStorage[_packed.recipient].push(claim);
            emit GenftNewClaim(
                msg.sender,
                claimStorage[_packed.recipient].length - 1,
                claim.readyBlock
            );
        }
    }

    /**
     * @notice The DAPP must be aware of how many `_deadClaims` are passed since
     * too many `deadClaims` will result in wasted gas rebates.
     * @dev Checks a claim for a specific Claim index.  Also marks that index
     * as having been read previously.  This way, the end user can save gas when
     * they decide to use claimAllNfts() :D
     * @param _params includes the claim storage index and the flags to specify
     * the gas rebate policy for this claim.
     * @param _deadClaims are extra GENFT Claim storage indexes to delete for
     * the gas rebate.
     */
// TODO: give the option to delete an index, too
// 'deadClaims' will be deleted.
//    function claimNft(uint256 index, uint256[] calldata deadClaims)
    function claimNft(
        LibGenius.PackedClaimNft calldata _params,
        uint256[] calldata _deadClaims
    )
// TODO: can this function become less expensive?
// Note that the Batch Claim will have to modify its salt value
// ...now that I think about it, how do we prevent salts from going out of
// bounds?  Maybe we prevent it by casting the uint of salt up to 256...
        external oneClaimProcessPerBlock nonReentrant returns(uint256 genftId)
// TODO: security
// Does this even need to be nonReentrant...?
    {
        address latest = _latestEdition;
// TODO: discuss
// Will we consider using a default edition?
        if (latest == address(0)) {
            revert ENoEditionsAvailable();
        }

        // STEP 1: load and validate the claim
// TODO: do we cache the claim?  will that save gas?
        ClaimStorage memory claim = claimStorage[msg.sender][_params.index];
        _validateClaim(claim, true);

// TODO: if we do this state variable, then do we even need to modify this
// function with nonReentrant?
        // STEP 2: update the last block that any NFT was claimed by the user
        lastClaimBlock[msg.sender] = block.number;

        // STEP 3: see if the user received a random GENFT! :)
// TODO: how about make a batch claim?  then the 0 for salt (3rd parameter, below)
// can increment...

// TODO: test
// Need to test that the block hash is available even when the condition below is
// at its outer limit of the readyBlock being block.number - 256 - 1.
        if (claim.readyBlock > block.number - 256) {
            genftId = _processClaimToMint(claim, latest, 0);

            // STEP 4: update the claim so it is not used again
// NOTE: we will not do this as to prevent things from getting too expensive.
//            claimStorage[msg.sender][index].claimedOn = uint40(block.timestamp);

            // TODO: consider using the same storage mechanism as Auctions.sol
// TODO: how much gas is even saved when using this 'pop' method?  Because if
// the end user is going to save some gas by doing this, then we should give
// them some refund...
//            uint256 length = claimStorage[msg.sender].length;
//            if (length > 1) {
//                unchecked {
//                claimStorage[msg.sender][0] = claimStorage[msg.sender][length - 1];
//                } // end unchecked
//            }
//            claimStorage[msg.sender].pop();


            // If the user failed to mint an NFT :(  No event is logged!
            if (genftId == 0) {
                if (_params.flag == CLAIM_NFT_REBATE_ON_FAIL) {
                    delete claimStorage[msg.sender][_params.index];
                }
            }
            else {
                // The user succeeded in minting an NFT! :)
                emit GenftClaimed(msg.sender, genftId);
                if (_params.flag == CLAIM_NFT_REBATE_ON_SUCCESS) {
                    delete claimStorage[msg.sender][_params.index];
                }
                else {
                    // User opted to pay extra gas to update this storage record
                    // ...making it impossible to claim again =X
                    claimStorage[msg.sender][_params.index].chances = 0;
                }
            }
// TODO: research
// Is it even possible for the user to attempt to mint this this again?
// Do we need to prevent the user from trying again to yield a different result?
// If we need to, then implement a logic where the claim's `chances` is set to
// 0, which will effectively make it impossible to mint a GENFT.
        }
        // Else the claim has expired :(
        else {
            // When the Claim's ready block is over 256 blocks ago, the claim
            // has expired and the user cannot mint an NFT :\  The best they can
            // do is save this Claim and use it for a gas rebate in the future.
            revert EClaimExpired();
        }

        // FINALLY: if there are dead claims to use for a gas refund, get to it!
        if (_deadClaims.length != 0) {
            uint256 i;
            do {
                delete claimStorage[msg.sender][_deadClaims[i]];
                unchecked { ++i; }
            } while (i < _deadClaims.length);
        }
    }

    /**
     * @dev Checks *all* available claim data and mints NFTs when lucky :)
     * @param _flag CLAIM_NFT_ flags to determine how to handle claim rebates
     * @param _indexes all of the claim IDs to check for NFT mint claiming
     * @param _deadClaims are the claims to use for gas rebate
     */
// TODO: get feedback from UI development as to whether these rebate options are
// helpful or not...
    function claimNftBatch(
        uint256 _flag,
        uint256[] calldata _indexes,
        uint256[] calldata _deadClaims
    )
        external oneClaimProcessPerBlock nonReentrant
// TODO: security
// Does this even need to be nonReentrant...?
        returns(uint256[] memory genftId)
// TODO: genftId array is dynamic and needs to have its memory allocated
    {
// TODO: allow the user to specify dead claims...?
        address latest = _latestEdition;
// TODO: discuss
// Consider using a default edition.  Maybe that can be the Special Edition...?
        if (latest == address(0)) {
            revert ENoEditionsAvailable();
        }

// NOTE: if _indexes length is zero... thennnn we gotta do something like fail?
        if (_indexes.length == 0) {
// TODO: discuss
// Should we also revert if the length is < 2 ?  Not sure why anyone will use
// this functionality if they're not doing it in bulk...?
            revert DappNoIndex();
        }
        genftId = new uint256[](_indexes.length);

// TODO: if we do this state variable, then do we even need to modify this
// function with nonReentrant?
        // STEP 1: update the last block that any NFT was claimed by the user
        // NOTE: bulk claims can be done within a single block.
        lastClaimBlock[msg.sender] = block.number;
// ^-- TODO: is there a possible way to save gas by using different storage?

// TODO: when we claim all, we must increment the salt so thattttt,
// so that people can claim a shitload per transaction without minting the same
// GENFTs (more random).

        // STEP 2: if there are no claims, then revert with the generic Claim(s)
        // Do(es) Not Exist error.
//        uint256 numClaims = claimStorage[msg.sender].length;
//        if (numClaims == 0) {
//            revert EClaimDoesNotExist();
//        }

        // `numGenfts` will be used to re-size the array of GENFT IDs that were
        // minted by the user's claims.  This saves gas when logging the array
        // of minted GENFTs.
        uint256 numGenfts;
        uint256 i;
        do {
            // STEP 3: load and validate the claim
// TODO: gas optimization
// Do we cache the claim?  Will that save gas?
// Also, is it better on gas to do the declaration outside of the loop?
            ClaimStorage memory claim = claimStorage[msg.sender][_indexes[i]];
            if (!_validateClaim(claim, false)) {
// TODO: gas optimization
// I believe we do not need to set this to zero.
//                genftId[i] = 0;
                unchecked { ++i; }
                continue;
            }

// TODO: gas optimization / DRY-ness
// It may be good on Genius AI gas policies for this to be within an internal
// function _claimNft ?

            // Ensure that the claim has not expired
            if (claim.readyBlock > block.number - 256) {
                // STEP 4: see if the user received a random GENFT! :)
// TODO: gas optimization!!!
// This can also be done in bulk form
                genftId[numGenfts] = _processClaimToMint(claim, latest, i);

                // Whether the user failed to mint an NFT, execute the user's
                // preference for gas rebates.
                if (genftId[numGenfts] == 0) {
                    if (_flag == CLAIM_NFT_REBATE_ON_FAIL) {
                        delete claimStorage[msg.sender][_indexes[i]];
                    }
                }
                else {
                    // The user succeeded in minting an NFT! :)
                    if (_flag == CLAIM_NFT_REBATE_ON_SUCCESS) {
                        delete claimStorage[msg.sender][_indexes[i]];
                    }
                    unchecked { ++numGenfts; }
                }
            }
            // Else it expired.  (Do nothing.)

            unchecked { ++i; }
        } while(i < _indexes.length);

        // NOTE: even if no claims were processed, the code below is all valid
        // and must execute for cleanup.

        // FINALLY: clean up storage for that sweet, sweet gas refund
// TODO: gas optimization (consider using the 'prohibited' index since the user
// may not want extra costs just to write a new Claim!  Also, use a parameter
// for this function that specifies whether the end user wants to remove ALL
// indexes or keep the prohibited one...to save future gas ;)

// TODO: determine how much gas is saved/refunded for each array element :)

// PROBLEM!!!!  the next time the user goes to mint a GENFT, it will cost them
// double the gas to create this claim storage :|
//        delete claimStorage[msg.sender];

// TODO: --^
// considering this problem, what's a better solution?  Is it a solution to pop
// all of the array items except the first one, and invalidate the first one
// with claimedOn = now? ;x  such as with the code below...
//
//        i = numClaims - 1;
//        do {
//            claimStorage[msg.sender].pop();
//            unchecked { --i; }
//        } while(i > 0);
//        claimStorage[msg.sender][0].claimedOn = uint40(block.timestamp);

        // FINALLY: if there are dead claims to use for a gas refund, get to it!
        if (_deadClaims.length != 0) {
            i = 0;
            do {
                delete claimStorage[msg.sender][_deadClaims[i]];
                unchecked { ++i; }
            } while (i < _deadClaims.length);
        }

// TODO: gas optimization
// If all of the values are 0, then how about we do not emit this?
// Likewise, shouldn't we only emit the successful genftId(s)?  Do we need to
// repeat the `_indexes` ?  Will that even be useful?

// TODO: research
// Do we effectively save gas by re-sizing the array in assembly here and
// logging less bytes?  I am unsure of the mstore cost here combined with the
// cost of incrementing the `numGenfts` variable, but I do know the cost is 3
// gas per byte that is emitted.  HELP! <3
        if (numGenfts != genftId.length && numGenfts != 0) {
// TODO: gas optimization
// Does this even save gas?  I think it'll save 96 gas for each 0-valued
// element that is not emitted!
            uint256[] memory reportIds = new uint256[](numGenfts);
            assembly {
                mcopy(reportIds, genftId, numGenfts)
            }
            emit GenftClaimedBatch(msg.sender, reportIds);
        }
        else if (numGenfts != 0) {
            emit GenftClaimedBatch(msg.sender, genftId);
        }
        // No event will be logged if no GENFTs were minted
    }

// TODO: research
// The following functions were commented out because it is believed that they
// are not necessary.  Is this true?

//    /**
//     * @dev Handles the receipt of a single ERC1155 token type. This function is
//     * called at the end of a `safeTransferFrom` after the balance has been updated.
//     *
//     * NOTE: To accept the transfer, this must return
//     * `bytes4(keccak256("onERC1155Received(address,address,uint256,uint256,bytes)"))`
//     * (i.e. 0xf23a6e61, or its own function selector).
//     *
//     * @param operator The address which initiated the transfer (i.e. msg.sender)
//     * @param from The address which previously owned the token
//     * @param id The ID of the token being transferred
//     * @param value The amount of tokens being transferred
//     * @param data Additional data with no specified format
//     * @return `bytes4(keccak256("onERC1155Received(address,address,uint256,uint256,bytes)"))` if transfer is allowed
//     */
//    function onERC1155Received(
//// TODO: this gives compiler warnings.  What are we to do about them?
//        address operator,
//        address from,
//        uint256 id,
//        uint256 value,
//        bytes calldata data
//    ) external pure override returns(bytes4) {
//        return IERC1155Receiver.onERC1155Received.selector;
//    }

//    /**
//     * @dev Handles the receipt of a multiple ERC1155 token types. This function
//     * is called at the end of a `safeBatchTransferFrom` after the balances have
//     * been updated.
//     *
//     * NOTE: To accept the transfer(s), this must return
//     * `bytes4(keccak256("onERC1155BatchReceived(address,address,uint256[],uint256[],bytes)"))`
//     * (i.e. 0xbc197c81, or its own function selector).
//     *
//     * @param operator The address which initiated the batch transfer (i.e. msg.sender)
//     * @param from The address which previously owned the token
//     * @param ids An array containing ids of each token being transferred (order and length must match values array)
//     * @param values An array containing amounts of each token being transferred (order and length must match ids array)
//     * @param data Additional data with no specified format
//     * @return `bytes4(keccak256("onERC1155BatchReceived(address,address,uint256[],uint256[],bytes)"))` if transfer is allowed
//     */
//    function onERC1155BatchReceived(
//// TODO: this gives compiler warnings.  What are we to do about them?
//        address operator,
//        address from,
//        uint256[] calldata ids,
//        uint256[] calldata values,
//        bytes calldata data
//    ) external pure override returns(bytes4) {
//        return IERC1155Receiver.onERC1155BatchReceived.selector;
//    }

//    /**
//     * @dev See {IERC165-supportsInterface}.
//     */
//    function supportsInterface(bytes4 interfaceId)
//        public
//        view
//        virtual
//        override
//        returns(bool)
//    {
//        return interfaceId == type(IERC1155).interfaceId;
//    }

    /***************************************************************************
     *
     *
     * PUBLIC ACCESS FUNCTIONALITY for the user and this contract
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

    function _burnGenft(address account, uint256 id) internal {
        IGenftAccess(_latestEdition).burn(account, id, 1);
    }

    /**
     * @dev Burns a batch of the latest edition's GENFTs
     * @param account of the GENFT owner
     * @param ids for all of the LATEST EDITION'S GENFT to burn
     * @param amounts for each id that will be burned
     */
    function _burnGenftBatch(
        address account,
        uint256[] calldata ids,
        uint256[] calldata amounts
    ) internal {
        IGenftAccess(_latestEdition).burnBatch(account, ids, amounts);
    }

    /**
     * @notice Removes the `_account`'s ClaimStorage from storage
     * @param _account that owns the claims to be used for the gas rebate
     * @param _deadClaims that will be deleted for the gas rebate
     */
    function _deleteClaims(address _account, uint256[] calldata _deadClaims)
        internal
    {
        uint256 i;
        do {
            delete claimStorage[_account][_deadClaims[i]];
            unchecked { ++i; }
        } while (i < _deadClaims.length);
    }

    /**
     * @dev will revert one of the many errors if there is an issue with the
     * user's claim.  Will not revert or return false if the claim has expired.
     * @param claim to be examined and validated
     * @param die is set to 'true' if you want to revert when invalid
     * @return bool whether or not the claim is valid
     */
    function _validateClaim(ClaimStorage memory claim, bool die)
        internal view returns(bool)
    {
        // STEP 1: have we reached the block where this claim is ready?
        if (block.number < claim.readyBlock) {
            if (die) {
                revert EClaimNotReady();
            }
            else {
                return false;
            }
        }

        // STEP 2: if this claim does not exist, then `readyBlock` will be 0
        if (claim.readyBlock == 0) {
            if (die) {
                revert EClaimDoesNotExist();
            }
            else {
                return false;
            }
        }

        // STEP 3: has this claim already been claimed?
        if (claim.chances == 0) {
            if (die) {
                revert EAlreadyClaimed();
            }
            else {
                return false;
            }
        }

        return true;
    }

    /**
     * @dev Checks if the claim will mint a GENFT, returning the ID or 0 :)
     * Notice that this function assumes that the external functions did the
     * necessary data checks...
     * @param claim is the ClaimStorage data in memory
     * @param latestEdition cached from storage
     * @param salt is an extra number to add to the salt to support processing
     *        multiple claims.
     */
    function _processClaimToMint(
        ClaimStorage memory claim,
        address latestEdition,
        uint256 salt
    ) internal returns(uint256 genftId) {
// TODO: do you know of a better way to do this with gas?  if so, implement it!
        unchecked {
            // NOTE: overflow is acceptable due to how the salting is intended
            // to work--to simply be a different value.
// TODO: implement
// Salt of 0, is that acceptable?
            salt = salt == 0 ? claim.salt : claim.salt + salt;
        }

// TODO: Johnathan, if the genftId (for version 1's code while calling mintNft)
// is 0, then the UI knows that there was no GENFT minted, right?

        // NOTE: the {_probability} and {_rand} functions will always receive
        // the block number that comes BEFORE the claim's `readyBlock`.  This
        // prevents the end user from calling the {claimNft} functions on the
        // exact block when the claim is ready and resulting in {blockhash} not
        // returning a blank hash due to the hash being unknown.
        unchecked {
        if (
            claim.chances == PHI_PRECISION ||
            _probability(msg.sender, claim.readyBlock - 1, claim.chances,
                claim.weight, salt)
        ) {
            // STEP 4: they did!  Mint it! :)  In regards to "unchecked",
            // the addition (below) intentionally overloads the salt value.
            genftId = IGenftAccess(latestEdition).mint(
                msg.sender,
// TODO: what if the end user waits too long to claim their GENFTs???  it appears
// that only 1 hour of blocks is saved for Ethereum, and that's going to be much
// less for Binance and others...
                _rand(msg.sender, claim.readyBlock - 1, salt + PHI_NPOW_2),
                _rand(msg.sender, claim.readyBlock - 1, salt + PHI_NPOW_3)
            );
        }
        else {
            genftId = 0;
        }
        } // end unchecked
    }

/**
 * @dev Calculates a secure-ish random 256-bit number for GENFTs.  These are the
 * motivations and purposes behind each parameter to calculate the random
 * number:
 *
 *      *** THIS FUNCTIONALITY SHOULD NOT BE USED FOR HUGE FINANCIAL PRIZES ***
 *
 *      Any functionality that uses {rand} must recognize that the "prize" they
 *      win must have net benefit to the Genius ecosystem.
 *
 * 1. salt: each function that initially invokes the first {_probability} or
 *      {_rand} function will originate with its own unique `salt`.  This is to
 *      ensure that when multiple functions are called by the EOA within the
 *      same transaction, the EOA will have equally-random chances to yield a
 *      completely different GENFT.  The block timestamp is added to salt to
 *      make it more difficult for an end user to predict which GENFT they'll
 *      mint.
 * 2. timestamp: this is used as it is the only value that cannot be reasonably
 *      determined by computing.
 *
 * 3. blockhash: the only EOAs that can reasonably use this to their advantage
 *      are EOAs that run the function to summarize a Genius Calendar period.
 *      That is because these functions have a 100% chance to mint a GENFT.
 *      This allows them to merely "choose the GENFTs that they want".
 *
 *      In most cases, the EOA is prevented from "waiting for the right moment"
 *      to determine their best chances of random success because most Genius
 *      functionality has one of the following qualities:
 *
 *      a. It is a "first-come, first-to-benefit" function, e.g. the functions
 *          to claimAuction, releaseShares, etc.
 *      b. The function is necessary for "cleaning up" or updating Genius'
 *          environment, active shares, etc., and therefore, the EOA should be
 *          rewarded as they wish.
 *      c. The EOA had to have input something of value to the network, i.e.
 *          they had to put up a significant, non-dust amount of GENI capital,
 *          which ultimately benefitted the Genius end users.
 *      d. The reward is a Genius NFT.
 *
 *      Therefore, if it is worth it for the EOA to exert the positioning and
 *      effort to influence the block timestamp (a number that can reasonably
 *      be guessed or predicted), even though the success is not guaranteed,
 *      then the repeated action to guess correctly is a design to benefit the
 *      Genius end user and ecosystem.  Since the purpose of GENFTs is purely
 *      collectibles and *not* for significant financial value, it is perfectly
 *      acceptable for EOAs to "game" the possibilities of yielding the GENFT
 *      that they desire.
 *
 * 4. account: used so that different EOAs running the same GENFT minting
 *      functions within the same block will not generate the same GENFTs.
 *      Likewise, if different accounts are unpacking booster/ultimate packs
 *      within the same transaction, this will ensure that the end users do not
 *      unpack the same GENFTs.
 *
 * Finally, it should be noted that the GENFT controller prevents EOAs from
 * minting GENFTs with the same randomization salt or unpacking to mint multiple
 * GENFTs within the same block.  This is done to prevent the end user from
 * duplicating multiple copies of the same GENFTs.
 *
 * NOTE: `blockNumber` should be a block with an unknown hash, such as a block
 * in the future.  This way, the random number generator is truly random, since
 * no human being or computer can predict the entire block hash of a future
 * block.  Note that if you are using a hash for a block number that already
 * exists, any app has a high chance of guessing the random number correctly.
 * If the prior block number is used, then this number will be considered pseudo
 * random because there is no guarantee that any transaction will make it into
 * the next set of blocks, which gives apps a better likelihood of guessing the
 * block hash correctly.
 *
 * @param account address used to generate a random number
 *
 * @param salt  when multiple random numbers are necessary, this is used to add
 * some randomness.  This is important because within a single transaction, the
 * random number will be exactly the same without this `salt`.
 */
    function _rand(address account, uint256 blockNumber, uint256 salt)
        internal view returns(uint256 number)
    {
        // If the block number will not yield a value when passed to {blockhash}
        // then revert so the developer can fix their code!
        if (blockNumber == block.number || blockNumber < block.number - 255) {
            revert EBlockhashUnknown();
        }

        // This is unchecked because these operations will definitely overflow,
        // and they are intended to overflow :)
        unchecked {
            number = uint256(
// TODO: research!  Is there a more gas efficient way to do this?  for example,
// will it cost less gas if we typecast these to uint256 and ADD all of them
// together?
                keccak256(abi.encodePacked(
                    salt,
// TODO: remove the timestamp -- it can be used to change the PREDETERMINED
// outcome of the randomness of the block hash.
//                    block.timestamp,
                    blockhash(blockNumber),
                    account
                ))
            );
        }
    }

/**
 * @notice You tell the function the "probability" that something will happen,
 * and this function tells you if it happened :)
 *
 * @dev Before calling this function, we may as well do the following before
 * invoking this method:
 *
 *      // Skip checking the probability if the chances are already 100%
 *      if (chances == PHI_PRECISION || _probability(...
 *
 * @param account address used for the calculation.
 * @param blockNumber the block to fetch the hash.
 * @param chances The number of chances of successes if this function were
 * called the "total" number of times.
 * @param weight A number between 0 and 20,000.  This number will be divided
 * by 10**4 (the Premium Precision) and a value of 2 will double the probability
 * of the chances.  It is suggested to set the Premium "weight" of a Miner's
 * Genius (or Shares) to this value.
 * @param  salt The developer must anticipate that this function will be
 * called multiple times within a transaction, and therefore, this salt value
 * will make the "random" number different each time this function is invoked
 * within the same transaction.
 * @return  Whether the probability test was succcessful :)
 */
    function _probability(
        address account,
        uint256 blockNumber,
        uint256 chances,
        uint256 weight,
        uint256 salt
    ) internal view returns(bool) {
        // STEP 1: modify the chances based on weight, if specified.  A weight
        // of 0 will disable weighing the chances.
// TODO: is it even possible for weight to be 0?  ah yes, it looks like having
// weight 0 is important...
        if (weight != 0) {
// TODO: gas optimization
// Needs to be unchecked (and proven to not overflow)
            chances = chances * weight / PREMIUM_PRECISION;
            if (chances == 0) {
                return false;
            }
        }

// TODO: how can we "carry over" the total to increase the chances of minting
// something that is more rare?  Possibly: we could return the value of the
// random number, and the underlying code can know that if the number is less
// than PHI_PRECISION, then it failed.  And if the number is > PHI_PRECISION,
// then there's a "multiple" to increase the end user's changes of minting a
// more rare GENFT...
//
// NOTE: the function checking this should already check to see if chances ==
// PHI_PRECISION... let's go ahead and just check > here.
        if (chances > PHI_PRECISION) {
            return true;
        }

        // NOTE: beyond this point, chances < total, and therefore, it is not
        // possible for chances to be equal to or greater than total, resulting
        // in an overflow.

        // STEP 2: Find a random number between 0 and the total.
// TODO: gas optimization
// Uncheck %, right?  I believe those are still checked...
        uint256 r = _rand(account, blockNumber, salt) % PHI_PRECISION;

        // STEP 3: Is the random number within the probability range of chance?
        // The minimum that (total - chances) will be is 1, so therefore, if the
        // random number is 0, then the return value will be false.  In the
        // situation where this is a "1 in X" chance, "random" must be 0 in
        // order for the logical expression (below) to be true.
        unchecked {
            return r >= PHI_PRECISION - chances;
        }
    }
}
