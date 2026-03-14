
## Overview

Sacred Ledger provides a trustless, immutable system for tracking community contributions across multiple campaigns. The platform supports various donation types, maintains donor privacy while ensuring transparency, and enables campaign-specific fund allocation.

## Core Features

### Donation Management
- Record individual contributions with customizable metadata
- Support for multiple donation types (tithe, zakat, sadaqah, general)
- Anonymous and attributed donation options
- Recurring donation tracking

### Campaign System
- Create and manage fundraising campaigns
- Set funding goals and deadlines
- Track campaign progress in real-time
- Campaign completion and withdrawal mechanisms

### Financial Tracking
- Comprehensive donation history per donor
- Campaign-specific fund allocation
- Total contribution summaries
- Monthly and annual reporting capabilities

### Administrative Controls
- Campaign creator governance
- Withdrawal authorization for completed campaigns
- Emergency pause functionality
- Beneficiary verification system

## Smart Contract Architecture

The system operates through a single contract managing:
- Donor records and contribution history
- Campaign lifecycle and metadata
- Fund distribution and withdrawal logic
- Statistical aggregation and reporting

## Data Structures

**Donations**: Individual contribution records with amount, type, timestamp, and optional campaign linkage

**Campaigns**: Fundraising initiatives with goals, deadlines, raised amounts, and beneficiary information

**Donor Profiles**: Aggregated statistics including total donated, campaign count, and contribution frequency

## Usage Scenarios

1. **Community Mosque**: Track weekly Friday collections and special Ramadan campaigns
2. **Church Tithes**: Record systematic giving and building fund contributions  
3. **Charity Organizations**: Manage multiple simultaneous relief campaigns
4. **Community Projects**: Transparent fundraising for local infrastructure development

## Security Considerations

- Only campaign creators can withdraw allocated funds
- Donations are immutable once recorded
- Campaign deadlines enforced on-chain
- No external dependencies or cross-contract risks

## Getting Started

```bash
# Check contract syntax
clarinet check

# Run test suite
npm test

# Deploy to devnet
clarinet integrate
```

## Technical Stack

- **Language**: Clarity
- **Development**: Clarinet CLI
- **Testing**: Vitest + Clarinet SDK
- **Network**: Stacks Blockchain

## License

MIT License - Open source for community benefit
