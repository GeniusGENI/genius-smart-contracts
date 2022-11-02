// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/cryptography/draft-EIP712.sol";

abstract contract EditionAbstract is ERC721, Ownable, EIP712 {
    uint256[] public tokenIds;

    constructor(
        string memory _name,
        string memory _symbol,
        string memory _version
    ) ERC721(_name, _symbol) EIP712(_name, _version) {}

    function mint(address to, uint256 tokenId) public virtual {
        tokenIds.push(tokenId);
    }

    // The following functions are overrides required by Solidity.

    function _afterTokenTransfer(
        address from,
        address to,
        uint256 tokenId
    ) internal override(ERC721) {
        super._afterTokenTransfer(from, to, tokenId);
    }
}
