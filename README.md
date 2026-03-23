# 🌳 Forest Revival Initiative — Smart Contract

A Clarity smart contract for managing reforestation campaigns on the Stacks blockchain. Planters register, set tree-planting goals, log their progress, and earn rewards and medals for completing campaigns.

---

## Overview

The Forest Revival Initiative incentivizes real-world tree planting by tracking planting campaigns on-chain. Participants earn **green credits**, advance through **forester levels**, collect **medals**, and can withdraw token rewards upon completing their campaigns.

---

## Features

- **Planter registration** — onboard as a tree planter with a persistent profile
- **Planting campaigns** — define a tree goal, deadline, and forest region
- **Activity logging** — record trees planted against active campaigns
- **Reward system** — claim token rewards upon fulfilling a campaign goal
- **Green credits & levels** — accumulate credits per tree planted and level up automatically
- **Medals** — earn commemorative on-chain medals for each completed campaign
- **Treasury management** — admin-controlled fund that backs campaign rewards

---

## Contract Architecture

### Data Variables

| Variable | Type | Description |
|---|---|---|
| `forest-admin` | `principal` | Contract administrator |
| `green-treasury` | `uint` | Pool of funds available for rewards |
| `planter-registry` | `uint` | Total number of registered planters |

### Data Maps

| Map | Key | Description |
|---|---|---|
| `tree-planters` | `principal` | Planter profile (credits, level, days, rewards, campaign count) |
| `planting-campaigns` | `{planter, campaign-id}` | Campaign details (goal, progress, deadline, reward, region) |
| `forester-medals` | `principal` | List of medals earned (up to 10) |

---

## Public Functions

### `become-tree-planter`
Registers the caller as a new tree planter.

```clarity
(become-tree-planter) → (ok true)
```

- Fails with `ERR-PLANTER-EXISTS` if the caller is already registered.
- Initializes the planter at forester level 1 with zero credits.

---

### `initiate-campaign`
Creates a new planting campaign for the caller.

```clarity
(initiate-campaign (tree-goal uint) (end-date uint) (region (string-ascii 20))) → (ok campaign-id)
```

| Parameter | Description |
|---|---|
| `tree-goal` | Number of trees to plant (must be > 0) |
| `end-date` | Deadline expressed as a **burn block height** (must be greater than the current `burn-block-height`) |
| `region` | Forest region name (max 20 characters) |

- Reward is calculated at creation time via `calculate-tree-reward`.
- Returns the new `campaign-id`.

---

### `record-tree-planting`
Logs trees planted against an active campaign.

```clarity
(record-tree-planting (campaign-id uint) (trees-count uint)) → (ok {planted, fulfilled, credits})
```

| Parameter | Description |
|---|---|
| `campaign-id` | ID of the campaign to update |
| `trees-count` | Number of trees planted in this activity |

- Awards **10 green credits** per tree planted.
- Updates the planter's forester level automatically.
- If the campaign goal is reached, marks the campaign as fulfilled and awards a medal.
- Fails if the campaign is already fulfilled or past its deadline.

---

### `withdraw-tree-rewards`
Claims the token reward for a fulfilled campaign.

```clarity
(withdraw-tree-rewards (campaign-id uint)) → (ok reward-amount)
```

- Requires the campaign to be marked as fulfilled.
- Deducts the reward from the treasury and records it in the planter's `harvested-rewards`.
- Fails with `ERR-TREASURY-DEPLETED` if the treasury cannot cover the reward.

---

## Read-Only Functions

| Function | Description |
|---|---|
| `get-planter-profile (planter)` | Returns the full profile of a planter |
| `get-campaign-status (planter) (campaign-id)` | Returns details of a specific campaign |
| `get-planter-medals (planter)` | Returns the list of medals earned by a planter |
| `get-initiative-metrics` | Returns total registered planters and treasury balance |

---

## Admin Functions

### `fund-green-treasury`
Deposits funds into the reward treasury.

```clarity
(fund-green-treasury (amount uint)) → (ok true)
```

- Admin only. Fails with `ERR-ADMIN-ONLY` for any other caller.

### `reassign-forest-admin`
Transfers admin rights to a new principal.

```clarity
(reassign-forest-admin (new-admin principal)) → (ok true)
```

- Admin only. The new admin must differ from the current one.

---

## Reward & Credit Formulas

| Mechanic | Formula |
|---|---|
| Green credits per tree | `trees × 10` |
| Campaign reward | `(tree-goal ÷ 100) × 100` |
| Forester level | `1 + (total-credits ÷ 1000)` |

> **Note:** The campaign reward formula effectively returns `tree-goal` rounded down to the nearest 100, then divided by 100 (integer division). For example, a goal of 500 trees yields a reward of `5` units.

---

## Error Codes

| Code | Constant | Cause |
|---|---|---|
| `u100` | `ERR-ADMIN-ONLY` | Caller is not the forest admin |
| `u101` | `ERR-PLANTER-EXISTS` | Caller is already registered |
| `u102` | `ERR-PLANTER-NOT-FOUND` | Caller is not a registered planter |
| `u103` | `ERR-INVALID-OBJECTIVE` | Invalid goal, deadline, or region |
| `u104` | `ERR-TREASURY-DEPLETED` | Treasury has insufficient funds |
| `u105` | `ERR-INVALID-DEPOSIT` | Deposit amount must be > 0 |
| `u106` | `ERR-INVALID-PLANTING` | Trees-count must be > 0 |
| `u107` | `ERR-INVALID-CAMPAIGN` | Campaign ID does not exist |

---

## Usage Flow

```
1. Admin deploys contract and calls fund-green-treasury to seed the reward pool.

2. User calls become-tree-planter to register.

3. User calls initiate-campaign with a tree goal, deadline, and region.

4. User calls record-tree-planting one or more times to log progress.

5. Once the goal is met, the campaign is automatically marked fulfilled
   and a medal is awarded.

6. User calls withdraw-tree-rewards to claim their token reward.
```

---

## Limitations & Considerations

- Each planter can hold a **maximum of 10 medals**. Additional medals cannot be awarded once this limit is reached (the contract will panic on overflow).
- Campaign IDs are sequential and stored as the count of ongoing campaigns — there is no mechanism to delete or archive campaigns.
- The contract does not perform actual STX/token transfers; `green-treasury` is an internal accounting variable and rewards are tracked on-chain rather than transferred natively.
- Deadlines are enforced using **`burn-block-height`** (Bitcoin block height, ~10 min/block) rather than Unix timestamps. Callers must pass `end-date` as a future burn block height, not a timestamp.
- Medal names are formed by concatenating the prefix `"Reforested"` with the campaign's `forest-region` (e.g. `"ReforestedAmazon Basin"`). The combined string must not exceed 30 characters, which is guaranteed by the 20-character region limit.

---

## License

This contract is provided as open-source software. See repository root for license details.