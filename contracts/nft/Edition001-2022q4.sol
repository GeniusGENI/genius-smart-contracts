// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "./EditionAbstract.sol";

contract Edition001 is EditionAbstract {
    using Counters for Counters.Counter;
    Counters.Counter private _tokenIdCounter;

    constructor()
        EditionAbstract("Genius NFT Edition 001-2022q4", "GNFT-001", "1")
    {}

    function mint(address to) public override onlyOwner {
        uint256 tokenId = _tokenIdCounter.current();
        _tokenIdCounter.increment();
        _safeMint(to, tokenId);
    }
}
