## Overview

SteamDAO is a decentralized platform that funds and manages student innovation projects in STEAM (Science, Technology, Engineering, Arts, and Mathematics) fields. The platform enables students to propose innovative projects, receive funding through community voting, and track milestone-based progress.

## Features

### Project Management
- **Project Proposals**: Students can submit detailed project proposals with funding requirements
- **Milestone Tracking**: Projects are divided into milestones with specific deliverables
- **Progress Monitoring**: Track completion status of each milestone

### Funding Mechanism
- **Community Funding**: Members can contribute STX tokens to fund projects
- **Voting System**: Community votes on which projects receive funding
- **Milestone-Based Releases**: Funds are released incrementally as milestones are completed
- **Refund System**: Contributors can request refunds if projects fail to meet milestones

### Governance
- **Democratic Voting**: One token equals one vote
- **Proposal Lifecycle**: Projects go through submission, voting, funding, and execution phases
- **Admin Controls**: Platform administrators can moderate and manage the ecosystem

## Smart Contract Functions

### Public Functions

#### Project Creation & Management
- `create-project`: Submit a new STEAM project proposal
- `add-milestone`: Add milestones to approved projects
- `complete-milestone`: Mark milestones as completed
- `approve-milestone`: Approve milestone completion (admin)

#### Funding
- `fund-project`: Contribute STX to a project
- `request-refund`: Request refund if project fails
- `release-milestone-funds`: Release funds for completed milestones

#### Voting
- `vote-on-project`: Cast vote to approve/reject a project
- `finalize-voting`: Close voting period and determine outcome

### Read-Only Functions
- `get-project`: Retrieve project details
- `get-milestone`: Get milestone information
- `get-project-funding`: Check funding status
- `get-vote-count`: View voting results
- `is-project-active`: Check if project is active

## Project Lifecycle

1. **Submission**: Student submits project proposal with description, funding goal, and duration
2. **Voting Period**: Community votes for 1000 blocks (~7 days)
3. **Funding**: Approved projects enter funding phase
4. **Execution**: Creator adds milestones and completes them progressively
5. **Fund Release**: Funds released as milestones are approved by admins
6. **Completion**: Project marked complete when all milestones done

## Data Structures

### Project
- ID, creator, title, description
- Funding goal and raised amount
- Status (pending, active, completed, failed)
- Voting period, vote counts
- Milestone tracking

### Milestone
- Project ID, milestone number
- Description, funding allocation
- Completion and approval status

### Contributions
- Contributor address, project ID
- Amount contributed
- Refund status

## Security Features

- Owner-only functions for admin actions
- Refund protection for contributors
- Milestone-based fund release prevents fraud
- Voting period enforcement
- Input validation on all parameters

## Getting Started

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Installation

```bash
git clone <repository-url>
cd steam-dao
clarinet check
```

### Testing

```bash
clarinet test
```

### Deployment

```bash
clarinet deploy
```

## Configuration Files

- `Clarinet.toml`: Project configuration
- `package.json`: Node dependencies
- `settings/`: Network-specific settings

## Contributing

Contributions are welcome! Please submit pull requests or open issues for improvements.

## License

MIT License
