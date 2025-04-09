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

address constant V1_GENIUS_CONTRACT_AUCTIONS = 0xCf7Ed3AccA5a467e9e704C703E8D87F634fB0Fc9;
address constant V1_GENIUS_CONTRACT_CALENDAR = 0xDc64a140Aa3E981100a9becA4E685f962f0cF6C9;
// Previously named "StabilityPool.sol"
address constant V1_GENIUS_CONTRACT_MINERS = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
address constant V1_GENIUS_CONTRACT_NFT_CONTROLLER = 0x2279B7A0a67DB372996a5FaB50D91eAA73d2eBe6;
address constant V1_GENIUS_CONTRACT_NFT_001_EDITION = 0x0001196f33963B1e3A93836887a8080dF3888888;
// TODO: remove this if it is still unused
address constant V1_GENIUS_CONTRACT_NFT_001_PACKS = address(0);
// Previously named "Penalty.sol"
address constant V1_GENIUS_CONTRACT_PREMIUM = 0x44444444444FBb03DDee0cce1B8191d0A64BC5Ee;
address constant V1_GENIUS_CONTRACT_TOKEN = 0xe7f1725E7734CE288F8367e1Bb143E90bb3F0512;
address constant V1_GENIUS_CONTRACT_VAULT = 0xDCA692d433Fe291ef72c84652Af2fe04DA4B4444;
// TODO: Going to need this...
address constant V1_GENIUS_CONTRACT_NFT_ROYALTIES = address(0);

/*******************************************************************************
 *
 * GENIUS UPGRADE CONTRACTS
 *
 ******************************************************************************/

address constant GENIUS_CONTRACT_AUCTIONS = 0x59b670e9fA9D0A427751Af201D676719a970857b;
address constant GENIUS_CONTRACT_CALENDAR = 0x8464135c8F25Da09e49BC8782676a84730C318bC;
address constant GENIUS_CONTRACT_COLLATERAL_AUCTIONS = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
address constant GENIUS_CONTRACT_GIFT_TOKEN = 0x057ef64E23666F000b34aE31332854aCBd1c8544;
//address constant GENIUS_CONTRACT_COLLATERAL_AUCTION = address(0);
address constant GENIUS_CONTRACT_LEGACY = 0x5FbDB2315678afecb367f032d93F642f64180aa3;
address constant GENIUS_CONTRACT_MINERS = 0x0116686E2291dbd5e317F47faDBFb43B599786Ef;
address constant GENIUS_CONTRACT_NFT_CONTROLLER = 0x7ef8E99980Da5bcEDcF7C10f41E55f759F6A174B;
// This *only* refers to the Genius NFT First Edition (v2)
address constant GENIUS_CONTRACT_NFT_EDITION = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
// This is the Royalty Receiver Contract
address constant GENIUS_CONTRACT_NFT_ROYALTIES = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
address constant GENIUS_CONTRACT_REWARDS = 0x0165878A594ca255338adfa4d48449f69242Eb8F;
address constant GENIUS_CONTRACT_TOKEN = 0x72bb9c7ffbE2Ed234e53bc64862DdA6d9fFF333b;
address constant GENIUS_CONTRACT_TRUST = 0x6BdBb69660E6849b98e8C524d266a0005D3655F7;
address constant GENIUS_CONTRACT_VAULT = 0xbdEd0D2bf404bdcBa897a74E6657f1f12e5C6fb6;

// TODO: this will be set to the Migration contract -- remove this TODO before
// publicizing this Genius Library source code.
address constant GENIUS_CONTRACT_EXODUS = address(0);
