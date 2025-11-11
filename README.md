# OKR-Reality-Aligner

> Translates 'stretch goals' into 'reasonable Tuesdays'

## Overview

The OKR-Reality-Aligner is a smart contract system built on the Stacks blockchain that helps organizations manage and calibrate their Objectives and Key Results (OKRs) with realistic expectations. This system provides two core functionalities:

1. **Key Result Decaffeinator** - Removes subjective adjectives and ensures metrics are measurable
2. **Quarter Slip Predictor** - Forecasts timeline adjustments and predicts when Q2 quietly becomes Q3

## Features

### Key Result Decaffeinator Contract
- Validates and sanitizes key results to ensure they are measurable
- Removes vague descriptors and adjectives from OKR definitions
- Tracks historical performance metrics for accuracy
- Provides scoring mechanisms for result quality
- Maintains a registry of approved measurable metrics

### Quarter Slip Predictor Contract
- Analyzes project timelines and predicts delivery slippage
- Tracks velocity and completion rates across quarters
- Forecasts realistic timeline adjustments
- Maintains historical data for prediction accuracy
- Provides risk scoring for timeline commitments

## Architecture

This project consists of two independent smart contracts:

- `key-result-decaffeinator.clar` - Handles the validation and measurement of key results
- `quarter-slip-predictor.clar` - Manages timeline predictions and slippage forecasting

Both contracts are designed to work independently without cross-contract calls or trait dependencies.

## Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or higher
- Node.js v16 or higher
- Git

## Installation

```bash
# Clone the repository
git clone https://github.com/maryamshehu11245-hub/OKR-Reality-Aligner.git

# Navigate to the project directory
cd OKR-Reality-Aligner

# Install dependencies
npm install
```

## Usage

### Running Tests

```bash
# Check contract syntax
clarinet check

# Run all tests
npm test
```

### Deploying Contracts

```bash
# Deploy to Devnet
clarinet integrate

# Deploy to Testnet
clarinet deploy --testnet
```

## Contract Functions

### Key Result Decaffeinator

- `submit-key-result` - Submit a key result for validation
- `evaluate-measurability` - Score the measurability of a key result
- `get-sanitized-result` - Retrieve the cleaned, measurable version
- `update-metric-score` - Update performance tracking

### Quarter Slip Predictor

- `register-project` - Register a new project with timeline
- `update-progress` - Update project completion percentage
- `predict-slippage` - Calculate predicted delivery date
- `get-risk-score` - Retrieve risk assessment for timeline

## Project Structure

```
OKR-Reality-Aligner/
├── contracts/
│   ├── key-result-decaffeinator.clar
│   └── quarter-slip-predictor.clar
├── tests/
│   ├── key-result-decaffeinator.test.ts
│   └── quarter-slip-predictor.test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Contributing

Contributions are welcome! Please feel free to submit a Pull Request.

## License

MIT License

## Contact

- GitHub: [@maryamshehu11245-hub](https://github.com/maryamshehu11245-hub)

## Acknowledgments

Built with [Clarinet](https://github.com/hirosystems/clarinet) for the Stacks blockchain.
