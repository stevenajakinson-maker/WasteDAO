
A decentralized autonomous organization (DAO) for collective urban cleanup initiatives built on Stacks blockchain using Clarity smart contracts.

## Overview

WasteDAO enables communities to collaboratively organize and fund waste cleanup initiatives through a transparent, blockchain-based governance system. Community members can propose cleanup projects, vote on initiatives, allocate resources, and track progress in a decentralized manner.

## Features

### 🗳️ Governance System
- **Democratic Voting**: Community members vote on cleanup proposals
- **Membership Management**: Join the DAO and earn voting rights through participation
- **Proposal Lifecycle**: Create, vote on, and execute cleanup initiatives
- **Transparent Decision Making**: All votes and decisions recorded on blockchain

### 🗂️ Waste Management Proposals
- **Project Creation**: Submit detailed cleanup proposals with location, scope, and budget
- **Status Tracking**: Monitor proposal progress from submission to completion
- **Resource Allocation**: Transparent budget management and fund distribution
- **Impact Measurement**: Track cleanup results and environmental impact

### 💰 Reward System
- **Contribution Rewards**: Earn tokens for participating in cleanup activities
- **Completion Bonuses**: Additional rewards for successfully completed projects
- **Community Recognition**: Build reputation through consistent participation

## Smart Contracts

### 1. waste-governance.clar
Handles DAO governance including:
- Member registration and management
- Voting mechanism implementation
- Governance token distribution
- Member reputation tracking
- Voting power calculation

### 2. waste-proposals.clar
Manages cleanup proposals including:
- Proposal creation and validation
- Budget allocation and tracking
- Status updates and milestone tracking
- Reward distribution
- Completion verification

## How It Works

### For Community Members

1. **Join the DAO**: Register as a member and receive initial voting tokens
2. **Propose Cleanups**: Submit cleanup proposals with detailed information:
   - Location coordinates or description
   - Estimated cleanup scope and timeline
   - Required resources and budget
   - Expected environmental impact

3. **Vote on Proposals**: Use voting tokens to support promising initiatives
4. **Participate in Cleanups**: Join approved cleanup activities
5. **Earn Rewards**: Receive tokens for participation and successful completion

### For Proposal Creators

1. **Create Detailed Proposals**: Include all necessary information for community evaluation
2. **Engage Community**: Respond to questions and build support for your proposal
3. **Execute Approved Projects**: Lead cleanup activities if your proposal passes
4. **Report Progress**: Update proposal status and submit completion evidence
5. **Distribute Rewards**: Fairly compensate all participants

## Proposal Lifecycle

```
Proposed → Voting → Approved/Rejected → In Progress → Completed → Rewards Distributed
```

### Status Descriptions

- **Proposed**: New proposal awaiting community review
- **Voting**: Active voting period (configurable duration)
- **Approved**: Proposal passed community vote, funding allocated
- **Rejected**: Proposal did not meet voting threshold
- **In Progress**: Cleanup activities underway
- **Completed**: Cleanup finished, awaiting verification
- **Rewards Distributed**: Final rewards paid to participants

## Governance Parameters

- **Minimum Proposal Deposit**: Prevents spam proposals
- **Voting Period**: Standard duration for community voting
- **Approval Threshold**: Percentage of votes needed for approval
- **Quorum Requirement**: Minimum participation for valid votes
- **Member Registration Fee**: Small fee to join DAO (anti-spam measure)

## Technical Architecture

### Data Structures

**Members**
```clarity
{
  member-id: uint,
  address: principal,
  voting-power: uint,
  reputation-score: uint,
  join-block: uint,
  proposals-created: uint,
  cleanup-participation: uint
}
```

**Proposals**
```clarity
{
  proposal-id: uint,
  creator: principal,
  title: (string-ascii 100),
  description: (string-ascii 500),
  location: (string-ascii 200),
  budget-requested: uint,
  status: (string-ascii 20),
  votes-for: uint,
  votes-against: uint,
  voting-deadline: uint,
  created-at: uint,
  participants: (list 50 principal)
}
```

## Security Features

- **Access Controls**: Role-based permissions for different operations
- **Input Validation**: Comprehensive validation of all user inputs
- **State Consistency**: Atomic operations to prevent inconsistent states
- **Economic Incentives**: Deposit mechanisms to prevent abuse
- **Time-based Logic**: Proper handling of voting deadlines and proposal lifecycles

## Development Setup

### Prerequisites
- [Clarinet](https://docs.hiro.so/clarinet/) installed
- Node.js and npm for development tools

### Installation

1. Clone the repository:
```bash
git clone <repository-url>
cd WasteDAO
```

2. Install dependencies:
```bash
npm install
```

3. Check contract syntax:
```bash
clarinet check
```

4. Run tests:
```bash
clarinet test
```

### Testing

The project includes comprehensive tests for both contracts:
- Unit tests for individual functions
- Integration tests for cross-contract interactions
- Edge case testing for security vulnerabilities

## Usage Examples

### Creating a Proposal
```clarity
(contract-call? .waste-proposals create-proposal
  "Downtown Park Cleanup"
  "Remove litter and debris from Central Park area, estimated 4-hour community cleanup"
  "Central Park, 123 Main Street"
  u1000000) ;; 1000 STX budget
```

### Voting on Proposals
```clarity
(contract-call? .waste-governance vote-on-proposal u1 true) ;; Vote YES on proposal #1
```

### Joining the DAO
```clarity
(contract-call? .waste-governance register-member)
```

## Contributing

We welcome contributions to improve WasteDAO! Please:

1. Fork the repository
2. Create a feature branch
3. Add comprehensive tests for new functionality
4. Ensure all tests pass with `clarinet test`
5. Submit a pull request with detailed description

## Environmental Impact

WasteDAO aims to make a real-world environmental impact by:
- **Organizing Regular Cleanups**: Coordinated community action
- **Data Collection**: Tracking waste removal metrics
- **Awareness Building**: Education through participation
- **Scalable Model**: Framework replicable in other communities

## Future Enhancements

- **Mobile App Integration**: User-friendly interface for proposal management
- **GPS Integration**: Location verification for cleanup activities
- **Photo Evidence**: Before/after cleanup documentation
- **Impact Metrics**: Environmental impact calculations and reporting
- **Inter-DAO Collaboration**: Connect with other environmental DAOs
- **NFT Badges**: Recognition tokens for outstanding contributors

## License

MIT License - see LICENSE file for details

## Support

For questions, suggestions, or support:
- Create an issue on GitHub
- Join our community Discord
- Follow us on Twitter for updates

---

**Together, we can build cleaner, more sustainable communities through decentralized collaboration!** 🌱