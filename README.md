# Floodsafe - Flood Relief Escrow System 🗂️

## Overview

Floodsafe is a decentralized flood relief escrow system built on the Stacks blockchain using Clarity smart contracts. It automatically releases emergency funds when flood disasters are detected through oracle triggers, ensuring rapid response to flood emergencies without manual intervention.

## Key Features

- **Oracle-Triggered Releases**: Automatic fund disbursement based on verified flood data
- **Emergency Fund Management**: Secure holding and distribution of relief funds
- **Multi-Beneficiary Support**: Distribute funds to multiple affected parties
- **Transparent Operations**: All fund movements recorded on-chain
- **Disaster Response**: Immediate financial aid when floods are detected
- **Geographic Targeting**: Location-specific fund allocation and release

## System Architecture

The Floodsafe system consists of two main smart contracts:

1. **Flood Escrow Contract** (`flood-escrow.clar`)
   - Manages emergency fund deposits and automatic releases
   - Handles oracle data integration for flood detection
   - Tracks beneficiary registrations and fund distributions

2. **Oracle Manager Contract** (`oracle-manager.clar`)
   - Manages trusted oracle data sources for flood monitoring
   - Validates flood severity and location data
   - Triggers automatic fund releases based on predefined criteria

## How It Works

1. **Fund Setup**: Relief organizations deposit emergency funds into escrow
2. **Beneficiary Registration**: Affected communities register for potential aid
3. **Oracle Monitoring**: System continuously monitors flood data from trusted sources
4. **Automatic Trigger**: When flood conditions are detected, funds are automatically released
5. **Immediate Distribution**: Emergency funds are distributed to registered beneficiaries
6. **Transparent Tracking**: All operations are recorded on-chain for accountability

## Use Cases

- **Emergency Relief Organizations**: Rapid deployment of disaster funds
- **Government Agencies**: Automatic disaster response funding
- **Insurance Companies**: Parametric flood insurance payouts
- **Community Relief**: Local flood response fund management
- **International Aid**: Cross-border flood relief coordination

## Oracle Integration

The system integrates with weather and flood monitoring oracles to:
- Detect flood events in real-time
- Verify flood severity levels
- Confirm geographic impact areas
- Trigger automatic fund releases based on predefined thresholds

## Security Features

- **Oracle Validation**: Multiple oracle sources for data verification
- **Fund Safety**: Escrowed funds protected until valid triggers
- **Access Controls**: Role-based permissions for fund management
- **Emergency Overrides**: Manual intervention capabilities for edge cases
- **Audit Trail**: Complete transaction history for accountability

## Flood Detection Criteria

The system triggers fund releases based on:
- **Water Level Thresholds**: Predefined flood stage levels
- **Geographic Boundaries**: Specific affected areas
- **Duration Requirements**: Minimum flood duration to prevent false triggers
- **Severity Ratings**: Different funding levels based on flood severity

## Getting Started

### Prerequisites

- Node.js (v16 or higher)
- Clarinet CLI tool
- Stacks wallet for testing
- Access to flood monitoring oracles

### Installation

1. Clone the repository
2. Install dependencies: `npm install`
3. Run tests: `npm test`
4. Deploy locally: `clarinet console`

### Basic Usage

```clarity
;; Register for flood relief
(contract-call? .flood-escrow register-beneficiary 
  "Location: Downtown Area"
  u1000000  ;; 1 STX maximum relief amount
)

;; Check flood status
(contract-call? .oracle-manager get-flood-status 
  "location-id"
)

;; Deposit relief funds (relief organizations)
(contract-call? .flood-escrow deposit-relief-funds
  u10000000  ;; 10 STX emergency fund
  "Hurricane Season 2024"
)
```

## Emergency Response Workflow

1. **Pre-Disaster**: Relief funds are deposited and beneficiaries registered
2. **Detection**: Oracle detects flood conditions meeting trigger criteria
3. **Validation**: Multiple oracle sources confirm flood event
4. **Trigger**: Smart contract automatically initiates fund release
5. **Distribution**: Emergency funds distributed to affected beneficiaries
6. **Reporting**: Transaction details recorded for transparency and auditing

## Disaster Categories

The system supports different flood types:
- **Flash Floods**: Rapid onset, high-priority releases
- **River Floods**: Gradual onset, staged releases
- **Coastal Floods**: Storm surge and tidal flooding
- **Urban Floods**: City drainage system overflow
- **Dam Failure**: Critical infrastructure flooding

## Benefits

- **Speed**: Automatic releases eliminate bureaucratic delays
- **Transparency**: Blockchain ensures all transactions are auditable
- **Reliability**: Smart contracts execute without human intervention
- **Scalability**: Can handle multiple simultaneous flood events
- **Trust**: Decentralized system reduces corruption risks
- **Global Reach**: Cross-border disaster response capabilities

## Development

### Running Tests

```bash
npm test
```

### Checking Contract Syntax

```bash
clarinet check
```

### Local Development

```bash
clarinet console
```

## Contributing

1. Fork the repository
2. Create a feature branch
3. Make your changes
4. Run tests to ensure everything works
5. Submit a pull request

## License

MIT License - see LICENSE file for details

## Emergency Contacts

For critical issues during flood emergencies, contact the system administrators or use the emergency override functions built into the smart contracts.

## Support

For questions, issues, or feature requests, please open an issue on GitHub.

---

**Built with ❤️ for flood disaster relief on the Stacks blockchain**
