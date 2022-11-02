// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "@openzeppelin/contracts/access/AccessControl.sol";
import "./nft/GnftEdition.sol";

error ExpiredEdition(uint256 passedTime);
error InvalidEdition(); 

interface IGenius {
    function setGnftContract(address gnftAddress) external;
}

interface IMiners {
}

interface IStability {
}

contract GnftController is ReentrancyGuard, AccessControl {

    /// @dev constants to represent roles
    bytes32 public constant OWNER_ROLE = keccak256("OWNER_ROLE");
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant GAO_ROLE = keccak256("GAO_ROLE");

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
        
        _grantRole(OWNER_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(GAO_ROLE, msg.sender);

        IGenius(_geniAddress).setGnftContract(address(this));
    }

    function newEdition(address _newEditionAddress) external onlyRole(GAO_ROLE)  {
        //TODO we will implement newEdition according to the guid on Lucid chart
        Edition memory currentEdition = getCurrentEdition();
        uint256 p = block.timestamp - currentEdition.startTime;
        if( p < 90 days) {
            revert ExpiredEdition({passedTime: p});
        }

        currentEdition = Edition({
            editionAddress: _newEditionAddress,
            startTime: block.timestamp
        });
        
        editionList.push(currentEdition);
        currentEditionIndex = editionList.length;
    }

    function getCurrentEdition() public view returns (Edition memory) {
        if(currentEditionIndex == 0) {
            revert InvalidEdition();
        }
        return editionList[currentEditionIndex - 1];
    }
}
