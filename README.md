# ArbitrationPay

A decentralized protocol for securing tokenized funds dedicated to covering arbitration costs and related settlement payments on the Stacks blockchain. Funds are held in escrow and released upon the arbitrator's final on-chain decision.

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Technical Specifications](#technical-specifications)
- [Installation](#installation)
- [Usage](#usage)
- [Contract Functions](#contract-functions)
- [Deployment Guide](#deployment-guide)
- [Security Notes](#security-notes)
- [License](#license)

## Overview

ArbitrationPay provides a trustless mechanism for parties to lock funds in smart contract escrow during dispute resolution. The protocol ensures that arbitration costs and settlement payments are secured on-chain and automatically distributed based on the arbitrator's binding decision.

### How It Works

1. **Case Creation**: A claimant initiates an arbitration case by specifying the respondent, arbitrator, total amount, and arbitrator fee
2. **Funding**: Both parties deposit their required STX into the contract
3. **Arbitration**: Once fully funded, the arbitrator begins the arbitration process
4. **Resolution**: The arbitrator submits a final decision with payout percentages
5. **Distribution**: Funds are automatically distributed to all parties based on the decision

## Features

- **Decentralized Escrow**: Funds are held securely in the smart contract until resolution
- **Arbitrator Registry**: Verified arbitrators can register and build reputation on-chain
- **Flexible Decisions**: Support for claimant wins, respondent wins, or split decisions with custom percentages
- **Automatic Distribution**: Instant payout execution upon decision submission
- **Case Cancellation**: Claimants can cancel cases before arbitration begins with full refunds
- **Transparent Tracking**: All case details and arbitrator statistics are publicly verifiable
- **Status Management**: Clear case lifecycle from pending through resolution or cancellation

## Technical Specifications

| Attribute | Value |
|-----------|-------|
| Blockchain | Stacks |
| Language | Clarity |
| Version | 1.0.0 |
| Contract Owner | Deployer address |
| Protocol Fee | 100 basis points (1%) |

### Case Statuses

| Status | Code | Description |
|--------|------|-------------|
| Pending | 0 | Case created, awaiting full funding |
| Funded | 1 | Both parties have deposited required amounts |
| In Arbitration | 2 | Arbitrator has started the review process |
| Resolved | 3 | Decision submitted and payouts distributed |
| Cancelled | 4 | Case cancelled with refunds issued |

### Decision Types

| Decision | Code | Description |
|----------|------|-------------|
| None | 0 | No decision yet |
| Claimant Wins | 1 | Full award to claimant |
| Respondent Wins | 2 | Full award to respondent |
| Split | 3 | Custom percentage split between parties |

### Error Codes

| Error | Code | Description |
|-------|------|-------------|
| ERR-NOT-AUTHORIZED | u100 | Caller lacks permission for this action |
| ERR-CASE-NOT-FOUND | u101 | Case ID does not exist |
| ERR-CASE-ALREADY-EXISTS | u102 | Case with this ID already exists |
| ERR-INVALID-STATUS | u103 | Action not allowed in current status |
| ERR-INSUFFICIENT-FUNDS | u104 | Not enough funds available |
| ERR-TRANSFER-FAILED | u105 | STX transfer operation failed |
| ERR-INVALID-AMOUNT | u106 | Amount must be greater than zero |
| ERR-INVALID-DECISION | u107 | Decision type not recognized |
| ERR-CASE-ALREADY-RESOLVED | u108 | Case has already been resolved |

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v1.0.0 or higher
- [Node.js](https://nodejs.org/) v16 or higher
- [npm](https://www.npmjs.com/) or [yarn](https://yarnpkg.com/)

### Setup

1. Clone the repository:

```bash
git clone https://github.com/your-org/ArbitrationPay.git
cd ArbitrationPay
```

2. Install dependencies:

```bash
cd ArbitrationPay_contract
npm install
```

3. Run tests:

```bash
clarinet test
```

4. Start a local development console:

```bash
clarinet console
```

## Usage

### Register as an Arbitrator

Before arbitrating cases, register your address:

```clarity
(contract-call? .ArbitrationPay register-arbitrator)
```

### Create an Arbitration Case

As a claimant, create a new case specifying the respondent, arbitrator, total amount needed, and arbitrator fee:

```clarity
(contract-call? .ArbitrationPay create-case
    'SP2RESPONDENT123...  ;; respondent address
    'SP3ARBITRATOR456...  ;; arbitrator address
    u1000000              ;; total amount (in microSTX)
    u50000                ;; arbitrator fee (in microSTX)
)
```

### Deposit Funds

**As Claimant:**

```clarity
(contract-call? .ArbitrationPay deposit-claimant u0 u500000)
```

**As Respondent:**

```clarity
(contract-call? .ArbitrationPay deposit-respondent u0 u500000)
```

### Start Arbitration

Once the case is fully funded, the arbitrator starts the process:

```clarity
(contract-call? .ArbitrationPay start-arbitration u0)
```

### Submit Decision

The arbitrator submits the final decision with payout distribution:

```clarity
;; Claimant wins 70%, respondent gets 30%
(contract-call? .ArbitrationPay submit-decision
    u0     ;; case-id
    u3     ;; decision type (SPLIT)
    u70    ;; claimant percentage
)

;; Claimant wins 100%
(contract-call? .ArbitrationPay submit-decision
    u0     ;; case-id
    u1     ;; decision type (CLAIMANT-WINS)
    u100   ;; claimant percentage
)

;; Respondent wins 100%
(contract-call? .ArbitrationPay submit-decision
    u0     ;; case-id
    u2     ;; decision type (RESPONDENT-WINS)
    u0     ;; claimant percentage
)
```

### Cancel a Case

Claimant can cancel before arbitration begins:

```clarity
(contract-call? .ArbitrationPay cancel-case u0)
```

### Query Case Information

```clarity
;; Get full case details
(contract-call? .ArbitrationPay get-case u0)

;; Get case status
(contract-call? .ArbitrationPay get-case-status u0)

;; Get remaining deposit amounts
(contract-call? .ArbitrationPay get-remaining-deposits u0)

;; Get total case count
(contract-call? .ArbitrationPay get-case-count)
```

### Query Arbitrator Information

```clarity
;; Check if address is active arbitrator
(contract-call? .ArbitrationPay is-arbitrator 'SP3ARBITRATOR456...)

;; Get arbitrator statistics
(contract-call? .ArbitrationPay get-arbitrator-info 'SP3ARBITRATOR456...)
```

## Contract Functions

### Public Functions

#### `register-arbitrator`
Registers the caller as an active arbitrator in the protocol.

- **Parameters**: None
- **Returns**: `(response bool uint)`
- **Access**: Public

#### `deactivate-arbitrator`
Deactivates the caller's arbitrator status while preserving their history.

- **Parameters**: None
- **Returns**: `(response bool uint)`
- **Access**: Registered arbitrators only

#### `create-case`
Creates a new arbitration case.

- **Parameters**:
  - `respondent` (principal): Address of the respondent party
  - `arbitrator` (principal): Address of the assigned arbitrator
  - `total-amount` (uint): Total STX required for the case
  - `arbitrator-fee` (uint): Fee allocated to the arbitrator
- **Returns**: `(response uint uint)` - Returns case ID on success
- **Access**: Public

#### `deposit-claimant`
Deposits STX funds as the claimant.

- **Parameters**:
  - `case-id` (uint): The case identifier
  - `amount` (uint): Amount of STX to deposit
- **Returns**: `(response bool uint)`
- **Access**: Claimant of the case only

#### `deposit-respondent`
Deposits STX funds as the respondent.

- **Parameters**:
  - `case-id` (uint): The case identifier
  - `amount` (uint): Amount of STX to deposit
- **Returns**: `(response bool uint)`
- **Access**: Respondent of the case only

#### `start-arbitration`
Initiates the arbitration process for a fully funded case.

- **Parameters**:
  - `case-id` (uint): The case identifier
- **Returns**: `(response bool uint)`
- **Access**: Assigned arbitrator only

#### `submit-decision`
Submits the final arbitration decision and triggers fund distribution.

- **Parameters**:
  - `case-id` (uint): The case identifier
  - `decision` (uint): Decision type (1=claimant wins, 2=respondent wins, 3=split)
  - `claimant-percentage` (uint): Percentage (0-100) awarded to claimant
- **Returns**: `(response bool uint)`
- **Access**: Assigned arbitrator only

#### `cancel-case`
Cancels a case and refunds all deposits to their respective parties.

- **Parameters**:
  - `case-id` (uint): The case identifier
- **Returns**: `(response bool uint)`
- **Access**: Claimant only, before arbitration starts

### Read-Only Functions

#### `get-case`
Retrieves all details of a specific case.

- **Parameters**: `case-id` (uint)
- **Returns**: `(optional {...})` - Case data tuple or none

#### `get-arbitrator-info`
Retrieves arbitrator registration and statistics.

- **Parameters**: `arbitrator` (principal)
- **Returns**: `(optional {...})` - Arbitrator data or none

#### `is-arbitrator`
Checks if an address is an active registered arbitrator.

- **Parameters**: `address` (principal)
- **Returns**: `bool`

#### `get-case-count`
Returns the total number of cases created.

- **Parameters**: None
- **Returns**: `uint`

#### `get-case-status`
Returns the status code of a specific case.

- **Parameters**: `case-id` (uint)
- **Returns**: `(optional uint)`

#### `get-remaining-deposits`
Calculates remaining deposits needed to fully fund a case.

- **Parameters**: `case-id` (uint)
- **Returns**: `(optional {...})` - Deposit status tuple or none

#### `get-protocol-fee-basis-points`
Returns the current protocol fee in basis points.

- **Parameters**: None
- **Returns**: `uint`

## Deployment Guide

### Local Development

1. Start the Clarinet console:

```bash
cd ArbitrationPay_contract
clarinet console
```

2. Deploy and test functions interactively

### Testnet Deployment

1. Configure your deployment settings in `settings/Testnet.toml`

2. Deploy to testnet:

```bash
clarinet deployments apply --testnet
```

3. Verify the deployment on the [Stacks Explorer](https://explorer.stacks.co/?chain=testnet)

### Mainnet Deployment

1. Configure mainnet settings in `settings/Mainnet.toml`

2. Ensure sufficient STX for deployment fees

3. Deploy to mainnet:

```bash
clarinet deployments apply --mainnet
```

4. Verify on [Stacks Explorer](https://explorer.stacks.co/)

### Post-Deployment Verification

After deployment, verify the contract by:

1. Checking contract existence on the explorer
2. Calling read-only functions to confirm state initialization
3. Registering a test arbitrator
4. Creating and completing a test case (testnet only)

## Security Notes

### Access Control

- **Role-based permissions**: Only designated parties can perform specific actions
- **Arbitrator verification**: Only registered and active arbitrators can be assigned to cases
- **Status-based guards**: Functions validate case status before execution

### Fund Safety

- **Escrow isolation**: All deposited funds are held in the contract until resolution
- **Atomic transfers**: Payouts are executed atomically to prevent partial distributions
- **Refund mechanism**: Cancelled cases return full deposits to original depositors

### Known Considerations

1. **Arbitrator Trust**: The protocol relies on arbitrators to make fair decisions. Choose arbitrators carefully based on their on-chain reputation.

2. **No Dispute Escalation**: Once a decision is submitted, it is final and irreversible on-chain.

3. **Single Arbitrator**: Each case has only one arbitrator with full decision authority.

4. **No Partial Withdrawals**: Parties cannot withdraw deposits once made (except through cancellation or resolution).

5. **Block Height Timestamp**: Case creation time is recorded using block height, not wall clock time.

### Best Practices

- Verify arbitrator credentials and history before case creation
- Ensure adequate funding to cover the total amount plus arbitrator fees
- Keep track of case IDs for monitoring and reference
- Review case details using read-only functions before depositing

### Audit Status

This contract should undergo a professional security audit before mainnet deployment with significant funds.

## Development

### Running Tests

```bash
cd ArbitrationPay_contract
npm test
# or
clarinet test
```

### Project Structure

```
ArbitrationPay/
├── ArbitrationPay_contract/
│   ├── contracts/
│   │   └── ArbitrationPay.clar    # Main contract
│   ├── tests/                      # Test files
│   ├── settings/                   # Network configurations
│   ├── Clarinet.toml              # Clarinet configuration
│   └── package.json               # Node dependencies
├── .gitignore
└── README.md
```

## Contributing

Contributions are welcome! Please submit issues and pull requests to the repository.

## License

This project is licensed under the MIT License. See the LICENSE file for details.
