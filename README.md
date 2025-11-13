# 🐟 Sustainable Fishing Traceability & Bounty System

A blockchain-based smart contract system that promotes sustainable fishing practices through sensor verification and bounty rewards.

## 🌊 Overview

This Clarity smart contract enables:
- 📊 **Catch Registration**: Fishers register their catches with species, weight, and location data
- 🔍 **Sensor Verification**: Trusted sensors/oracles verify catch sustainability 
- 💰 **Bounty Rewards**: Sustainable catches earn STX token bounties
- 📈 **Traceability**: Complete fishing activity tracking and statistics

## 🚀 Features

### Fisher Functions
- `register-catch` - Record new fishing catch with metadata
- `claim-bounty` - Claim STX rewards for verified sustainable catches
- `fund-bounty-pool` - Contribute STX to the reward pool

### Sensor/Oracle Functions  
- `verify-catch` - Verify catch sustainability status
- Reputation system based on verification accuracy

### Admin Functions
- `register-sensor` - Add new verification sensors
- `deactivate-sensor` - Remove malicious sensors  
- `set-bounty-rate` - Adjust STX reward per kg
- `emergency-withdraw` - Contract owner emergency functions

### Read-Only Functions
- `get-catch` - Fetch catch details by ID
- `get-fisher-stats` - View fisher's performance metrics
- `get-sensor` - Check sensor status and reputation
- `get-bounty-pool` - View available reward balance
- `calculate-bounty` - Estimate rewards for catch weight

## 💻 Usage

### 1. Setup
```bash
clarinet console
```

### 2. Register as Fisher
```clarity
(contract-call? .Sustainable-Fishing-Traceability register-catch "Tuna" u50 "Pacific Ocean - 34.0522N, 118.2437W")
```

### 3. Sensor Verification
```clarity
(contract-call? .Sustainable-Fishing-Traceability verify-catch u1 true)
```

### 4. Claim Bounty
```clarity
(contract-call? .Sustainable-Fishing-Traceability claim-bounty u1)
```

### 5. Fund Reward Pool
```clarity
(contract-call? .Sustainable-Fishing-Traceability fund-bounty-pool)
```

## 📋 Contract Constants

| Constant | Value | Description |
|----------|-------|-------------|
| `bounty-per-kg` | 100 STX | Default reward rate per kilogram |
| Error codes | u100-u105 | Various error conditions |

## 🗺️ Data Structures

### Catches Map
- **catch-id** → catch details (fisher, species, weight, location, verification status)

### Sensors Map  
- **sensor-id** → sensor info (active status, reputation score, total verifications)

### Fisher Stats Map
- **fisher** → performance metrics (total catches, sustainable catches, earned bounties)

## 🎯 Sustainability Tracking

The contract tracks:
- ✅ Total catches vs sustainable catches ratio
- 🏆 Fisher sustainability ratings (0-100%)  
- 📊 Sensor verification accuracy scores
- 💎 Cumulative bounty distributions

## 🔒 Security Features

- Owner-only sensor management
- Catch verification prevents double-claiming
- Sensor reputation system deters false verifications
- Emergency withdrawal capabilities for contract owner

## 🌱 Environmental Impact

This system incentivizes:
- 🐠 Sustainable fishing practices
- 📍 Accurate location reporting  
- 🔬 Scientific data collection
- 🌍 Ocean conservation efforts

## 🛠️ Development

Built with [Clarinet](https://github.com/hirosystems/clarinet) for Stacks blockchain.

### Testing
```bash
clarinet test
```

### Deployment
```bash
clarinet deploy
```

---

**🌊 Help preserve our oceans through blockchain technology! 🌊**
