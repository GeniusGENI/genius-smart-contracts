# Genius Smart Contracts

[![Report a vulnerability](https://img.shields.io/badge/security-report%20a%20vulnerability-critical?logo=github)](https://github.com/GeniusGENI/genius-smart-contracts/security/advisories/new)
[![Security policy](https://img.shields.io/badge/security-policy-blue?logo=github)](SECURITY.md)
[![License: MIT](https://img.shields.io/badge/license-MIT-green.svg)](LICENSE)
[![Solidity](https://img.shields.io/badge/solidity-0.8.4%20%7C%200.5.13-363636?logo=solidity)](hardhat.config.js)
[![Hardhat](https://img.shields.io/badge/built%20with-Hardhat-yellow)](https://hardhat.org/)

Public release repository for the **Genius** smart contracts.

This repository contains the Solidity contracts, Hardhat configuration, deployment scripts, tests, ABI files, and supporting data used for Genius protocol contract releases.

## Security

Please **do not open public GitHub issues for vulnerabilities, suspected exploits, private key exposure, live-contract risks, or disclosure-sensitive findings**.

Use GitHub Private Vulnerability Reporting instead:

**[Report a vulnerability privately](https://github.com/GeniusGENI/genius-smart-contracts/security/advisories/new)**

Security reports may include, but are not limited to:

- smart-contract logic errors
- reward, mining, penalty, auction, or accounting issues
- access-control or privilege-escalation flaws
- deployment-script or configuration risks
- private key, secret, or signing-process exposure
- NFT contract issues
- cross-chain deployment inconsistencies

See [`SECURITY.md`](SECURITY.md) for scope, expectations, and coordinated disclosure guidance.

## Repository Layout

```text
contracts/        Core Solidity contracts
contracts/nft/    NFT-related contracts
scripts/          Deployment and operational scripts
test/             Hardhat tests
data/             Supporting deployment/protocol data
utils/            Utility scripts and helpers
```

Notable contracts include `Genius.sol`, `Miners.sol`, `Auction.sol`, `Calendar.sol`, `Penalty.sol`, `StabilityPool.sol`, `Hexodus.sol`, and NFT-related contracts under `contracts/nft/`.

## Development

Install dependencies:

```bash
yarn install
```

Compile contracts:

```bash
yarn compile
```

Run tests:

```bash
yarn test
```

Check contract sizes:

```bash
yarn size
```

## Deployment

Deployment scripts are provided under `scripts/` for local, testnet, and mainnet-style environments. Review `.env.example`, `.env.mainnet.example`, and `hardhat.config.js` before running any deployment command.

Never commit private keys, RPC secrets, signer mnemonics, deployment wallets, or production `.env` files.

## License

This repository is released under the MIT License. See [`LICENSE`](LICENSE).
