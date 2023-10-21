// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;

import "../GeniusCore.sol";
import "../GeniusLib.sol";
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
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

error ErrorNullAddress();
error ErrorNotGrantor();
error ErrorNotGenius();
error ErrorNotAllowed();
error ErrorEditionIndex();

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

 interface IGenius {
    function oaBeneficiary() external view returns (address);
    function oaGrantor() external view returns (address);
}

/*******************************************************************************
 *
 *
 * CONTRACT IMPLEMENTATION
 *
 *
 ******************************************************************************/

contract GenftController is GeniusCore, IERC1155Receiver {
    constructor() {
        // TODO: Set contracts from GeniusLib
        // Set version 2 contracts
        GeniusLib.checkForGenius(GENIUS_AUCTION_CONTRACT);
        GeniusLib.checkForGenius(GENIUS_CALENDAR_CONTRACT);
        GeniusLib.checkForGenius(GENIUS_MINERS_CONTRACT);
        GeniusLib.checkForGenius(GENIUS_STABILITY_CONTRACT);

        _v2genius = IGeniusPublic(GENIUS_TOKEN_CONTRACT);
        /**
        @dev need V1_GENIUS_EDITION_CONTRACT and V1_GENIUS_EDITION (where do I hardcode the struct?)
         */
        historicalEditions.push(V1_GENIUS_EDITION_CONTRACT);
        // TODO: set editionStorage to edition from v1
        // editionStorage[V1_GENIUS_EDITION_CONTRACT] = ;
    }

    /***************************************************************************
     *
     *
     * GENIUS CONTRACTS
     * TODO: remove this comment line after reading: append name with v1/v2
     *
     *
     **************************************************************************/

    // Genius v2
    IGeniusPublic public immutable _v2genius;
    IGenftEdition public currentEditionContract;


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
    event NewEdition(
        address indexed editionAddress, 
        uint40 timestamp
    );

    /***************************************************************************
     *
     *
     * Storage Data Structs
     *
     *
     **************************************************************************/
     struct EditionStorage {
        address editionAddress;
        uint40 startTime;
        uint56 reserved;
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
    address[] public historicalEditions;

    mapping(address => EditionStorage) public editionStorage;

    
    // mapping variable to check if the _recipient received a NFT in current
    // block with the same "salt" for the hash.  The value stored in this
    // mapping is the salt used.
    mapping(address => mapping(uint256 => uint256)) public oneUserSaltPerBlock;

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

    uint256 internal maxAgeToExpel = 60 days;

    /***************************************************************************
     *
     *
     * Cache Data Structs
     *
     *
     **************************************************************************/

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
      * @dev expel editions
      * @dev called by only grantor
      * @param _editionAddress edition to expel
      */
    function expelEdition(address _editionAddress) external {
        if (msg.sender != _v2genius.oaGrantor()) {
            revert ErrorNotGrantor();
        }
        if (_editionAddress == address(0)) {
            revert ErrorNullAddress();
        }

        EditionStorage storage targetEdition = editionStorage[_editionAddress];

        if (targetEdition.editionAddress == address(0)) {
            revert EEditionNotFound();
        }
        if (block.timestamp - targetEdition.startTime > maxAgeToExpel) {
            revert EMaxExpelAge();
        }

        address[] memory editions = historicalEditions;
        uint256 editionsListLength = editions.length;
        uint256 lastEdition = editionsListLength - 1;
        address latestEditionAddress = editions[lastEdition];

        if (latestEditionAddress == _editionAddress) {
            currentEditionContract = IGenftEdition(editions[lastEdition - 1]);
            historicalEditions.pop();
        } else {
            uint256 targetEditionIndex;
            for (uint256 i; i < editionsListLength;) {
                if (editions[i] == _editionAddress) {
                    targetEditionIndex = i;
                    break;
                }
                unchecked {
                    ++i;
                }
            }
            
            historicalEditions[targetEditionIndex] = editions[lastEdition];
            historicalEditions.pop();
        }
        delete editionStorage[_editionAddress];
    }

    /**
     * @dev add a new edition
     * @dev called by only owner, edition id starts from 1
     * @param _newEditionAddress address of a new edition
    */
    function newEdition(address _newEditionAddress) external {
        if (_newEditionAddress == address(0)) {
            revert ErrorNullAddress();
        }
        address[] memory editions = historicalEditions;
        if (_newEditionAddress == editions[editions.length - 1]) {
            revert EEditionAddress();
        }
        if (msg.sender != _v2genius.oaGrantor()) {
            revert ErrorNotGrantor();
        }

        historicalEditions.push(_newEditionAddress);
        editionStorage[_newEditionAddress] = EditionStorage({
            editionAddress: _newEditionAddress,
            startTime: uint40(block.timestamp),
            reserved: 0
        });
        currentEditionContract = IGenftEdition(_newEditionAddress);
        emit NewEdition(_newEditionAddress, block.timestamp);
    }

    /**
     * @dev set reserved amount for an edition (id in v1)
     * @dev called by only owner
     * @param _editionAddress address of an edition
     * @param _reserved reserved id
    */
    function setReserved(address _editionAddress, uint256 _reserved)
        external
    {
        if (msg.sender != _v2genius.oaGrantor()) {
            revert ErrorNotGrantor();
        }
        if (_editionAddress == address(0)) {
            revert ErrorNotGrantor();
        }

        editionStorage[_editionAddress].reserved = uint56(_reserved);
    }

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/

    /**
    * @dev mint NFT with salt
    * @dev called by only owner
    * @param _recipient address of a new edition
    * @param _salt salt for randomization
    */
    function mintNft(
        address _recipient,
        uint256 _salt
    ) external returns (uint256) {
        /**
        @dev we should order these by the most likely contract to call this function first for short circuting.
        @dev alternatively having a router contract that handles the logic of which contract to call this function.
         */
        if (
            msg.sender != GENIUS_AUCTION_CONTRACT &&
            msg.sender != GENIUS_CALENDAR_CONTRACT &&
            msg.sender != GENIUS_MINERS_CONTRACT &&
            msg.sender != GENIUS_STABILITY_CONTRACT &&
            msg.sender != GENIUS_TOKEN_CONTRACT 
        ) {
            revert ErrorNotAllowed();
        }

        if (_salt == 0) {
            revert ESaltIsZero();
        }

        if (oneUserSaltPerBlock[_recipient][block.number] == _salt) {
            return 0;
        }

        oneUserSaltPerBlock[_recipient][block.number] = _salt;

        unchecked {
            // STEP 1: use the random function to get a random number
            // (copy it over from Auction.sol) -- start with _nextSalt++.
            uint256 rx = GeniusLib.random(_recipient, ++_salt);

            // STEP 2: get a second number by using the random number function
            // by passing the first random number as the nonce.  Use _nextSalt++.
            uint256 ry = GeniusLib.random(_recipient, ++_salt);

            // STEP 3: call the edition's "public mint" function, which will
            // use random number 1 and 2 to select the card from the 2-dimensional
            // mapping that is found within the Edition.
            // NOTE: r1 and r2 should be restricted with MAX values
            // because they occur overflow when generating tokenId within edition's mint function
            // determine how to generate token id from r1 and r2 within edition's mint function
            (uint256 tokenId, uint8 r, uint8 v) = currentEditionContract.mint(
                _recipient, 1, rx, ry);
            
            return tokenId;
        }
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
    ) external pure override returns (bytes4) {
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
    ) external pure override returns (bytes4) {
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
        returns (bool)
    {
        return
            interfaceId == type(IERC1155).interfaceId;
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
