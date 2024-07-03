// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.23;
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";
import "../Core.sol";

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

interface IGenft {}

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

contract NftController is GeniusCore, IERC1155Receiver {
    constructor() {
        _v2calendar = ICalendarAccess(GENIUS_CONTRACT_CALENDAR);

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
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v2
    ICalendarAccess internal immutable _v2calendar;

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
    event GenftReady(address indexed account, uint256 index, uint40 readyBlock);
    event GenftClaimed(address indexed account, uint256 index, uint256 genftId);
    // NOTE: no event is emitted if the end user's claim does not yield a GENFT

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

    event AbilityMinerUpgraded(address indexed powner, uint24 minerKey,
        uint64 genius, uint88 shares);

    event AbilityMinerCancel(
        address indexed powner,
        uint24 minerKey,
        uint64 genius,
        uint16 promiseDays,
        uint8 shareFlags,
        uint88 shares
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
        // TODO: Research that specifying 2x higher than PHI_PRECISION will end-
        // up giving the user double the chances to receive any of the other
        // non-common rarities.
        //
        // TODO: Also, this will need to be documented for future GENFT authors
        // to understand this part...
        uint96 chances;
        uint32 weight;
        uint40 salt;
        uint40 claimedOn;
// TODO: remove this if it remains
        uint8 unused;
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

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    modifier onlyGeniusContracts {
// TODO:
// Other Genius contracts that will likely have access:
//
//      1. Royalty Receiver
//      2. Auctions
//      3. Calendar
//      4. Miners

        if (msg.sender != GENIUS_CONTRACT_COLLATERAL_AUCTIONS
//            && msg.sender !=
//            && msg.sender != GENIUS_CONTRACT_MINERS
        ) {
            revert EUnauthorized();
        }

        _;
    }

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
    function burnGenft(address account, uint256 id) external onlyGeniusContracts {
// TODO: does this even need to be non-reentrant?
// TODO: consider renaming interface so that it is less ambiguous between a
// GENFT (Genius Edition NFT) and the Genius Edition NFT Contract.  Wait.  They
// are the same, linguistically, right?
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
    function setReserved(address _edition, uint256 _reserved)
        external onlyGrantor
    {
// TODO: have the 'new edition' function set reserved data -- for da future :D
// This way, when the Grantor sets a new edition's data, they also are able to
// set the Reserved data at the time that the 'new edition' is create.
//
//        if (msg.sender != _v2genius.grantor()) {
//            revert EUnauthorized();
//        }

        if (editionStorage[_edition].startTime == 0) {
            revert EEditionNotFound();
        }

        editionStorage[_edition].reserved = uint216(_reserved);
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    // GENIUS V1 SUPPORT!
    /**
     * @dev For compatibility with v1 RRC and Editions contracts, only!
     */
// TODO: test this
    function currentEdition() external view returns(StandardEdition memory oe) {
        address current = _latestEdition;
        oe = StandardEdition({
            editionAddress: current,
            id: 2,//VERSION,
            startTime: editionStorage[current].startTime
        });
    }

// TODO: if we deploy a new RRC and editions contract, then we do not need this
    /**
     * @dev Necessary to support the Genius v1 style Royalty Receiver Contract
     */
    function currentEditionAddress() external view returns(address edition) {
        edition = _latestEdition;
    }

    /**
     * @dev Mint's a Genius NFT that can later be claimed.  If the latest
     * edition is the NULL address, then this function is still permitted to add
     * Claims to the user's storage for a future time when there is a new and
     * active edition :)
     * @param _packed packed data
     * @return claim data about when their GENFT will be ready
     */
    function mintNft(address _recipient, PackedMintNft calldata _packed)
        external nonReentrant returns(ClaimStorage memory claim)
    {
// TODO: does this need to be nonReentrant?
        /**
        @dev we should order these by the most likely contract to call this function first for short circuiting.
        @dev alternatively having a router contract that handles the logic of which contract to call this function.
         */

        // ^-- I completely agree with this.

// TODO: gas optimization
// Is it faster to have a bool memory array and do if (!authorized[CONTRACT]) revert EUnauthorized(); ?
        if (
// TODO: verify that ONLY the addresses that call mintNft are within this condition
            msg.sender != GENIUS_CONTRACT_AUCTIONS &&
            msg.sender != GENIUS_CONTRACT_CALENDAR &&
            msg.sender != GENIUS_CONTRACT_MINERS &&
            msg.sender != GENIUS_CONTRACT_VAULT &&
            msg.sender != GENIUS_CONTRACT_TOKEN &&
            msg.sender != GENIUS_CONTRACT_REWARDS
        ) {
            revert EUnauthorized();
        }

        if (_packed.salt == 0) {
            revert EInvalidSalt();
        }

        // STEP 1: calculate the weight if necessary
// TODO: may be better to specify weight as uint32 from the start.  Research
// this and put code with the more economic gas.
        uint256 weight;
        if (_packed.weight != 0) {
            if (_packed.mode == MODE_GENIUS) {
                // Step 1: Get the Share Rate (cached)
                DayShare memory ds = _dayShare;
                if (currentGeniusDay() > ds.day) {
                    ds.day = uint24(currentGeniusDay());
                    ds.shareRate = _v2miners.shareRate();
                    _dayShare = ds;
                }

                // Step 2: Convert the Genius amount to Shares.  Of course, this
                // is merely an estimate, and that is OK.  The Shares amount
                // is passed to the Calendar's Weighting system to get the
                // latest weight by Shares.
// TODO: inspect CCC policy for this...
// TODO: consider using the _v2vault.geniusWeight (or {weight}) since the mode is for the
// GENIUS weight!
                weight = _v2calendar.shareWeight(_packed.weight
                    * SHARE_PRECISION / ds.shareRate);
            }
            else if (_packed.mode == MODE_SHARES) {
// TODO: inspect CCC policy for this... consider using {weight} since I believe that is
// the name of the function anyways =X
                weight = _v2calendar.shareWeight(_packed.weight);
            }
            else {
                // For any other mode, we will just assume that the weight was
                // pre-calculated :)
                weight = _packed.weight;
            }
        }

        // STEP 2: create the claim
        unchecked {
            claim = ClaimStorage({
                // This claim will be ready in ~30 seconds (2 blocks from now)
                // for Ethereum.  For different chains that have shorter/longer
                // block target times, this time will of course be different :)
                readyBlock: uint40(block.number + GENFT_READY_BLOCKS),
                chances: _packed.chances,
                weight: uint32(weight),
                salt: _packed.salt,
                claimedOn: 0,
                unused: 0
            });

            claimStorage[_recipient].push(claim);
            emit GenftReady(msg.sender, claimStorage[_recipient].length - 1,
                claim.readyBlock);
        }
    }

    /**
     * @notice The DAPP must be aware of how many `deadClaims` are passed since
     * too many `deadClaims` will result in wasted gas rebates.
     * @dev Checks a claim for a specific Claim index.  Also marks that index
     * as having been read previously.  This way, the end user can save gas when
     * they decide to use claimAllNfts() :D
     * @param index of the GENFT Claim storage to claim the user's GENFT
     * @param deadClaims are GENFT Claim storage indexes that the user wants to
     * discard for a gas rebate.
     */
// TODO: give the option to delete an index, too
// 'deadClaims' will be deleted.
    function claimNft(uint256 index, uint256[] calldata deadClaims)
        external oneClaimProcessPerBlock nonReentrant returns(uint256 genftId)
    {
        address latest = _latestEdition;
        if (latest == address(0)) {
            revert ENoEditionsAvailable();
        }

        // STEP 1: load and validate the claim
// TODO: do we cache the claim?  will that save gas?
        ClaimStorage memory claim = claimStorage[msg.sender][index];
        _validateClaim(claim, true);

// TODO: if we do this state variable, then do we even need to modify this
// function with nonReentrant?
        // STEP 2: update the last block that any NFT was claimed by the user
        lastClaimBlock[msg.sender] = block.number;

        // STEP 3: see if the user received a random GENFT! :)
// TODO: how about make a batch claim?  then the 0 for salt (3rd parameter, below)
// can increment...

        if (claim.readyBlock > block.number - 256) {
            genftId = _processClaimToMint(claim, latest, 0);

            // STEP 4: update the claim so it is not used again
            claimStorage[msg.sender][index].claimedOn = uint40(block.timestamp);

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

            if (genftId != 0) {
                emit GenftClaimed(msg.sender, index, genftId);
            }
        }
// TODO: nothing because the claim expired :(
// Revert saying that the claim expired.  (Do not recreate the claim)
        else {
            // If the Claim's ready block is over 256 blocks ago, then we will
            // have to reset the claim's ready block.
            claimStorage[msg.sender][index].readyBlock
                = uint40(block.number + GENFT_READY_BLOCKS);
// TODO: rename this
            emit GenftReady(
                msg.sender,
                index,
                uint40(block.number + GENFT_READY_BLOCKS)
            );
        }

        // FINALLY: if there are dead claims to use for a gas refund, get to it!
        if (deadClaims.length != 0) {
            uint256 i;
            do {
                delete claimStorage[msg.sender][deadClaims[i]];
                unchecked { ++i; }
            } while (i < deadClaims.length);
        }
    }

    /**
     * @dev Checks *all* available claim data and mints NFTs when lucky :)
     */
    function claimAllNfts()
        external oneClaimProcessPerBlock nonReentrant
        returns(uint256[] memory genftId)
    {
// TODO: allow the user to specify dead claims...?
        address latest = _latestEdition;
        if (latest == address(0)) {
            revert ENoEditionsAvailable();
        }

// TODO: if we do this state variable, then do we even need to modify this
// function with nonReentrant?
        // STEP 1: update the last block that any NFT was claimed by the user
        lastClaimBlock[msg.sender] = block.number;

// TODO: is there a possible way to save gas by using different storage?


// TODO: when we claim all, we must increment the salt so thattttt,
// so that people can claim a shitload per transaction.

        // STEP 2: if there are no claims, then revert with the generic Claim(s)
        // Do(es) Not Exist error.
        uint256 numClaims = claimStorage[msg.sender].length;
        if (numClaims == 0) {
            revert EClaimDoesNotExist();
        }

        uint256 i;
        do {
            // STEP 3: load and validate the claim
// TODO: do we cache the claim?  will that save gas?
            ClaimStorage memory claim = claimStorage[msg.sender][i];
            if (!_validateClaim(claim, false)) {
                genftId[i] = 0;
                unchecked { ++i; }
                continue;
            }

            // STEP 4: see if the user received a random GENFT! :)
            genftId[i] = _processClaimToMint(claim, latest, i);
            unchecked { ++i; }
        } while(i < numClaims);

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
        delete claimStorage[msg.sender];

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
    }

    /**
     * @dev Handles the receipt of a single ERC1155 token type. This function is
     * called at the end of a `safeTransferFrom` after the balance has been updated.
     *
     * NOTE: To accept the transfer, this must return
     * `bytes4(keccak256("onERC1155Received(address,address,uint256,uint256,bytes)"))`
     * (i.e. 0xf23a6e61, or its own function selector).
     *
     * @param operator The address which initiated the transfer (i.e. msg.sender)
     * @param from The address which previously owned the token
     * @param id The ID of the token being transferred
     * @param value The amount of tokens being transferred
     * @param data Additional data with no specified format
     * @return `bytes4(keccak256("onERC1155Received(address,address,uint256,uint256,bytes)"))` if transfer is allowed
     */
    function onERC1155Received(
        address operator,
        address from,
        uint256 id,
        uint256 value,
        bytes calldata data
    ) external pure override returns(bytes4) {
        return IERC1155Receiver.onERC1155Received.selector;
    }

    /**
     * @dev Handles the receipt of a multiple ERC1155 token types. This function
     * is called at the end of a `safeBatchTransferFrom` after the balances have
     * been updated.
     *
     * NOTE: To accept the transfer(s), this must return
     * `bytes4(keccak256("onERC1155BatchReceived(address,address,uint256[],uint256[],bytes)"))`
     * (i.e. 0xbc197c81, or its own function selector).
     *
     * @param operator The address which initiated the batch transfer (i.e. msg.sender)
     * @param from The address which previously owned the token
     * @param ids An array containing ids of each token being transferred (order and length must match values array)
     * @param values An array containing amounts of each token being transferred (order and length must match ids array)
     * @param data Additional data with no specified format
     * @return `bytes4(keccak256("onERC1155BatchReceived(address,address,uint256[],uint256[],bytes)"))` if transfer is allowed
     */
    function onERC1155BatchReceived(
        address operator,
        address from,
        uint256[] calldata ids,
        uint256[] calldata values,
        bytes calldata data
    ) external pure override returns(bytes4) {
        return IERC1155Receiver.onERC1155BatchReceived.selector;
    }

    /**
     * @dev See {IERC165-supportsInterface}.
     */
    function supportsInterface(bytes4 interfaceId)
        public
        view
        virtual
        override
        returns(bool)
    {
        return interfaceId == type(IERC1155).interfaceId;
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
     * @notice Cancels a Miner
     * @param minerKey of the owner's Miner
     * @param genftIds must be <= 2 IDs
     * @param amounts must be a sum of 2
     */
    function cancelMiner(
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
                unused: 0
            })
        );

        // STEP 2: Ability Rules
        //
        //  1. The miner must exist and have NOT been Proof of Exodus
        //
        if (miner.state & MINER_STATE_EXODUS != 0 || miner.promiseDays == 0) {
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
    function upgradeToAdvanced(uint256 minerKey, uint256 genftId) external {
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
                unused: 0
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
     * @notice Ability Template
     * @param minerKey of the owner's Miner
     * @param genftId to burn as ability cost
     */
    function abilityTemplate(uint256 minerKey, uint256 genftId) external {
        // STEP 1: phrase target and effect

        // STEP 2: Ability Rules
        //
        //  1.

        // STEP 3: accept the ability cost

        // FINALLY: log the ability result
    }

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
     * @dev will revert one of the many errors if there is an issue with the
     * user's claim.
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
        if (claim.claimedOn > 0) {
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
            try IGenftAccess(latestEdition).mint(
                msg.sender,
// TODO: what if the end user waits too long to claim their GENFTs???  it appears
// that only 1 hour of blocks is saved for Ethereum, and that's going to be much
// less for Binance and others...
                _rand(msg.sender, claim.readyBlock - 1, salt + PHI_NPOW_2),
                _rand(msg.sender, claim.readyBlock - 1, salt + PHI_NPOW_3)
            ) returns(uint256 id) {
                genftId = id;
            }
            catch {
                // Upon failing to mint the expected Version 2 parameters,
                // use the legacy GENFT Version 1 minting parameters.  The extra
                // parameter specifies a quantity of 1 GENFTs to mint.
// TODO: test that minting the first edition works, and test that minting future
// editions will work using the new format within 'try' (above).
                (genftId,,) = IGenftAccess(latestEdition).mint(
                    msg.sender, 1,
                    _rand(msg.sender, claim.readyBlock - 1, salt + PHI_NPOW_2),
                    _rand(msg.sender, claim.readyBlock - 1, salt + PHI_NPOW_3)
                );
            }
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
 * @dev You tell the function the "probability" that something will happen, and
 * this function tells you if it happened :)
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
        if (weight > 0) {
            chances = chances * weight / PREMIUM_PRECISION;
        }

// TODO: how can we "carry over" the total to increase the chances of minting
// something that is more rare?  Possibly: we could return the value of the
// random number, and the underlying code can know that if the number is less
// than PHI_PRECISION, then it failed.  And if the number is > PHI_PRECISION,
// then there's a "multiple" to increase the end user's changes of minting a
// more rare GENFT...
        if (chances >= PHI_PRECISION) {
            return true;
        }

        // NOTE: beyond this point, chances < total, and therefore, it is not
        // possible for chances to be equal to or greater than total, resulting
        // in an overflow.

        // STEP 2: Find a random number between 0 and the total.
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
