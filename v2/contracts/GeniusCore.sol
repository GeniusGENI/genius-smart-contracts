// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2023. All Rights Reserved.
pragma solidity ^0.8.4;
import "@openzeppelin/contracts/security/ReentrancyGuard.sol";


/**
 *  DEVELOPER NOTE:
 *
 *  This file acts as a "Private Library" for all Genius functionality shared between contracts.  Most information is
 *  also acceptable for GeniusLib.sol; however, keep in mind that the purpose of GeniusLib.sol is to be public
 *  information for other community developers.  Therefore, functionality that will not be exposed to communities
 *  developers--such as Migrations, contract development state, deployment-specific items, etc.--will only exist in this
 *  document.
 *
 *  Read all comments below to learn by example.
 *
 *  NAMING CONVENSIONS ARE IMPORTANT.  Follow all naming conventions by example and discuss with the team as necessary.
 *
 *  Also, the only constants that should ever be modified have a "TODO" comment.
 */

// Possible Genius Contract Environments
uint256 constant ENV_HARDHAT = 0;
uint256 constant ENV_TESTNET = 1;
uint256 constant ENV_MAINNET = 2;


/**
 *  Genius v1 Contracts
 *
 *  Source:
 *  https://www.gleipnirsecurity.com/_files/ugd/a4dd88_02edf4a4aeef4e6d950db85175488ebb.pdf
 */
address constant V1_GENIUS_NFT_CONTROLLER_CONTRACT = 0x4444444444329C1eC1E8e5aC8903d183F91f3A3f;
address constant V1_GENIUS_AUCTION_CONTRACT = 0x4444445594EE5DeF125A9a30C9962dB911f24444;
address constant V1_GENIUS_CALENDAR_CONTRACT = 0x44444489FA9588870d4e06003B516d54A2af4444;
// Previously named "StabilityPool.sol"
address constant V1_GENIUS_COLLATERAL_VAULT_CONTRACT = 0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444;
address constant V1_GENIUS_TOKEN_CONTRACT = 0x444444444444C1a66F394025Ac839A535246FCc8;
// NOTE: the Hexodus contract may be upgraded!  it may just fizzle
address constant V1_GENIUS_HEXODUS_CONTRACT = 0x3692DAb89BC1F77c9FD4D42F6a69E858f5da5555;
address constant V1_GENIUS_MINERS_CONTRACT = 0x4444444ffA9bD8AF854Ea4E353756b06472F4444;
// Previously named "Penalty.sol"
address constant V1_GENIUS_PREMIUM_CONTRACT = 0x44444444444FBb03DDee0cce1B8191d0A64BC5Ee;


/**
 *  Genius v2 Contracts
 *
 *  These are the contract addresses that are not exposed to community developers via GeniusLib.sol.
 */
// TODO: update with a vanity address -- this is null because it is currently unknown.
address constant GENIUS_MIGRATION_CONTRACT = address(0);


/**
 *  Genius v2 State Constants
 */

// TODO: changing this value will (should) change the behavior of all tests, contract constructors, etc.
uint256 constant GENIUS_ENVIRONMENT = ENV_HARDHAT;


// TODO: Allan, you stated that this should be an 'abstract'.  Can you show me
// what you mean by implementing that here?
abstract contract GeniusCore is ReentrancyGuard {
    uint8 public constant VERSION = 2;
    uint256 public constant PHI_PRECISION = 1000000000000000000000000000;
    uint256 public constant PHI = 1618033988749894848204586834;
    uint256 public constant PHI_NPOW_1 = 618033988749894848204586834;
    uint256 public constant PHI_NPOW_2 = 381966011250105151795413165;
    uint256 public constant PHI_NPOW_3 = 236067977499789696409173668;
    uint256 public constant PHI_NPOW_4 = 145898033750315455386239496;
    uint256 public constant PHI_NPOW_5 = 90169943749474241022934171;
    uint256 public constant PENALTY_COUNTER_PRECISION = 1000000000000;
    uint256 public constant MAX_AUCTION_MINER_INDEX = 2**16 - 1;
    uint256 public constant DEADLINE = 0x7fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

}
