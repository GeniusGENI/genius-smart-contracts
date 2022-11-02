// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";

import "./nft/EditionAbstract.sol";

error LiveEdition(uint256 passedTime);
error InvalidEdition(); 

interface IGenius {
    function setGnftContract(address gnftAddress) external;
}

interface IMiners {
}

interface IStability {
}

contract Gnft is ReentrancyGuard {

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

    uint256 currentEditionIndex;

    constructor(address _geniAddress, address _minersAddress, address _stabilityAddress) {
        geniAddress = _geniAddress;
        minersAddress = _minersAddress;
        stabilityAddress = _stabilityAddress;

        IGenius(_geniAddress).setGnftContract(address(this));
    }

    function newEdition(address _newEditionAddress) external {
        //TODO we will implement newEdition according to the guid on Lucid chart
        Edition memory currentEdition = getCurrentEdition();
        uint256 p = block.timestamp - currentEdition.startTime;
        if (p < 90 days) {
            revert LiveEdition({passedTime: p});
        }

        currentEdition = Edition({
            editionAddress: _newEditionAddress,
            startTime: block.timestamp
        });
        
        editionList.push(currentEdition);
        currentEditionIndex = editionList.length;
    }

    function emergencyUpdateEdition(address _newEditionAddress) external {
        if (currentEditionIndex == 0) {
            revert InvalidEdition();
        }
        Edition storage currentEdition = editionList[currentEditionIndex];
        currentEdition.editionAddress = _newEditionAddress;
        currentEdition.startTime = block.timestamp;
    }

    function getCurrentEdition() public view returns (Edition memory) {
        if (currentEditionIndex == 0) {
            revert InvalidEdition();
        }
        return editionList[currentEditionIndex - 1];
    }

    function mintNft(address _recipient) external {
        
    }
    
    function nftEdition(address _owner, uint256 tokenId) view external {
        //TODO identify edition address, 
    }
}
