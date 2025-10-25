# Medication Reminder with Rewards Smart Contract

A Clarity smart contract that incentivizes medication adherence through blockchain-based tracking and reward distribution on the Stacks blockchain.

## Overview

This smart contract helps patients maintain medication schedules by tracking adherence and rewarding consistent compliance with STX tokens. It combines healthcare accountability with tokenized incentives to improve treatment outcomes.

## Key Features

### 📋 Medication Management
- **Add Medications**: Patients can register medications with name, dosage, and frequency
- **Track Schedules**: Automatic calculation of when doses are due based on frequency
- **Deactivate Medications**: Remove medications when treatment is complete

### ✅ Adherence Tracking
- **Record Doses**: Log each medication dose taken with blockchain timestamp
- **On-Time Verification**: 20-block grace period to determine if dose was taken on time
- **Immutable Records**: All adherence data stored permanently on-chain

### 🔥 Streak System
- **Current Streak**: Tracks consecutive on-time doses
- **Longest Streak**: Records personal best adherence streak
- **Streak Reset**: Automatically resets when dose is missed or late

### 🎁 Reward Mechanism
- **Base Rewards**: Earn tokens for each on-time dose (default: 100 units)
- **Streak Bonuses**: Additional rewards for maintaining 7+ day streaks (50 units per week)
- **Claimable Rewards**: Accumulate pending rewards and claim when minimum streak is met
- **Fundable Pool**: Contract can receive STX deposits to fund reward distribution

## Contract Architecture

### Data Structures

**Medications Map**
```clarity
{ med-id: uint } → {
  patient, name, dosage, 
  frequency-hours, start-block,
  active, total-doses
}
```

**Adherence Records**
```clarity
{ patient, med-id, dose-number } → {
  taken-block, on-time, verified
}
```

**Patient Statistics**
```clarity
{ patient } → {
  total-medications, current-streak,
  longest-streak, total-rewards, pending-rewards
}
```

## Usage Guide

### For Patients

**1. Add a Medication**
```clarity
(contract-call? .medication-reminder add-medication 
  "Aspirin" 
  "100mg" 
  u24) ;; Take every 24 hours
```

**2. Record Taking a Dose**
```clarity
(contract-call? .medication-reminder record-dose u1)
```
- Must be taken at or after scheduled time
- 20-block grace period for "on-time" status
- Automatically updates streak and pending rewards

**3. Claim Rewards**
```clarity
(contract-call? .medication-reminder claim-rewards)
```
- Requires minimum 7-day streak
- Transfers pending rewards to your account
- Resets pending rewards to zero

**4. Check Your Stats**
```clarity
(contract-call? .medication-reminder get-patient-stats tx-sender)
```

**5. Deactivate Medication**
```clarity
(contract-call? .medication-reminder deactivate-medication u1)
```

### For Contract Owner

**Set Base Reward Amount**
```clarity
(contract-call? .medication-reminder set-base-reward u150)
```

**Set Streak Bonus**
```clarity
(contract-call? .medication-reminder set-streak-bonus u75)
```

**Set Minimum Streak Requirement**
```clarity
(contract-call? .medication-reminder set-min-streak u10)
```

### For Sponsors/Funders

**Fund the Reward Pool**
```clarity
(contract-call? .medication-reminder fund-reward-pool u10000)
```

## Read-Only Functions

- `get-medication`: Retrieve medication details by ID
- `get-adherence-record`: View specific dose record
- `get-patient-stats`: Check patient statistics
- `get-reward-pool`: View total available rewards
- `get-base-reward`: Check current base reward amount
- `calculate-reward`: Calculate reward for a given streak
- `is-dose-due`: Check if a medication dose is due

## Error Codes

| Code | Constant | Description |
|------|----------|-------------|
| u100 | err-owner-only | Action restricted to contract owner |
| u101 | err-not-found | Medication or record not found |
| u102 | err-already-exists | Resource already exists |
| u103 | err-unauthorized | User not authorized for action |
| u104 | err-invalid-input | Invalid parameter provided |
| u105 | err-already-taken | Dose already recorded |
| u106 | err-too-early | Dose taken before scheduled time |
| u107 | err-insufficient-funds | Reward pool has insufficient funds |
| u108 | err-streak-not-met | Minimum streak requirement not met |

## Reward Calculation

**Base Reward**: Fixed amount per on-time dose (default: 100)

**Streak Bonus**: Additional reward for maintaining streaks
```
bonus = streak_bonus × (current_streak ÷ min_streak)
total_reward = base_reward + bonus
```

**Example**: With 14-day streak and default settings:
- Base: 100
- Bonus: 50 × (14 ÷ 7) = 100
- Total: 200 units per dose

## Time Calculations

- **Frequency**: Set in hours (e.g., u24 = once daily)
- **Block Conversion**: 1 hour ≈ 10 blocks
- **Grace Period**: 20 blocks (~2 hours) to mark dose as "on-time"
- **Scheduled Time**: `start-block + (dose-number × frequency × 10)`

## Security Features

- ✅ Owner-only administrative functions
- ✅ Patient authorization for medication actions
- ✅ Prevents double-recording of doses
- ✅ Validates sufficient reward pool before claims
- ✅ Enforces minimum streak for reward claims
- ✅ Immutable adherence records

## Use Cases

1. **Clinical Trials**: Track participant compliance with medication schedules
2. **Chronic Disease Management**: Incentivize long-term medication adherence
3. **Healthcare Programs**: Reward patients for maintaining treatment plans
4. **Insurance Incentives**: Reduce premiums for verified medication compliance
5. **Research Studies**: Collect verifiable adherence data

## Limitations

- Relies on patient self-reporting (no automated verification)
- Requires blockchain transaction for each dose recording
- Reward pool must be funded by external parties
- Block time variability may affect precise scheduling

## Future Enhancements

- Integration with IoT medication dispensers
- Multi-signature verification from healthcare providers
- NFT badges for milestone achievements
- Family/caregiver notification system
- Export adherence reports to healthcare providers
