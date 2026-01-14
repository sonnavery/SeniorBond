# SeniorBond

A synthetic assets protocol built on the Stacks blockchain that issues seniorcare tokens (SBT) pegged to demographic and eldercare service demand oracles, with yield tied to aging population metrics.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Oracle System](#oracle-system)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

SeniorBond is a DeFi protocol that creates synthetic assets backed by STX collateral. The protocol's unique value proposition ties yield generation to real-world demographic data, specifically aging population metrics and eldercare service demand. This creates a financial instrument that benefits from the global demographic shift toward an aging population.

### How It Works

1. Users deposit STX collateral to mint SeniorBond Tokens (SBT)
2. SBT can be staked to earn yield based on demographic oracle data
3. Yield rates dynamically adjust based on aging population metrics and eldercare demand indices
4. Users can burn SBT to redeem their underlying STX collateral

## Features

### Collateralized Token Minting
- Deposit STX to mint SeniorBond Tokens (SBT)
- 150% default collateralization ratio ensures protocol stability
- Mintable amount calculated based on demographic index and collateral ratio

### Dynamic Yield Generation
- Base yield rate of 8% APY
- Yield dynamically adjusts based on oracle-provided metrics:
  - Demographic index
  - Eldercare demand index
  - Aging population rate
- Higher aging population metrics result in higher yields

### Staking System
- Stake SBT tokens to earn yield
- Minimum stake amount: 1 SBT (1,000,000 micro-tokens)
- 24-hour cooldown period (~144 blocks) for unstaking
- Accumulated yield tracking with claim history

### Oracle Integration
- Multi-provider oracle system for demographic data feeds
- Batch oracle updates for efficiency
- Oracle admin and provider authorization system

### Protocol Safety
- Emergency pause functionality
- Maximum supply cap of 1 million tokens
- Comprehensive error handling

## Technical Specifications

| Specification | Value |
|--------------|-------|
| Token Name | SeniorBond Token |
| Token Symbol | SBT |
| Decimals | 6 |
| Maximum Supply | 1,000,000 SBT (1 trillion micro-tokens) |
| Base Yield Rate | 8% APY |
| Default Collateral Ratio | 150% |
| Minimum Stake Amount | 1 SBT |
| Unstaking Cooldown | ~24 hours (144 blocks) |
| Yield Precision | 6 decimals |
| Blocks Per Year | 52,560 (assuming ~10 min blocks) |

### Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | ERR-NOT-AUTHORIZED | Caller lacks required permissions |
| u101 | ERR-INVALID-AMOUNT | Invalid amount provided |
| u102 | ERR-INSUFFICIENT-BALANCE | Insufficient token balance |
| u103 | ERR-ORACLE-NOT-SET | Oracle data not initialized |
| u104 | ERR-INVALID-ORACLE-DATA | Invalid oracle data provided |
| u105 | ERR-COOLDOWN-NOT-MET | Unstaking cooldown period not elapsed |
| u106 | ERR-MAX-SUPPLY-REACHED | Maximum token supply reached |
| u107 | ERR-POSITION-NOT-FOUND | Staking/collateral position not found |
| u108 | ERR-INVALID-YIELD-RATE | Invalid yield rate value |
| u109 | ERR-CONTRACT-PAUSED | Protocol is paused |
| u110 | ERR-ALREADY-CLAIMED | Yield already claimed |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v1.0.0 or higher)
- [Node.js](https://nodejs.org/) (v16 or higher)
- [Stacks CLI](https://docs.stacks.co/docs/stacks-cli)

### Setup

1. Clone the repository:
```bash
git clone https://github.com/your-org/SeniorBond.git
cd SeniorBond
```

2. Install dependencies:
```bash
clarinet requirements
```

3. Run tests:
```bash
clarinet test
```

4. Check contract syntax:
```bash
clarinet check
```

## Usage

### Deposit Collateral and Mint Tokens

Deposit STX to mint SeniorBond tokens:

```clarity
(contract-call? .SeniorBond deposit-collateral-and-mint u10000000)
;; Deposits 10 STX (10,000,000 micro-STX) and mints proportional SBT
```

### Stake Tokens for Yield

Stake your SBT tokens to earn yield:

```clarity
(contract-call? .SeniorBond stake-tokens u1000000)
;; Stakes 1 SBT (1,000,000 micro-tokens)
```

### Claim Accumulated Yield

Claim your earned yield:

```clarity
(contract-call? .SeniorBond claim-yield)
;; Claims all accumulated yield and mints new SBT tokens
```

### Unstake Tokens

Unstake tokens after the cooldown period:

```clarity
(contract-call? .SeniorBond unstake-tokens u1000000)
;; Unstakes 1 SBT (requires 144 blocks since staking)
```

### Burn Tokens and Redeem Collateral

Burn SBT to redeem your STX collateral:

```clarity
(contract-call? .SeniorBond burn-and-redeem u1000000)
;; Burns 1 SBT and returns proportional STX collateral
```

### Query Protocol State

```clarity
;; Get current protocol state
(contract-call? .SeniorBond get-protocol-state)

;; Get your staking position
(contract-call? .SeniorBond get-staking-position tx-sender)

;; Get pending yield
(contract-call? .SeniorBond get-pending-yield tx-sender)

;; Get current yield rate
(contract-call? .SeniorBond get-current-yield-rate)

;; Calculate mintable tokens for STX amount
(contract-call? .SeniorBond get-mintable-for-stx u10000000)
```

## Contract Functions

### Public Functions

#### Token Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `deposit-collateral-and-mint` | `stx-amount: uint` | Deposit STX and mint SBT tokens |
| `burn-and-redeem` | `token-amount: uint` | Burn SBT and redeem STX collateral |

#### Staking Operations

| Function | Parameters | Description |
|----------|------------|-------------|
| `stake-tokens` | `amount: uint` | Stake SBT tokens to earn yield |
| `unstake-tokens` | `amount: uint` | Unstake SBT tokens (requires cooldown) |
| `claim-yield` | None | Claim accumulated yield |

#### Oracle Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `update-demographic-index` | `new-index: uint` | Update the demographic index |
| `update-eldercare-demand-index` | `new-index: uint` | Update eldercare demand index |
| `update-aging-population-rate` | `new-rate: uint` | Update aging population rate |
| `update-all-oracle-metrics` | `new-demographic-index: uint`, `new-eldercare-demand: uint`, `new-aging-rate: uint` | Batch update all oracle metrics |

#### Admin Functions

| Function | Parameters | Description |
|----------|------------|-------------|
| `set-oracle-admin` | `new-admin: principal` | Set the oracle admin address |
| `add-oracle-provider` | `provider: principal` | Authorize an oracle provider |
| `remove-oracle-provider` | `provider: principal` | Remove oracle provider authorization |
| `set-base-yield-rate` | `new-rate: uint` | Set the base yield rate |
| `set-collateral-ratio` | `new-ratio: uint` | Set the collateral ratio |
| `set-protocol-paused` | `paused: bool` | Pause or unpause the protocol |

### Read-Only Functions

| Function | Parameters | Returns |
|----------|------------|---------|
| `get-token-name` | None | Token name string |
| `get-token-symbol` | None | Token symbol string |
| `get-token-decimals` | None | Number of decimals |
| `get-total-supply` | None | Total token supply |
| `get-balance` | `account: principal` | Account balance |
| `get-demographic-index` | None | Current demographic index |
| `get-eldercare-demand-index` | None | Current eldercare demand index |
| `get-aging-population-rate` | None | Current aging population rate |
| `get-last-oracle-update` | None | Block of last oracle update |
| `get-all-oracle-metrics` | None | All oracle metrics |
| `get-protocol-state` | None | Complete protocol state |
| `get-staking-position` | `user: principal` | User's staking position |
| `get-collateral-deposit` | `user: principal` | User's collateral deposit |
| `get-pending-yield` | `user: principal` | User's pending yield |
| `get-current-yield-rate` | None | Current effective yield rate |
| `get-mintable-for-stx` | `stx-amount: uint` | Mintable tokens for STX |
| `is-oracle-provider` | `provider: principal` | Check if provider is authorized |
| `get-user-claim` | `user: principal`, `claim-id: uint` | Specific claim record |
| `get-user-claim-count` | `user: principal` | Total claims by user |
| `get-contract-owner` | None | Contract owner address |

## Oracle System

The SeniorBond protocol relies on three key oracle metrics:

### Demographic Index
- Base value: 100,000,000 (100 with 6 decimals)
- Represents overall demographic trends related to aging populations
- Higher values indicate stronger aging demographic trends

### Eldercare Demand Index
- Base value: 100,000,000 (100 with 6 decimals)
- Measures demand for eldercare services
- Directly affects yield multiplier

### Aging Population Rate
- Base value: 50,000 (5% with 6 decimals)
- Represents the rate of population aging
- Maximum value: 1,000,000 (100%)

### Yield Calculation

The yield rate is calculated as:
```
Yield Rate = Base Rate + (Aging Population Rate * Demand Multiplier)
Demand Multiplier = Eldercare Demand Index / 100,000,000
```

### Oracle Authorization

Only authorized parties can update oracle data:
- Oracle Admin (set by contract owner)
- Authorized Oracle Providers (managed by contract owner)

## Deployment Guide

### Testnet Deployment

1. Configure your Clarinet.toml for testnet:
```toml
[network]
name = "testnet"
```

2. Deploy the contract:
```bash
clarinet deploy --testnet
```

3. Verify deployment:
```bash
clarinet console --testnet
```

### Mainnet Deployment

1. Ensure thorough testing on testnet
2. Audit the contract code
3. Configure mainnet settings:
```toml
[network]
name = "mainnet"
```

4. Deploy with appropriate gas settings:
```bash
clarinet deploy --mainnet
```

### Post-Deployment Setup

1. Set up oracle providers:
```clarity
(contract-call? .SeniorBond add-oracle-provider 'SP_ORACLE_ADDRESS)
```

2. Configure initial oracle data:
```clarity
(contract-call? .SeniorBond update-all-oracle-metrics u100000000 u100000000 u50000)
```

3. Verify protocol state:
```clarity
(contract-call? .SeniorBond get-protocol-state)
```

## Security Notes

### Access Control
- Contract owner has exclusive access to admin functions
- Oracle updates restricted to authorized providers
- All public functions check for protocol pause state

### Collateralization
- 150% default collateralization protects against volatility
- Collateral ratio can be adjusted by contract owner
- Minimum collateral ratio enforced at 100%

### Staking Safety
- 24-hour cooldown prevents flash loan attacks
- Minimum stake amount prevents dust attacks
- Accumulated yield preserved during additional stakes

### Protocol Risks

1. **Oracle Risk**: The protocol depends on accurate oracle data. Oracle manipulation could affect yield calculations and token minting.

2. **Smart Contract Risk**: While the contract implements standard safety checks, users should understand smart contract risks are inherent to DeFi protocols.

3. **Collateral Risk**: STX price volatility could affect the real value of collateral and minted tokens.

4. **Yield Sustainability**: High yield rates depend on protocol reserves and token minting capacity.

### Best Practices

- Verify oracle data freshness using `get-last-oracle-update`
- Monitor collateral ratios during market volatility
- Start with small amounts when first interacting with the protocol
- Keep track of cooldown periods when planning unstaking

### Audit Status

This contract should undergo a professional security audit before mainnet deployment. The audit should cover:
- Access control mechanisms
- Mathematical operations and precision handling
- Oracle data validation
- Reentrancy and flash loan vectors

## License

This project is licensed under the MIT License. See the LICENSE file for details.

---

For questions, issues, or contributions, please open an issue on GitHub or contact the development team.
