// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "./EditionAbstract.sol";

contract Edition001 is EditionAbstract {
    constructor()
        EditionAbstract("Genius NFT Edition 001-2022q4", "GNFT-001", "1")
    {}

    function mint(address to, uint256 tokenId) public override onlyOwner {
        super.mint(to, tokenId);
        _safeMint(to, tokenId);
    }
}
