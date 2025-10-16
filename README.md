
## Overview

ToxiTrack is a decentralized community hazard tracking system built on the Stacks blockchain. It enables citizens, environmental organizations, and authorities to report, verify, and track toxic waste incidents in their communities, creating a transparent and immutable record of environmental hazards.

## Features

### Core Functionality
- **Incident Reporting**: Submit detailed toxic waste incident reports with location, severity, and evidence
- **Reporter Registry**: Manage verified reporters and their reputation scores
- **Community Verification**: Allow community members to verify and validate reports
- **Severity Classification**: Categorize incidents by severity level (LOW, MEDIUM, HIGH, CRITICAL)
- **Status Tracking**: Monitor incident resolution status (REPORTED, INVESTIGATING, RESOLVED, CLOSED)

### Smart Contracts

#### 1. Toxic Waste Tracker (`toxic-waste-tracker.clar`)
The main contract that handles:
- Incident reporting and storage
- Report status updates
- Severity assessment
- Community voting on incidents
- Report retrieval and querying

#### 2. Reporter Registry (`reporter-registry.clar`)
Manages the reporter ecosystem:
- Reporter registration and verification
- Reputation scoring system
- Reporter status management
- Activity tracking

## Contract Architecture

### Data Structures

**Incident Report**:
- `id`: Unique incident identifier
- `reporter`: Principal of the reporting user
- `location`: Geographical coordinates or description
- `description`: Detailed incident description
- `severity`: Severity level (u1-u4)
- `status`: Current status (u1-u4)
- `timestamp`: Block height when reported
- `evidence-hash`: Hash of supporting evidence
- `votes-confirm`: Number of confirming votes
- `votes-dispute`: Number of disputing votes

**Reporter Profile**:
- `principal`: Reporter's Stacks address
- `is-verified`: Verification status
- `reputation-score`: Reputation points (0-1000)
- `reports-submitted`: Total number of reports
- `registration-block`: Block height when registered

## Usage

### For Community Members
1. Register as a reporter through the reporter registry
2. Submit incident reports with detailed information
3. Vote to verify or dispute other reports
4. Track incident resolution progress

### For Authorities
1. Monitor reported incidents in their jurisdiction
2. Update incident status as investigation progresses
3. Mark incidents as resolved when appropriate

### For Environmental Organizations
1. Access comprehensive data on toxic waste incidents
2. Analyze trends and patterns in environmental hazards
3. Coordinate response efforts with other stakeholders

## Security Features

- **Immutable Records**: All reports are stored permanently on the blockchain
- **Reputation System**: Prevents spam through reporter scoring
- **Community Verification**: Multiple stakeholders can validate reports
- **Access Controls**: Only verified reporters can submit certain types of reports
- **Data Integrity**: Evidence hashing ensures report authenticity

## Development

### Prerequisites
- Clarinet CLI tool
- Node.js and npm
- Stacks wallet for testing

### Installation
```bash
git clone <repository-url>
cd ToxiTrack
npm install
```

### Testing
```bash
clarinet check
clarinet test
```

### Deployment
```bash
clarinet deploy --testnet
```

## Contract Functions

### Public Functions
- `report-incident`: Submit a new toxic waste incident
- `register-reporter`: Register as a verified reporter
- `vote-on-incident`: Vote to confirm or dispute a report
- `update-incident-status`: Update the status of an incident
- `get-incident-by-id`: Retrieve incident details by ID

### Read-Only Functions
- `get-reporter-info`: Get reporter profile information
- `get-incidents-by-location`: Filter incidents by location
- `get-incidents-by-severity`: Filter incidents by severity
- `get-reporter-reputation`: Get a reporter's reputation score
- `count-total-incidents`: Get total number of reported incidents

## Contributing

We welcome contributions from the community! Please:

1. Fork the repository
2. Create a feature branch
3. Write tests for your changes
4. Ensure all tests pass with `clarinet check`
5. Submit a pull request

## License

This project is licensed under the MIT License - see the LICENSE file for details.

## Disclaimer

ToxiTrack is a community-driven platform. While we strive for accuracy, users should verify critical information through official channels. The system is designed to complement, not replace, official environmental monitoring systems.

## Support

For questions, issues, or contributions, please open an issue on our GitHub repository or contact our development team.

---

*Building a safer, more transparent world through decentralized environmental monitoring.*