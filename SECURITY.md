# Security Policy

Genius is a smart-contract codebase. Please report suspected vulnerabilities privately and give the maintainers time to investigate.

## Preferred reporting channel

Use GitHub Private Vulnerability Reporting for this repository:

<https://github.com/GeniusGENI/genius-smart-contracts/security/advisories/new>

Do not report exploitable issues in public GitHub issues, pull requests, discussions, Telegram, Discord, X/Twitter, or other public community channels. Public channels are fine for non-sensitive questions, but they should not include exploit details, proof-of-concept code, private keys, transaction calldata, or addresses of affected users.

If the GitHub private report flow is unavailable, open a public issue that says only: `Please enable or check private vulnerability reporting for this repository.` Do not include vulnerability details in that issue.

## Supported code and versions

The current security review scope is:

| Area | In scope |
| --- | --- |
| Core Solidity contracts | `contracts/Genius.sol`, `contracts/Miners.sol`, `contracts/Calendar.sol`, `contracts/Auction.sol`, `contracts/StabilityPool.sol`, `contracts/Penalty.sol`, `contracts/Hexodus.sol`, `contracts/Utilities.sol` |
| NFT Solidity contracts | `contracts/nft/**` |
| Flattened contract artifacts | `Flattened-Genius.sol` when it corresponds to deployed or published source |
| Deployment and operational scripts | `scripts/**`, `hardhat.config.js`, `.env*.example`, `config.json`, and chain deployment configuration when they affect deployed behavior or key handling |
| Tests and tooling | `test/**`, `utils/**`, `package.json`, `yarn.lock`, and Hardhat build/test configuration where issues affect contract correctness or supply-chain safety |
| Public release tags | Published tags such as `genius-v1-mit` and historical deployment tags, to the extent they correspond to deployed or user-relevant contracts |

Reports about currently deployed Genius contracts are especially useful. Include the chain, contract address, block number, transaction hash, and source commit or tag when known.

Because smart contracts may be immutable once deployed, a valid finding may not always be fixable by patching the deployed bytecode. Remediation may involve a source patch, deployment-script change, migration guidance, UI/indexer mitigation, public advisory, monitoring rule, or community disclosure.

## High-value vulnerability classes

Please report any issue that could reasonably lead to one of the following:

- Unauthorized minting, burning, transfer, lock, unlock, or release of GENI.
- Incorrect supply accounting, burned supply accounting, locked supply accounting, miner reward shares, share-rate updates, penalties, auction settlement, stability-pool accounting, or Hexodus behavior.
- Bypass of Merkle claim validation, duplicate claims, unauthorized claim redirection, or claim amount manipulation.
- Unauthorized use of privileged one-time setters, deployment initialization, OA grantor/beneficiary changes, contract-address wiring, or cross-contract authorization.
- Reentrancy, callback, ERC20/ERC1155 receiver, approval, permit/signature, or external-call behavior that changes balances or accounting unexpectedly.
- Miner lifecycle issues: early end, late end, release shares, benevolence, collateral miner payout, LEM/EEM penalty logic, or reward redistribution errors.
- Auction, stability pool, NFT minting, or edition-controller bugs that allow theft, inflation, griefing, denial of legitimate user actions, or state corruption.
- Gas griefing or unbounded iteration that can permanently or economically prevent normal protocol operations.
- Chain-specific deployment issues, wrong constructor arguments, wrong Merkle root, wrong contract address wiring, leaked private keys, or unsafe operational scripts.
- Dependency or build-chain compromise that could alter compiled contracts, deployment output, ABI, verification output, or test results.

## Out of scope

The following are generally out of scope unless you can demonstrate a concrete security impact on contract state, funds, permissions, or deployment integrity:

- Token price, liquidity, market-making, exchange-listing, slippage, MEV, or economic opinions that do not exploit a contract bug.
- General complaints about tokenomics, emission design, rewards design, or protocol incentives without a correctness or exploitability issue.
- Issues requiring phishing, social engineering, physical access, compromised maintainer accounts, malware on a maintainer machine, or stolen private keys.
- Attacks against third-party RPC providers, block explorers, wallets, DEX frontends, analytics sites, Discord, Telegram, or unrelated infrastructure.
- Publicly known vulnerabilities in dependencies without a demonstrated impact on this repository or its deployment process.
- Best-practice observations without an exploit path, such as missing comments, formatting issues, naming preferences, or gas micro-optimizations.
- Automated scanner output with no reproduction, impact analysis, or explanation.
- Spam, rate-limit bypasses, denial-of-service against public websites or community channels, or issues that require sending large volumes of traffic.

## Safe testing rules

Please follow these rules when researching or validating a report:

- Use a local Hardhat network, testnet, private fork, or read-only mainnet fork whenever possible.
- Do not attack, drain, grief, lock, front-run, or otherwise interfere with real users, public liquidity pools, deployed contracts, or community infrastructure.
- Do not publish exploit code, transaction calldata, or a working attack path before the maintainers have had time to triage and coordinate disclosure.
- Do not access, modify, delete, or exfiltrate data or assets that do not belong to you.
- Keep proof-of-concept transactions minimal and non-destructive.
- If you discover active exploitation or an immediately exploitable critical issue, report it privately with `CRITICAL` in the title.

## What to include in a report

A good report should include:

1. A short title and severity estimate.
2. The affected contract, function, file path, commit hash, tag, deployed chain, and contract address, if known.
3. A clear description of the vulnerability and why it is exploitable.
4. Step-by-step reproduction instructions using Hardhat, a fork, testnet, or minimal script.
5. Expected behavior versus actual behavior.
6. Concrete impact: who can exploit it, what assets or accounting are affected, and worst-case outcome.
7. Any relevant transaction hashes, traces, logs, screenshots, test cases, or proof-of-concept code.
8. Suggested remediation, invariant, regression test, or monitoring rule, if you have one.

Please avoid submitting only scanner output. If a scanner result is valid, include the reasoning and a reproducible exploit or failure case.

## Severity guide

The maintainers may adjust severity during triage, but the following guide is useful for initial reporting:

| Severity | Examples |
| --- | --- |
| Critical | Unauthorized mint/burn; theft or permanent loss of user funds; bypass of core authorization; permanent protocol insolvency or unrecoverable state corruption; leaked production private key or deployment secret. |
| High | Major accounting error affecting supply, miner payouts, penalties, auctions, stability pool, or claims; exploitable griefing that prevents normal protocol operation; significant deployment misconfiguration affecting live contracts. |
| Medium | Limited accounting inconsistency, isolated permission mistake, denial of specific user actions, chain-specific deployment risk, or dependency/build issue with plausible but bounded impact. |
| Low | Defense-in-depth issue, weak validation with no direct exploit, non-sensitive information exposure, incomplete test coverage for a security invariant, or hardening recommendation. |
| Informational | Documentation mismatch, non-exploitable scanner finding, or maintenance suggestion. |

## Response expectations

The maintainers will try to:

- Acknowledge receipt within 3 business days.
- Provide an initial triage result or follow-up questions within 10 business days.
- Keep the reporter informed when there is a material status change.
- Credit the reporter in any public advisory or release note unless the reporter asks not to be credited.

These timelines are targets, not guarantees. Complex smart-contract findings may require additional time for reproduction, invariant testing, third-party review, deployment analysis, or coordinated disclosure.

## Coordinated disclosure

Please do not publicly disclose a vulnerability until the maintainers have completed triage and coordinated a disclosure plan.

For critical live-contract issues, the maintainers may need to prioritize user protection, monitoring, community guidance, or emergency disclosure before a source patch is available.

## Rewards and compensation

This repository does not currently promise a public bug bounty, reward, or compensation program. Submitting a report does not create an obligation to pay a reward. If a separate bounty program is created later, it should be documented here or linked from this policy.

## Security policy maintenance

Changes to this file should preserve a private reporting path, clear scope, safe testing rules, and response expectations. If this repository adds a dedicated security contact, multisig, audit contest, bounty program, or deployed-address registry, update this file at the same time.
