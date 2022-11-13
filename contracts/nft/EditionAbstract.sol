// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155URIStorage.sol";
import "@openzeppelin/contracts/token/ERC1155/extensions/ERC1155Supply.sol";
import "@openzeppelin/contracts/utils/cryptography/draft-EIP712.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

abstract contract EditionAbstract is EIP712, ERC1155Supply, ERC1155URIStorage, Ownable {
    uint256 internal constant PHI_PRECISION = 10**27;
    uint256[] public tokenIds;
    string _name;
    string _symbol;
    string _version;
    address public gnftAddress;
    mapping(uint256 => mapping(uint256 => uint256)) public coordsToTokenId;
    mapping(uint256 => uint256) public tokenIdToCoordX;
    mapping(uint256 => uint256) public tokenIdToCoordY;
    constructor(
        string memory name_,
        string memory symbol_,
        string memory version_
    ) EIP712(name_, version_) {
        name = name_;
        symbol = symbol_;
        version = version_;
    }

    /**
     * @notice name revealed on NFT market places 
     * @dev public function
     * @return name
     */
    function name() public view returns(string memory) {
        return _name;
    }

    /**
     * @notice symbol revealed on NFT market places 
     * @dev public function
     * @return symbol
     */
    function symbol() public view returns(string memory) {
        return _symbol;
    }

    /**
     * @dev version used for EIP712
     * @return version
     */
    function version() public view returns(string memory) {
        return _version;
    }

    /**
     * @notice mint ERC1155 token
     * @dev virtual function, should be overriden in the implementation contract
     * @param to receiver of the token
     * @param quantity of the token
     * @param rx X-coordination random number
     * @param ry Y-coordination random number
     */
    function mint(address to, uint256 quantity, uint256 rx, uint256 ry) public virtual {
    }

    // The following functions are overrides required by Solidity.

    function _afterTokenTransfer(
        address from,
        address to,
        uint256 tokenId
    ) internal override(ERC1155Supply) {
        super._afterTokenTransfer(from, to, tokenId);
    }

    function tokenURI(uint256 tokenId)
        public
        view
        override(ERC1155Supply)
        returns (string memory)
    {
        return super.tokenURI(tokenId);
    }

    function _burn(uint256 tokenId) internal override(ERC1155Supply) {
        super._burn(tokenId);
    }
}
