// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

import "./nft/EditionAbstract.sol";

error LiveEdition(uint256 passedTime);
error InvalidEdition();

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

    address public geniAddress;
    // IGenius public geniContract;

    address public minersAddress;
    // IMiners public minersContract;

    address public stabilityAddress;
    // IStability public stabilityContract;

    Edition currentEdition;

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

    function mintNft(address _recipient) external {}

    function nftEdition(address _owner, uint256 tokenId) external view {
        //TODO identify edition address,
    }
}
