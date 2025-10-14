# Subscription Box Enthusiasm Reality Gap Tracker

A comprehensive Clarity smart contract system for tracking and analyzing the phenomenon where subscription box excitement transforms into accumulating unopened packages and cancellation difficulties.

## Overview

This project consists of two main smart contracts that work together to document and analyze the subscription box reality gap - the space between initial enthusiasm and actual usage patterns.

### Problem Statement

The subscription box industry thrives on the concept of "discovering new products," but many subscribers find themselves dealing with:
- Growing stacks of unopened boxes that have lost their mystery appeal
- Complex cancellation processes that make it difficult to stop unwanted subscriptions
- A disconnect between the excitement of ordering and the reality of receiving monthly boxes of unused items

## Smart Contracts

### 1. Unboxing Procrastination Accumulation Monitor (`unboxing-procrastination-accumulation-monitor.clar`)

This contract tracks and monitors the growing stack of subscription boxes that have lost their mystery appeal somewhere between ordering and arriving.

**Key Features:**
- Track subscription box orders and delivery status
- Monitor unboxing delays and procrastination patterns  
- Calculate accumulation rates and storage impact
- Generate procrastination analytics and insights
- Manage subscription box inventory states

**Core Functions:**
- `register-subscription-box`: Record new subscription box arrivals
- `update-unboxing-status`: Track whether boxes are opened or remain sealed
- `calculate-procrastination-metrics`: Generate analytics on unboxing delays
- `get-accumulation-stats`: Retrieve current accumulation statistics
- `set-procrastination-alert`: Configure alerts for excessive accumulation

### 2. Cancellation Difficulty Obstacle Mapper (`cancellation-difficulty-obstacle-mapper.clar`)

This contract documents the labyrinthine customer service journey required to stop receiving monthly boxes of items you never use.

**Key Features:**
- Map cancellation process complexity and obstacles
- Track customer service interaction attempts
- Document hidden fees and retention tactics
- Measure time and effort required for successful cancellation
- Generate difficulty scores for different subscription services

**Core Functions:**
- `initiate-cancellation-attempt`: Start tracking a cancellation journey
- `log-customer-service-interaction`: Record each step in the cancellation process
- `document-obstacle`: Record specific barriers encountered during cancellation
- `calculate-difficulty-score`: Generate complexity ratings for cancellation processes
- `get-cancellation-analytics`: Retrieve comprehensive cancellation data

## Technology Stack

- **Language**: Clarity (Smart Contract Language for Stacks Blockchain)
- **Development Framework**: Clarinet
- **Testing**: Clarinet testing framework with TypeScript
- **Blockchain**: Stacks Blockchain

## Project Structure

```
├── contracts/
│   ├── unboxing-procrastination-accumulation-monitor.clar
│   └── cancellation-difficulty-obstacle-mapper.clar
├── tests/
│   ├── unboxing-procrastination-accumulation-monitor_test.ts
│   └── cancellation-difficulty-obstacle-mapper_test.ts
├── settings/
│   ├── Devnet.toml
│   ├── Testnet.toml
│   └── Mainnet.toml
├── Clarinet.toml
├── package.json
└── README.md
```

## Getting Started

### Prerequisites

- Node.js (v16 or higher)
- Clarinet CLI
- Git

### Installation

1. Clone the repository:
```bash
git clone https://github.com/amarbashir252-source/Subscription-Box-Enthusiasm-Reality-Gap-Tracker.git
cd Subscription-Box-Enthusiasm-Reality-Gap-Tracker
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

### Testing

Run the test suite to verify contract functionality:

```bash
clarinet test
```

### Deployment

Deploy contracts to different networks using Clarinet:

```bash
# Deploy to devnet
clarinet deployments apply -p deployments/dev.plan

# Deploy to testnet  
clarinet deployments apply -p deployments/testnet.plan
```

## Usage Examples

### Tracking Subscription Box Accumulation

```clarity
;; Register a new subscription box
(contract-call? .unboxing-procrastination-accumulation-monitor 
  register-subscription-box 
  "beauty-box-monthly" 
  "September 2024 Beauty Discovery Box"
  u1695600000) ;; timestamp

;; Update unboxing status after 30 days
(contract-call? .unboxing-procrastination-accumulation-monitor
  update-unboxing-status
  "beauty-box-monthly"
  false) ;; still unopened
```

### Documenting Cancellation Difficulties

```clarity
;; Start tracking cancellation attempt
(contract-call? .cancellation-difficulty-obstacle-mapper
  initiate-cancellation-attempt
  "premium-snack-subscription"
  u1695600000)

;; Log customer service interaction
(contract-call? .cancellation-difficulty-obstacle-mapper
  log-customer-service-interaction
  "premium-snack-subscription"
  "phone-call"
  "45-minute-hold-time"
  false) ;; unsuccessful attempt
```

## Data Models

### Subscription Box Data Structure
- Box ID (unique identifier)
- Subscription service name
- Delivery date
- Unboxing status (opened/unopened)
- Procrastination duration
- Contents description

### Cancellation Attempt Data Structure  
- Attempt ID (unique identifier)
- Subscription service name
- Start date
- Interaction log (array of attempts)
- Obstacles encountered
- Final status (cancelled/active)
- Total difficulty score

## Contributing

1. Fork the repository
2. Create a feature branch (`git checkout -b feature/amazing-feature`)
3. Commit your changes (`git commit -m 'Add some amazing feature'`)
4. Push to the branch (`git push origin feature/amazing-feature`)
5. Open a Pull Request

## Roadmap

- [ ] Integration with popular subscription box APIs
- [ ] Mobile app for easier tracking
- [ ] Community sharing of cancellation strategies
- [ ] Machine learning predictions for unboxing likelihood
- [ ] Gamification elements for accountability

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Support

For support and questions, please open an issue on GitHub or contact the development team.

## Acknowledgments

- Stacks Foundation for the Clarity language and development tools
- The subscription box community for inspiration and real-world use cases
- All the unopened boxes that inspired this tracking system