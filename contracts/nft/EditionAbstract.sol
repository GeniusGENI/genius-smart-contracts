// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
//import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155URIStorage.sol";
//import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Supply.sol";
import "@openzeppelin/contracts/utils/cryptography/draft-EIP712.sol";
import "@openzeppelin/contracts/utils/Strings.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC1155/IERC1155.sol";

import "./erc1155enu/token/ERC1155/base/ERC1155Base.sol";
import "./erc1155enu/token/ERC1155/enumerable/ERC1155Enumerable.sol";
import "./erc1155enu/token/ERC1155/metadata/ERC1155Metadata.sol";
import {IERC165, ERC165, ERC165Storage} from "./erc1155enu/introspection/ERC165.sol";

abstract contract EditionAbstract is
    EIP712,
    ERC165,
    ERC1155Base,
    ERC1155Metadata,
    ERC1155Enumerable
{
    using Strings for uint256;
    using ERC165Storage for ERC165Storage.Layout;
    error ErrorNotAllowed();
    error ErrorNullAddress();

    // Events
    /**
     * @dev emit when calling mint function, only by Gnft contract
     * @param to account to mint nft
     * @param tokenId token id, must a number > 0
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
    uint256 public immutable LAUNCH_TIMESTAMP;
    /**
     * Common Edition Variables
     */
    uint256 internal constant PHI_PRECISION = 10**27;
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
    // total amount of nft minted from rarity and variety
    mapping(uint8 => mapping(uint8 => uint256)) public cardCount;

    constructor(
        string memory name_,
        string memory symbol_,
        string memory version_,
        string memory baseUri_
    ) EIP712(name_, version_) {
        _name = name_;
        _symbol = symbol_;
        _version = version_;

        // NOTE: baseURI format is as following:
        // Format: "ipfs://CID/"
        // Example: "ipfs://JGkARStQ5yBXgyfG2ZH3Jby8w6BgQmTRCQF5TrfB2hPjrD/"
        _setBaseURI(baseUri_);
        _baseUri = baseUri_;
        _owner = msg.sender;

        ERC165Storage.layout().setSupportedInterface(
            type(IERC165).interfaceId,
            true
        );
        ERC165Storage.layout().setSupportedInterface(
            type(IERC1155).interfaceId,
            true
        );
        LAUNCH_TIMESTAMP = block.timestamp;
    }

    /**
     * @dev adds a contractURI virtual method to ERC1155 contract that
     * returns a URL for the storefront-level metadata for the edition contract.
     */
    function contractURI() external pure virtual returns (string memory) {
        // TODO: $PRODUCTION_CID must be replaced before launching this contract.
        // set $PRODUCTION_CID to the location of the NFT creative visual assets
        return "ipfs://$PRODUCTION_CID/storefront.json";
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
     * @dev adds a contractURI method to ERC1155 contract that
     * returns a URL for the storefront-level metadata for the edition contract.
     */
    function contractURI() external pure virtual returns (string memory) {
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
    ) internal override(ERC1155BaseInternal, ERC1155EnumerableInternal) {
        ERC1155EnumerableInternal._beforeTokenTransfer(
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
     * @dev   Calculates a secure-ish random 256-bit number for GENFTs.
     *        These are the motivations and purposes behind each parameter to
     *        calculate the random number:
     *
     *        1. salt: each function that initially invokes the first
     *           _probability / _random functions will originate with its own
     *           unique 'salt'.  This is to ensure that when multiple functions
     *           are called by the EOA within the same transaction, the EOA will
     *           have equally-random chances to yield a completely different
     *           GENFT.  The block timestamp is added to salt to make it more
     *           difficult for an end user to predict which GENFT they'll mint.
     *
     *        2. blockhash: the only EOAs that can reasonably use this to their
     *           advantage without adding significant costs for the transaction,
     *           such as the capital required to create a miner with a weight of
     *           1 or greater, are EOAs that run the function to "claim" their
     *           sacrifie tokens and EOAs that run the function to summarize
     *           a Genius Calendar period.  That is because these functions have
     *           a 100% chance to mint a GENFT.
     *
     *           However, the "claim" function can only be run once per EOA that
     *           participated in the Genius Sacrifice Event.  Therefore, this
     *           will not be useful for the EOA, even if they have the ability
     *           to influence the block hash.  See: https://sacrifice.to
     *
     *           In regards to the Calendar summarize functions, the EOA cannot
     *           waste time figuring out their best chances because if they are
     *           not the first EOA to run the function, then they lose the
     *           ability to run the function for the day/period.
     *
     *           For every other function, the EOA is prevented from spamming
     *           these functions not only from the blockchain's gas fee, but
     *           spam is additional prevented because every other function
     *           has one of the following qualities:
     *              a. It is a "first-come, first-to-benefit" function, e.g. the
     *                 functions to claimAuction, releaseShares, etc.
     *              b. The function is necessary for "cleaning up" or updating
     *                 Genius' environment, active shares, etc., and therefore,
     *                 the EOA should be rewarded as they wish.
     *              c. The EOA had to have input something of value to the
     *                 network, i.e. they had to put up a significant, non-dust
     *                 amount of GENI capital, which ultimately benefitted the
     *                 Genius end users.
     *
     *           Therefore, if it is worth it for the EOA to exert the position-
     *           ing and effort to influence random numbers for their purpose,
     *           then this action is also not guaranteed, and its repeated
     *           action is designed to benefit the Genius end user.  Since the
     *           purpose of GENFTs is purely as collectibles and *not* for
     *           significant financial value, it is perfectly acceptable for
     *           EOAs to "game" the possibilities of yielding the GENFT that
     *           they desire.
     *
     *        3. account: used so that different EOAs running the same GENFT
     *           minting functions within the same block will not generate the
     *           same GENFTs.  Likewise, if different accounts are unpacking
     *           booster/ultimate packs within the same transaction, this will
     *           ensure that the end users do not unpack the same GENFTs.
     *
     *        Finally, it should be noted that the GENFT controller prevents
     *        EOAs from minting GENFTs or unpacking to mint multiple GENFTs
     *        within the same block.  This is done to prevent the end user
     *        from duplicating multiple copies of the same GENFTs.
     *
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
