// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";
import "../GeniusCore.sol";

/*******************************************************************************
 *
 * GenftController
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
        _v2premium = IPremiumAccess(GENIUS_CONTRACT_PREMIUM);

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
    IPremiumAccess internal immutable _v2premium;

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
 * ALSO TODO: move edition abstract and other files from genft-editions to
 * ./v2/contracts/nft -- ok? :D  Maybe StandardMint.sol and such should be there...
 * we have "GeniusAccess", but it should be replaced with GeniusLib.sol.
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
        if (msg.sender != _v2genius.grantor()) {
            revert EUnauthorized();
        }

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
            id: VERSION,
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
        /**
        @dev we should order these by the most likely contract to call this function first for short circuiting.
        @dev alternatively having a router contract that handles the logic of which contract to call this function.
         */

        // ^-- I completely agree with this.

        if (
// TODO: verify that ONLY the addresses that call mintNft are within this condition
            msg.sender != GENIUS_CONTRACT_AUCTION &&
            msg.sender != GENIUS_CONTRACT_CALENDAR &&
            msg.sender != GENIUS_CONTRACT_MINERS &&
            msg.sender != GENIUS_CONTRACT_COLLATERAL_VAULT &&
            msg.sender != GENIUS_CONTRACT_TOKEN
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
        if (_packed.mode == 1) {
            // Calculate the weight based on the Miner's Genius
            weight = _v2premium.minerWeight(_packed.weight);
        }
        else if (_packed.mode == 2) {
// TODO: implement
//            weight = v2premium.minerWeightByShares(_packed.weight);
        }
        else {
            weight = _packed.weight;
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
        }
        claimStorage[_recipient].push(claim);
    }

    /**
     * @dev Checks a claim for a specific Claim index.  Also marks that index
     * as having been read previously.  This way, the end user can save gas when
     * they decide to use claimAllNfts() :D
     */
    function claimNft(uint256 index)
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
        genftId = _processClaimToMint(claim, latest, 0);

        // FINALLY: update the claim so it is not used again
        claimStorage[msg.sender][index].claimedOn = uint40(block.timestamp);

// TODO: how much gas is even saved when using this 'pop' method?  Because if
// the end user is going to save some gas by doing this, then we should give
// them some refund...
//        uint256 length = claimStorage[msg.sender].length;
//        if (length > 1) {
//            unchecked {
//            claimStorage[msg.sender][0] = claimStorage[msg.sender][length - 1];
//            } // end unchecked
//        }
//        claimStorage[msg.sender].pop();
    }

    /**
     * @dev Checks *all* available claim data and mints NFTs when lucky :)
     */
    function claimAllNfts()
        external oneClaimProcessPerBlock nonReentrant
        returns(uint256[] memory genftId)
    {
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
     * INTERNAL FUNCTIONALITY
     *
     *
     **************************************************************************/

    /**
     * @dev will revert one of the many errors if there is an issue with the
     * user's claim.
     * @param ClaimStorage the claim in question
     * @return bool whether or not the claim is valid.
     */
    function _validateClaim(ClaimStorage memory claim, bool die)
        internal returns(bool)
    {
        // STEP 1: if this claim does not exist, then `readyBlock` will be 0
        if (claim.readyBlock == 0) {
            if (die) {
                revert EClaimDoesNotExist();
            }
            else {
                return false;
            }
        }

        // STEP 2: has this claim already been claimed?
        if (claim.claimedOn > 0) {
            if (die) {
                revert EAlreadyClaimed();
            }
            else {
                return false;
            }
        }

        // STEP 3: have we reached the block where this claim is ready?
        if (block.number < claim.readyBlock) {
            if (die) {
                revert EClaimNotReady();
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
        if (
            probability(msg.sender, claim.readyBlock, claim.chances,
                PHI_PRECISION, claim.weight, salt)
        ) {
            // STEP 4: they did!  Mint it! :)  In regards to "unchecked",
            // the addition (below) intentionally overloads the salt value.
            unchecked {
            try IGenftAccess(latestEdition).mint(
                msg.sender,
                rand(msg.sender, claim.readyBlock, salt + PHI_NPOW_2),
                rand(msg.sender, claim.readyBlock, salt + PHI_NPOW_3)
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
                    rand(msg.sender, claim.readyBlock, salt + PHI_NPOW_2),
                    rand(msg.sender, claim.readyBlock, salt + PHI_NPOW_3)
                );
            }
            } // end unchecked
        }
        else {
            genftId = 0;
        }
    }

    /***************************************************************************
     *
     * PRIVATE FUNCTIONALITY -- Abstract Contracts ONLY!!!
     *
     * For abstract contracts, the private functionality will be within their
     * very own section.  If this contract is not abstract, do not implement
     * private functions, and remove this comment block!
     *
     **************************************************************************/
}
