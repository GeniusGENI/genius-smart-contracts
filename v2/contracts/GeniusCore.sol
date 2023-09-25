// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";


// TODO: Allan, you stated that this should be an 'abstract'.  Can you show me
// what you mean by implementing that here?
contract GeniusCore is ReentrancyGuard {
    uint8 public constant VERSION = 2;
    uint256 public constant PHI = 1618033988749894848204586834;
}
