// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "./GnftEdition.sol";

contract GnftEdition001 is GnftEdition {
    using Counters for Counters.Counter;
    Counters.Counter private _tokenIdCounter;
    constructor() GnftEdition("Genius NFT", "GNFT-001", "1") {}

    function safeMint(address to) public override onlyOwner {
        uint256 tokenId = _tokenIdCounter.current();
        _tokenIdCounter.increment();
        _safeMint(to, tokenId);
    }

}
