// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;
/**
@dev
    - assumed that GeniusCore & GeniusLib will be top level imports
    - commented out as unimplemented

import "../GeniusCore.sol";
import "../GeniusLib.sol";
*/

/**
    * @dev we probably don't need this reentrancy guard, but it's here and in the functions that use it (for now).
 */
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "./EditionAbstract.sol";

import "hardhat/console.sol";

/*******************************************************************************
 *
 * Genft (NFT Controller)
 *
 * TODO Description: TBD
 *
 ******************************************************************************/
/**
    * @dev these errors are assumed to be private and not shown to the public, from v1 contract.
 */
error ErrorNullAddress();
error ErrorNotGrantor();
error ErrorNotGenius();
error ErrorNotAllowed();
error ErrorEditionIndex();
// new errors for v2
error ErrorEditionAddress();
error SaltIsZero();
error ErrorEditionNotFound();
error ErrorMaxExpelAge();

 interface IGenius {
    function oaBeneficiary() external view returns (address);
    function oaGrantor() external view returns (address);
}

// TODO: add GeniusCore, GeniusLib when implemented
contract Genft is IERC1155Receiver, ReentrancyGuard {
    constructor(
        address _geniAddress,
        address _auctionAddress,
        address _calendarAddress,
        address _minersAddress,
        address _stabilityAddress,
        address _editionAddressV1,
        EditionStorage memory _editionStorageV1
    ) {
        if (
            _geniAddress == address(0) ||
            _auctionAddress == address(0) ||
            _calendarAddress == address(0) ||
            _minersAddress == address(0) ||
            _stabilityAddress == address(0) ||
            _editionAddressV1 == address(0)
        ) {
            revert ErrorNullAddress();
        }

        geniAddressV2 = _geniAddress;
        minersAddressV2 = _minersAddress;
        stabilityAddressV2 = _auctionAddress;
        auctionAddressV2 = _calendarAddress;
        calendarAddressV2 = _stabilityAddress;

        _geniContract = IGenius(_geniAddress);

        historicalEditions.push(_editionAddressV1);
        editionStorage[_editionAddressV1] = _editionStorageV1;
    }

    // Genius v2 -- should be internal.  If you believe that any of these should
    // be public, discuss it with the team before changing the visibility.
    // TODO: Only during development will these contracts remain as public.  After
    // the QA phrase is complete, these contracts will become internal again.
    address public immutable geniAddressV2;
    address public immutable minersAddressV2;
    address public immutable stabilityAddressV2;
    address public immutable auctionAddressV2;
    address public immutable calendarAddressV2;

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
        address indexed newEditionAddress,
        uint256 indexed launchTime
    );

    /**
    @dev v2 - id field removed from Edition struct
     */
    struct EditionStorage {
        address editionAddress;
        uint40 startTime;
        uint56 reserved;
    }

    // Genius v1
    // TODO V2: set the initial values for editionList / editionIds based on the
    // sanitized data from the Genius v1 GENFT Controller contract.
    address[] public historicalEditions;
    mapping(address => EditionStorage) public editionStorage;

    // Genius v2
    // Edition public currentEdition;
    EditionAbstract public currentEditionContract;
    // TODO V2: these variables will only be available for V2.  This helps save
    // a lot of gas :)
    /**
        * @dev how/should is the above condition to be enforced? eg, If we are adding editions from v1 to seed this contract.
     */
    address public currentEditionAddress;
    uint256 public maxAgeToExpel = 60 days;

    // mapping variable to check if the _recipient received a NFT in current
    // block with the same "salt" for the hash.  The value stored in this
    // mapping is the salt used.
    mapping(address => mapping(uint256 => uint256)) public oneUserSaltPerBlock;

    // Genius v1
    /**
        * @dev should this be explicitly marked private or internal?
     */
    IGenius _geniContract;

    // Genius v2

    /***************************************************************************
     *
     *
     * GRANTOR OR CONTRACT PRIVILEGE FUNCTIONALITY
     *
     *
     **************************************************************************/

    // TODO V2: we need a function that will "expel" an edition.  This will be
    // useful for editions that were launched and happen to have a SERIOUS issue
    // with the contract, or vulnerability.  Here's the process:
    //
    // Step 1A: is it the latest edition? then pop it off!
    // Step 1B: ...so that the latest edition is set to the prior edition.

    // TODO V2: prune editions OUT OF THE CONTRACT.  This is important in case an
    // edition has been deployed and shown to be destructive to the ecosystem of
    // Genius or introduces any level of vulnerability to the Genius ecosystem.
    //
    // Rules:
    //      1. It *can* be the latest edition, but then the latest edition structure
    //          must be reverted to the prior edition.
    //      2. The edition cannot be older than 60 days. -- perhaps this variable
    //          can be changed in the future by the Grantor?


     /**
      * @dev expel editions
      * @dev called by only grantor
      * @param _editionAddress edition to expel
      */
    function expelEdition(address _editionAddress) external nonReentrant {
        if (msg.sender != _geniContract.oaGrantor()) revert ErrorNotGrantor();
        if (_editionAddress == address(0)) revert ErrorNullAddress();

        EditionStorage memory targetEdition = editionStorage[_editionAddress];

        if (targetEdition.editionAddress == address(0)) revert ErrorEditionNotFound();
        if (block.timestamp - targetEdition.startTime < maxAgeToExpel) revert ErrorMaxExpelAge();

        address[] memory editions = historicalEditions;

        uint256 editionsListLength = editions.length;
        uint256 lastEdition = editionsListLength - 1;
        address latestEditionAddress = editions[lastEdition];

        if (latestEditionAddress == _editionAddress) {
            /**
            @dev this will underflow if we are removing the first edition and there are no more editions.
            Assuming this state will not be possible as v2 will launch with an edition.
             */
            currentEditionAddress = editions[lastEdition - 1];
            currentEditionContract = EditionAbstract(currentEditionAddress);
            historicalEditions.pop();
        } else {
            /**
                @dev can we pass in the targetEditionIndex in the parameter? Should be able to get this from a frontend. Gas savings.
             */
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
            console.log(targetEditionIndex);
            historicalEditions[targetEditionIndex] = historicalEditions[lastEdition];
            historicalEditions.pop();
        }
        delete editionStorage[_editionAddress];
    }

    /**
     * @dev add a new edition
     * @dev called by only owner, edition id starts from 1
     * @param _newEditionAddress address of a new edition
    */
    function newEdition(address _newEditionAddress) external nonReentrant {
        if (_newEditionAddress == address(0)) revert ErrorNullAddress();
        if (_newEditionAddress == currentEditionAddress) revert ErrorEditionAddress();
        if (msg.sender != _geniContract.oaGrantor()) revert ErrorNotGrantor();

        historicalEditions.push(_newEditionAddress);
        editionStorage[_newEditionAddress] = EditionStorage({
            editionAddress: _newEditionAddress,
            startTime: uint40(block.timestamp),
            reserved: 0
        });
        currentEditionContract = EditionAbstract(_newEditionAddress);
        currentEditionAddress = _newEditionAddress;

        emit NewEdition(_newEditionAddress, block.timestamp);
    }

    // TODO V2: let's have a function that handles "transfers" :)

    /**
        @dev transfer handling - what functionality would this override have?
    */

    /**
    * @dev mint NFT with salt
    * @dev called by only owner
    * @param _recipient address of a new edition
    * @param _salt salt for randomization
    */
    function mintNft(
        address _recipient,
        uint256 _salt
    ) external nonReentrant returns (uint256) {
        /**
        @dev we should order these by the most likely contract to call this function first for short circuting.
         */
        if (
            msg.sender != auctionAddressV2 &&
            msg.sender != calendarAddressV2 &&
            msg.sender != geniAddressV2 &&
            msg.sender != minersAddressV2 &&
            msg.sender != stabilityAddressV2
        ) {
            revert ErrorNotGenius();
        }

        if (_salt == 0) revert SaltIsZero();

        uint256 cachedSalt = oneUserSaltPerBlock[_recipient][block.number];

        /**
            @dev is this necessary if we are reverting on salt == 0?

        if (cachedSalt == _salt) {
            return 0;
        }
        */
        cachedSalt = _salt;

        unchecked {
            // STEP 1: use the random function to get a random number
            // (copy it over from Auction.sol) -- start with _nextSalt++.
            uint256 rx = _random(_recipient, ++_salt);

            // STEP 2: get a second number by using the random number function
            // by passing the first random number as the nonce.  Use _nextSalt++.
            uint256 ry = _random(_recipient, ++_salt);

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
    

    /***************************************************************************
     *
     *
     * EXTERNAL FUNCTIONALITY for the user's interface
     *
     *
     **************************************************************************/
    
    // TODO: implement after discussion
    function setReserved(address _editionAddress, uint56 _reserved)
        external
    {
        if (msg.sender != _geniContract.oaGrantor()) revert ErrorNotGrantor();
        if (_editionAddress == address(0)) revert ErrorNullAddress();

        editionStorage[_editionAddress].reserved = _reserved;
    }

    /***************************************************************************
     *
     *
     * PUBLIC AND INTERNAL ACCESS FUNCTIONALITY for the user and this contract
     *
     *
     **************************************************************************/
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
        }
    }
}
