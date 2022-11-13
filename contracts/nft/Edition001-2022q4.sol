// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "./EditionAbstract.sol";

contract Edition001 is EditionAbstract {

    uint256 constant MAX_MINT_X_SIZE = 10**9;
    constructor(address _gnftAddress)
        EditionAbstract("Genius NFT Edition 001-2022q4", "GNFT-001", "1")
    {
        require(_gnftAddress != address(0), "u");
        gnftAddress = _gnftAddress;
    }

    /**
     * @notice mint ERC1155 token
     * @dev virtual function, should be overriden in the implementation contract
     * should be called only by Gnft contract
     * @param to receiver of the token
     * @param quantity of the token
     * @param rx X-coordination random number
     * @param ry Y-coordination random number
     */
    function mint(address to, uint256 quantity, uint256 rx, uint256 ry) public override returns(uint256) {
        require(msg.sender == gnftAddress, "u");
        // determine token id
        uint256 tokenId = _genTokenId(rx, ry);
        coordsToTokenId[rx][ry] = tokenId;
        tokenIdToCoordX[tokenId] = rx;
        tokenIdToCoordY[tokenId] = ry;
        tokenIds.push(tokenId);
        _mint(to, tokenId, quantity, "0x00");
        return tokenId;
    }

    /**
     * @notice generates token id from rx and ry
     * @dev private function
     * @param rx x-coordination
     * @param ry y-coordination
     * @return token id
    */
    function _genTokenId(uint256 rx, uint256 ry) private view returns(uint256) {
        return rx * MAX_MINT_X_SIZE + ry;
    }

    function burn(address from, uint256 tokenId, uint256 amount) external {
        _burn(from, tokenId, amount);
    }
}
