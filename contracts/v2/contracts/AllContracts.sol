// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.23;

/*******************************************************************************
 *
 * @notice ORIGINAL GENIUS CONTRACTS ("OG")
 *
 * Source:
 * https://www.gleipnirsecurity.com/_files/ugd/a4dd88_02edf4a4aeef4e6d950db85175488ebb.pdf
 *
 ******************************************************************************/

address constant V1_GENIUS_CONTRACT_AUCTIONS = 0xCf7Ed3AccA5a467e9e704C703E8D87F634fB0Fc9;
address constant V1_GENIUS_CONTRACT_CALENDAR = 0xDc64a140Aa3E981100a9becA4E685f962f0cF6C9;
// Previously named "StabilityPool.sol"
address constant V1_GENIUS_CONTRACT_MINERS = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
address constant V1_GENIUS_CONTRACT_NFT_CONTROLLER = 0x2279B7A0a67DB372996a5FaB50D91eAA73d2eBe6;
address constant V1_GENIUS_CONTRACT_NFT_001_EDITION = 0x0001196f33963B1e3A93836887a8080dF3888888;
address constant V1_GENIUS_CONTRACT_NFT_001_PACKS = address(0);
// Previously named "Penalty.sol"
address constant V1_GENIUS_CONTRACT_PREMIUM = 0x44444444444FBb03DDee0cce1B8191d0A64BC5Ee;
address constant V1_GENIUS_CONTRACT_TOKEN = 0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512;
address constant V1_GENIUS_CONTRACT_VAULT = 0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444;

/*******************************************************************************
 *
 * GENIUS UPGRADE CONTRACTS
 *
 ******************************************************************************/

address constant GENIUS_CONTRACT_AUCTIONS = 0x4ed7c70F96B99c776995fB64377f0d4aB3B0e1C1;
address constant GENIUS_CONTRACT_CALENDAR = 0x09635F643e140090A9A8Dcd712eD6285858ceBef;
address constant GENIUS_CONTRACT_COLLATERAL_AUCTIONS = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
address constant GENIUS_CONTRACT_GIFT_TOKEN = 0xc5a5C42992dECbae36851359345FE25997F5C42d;
//address constant GENIUS_CONTRACT_COLLATERAL_AUCTION = address(0);
address constant GENIUS_CONTRACT_LEGACY = 0x5FbDB2315678afecb367f032d93F642f64180aa3;
address constant GENIUS_CONTRACT_MINERS = 0x67d269191c92Caf3cD7723F116c85e6E9bf55933;
address constant GENIUS_CONTRACT_NFT_CONTROLLER = 0x67d269191c92Caf3cD7723F116c85e6E9bf55933;
// This *only* refers to the Genius NFT First Edition (v2)
address constant GENIUS_CONTRACT_NFT_EDITION = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
address constant GENIUS_CONTRACT_NFT_ROYALTIES = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
address constant GENIUS_CONTRACT_REWARDS = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
address constant GENIUS_CONTRACT_TOKEN = 0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f;
address constant GENIUS_CONTRACT_VAULT = 0x4A679253410272dd5232B3Ff7cF5dbB88f295319;

// TODO: this will be set to the Migration contract -- remove this TODO before
// publicizing this Genius Library source code.
address constant GENIUS_CONTRACT_EXODUS = address(0);
