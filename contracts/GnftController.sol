// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022. All Rights Reserved.
pragma solidity 0.8.4;

import "@openzeppelin/contracts/security/ReentrancyGuard.sol";
import "./nft/GnftEdition.sol";

interface IGenius {
}

interface IMiners {
}

interface IStability {
}

contract GnftController is ReentrancyGuard {

    address public geniAddress;
    // IGenius public geniContract;

    address public minersAddress;
    // IMiners public minersContract;

    address public stabilityAddress;
    // IStability public stabilityContract;

    constructor(address _geniAddress, address _minersAddress, address _stabilityAddress) {
        geniAddress = _geniAddress;
        minerAddress = _minersAddress;
        stabilityAddress = _stabilityAddress;
    }

}
