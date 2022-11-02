// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

import "./nft/EditionAbstract.sol";

error LiveEdition(uint256 passedTime);

interface IGenius {
    function setGnftContract(address gnftAddress) external;
}

interface IMiners {}

interface IStability {}

contract Gnft is ReentrancyGuard, Ownable {
    struct Edition {
        address editionAddress;
        uint256 startTime;
    }

    Edition[] public editionList;

    mapping(uint256 => Edition) public tokenEditionInfo;

    address public geniAddress;
    // IGenius public geniContract;

    address public minersAddress;
    // IMiners public minersContract;

    address public stabilityAddress;
    // IStability public stabilityContract;

    Edition public currentEdition;

    constructor(
        address _geniAddress,
        address _minersAddress,
        address _stabilityAddress
    ) {
        geniAddress = _geniAddress;
        minersAddress = _minersAddress;
        stabilityAddress = _stabilityAddress;

        IGenius(_geniAddress).setGnftContract(address(this));
    }

    function newEdition(address _newEditionAddress) external onlyOwner {
        //TODO we will implement newEdition according to the guid on Lucid chart
        uint256 p = block.timestamp - currentEdition.startTime;
        if (p < 90 days) {
            revert LiveEdition({passedTime: p});
        }

        Edition memory _newEdition = Edition({
            editionAddress: _newEditionAddress,
            startTime: block.timestamp
        });
        currentEdition = _newEdition;
        editionList.push(currentEdition);
    }

    function emergencyUpdateEdition(address _newEditionAddress)
        external
        onlyOwner
    {
        currentEdition.editionAddress = _newEditionAddress;
        currentEdition.startTime = block.timestamp;
    }

    function mintNft(address _recipient) external onlyOwner {
        // Generate random number for token Id
        uint256 tokenId = _random(type(uint256).max);
        tokenEditionInfo[tokenId] = currentEdition;
        EditionAbstract(currentEdition.editionAddress).mint(
            _recipient,
            tokenId
        );
    }

    function nftEdition(uint256 tokenId)
        external
        view
        returns (Edition memory)
    {
        return tokenEditionInfo[tokenId];
    }

    /// @dev calculates a random number between 0 - number
    function _random(uint256 number) internal view returns (uint256) {
        return
            uint256(
                keccak256(
                    abi.encodePacked(
                        block.timestamp,
                        block.difficulty,
                        msg.sender
                    )
                )
            ) % number;
    }
}
