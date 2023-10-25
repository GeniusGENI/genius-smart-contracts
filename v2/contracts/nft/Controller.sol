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

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract NftController is GeniusCore, IERC1155Receiver {
    constructor() {
        /**
         * @dev need V1_GENIUS_EDITION_CONTRACT and V1_GENIUS_EDITION (where do I hardcode the struct?)
         */

        editions.push(V1_GENIUS_CONTRACT_NFT_001_EDITION);

        // TODO: set editionStorage to edition from v1
        // editionStorage[V1_GENIUS_EDITION_CONTRACT] = ;
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     *
     *
     **************************************************************************/

    // Genius v2
    IGenftAccess public currentEdition;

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
        uint40 startTime;
        uint216 reserved;
// TODO: what about saving the packs address? =X
// Should there be a way to get additional contract addresses from Editions :(
// ADDRESS: what about the PACKS address?  Sheitttt....
     }

// TODO: perhaps this should be in an Genius Edition NFT Abstract? o.O
    struct ClaimStorage {
// TODO: is this sufficient?  If block time is 1 second, this will last a really
// long time :D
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
// TODO: remove this if it remains unused...?
        uint48 unused;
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
// TODO: removing...
//    mapping(address => mapping(uint256 => uint256)) public oneUserSaltPerBlock;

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
     * @param _newEditionAddress address of a new edition
    */
    function newEdition(address _newEdition) external onlyGrantor {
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
            reserved: 0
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
        if (_edition == address(0)) {
            revert ENullAddress();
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
    function currentEditionAddress() external view returns(address edition) {
        edition = _latestEdition;
    }

    /***************************************************************************
     *
     * Public Function Parameter Call-data -- Memory Data Structures
     *
     * NOTE: any packed function parameter structures for functions within this
     * Library are declared above the function, itself.  Public structures that
     * Are used within the Genius smart contracts are defined here, below.
     *
     **************************************************************************/

// TODO: move this to GeniusLib, right? :D
    struct PackedMintNft {
        uint96 chances;
// TODO: read comments carefully about mode 0!  It may be removed in the future...
        // Mode = 0 when the weight was pre-calculated by the function caller.
        //      , This value will only be supplied if the Miner's contract is
        //      , able to calculate the weight without doing a CCC.
        // Mode = 1 means the caller is requesting the contract to calculate the
        //      , ultimate resulting weight by using the `weight` value as the
        //      , Miner's Genius amount.
        // Mode = 2 means the caller requests this contract to calculate the
        //      , ultimate resulting weight by using the `weight` value as the
        //      , Miner's amount of Shares.
        uint8 mode;
        // the weight is the number of principal or shares
        uint88 weight;
// TODO: now that we are grabbing a block hash for a future block, do we need to even supply a salt?
// or can those be pre-determined?
        uint40 salt;
    }

    /**
     * @dev Mint's a Genius NFT that can later be claimed
     * @param _recipient address of a new edition
     * @param _salt salt for randomization
     * @return claim data about when their GENFT will be ready
     */
    function mintNft(address _recipient, PackedMintNft calldata _packed)
        external returns(ClaimStorage memory claim)
    {
// TODO: non re-entrant?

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
        if (_packed.mode == 1) {
            // Calculate the weight based on the Miner's Genius
// TODO: implement
//            _packed.weight = _v2premium.minerWeight(_packed.weight);
        }
        else if (_packed.mode == 2) {
// TODO: implement
//            _packed.weight = v2premium.minerWeightByShares(_packed.weight);
        }

        // STEP 2: create the claim
        unchecked {
            claim = ClaimStorage({
                // This claim will be ready in 30 seconds (2 blocks from now)
                readyBlock: uint40(block.number + GENFT_READY_BLOCKS),
                chances: _packed.chances,
                weight: uint32(_packed.weight),
                salt: _packed.salt,
                unused: 0
            });
        }
        claimStorage[_recipient].push(claim);
    }

    function claimNft() external returns(uint256 genftId) {
// TODO: is there a possible way to save gas by using different storage?

        address latestEdition = _latestEdition;
        if (latestEdition == address(0)) {
            revert ENoEditionsAvailable();
        }

        // STEP 1: revert if the end user already claimed during this block OR
        // the upcoming claim isn't ready yet (must wait more blocks).  If we
        // are all good, then read the latest block number for when the random
        // number is ready :)

        // but if the end user already claimed during this block...
        if (block.number <= lastClaimBlock[msg.sender]) {
            revert EOnlyClaimOncePerBlock();
        }

        // Load now to save the poor chap some gas for trying to claim multiple
        // times <3
        ClaimStorage memory cs = claimStorage[msg.sender][0];

        // ...OR if the blockchain hasn't reached the block to where the NFT
        // will be ready to be possibly minted...
        if (block.number < cs.readyBlock) {
// TODO: only allow the user to claim once per block.  If the current block
// number is the same as the most recent block, then STOP the user! :)
            revert EClaimNotReady();
        }

        // STEP 2: update the last block that an NFT was claimed by the user
        lastClaimBlock[msg.sender] = block.number;

        // STEP 3: see if the user received a random GENFT! :)
        if (
            probability(msg.sender, cs.readyBlock, cs.chances, PHI_PRECISION,
                cs.weight, cs.salt)
        ) {
            // STEP 4: they did!  Mint it! :)  In regards to "unchecked",
            // the addition (below) intentionally overloads the salt value.
            unchecked {
            try IGenftAccess(latestEdition).mint(
                msg.sender,
                rand(msg.sender, cs.readyBlock, cs.salt + PHI_NPOW_2),
                rand(msg.sender, cs.readyBlock, cs.salt + PHI_NPOW_3)
            ) returns(uint256 id) {
                genftId = id;
            }
            catch {
                // Upon failing to mint the expected Version 2 parameters,
                // use the legacy GENFT Version 1 minting parameters.
// TODO: with solidity, is there a way to ignore other values in the return tuple?
// Asking because we do not need to be concerned with the last 2 parameters any more...
                uint8 r;
                uint8 v;
                (genftId, r, v) = IGenftAccess(latestEdition).mint(
                        msg.sender, 1,
                        rand(msg.sender, cs.readyBlock, cs.salt + PHI_NPOW_2),
                        rand(msg.sender, cs.readyBlock, cs.salt + PHI_NPOW_3)
                    );
            }
            } // end unchecked
        }

        // FINALLY: Delete the user's Claim; we will never need this again!
        uint256 length = claimStorage[msg.sender].length;
        if (length > 1) {
            unchecked {
            claimStorage[msg.sender][0] = claimStorage[msg.sender][length - 1];
            } // end unchecked
        }
        claimStorage[msg.sender].pop();
// TODO: ---^
// TODO: does this method of deleting save any gas at all???  Or do we need a different
// strategy to delete/save gas?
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
