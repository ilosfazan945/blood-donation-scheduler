## Overview

This smart contract manages blood donation appointments and rewards donors with tokens based on their donation history, punctuality, and consistency. Hospitals and donation centers can register, create appointment slots, and track donor performance metrics.

## Core Features

### Donor Management
- Donor registration with unique profiles
- Track donation history and appointment records
- Monitor punctuality rates and consistency metrics
- Accumulate reward tokens for successful donations

### Appointment Scheduling
- Create and manage appointment slots with specific time windows
- Book appointments with available capacity tracking
- Cancel appointments with token penalties
- Check-in and complete donation records

### Hospital Registration
- Register donation centers and hospitals
- Manage appointment slot availability
- Track total donations processed
- Monitor facility performance

### Token Reward System
- Base rewards for completed donations
- Bonus multipliers for consistent donors
- Punctuality incentives for on-time arrivals
- Penalty system for no-shows and late cancellations

### Analytics and Metrics
- Donor reliability scores
- Completion rates
- Average donations per donor
- Token distribution statistics

## Contract Functions

### Administrative
- `initialize`: Set up contract owner and parameters
- `register-hospital`: Add new donation centers
- `update-reward-rates`: Modify token distribution parameters

### Hospital Operations
- `create-appointment-slot`: Open new donation time slots
- `cancel-slot`: Remove available appointments
- `check-in-donor`: Record donor arrival
- `complete-donation`: Finalize donation and distribute rewards

### Donor Operations
- `register-donor`: Create donor profile
- `book-appointment`: Reserve donation slot
- `cancel-appointment`: Remove booking
- `claim-rewards`: Withdraw accumulated tokens

### Query Functions
- `get-donor-info`: Retrieve donor statistics
- `get-appointment-details`: View slot information
- `get-hospital-stats`: Check facility metrics
- `calculate-reward-amount`: Preview token rewards

## Token Economics

Donors earn tokens through:
- **Base Donation Reward**: 100 tokens per completed donation
- **Consistency Bonus**: Up to 50% additional for regular donors (5+ donations)
- **Punctuality Bonus**: 20% extra for on-time check-ins
- **First-Time Bonus**: 50 extra tokens for initial donation

Penalties apply for:
- **Late Cancellation**: 25 token deduction (less than 24 hours notice)
- **No-Show**: 50 token deduction and reliability score impact

## Data Structures

### Donor Profile
- Principal address
- Total donations completed
- Appointments booked
- Cancellations made
- Token balance
- Reliability score
- Registration timestamp

### Appointment Slot
- Unique slot ID
- Hospital principal
- Scheduled time
- Capacity and current bookings
- Slot status (active/completed/cancelled)
- Token reward amount

### Hospital Record
- Principal address
- Name and registration time
- Total donations processed
- Active status

## Usage Example

1. Hospital registers: `(contract-call? .blood-donation-scheduler register-hospital "City Blood Bank")`
2. Hospital creates slots: `(contract-call? .blood-donation-scheduler create-appointment-slot u1735689600 u10 u100)`
3. Donor registers: `(contract-call? .blood-donation-scheduler register-donor)`
4. Donor books: `(contract-call? .blood-donation-scheduler book-appointment u1)`
5. Check-in on arrival: `(contract-call? .blood-donation-scheduler check-in-donor u1 donor-principal)`
6. Complete donation: `(contract-call? .blood-donation-scheduler complete-donation u1 donor-principal)`
7. Claim rewards: `(contract-call? .blood-donation-scheduler claim-rewards)`

## Development

Built with Clarinet and Clarity for the Stacks blockchain.

### Prerequisites
- Clarinet CLI installed
- Basic understanding of Clarity smart contracts

### Testing
```bash
clarinet check
clarinet test
```

## Security Considerations

- Only registered hospitals can create and manage slots
- Donors cannot double-book appointments
- Token balances are internally tracked and secured
- Time-based validations prevent gaming the system
- Reliability scores prevent abuse of cancellation policies

## Future Enhancements

- Blood type matching for urgent needs
- Emergency appointment prioritization
- Donor milestone achievements
- Hospital reputation system
- Cross-facility donation tracking
