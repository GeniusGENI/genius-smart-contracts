// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155Receiver.sol";
import "./EditionAbstract.sol";

error ErrorNullAddress();
error ErrorNotGrantor();
error ErrorNotGenius();
error ErrorNotAllowed();
error ErrorEditionIndex();

interface IGenius {
    function oaBeneficiary() external view returns (address);
    function oaGrantor() external view returns (address);
}

contract Genft is IERC1155Receiver, ReentrancyGuard {
    // Events
    event NewEdition(
        address indexed newEditionAddress,
        uint256 indexed editionId,
        uint256 launchTime
    );

    // Penalty Counter Precision: 10 ** 12
    uint256 internal constant PENALTY_COUNTER_PRECISION = 1000000000000;
// TODO V2: I believe PHI_PRECISION is not used anywhere,
//    uint256 public constant PHI_PRECISION = 10**27;
// TODO V2: therefore, add PHI to signal "this is Genius"
    uint256 public constant PHI = 1618033988749894848204586834;

    struct Edition {
        address editionAddress;
        uint56 id;
        uint40 startTime;
    }

// TODO V2: set the initial values for editionList / editionIds based on the
// sanitized data from the Genius v1 GENFT Controller contract.
    mapping(uint256 => Edition) public editionList;
// TODO V2: do we really need this? refactor plz?
    mapping(address => uint256) public editionIds;
// TODO V2: do we really need this? refactor plz?
    uint256 _editionCounter;

    address public geniAddress;
    address public minersAddress;
    address public stabilityAddress;
    address public auctionAddress;
    address public calendarAddress;

    IGenius _geniContract;

    Edition public currentEdition;
    // TODO V2: these variables will only be available for V2.  This helps save
    // a lot of gas :)
    address public currentEditionAddress;

    EditionAbstract public currentEditionContract;

    // mapping variable to check if the _recipient received a NFT in current
    // block with the same "salt" for the hash.  The value stored in this
    // mapping is the salt used.
    mapping(address => mapping(uint256 => uint256)) public oneUserSaltPerBlock;

    constructor(
        address _geniAddress,
        address _auctionAddress,
        address _calendarAddress,
        address _minersAddress,
        address _stabilityAddress,
    ) {
        if (
            _geniAddress == address(0) ||
            _auctionAddress == address(0) ||
            _calendarAddress == address(0) ||
            _minersAddress == address(0) ||
            _stabilityAddress == address(0) ||
        ) {
            revert ErrorNullAddress();
        }

        geniAddress = _geniAddress;
        minersAddress = _minersAddress;
        auctionAddress = _auctionAddress;
        calendarAddress = _calendarAddress;
        stabilityAddress = _stabilityAddress;

        _geniContract = IGenius(_geniAddress);
    }

    /**
     * @dev allows only Genius contracts
     */
// TODO V2: this is only used once.  do we really need it?
    modifier onlyGenius() {
        if (
            msg.sender != auctionAddress &&
            msg.sender != calendarAddress &&
            msg.sender != geniAddress &&
            msg.sender != minersAddress &&
            msg.sender != stabilityAddress
        ) {
            revert ErrorNotGenius();
        }
        _;
    }

    /**
     * @notice add a new edition
     * @dev called by only owner, edition id starts from 1
     * @param _newEditionAddress address of a new edition
     */
    function newEdition(address _newEditionAddress) external nonReentrant {
        if (_newEditionAddress == address(0)) revert ErrorNullAddress();
        // TODO V2:
        // Revert if the new edition is the same as the old edition.
        if (msg.sender != _geniContract.oaGrantor()) {
            revert ErrorNotGrantor();
        }

// TODO V2: this can be majorly refactored.  When adding a new edition,
// All we need to do is 1) add it to the mapping, and 2) add it to a historical
// and sequential record of all GENFT editions ever created.
        _editionCounter++;
        Edition memory _newEdition = Edition({
            editionAddress: _newEditionAddress,
            id: uint56(_editionCounter),
            startTime: uint40(block.timestamp)
        });

        if (address(currentEditionContract) != address(0)) {
            currentEditionContract.setExpired(block.timestamp);
        }

        currentEdition = _newEdition;
        // TODO V2: save the current edition address for easier and tx cost-
        // efficient access.
        currentEditionAddress = _newEditionAddress;
        currentEditionContract = EditionAbstract(_newEditionAddress);
        editionIds[_newEditionAddress] = _editionCounter;
        editionList[_editionCounter] = _newEdition;

        emit NewEdition(_newEditionAddress, _editionCounter, block.timestamp);
    }

// TODO V2: we need a function that will "expel" an edition.  This will be
// useful for editions that were launched and happen to have a SERIOUS issue
// with the contract, or vulnerability.  Here's the process:
//
// Step 1A: is it the latest edition? then pop it off!
// Step 1B: ...so that the latest edition is set to the prior edition.

// TODO V2: let's have a function that handles "transfers" :)

    /**
     * @notice mint NFT with salt
     * @dev called by only owner
     * @param _recipient address of a new edition
     * @param _salt salt for randomization
     */
    function mintNft(
        address _recipient,
        uint256 _salt
    ) external onlyGenius nonReentrant returns (uint256) {
        // TODO V2:
        // perhaps we should just NOT allow a salt of 0 to be used?
        // we can throw a revert message... and hopefully this will help
        // developers while they are developing!
        if (oneUserSaltPerBlock[_recipient][block.number] == _salt) {
            return 0;
        }
        oneUserSaltPerBlock[_recipient][block.number] = _salt;

        unchecked {
        // STEP 1: use the random function to get a random number
        // (copy it over from Auction.sol) -- start with _nextSalt++.
        uint256 rx = _random(_recipient, _salt++);

        // STEP 2: get a second number by using the random number function
        // by passing the first random number as the nonce.  Use _nextSalt++.
        uint256 ry = _random(_recipient, _salt++);

        // STEP 3: call the edition's "public mint" function, which will
        // use random number 1 and 2 to select the card from the 2-dimensional
        // mapping that is found within the Edition.
        // NOTE: r1 and r2 should be restricted with MAX values
        // because they occur overflow when generating tokenId within edition's mint function
        // determine how to generate token id from r1 and r2 within edition's mint function
        (uint256 tokenId, uint8 r, uint8 v) = currentEditionContract.mint(
            _recipient, 1, rx, ry);

        return tokenId;
        } // end unchecked
    }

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

    /**
     * @dev getter to edition by index given
     * @param index must be > 0
     * @return Edition struct
     */
    function getEditionByIndex(uint256 index) external view returns (Edition memory) {
        if (index == 0) {
            revert ErrorEditionIndex();
        }
        return editionList[index];
    }

    /**
     * @dev getter to eidtion by address given
     * @param editionAddress edition NFT contract address
     * @return Edition struct
     */
    function getEditionByAddress(address editionAddress) external view returns (Edition memory) {
        uint256 index = editionIds[editionAddress];
        if (index == 0) {
            revert ErrorEditionIndex();
        }
        return editionList[index];
    }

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
     * @dev getter to next edition index
     * @return next edition index
     */
    function nextIndex() external view returns (uint256) {
        return _editionCounter + 1;
    }

// TODO V2:
// Need a function to determine if a contract address was a prior GENFT address.
// This will allow GENFTs to have "long lasting" permissions, such as allowing a
// Miner to be transferred within or without a GENFT.
}
