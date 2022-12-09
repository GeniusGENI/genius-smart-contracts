// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155URIStorage.sol";
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Supply.sol";
import "@openzeppelin/contracts/utils/cryptography/draft-EIP712.sol";
import "@openzeppelin/contracts/utils/Strings.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";

abstract contract EditionAbstract is EIP712, ERC1155Supply, ERC1155URIStorage {
    using Strings for uint256;

    error ErrorNotAllowed();
    error ErrorNullAddress();

    // Events
    /**
     * @dev emit when calling mint function, only by Gnft contract
     * @param to account to mint nft
     * @param tokenId token id
     * @param quantity amount of the token minted
     * @param rarity rarity
     * @param variety variety
     */
    event Mint(
        address indexed to,
        uint256 tokenId,
        uint256 quantity,
        uint8 rarity,
        uint8 variety
    );

    /**
     * Common Edition Constants
     */
    uint256 public constant ULTIMATE_TOKEN_ID = 2**255 - 1;
    uint256 public constant BOOSTER_TOKEN_ID = 2**255 - 2;

    /**
     * Common Edition Variables
     */
    uint256 internal constant PHI_PRECISION = 10**27;
    uint256[] public tokenIds;
    string _name;
    string _symbol;
    string _version;
    address public gnftAddress;
    address public geniAddress;
    string private _baseUri;
    address private _owner;

    // total amount minted
    uint256 mintCount;
    // rarity from token id
    mapping(uint256 => uint8) public tokenToRarity;
    // variety from token id
    mapping(uint256 => uint8) public tokenToVariety;
    // token id used
    mapping(uint256 => bool) public usedTokenId;
    // total amount of nft minted from rarity and variety
    mapping(uint8 => mapping(uint8 => uint256)) public cardCount;

    constructor(
        string memory name_,
        string memory symbol_,
        string memory version_,
        string memory baseUri_
    ) EIP712(name_, version_) ERC1155(baseUri_) {
        _name = name_;
        _symbol = symbol_;
        _version = version_;

        // NOTE: baseURI format is as following:
        // Format: "ipfs://CID/"
        // Example: "ipfs://JGkARStQ5yBXgyfG2ZH3Jby8w6BgQmTRCQF5TrfB2hPjrD/"
        _setBaseURI(baseUri_);
        _baseUri = baseUri_;
        _owner = msg.sender;
    }

    /**
     * @notice name revealed on NFT market places
     * @dev public function
     * @return name
     */
    function name() public view returns (string memory) {
        return _name;
    }

    /**
     * @notice symbol revealed on NFT market places
     * @dev public function
     * @return symbol
     */
    function symbol() public view returns (string memory) {
        return _symbol;
    }

    /**
     * @dev version used for EIP712
     * @return version
     */
    function version() public view returns (string memory) {
        return _version;
    }

    /**
     * @dev the number of edition version
     * @return version
     */
    function editionVersion() public pure virtual returns (uint256);

    /**
     * @dev See {IERC1155MetadataURI-uri}.
     *
     * This implementation returns the same URI for *all* token types. It relies
     * on the token type ID substitution mechanism
     * https://eips.ethereum.org/EIPS/eip-1155#metadata[defined in the EIP].
     *
     * Clients calling this function must replace the `\{id\}` substring with the
     * actual token type ID.
     */
    function uri(uint256 tokenId)
        public
        view
        virtual
        override(ERC1155, ERC1155URIStorage)
        returns (string memory)
    {
        return ERC1155URIStorage.uri(tokenId);
    }

    /**
     * @dev adds a contractURI method to ERC1155 contract that
     * returns a URL for the storefront-level metadata for the edition contract.
     */
    function contractURI() external view returns (string memory) {
        // https://docs.opensea.io/docs/contract-level-metadata
        return string(abi.encodePacked(_baseUri, "metadata.json"));
    }

    /**
     * @dev getter to base URI
     * returns baseURI.
     */
    function baseURI() external view returns (string memory) {
        return _baseUri;
    }

    /**
     * @notice update base uri
     * @dev called by owner, changing new CID on IPFS
     * @param baseUri_ base uri in the format: ipfs://CID/
     */
    function setBaseURI(string memory baseUri_) external {
        if (msg.sender != _owner) {
            revert ErrorNotAllowed();
        }
        ERC1155._setURI(baseUri_);
        _setBaseURI(baseUri_);
        _baseUri = baseUri_;
    }

    /**
     * @notice mint ERC1155 token
     * @dev virtual function, should be overriden in the implementation contract
     * @param to receiver of the token
     * @param quantity of the token
     * @param rarityRand random for rarity
     * @param varietyRand random for variety
     */
    function mint(
        address to,
        uint256 quantity,
        uint256 rarityRand,
        uint256 varietyRand
    )
        public
        virtual
        returns (
            uint256,
            uint8,
            uint8
        )
    {}

    /**
     * @dev Hook that is called before any token transfer. This includes minting
     * and burning, as well as batched variants.
     *
     * The same hook is called on both single and batched variants. For single
     * transfers, the length of the `id` and `amount` arrays will be 1.
     *
     * Calling conditions (for each `id` and `amount` pair):
     *
     * - When `from` and `to` are both non-zero, `amount` of ``from``'s tokens
     * of token type `id` will be  transferred to `to`.
     * - When `from` is zero, `amount` tokens of token type `id` will be minted
     * for `to`.
     * - when `to` is zero, `amount` of ``from``'s tokens of token type `id`
     * will be burned.
     * - `from` and `to` are never both zero.
     * - `ids` and `amounts` have the same, non-zero length.
     *
     */
    function _beforeTokenTransfer(
        address operator,
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory amounts,
        bytes memory data
    ) internal override(ERC1155, ERC1155Supply) {
        ERC1155Supply._beforeTokenTransfer(
            operator,
            from,
            to,
            ids,
            amounts,
            data
        );
    }

    /**
     * @dev Hook that is called after any token transfer. This includes minting
     * and burning, as well as batched variants.
     *
     * The same hook is called on both single and batched variants. For single
     * transfers, the length of the `id` and `amount` arrays will be 1.
     *
     * Calling conditions (for each `id` and `amount` pair):
     *
     * - When `from` and `to` are both non-zero, `amount` of ``from``'s tokens
     * of token type `id` will be  transferred to `to`.
     * - When `from` is zero, `amount` tokens of token type `id` will be minted
     * for `to`.
     * - when `to` is zero, `amount` of ``from``'s tokens of token type `id`
     * will be burned.
     * - `from` and `to` are never both zero.
     * - `ids` and `amounts` have the same, non-zero length.
     *
     */
    function _afterTokenTransfer(
        address operator,
        address from,
        address to,
        uint256[] memory ids,
        uint256[] memory amounts,
        bytes memory data
    ) internal override(ERC1155) {}

    /**
     * @dev    Calculates a secure-ish random 256-bit number.
     * @param account address used to generate a random number
     * @param salt  when multiple random numbers are necessary, this is used
     *                to add some randomness.  This is important because within
     *                a single transaction, the random number will be exactly
     *                the same without this _salt.
     */
    function _random(address account, uint256 salt) internal view virtual returns (uint256) {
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
