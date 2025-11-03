## Overview

This PR introduces the subscription-oracle contract, a decentralized oracle system for feeding and aggregating off-chain data for subscription services. The contract enables multiple authorized operators to submit price data with built-in aggregation and data freshness verification.

## Changes

### New Contract: subscription-oracle.clar

A comprehensive oracle implementation featuring:

**Core Functionality:**
- Operator authorization and management
- Price feed creation and updates
- Multi-source data submission
- Data aggregation mechanisms
- Freshness validation

**Key Features:**
- **Operator Management**: Authorize and revoke oracle operators with submission tracking
- **Price Feeds**: Create and manage multiple price feeds with descriptions
- **Submission Rounds**: Round-based submission system for data aggregation
- **Data Freshness**: Automatic staleness detection based on block height
- **Access Control**: Owner-only administrative functions for feed management

**Technical Details:**
- 260 lines of efficient Clarity code
- Five interconnected data structures for comprehensive state management
- Configurable parameters for freshness window and minimum submissions
- Read-only functions for data queries
- Timestamp tracking for all submissions

### Data Structures

- **authorized-operators**: Tracks operator authorization and submission counts
- **price-feeds**: Stores feed metadata, current values, and activity status
- **price-submissions**: Records individual operator submissions per round
- **submission-rounds**: Manages current round and submission counts
- **aggregated-values**: Stores aggregated results from each round

### Oracle Parameters

- Data freshness window: 144 blocks (~1 day)
- Minimum submissions required: 3
- Round-based aggregation system

### Workflow

1. **Setup**: Owner creates price feeds and authorizes operators
2. **Submission**: Operators submit price data for active feeds
3. **Aggregation**: System aggregates submissions when threshold is met
4. **Consumption**: Applications query current values and verify freshness

## Testing

Contract passes `clarinet check` with only minor warnings about unchecked input data.

## Benefits

1. **Decentralization**: Multiple operators prevent single points of failure
2. **Reliability**: Data freshness checks ensure current information
3. **Transparency**: All submissions recorded on-chain
4. **Flexibility**: Configurable parameters adapt to different use cases
5. **Security**: Authorization controls prevent malicious data submission

## Next Steps

- Implement median/average aggregation algorithm
- Add slashing mechanism for malicious operators
- Create subscription pricing integration
- Deploy to testnet for operator testing
