// SPDX-License-Identifier: UNLICENSED
// Genius is NOT LICENSED FOR COPYING.
// Genius (C) 2022-2024. All Rights Reserved.
pragma solidity 0.8.26;

/*******************************************************************************
 *
 * @notice ORIGINAL GENIUS CONTRACTS ("OG")
 *
 * Source:
 * https://www.gleipnirsecurity.com/_files/ugd/a4dd88_02edf4a4aeef4e6d950db85175488ebb.pdf
 *
 * TODO: source is gone :( where else can it be posted?
 *
 ******************************************************************************/

address constant V1_GENIUS_CONTRACT_AUCTIONS = 0x4444445594EE5DeF125A9a30C9962dB911f24444;
address constant V1_GENIUS_CONTRACT_CALENDAR = 0x44444489FA9588870d4e06003B516d54A2af4444;
// Previously named "StabilityPool.sol"
address constant V1_GENIUS_CONTRACT_MINERS = 0x4444444ffA9bD8AF854Ea4E353756b06472F4444;
address constant V1_GENIUS_CONTRACT_NFT_CONTROLLER = 0x4444444444329C1eC1E8e5aC8903d183F91f3A3f;
address constant V1_GENIUS_CONTRACT_NFT_001_EDITION = 0x0001196f33963B1e3A93836887a8080dF3888888;
// TODO: remove this if it is still unused
address constant V1_GENIUS_CONTRACT_NFT_001_PACKS = address(0);
// Previously named "Penalty.sol"
address constant V1_GENIUS_CONTRACT_PREMIUM = 0x44444444444FBb03DDee0cce1B8191d0A64BC5Ee;
address constant V1_GENIUS_CONTRACT_TOKEN = 0x444444444444C1a66F394025Ac839A535246FCc8;
address constant V1_GENIUS_CONTRACT_VAULT = 0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444;
// TODO: Going to need this...
address constant V1_GENIUS_CONTRACT_NFT_ROYALTIES = address(0);

/*******************************************************************************
 *
 * GENIUS UPGRADE CONTRACTS
 *
 ******************************************************************************/

address constant GENIUS_CONTRACT_AUCTIONS = address(0);
address constant GENIUS_CONTRACT_CALENDAR = address(0);
address constant GENIUS_CONTRACT_COLLATERAL_AUCTIONS = address(0);
address constant GENIUS_CONTRACT_GIFT_TOKEN = address(0);
//address constant GENIUS_CONTRACT_COLLATERAL_AUCTION = address(0);
address constant GENIUS_CONTRACT_LEGACY = 0xAAC1abdb4fB7a91a0e2E036dFacC45F708ed6a39;
address constant GENIUS_CONTRACT_MINERS = address(0);
address constant GENIUS_CONTRACT_NFT_CONTROLLER = address(0);
// This *only* refers to the Genius NFT First Edition (v2)
address constant GENIUS_CONTRACT_NFT_EDITION = address(0);
// This is the Royalty Receiver Contract
address constant GENIUS_CONTRACT_NFT_ROYALTIES = address(0);
address constant GENIUS_CONTRACT_REWARDS = address(0);
address constant GENIUS_CONTRACT_TOKEN = address(0);
address constant GENIUS_CONTRACT_TRUST = address(0);
address constant GENIUS_CONTRACT_VAULT = address(0);

// TODO: this will be set to the Migration contract -- remove this TODO before
// publicizing this Genius Library source code.
address constant GENIUS_CONTRACT_EXODUS = address(0);
