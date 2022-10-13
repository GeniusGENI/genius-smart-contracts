// SPDX-License-Identifier: MIT

pragma solidity 0.8.4;

import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/token/ERC721/ERC721.sol";

contract PromiseDaysNFT is ERC721, Ownable {

    string public baseUri;
    uint256 public tokenCounter;
    address public minersAddress;

    constructor(address _minersAddress) ERC721("4444", "4444") {
        baseUri = "ipfs://xxxxxxxxxxxxxxxxxxxxxxxxxxxxx/";
        tokenCounter = 0;
        minersAddress = _minersAddress;
    }

    function mint(address recipient) external payable {
        require(msg.sender == minersAddress, "M");
        _safeMint(recipient, tokenCounter);
        tokenCounter += 1;
    }

    function setBaseUri(string memory _baseUri) external onlyOwner {
        baseUri = _baseUri;
    }
}
