# FeatureForge

**Customer-signal aggregator for weighted feature-request governance**

FeatureForge is a Clarity smart contract deployed on the Stacks blockchain that enables stakeholders to submit, vote on, and prioritize feature requests using a weighted governance model. It drives product roadmaps based on aggregated customer signals, ensuring that higher-tier stakeholders carry proportionally greater influence in shaping development priorities.

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Architecture](#architecture)
- [Constants Reference](#constants-reference)
- [Contract Functions](#contract-functions)
  - [Admin Management](#admin-management)
  - [Voter Registration](#voter-registration)
  - [Feature Submission](#feature-submission)
  - [Voting](#voting)
  - [Feature Status Management](#feature-status-management)
  - [Read-Only Functions](#read-only-functions)
- [Error Codes](#error-codes)
- [Installation](#installation)
- [Testing](#testing)
- [Deployment](#deployment)
- [Usage Examples](#usage-examples)
- [License](#license)

---

## Overview

Product teams often struggle to prioritize feature requests objectively. FeatureForge solves this by providing an on-chain governance layer where registered voters cast weighted votes on submitted feature requests. Vote weight is determined by a voter's tier (Basic, Pro, or Enterprise), producing a transparent, auditable signal that reflects both the volume and quality of demand for each feature.

### How It Works

1. The contract owner deploys the contract and optionally adds admins.
2. Admins register voters and assign them a weight tier.
3. Registered voters submit feature requests.
4. Registered voters cast one weighted vote per feature.
5. Admins review aggregated scores and update feature statuses to reflect roadmap decisions.

---

## Features

- **Weighted Voting** -- Three voter tiers (Basic, Pro, Enterprise) with weights of 1, 3, and 5 respectively, ensuring that high-value stakeholders have proportional influence.
- **Feature Lifecycle Management** -- Features progress through five statuses: Proposed, Approved, In Progress, Completed, and Rejected.
- **Admin Delegation** -- The contract owner can delegate management capabilities to additional admin principals.
- **Submission Gating** -- A global toggle allows admins to open or close feature submissions without redeploying the contract.
- **One Vote Per Voter Per Feature** -- Prevents double-voting while preserving transparency through on-chain vote records.
- **Aggregated Scoring** -- Each feature maintains a cumulative weighted score and raw vote count for flexible prioritization.
- **On-Chain Auditability** -- All submissions, votes, and status changes are recorded on the Stacks blockchain.

---

## Architecture

### Data Variables

| Variable | Type | Description |
|---|---|---|
| `feature-id-nonce` | `uint` | Auto-incrementing counter used to assign unique feature IDs. |
| `total-voters` | `uint` | Running count of all registered voters. |
| `submissions-open` | `bool` | Global flag controlling whether new feature submissions are accepted. |

### Data Maps

| Map | Key | Value | Description |
|---|---|---|---|
| `features` | `uint` (feature ID) | `{ title, description, submitter, status, total-weighted-score, vote-count, created-at }` | Core storage for all feature requests. |
| `votes` | `{ feature-id: uint, voter: principal }` | `{ weight: uint }` | Tracks individual votes and the weight applied. |
| `voter-registry` | `principal` | `{ tier: uint, registered-at: uint }` | Maps registered voters to their tier and registration block height. |
| `admins` | `principal` | `bool` | Tracks which principals have admin privileges. |

---

## Constants Reference

### Feature Status Codes

| Constant | Value | Description |
|---|---|---|
| `STATUS-PROPOSED` | `u1` | Feature has been submitted and is open for voting. |
| `STATUS-APPROVED` | `u2` | Feature has been approved and is open for voting. |
| `STATUS-IN-PROGRESS` | `u3` | Feature is actively being developed. Voting is closed. |
| `STATUS-COMPLETED` | `u4` | Feature development is complete. Voting is closed. |
| `STATUS-REJECTED` | `u5` | Feature has been rejected. Voting is closed. |

### Voter Weight Tiers

| Constant | Value | Vote Weight |
|---|---|---|
| `TIER-BASIC` | `u1` | 1x weight per vote |
| `TIER-PRO` | `u3` | 3x weight per vote |
| `TIER-ENTERPRISE` | `u5` | 5x weight per vote |

---

## Contract Functions

### Admin Management

#### `add-admin`

Adds a new admin principal. Restricted to the contract owner.

| Parameter | Type | Description |
|---|---|---|
| `new-admin` | `principal` | The principal to grant admin privileges to. |

**Returns:** `(response bool uint)` -- `(ok true)` on success.

**Authorization:** Contract owner only.

---

#### `remove-admin`

Removes an existing admin principal. Restricted to the contract owner.

| Parameter | Type | Description |
|---|---|---|
| `admin-to-remove` | `principal` | The principal to revoke admin privileges from. |

**Returns:** `(response bool uint)` -- `(ok true)` on success.

**Authorization:** Contract owner only.

---

#### `set-submissions-open`

Toggles whether new feature submissions are accepted. Can be used to freeze submissions during review periods.

| Parameter | Type | Description |
|---|---|---|
| `open` | `bool` | `true` to allow submissions, `false` to pause them. |

**Returns:** `(response bool uint)` -- `(ok true)` on success.

**Authorization:** Contract owner or admin.

---

### Voter Registration

#### `register-voter`

Registers a new voter at a specified weight tier. A principal can only be registered once.

| Parameter | Type | Description |
|---|---|---|
| `voter` | `principal` | The principal to register as a voter. |
| `tier` | `uint` | The weight tier to assign (`u1`, `u3`, or `u5`). |

**Returns:** `(response bool uint)` -- `(ok true)` on success.

**Authorization:** Contract owner or admin.

---

#### `update-voter-tier`

Updates an existing voter's weight tier. Does not retroactively change previously cast votes.

| Parameter | Type | Description |
|---|---|---|
| `voter` | `principal` | The registered voter whose tier will be updated. |
| `new-tier` | `uint` | The new weight tier to assign (`u1`, `u3`, or `u5`). |

**Returns:** `(response bool uint)` -- `(ok true)` on success.

**Authorization:** Contract owner or admin.

---

### Feature Submission

#### `submit-feature`

Submits a new feature request. The caller must be a registered voter and submissions must be open.

| Parameter | Type | Description |
|---|---|---|
| `title` | `(string-utf8 100)` | The feature title. Must be non-empty. |
| `description` | `(string-utf8 500)` | A detailed description of the feature request. |

**Returns:** `(response uint uint)` -- `(ok <feature-id>)` on success, where `<feature-id>` is the auto-assigned ID.

**Authorization:** Any registered voter (when submissions are open).

---

### Voting

#### `vote-on-feature`

Casts a weighted vote on a feature request. The vote weight is determined by the caller's registered tier. Each voter may vote only once per feature, and the feature must have a votable status (Proposed or Approved).

| Parameter | Type | Description |
|---|---|---|
| `feature-id` | `uint` | The ID of the feature to vote on. |

**Returns:** `(response uint uint)` -- `(ok <weight>)` on success, where `<weight>` is the vote weight that was applied.

**Authorization:** Any registered voter.

---

### Feature Status Management

#### `update-feature-status`

Updates the lifecycle status of a feature request. Setting a feature to In Progress, Completed, or Rejected will close it for further voting.

| Parameter | Type | Description |
|---|---|---|
| `feature-id` | `uint` | The ID of the feature to update. |
| `new-status` | `uint` | The new status code (`u1` through `u5`). |

**Returns:** `(response bool uint)` -- `(ok true)` on success.

**Authorization:** Contract owner or admin.

---

### Read-Only Functions

#### `get-feature`

Returns the full details of a feature request, or `none` if the ID does not exist.

| Parameter | Type | Description |
|---|---|---|
| `feature-id` | `uint` | The feature ID to look up. |

**Returns:** `(optional { title, description, submitter, status, total-weighted-score, vote-count, created-at })`

---

#### `get-feature-score`

Returns the current aggregated weighted score of a feature.

| Parameter | Type | Description |
|---|---|---|
| `feature-id` | `uint` | The feature ID to look up. |

**Returns:** `(response uint uint)` -- `(ok <score>)` or `(err u101)` if not found.

---

#### `get-feature-status`

Returns the current status code of a feature.

| Parameter | Type | Description |
|---|---|---|
| `feature-id` | `uint` | The feature ID to look up. |

**Returns:** `(response uint uint)` -- `(ok <status>)` or `(err u101)` if not found.

---

#### `get-vote-count`

Returns the raw number of votes cast on a feature (unweighted count).

| Parameter | Type | Description |
|---|---|---|
| `feature-id` | `uint` | The feature ID to look up. |

**Returns:** `(response uint uint)` -- `(ok <count>)` or `(err u101)` if not found.

---

#### `has-voted`

Checks whether a specific principal has already voted on a given feature.

| Parameter | Type | Description |
|---|---|---|
| `feature-id` | `uint` | The feature ID to check. |
| `voter` | `principal` | The principal to check. |

**Returns:** `bool` -- `true` if the principal has voted, `false` otherwise.

---

#### `get-voter-info`

Returns registration details for a voter, or `none` if the principal is not registered.

| Parameter | Type | Description |
|---|---|---|
| `voter` | `principal` | The principal to look up. |

**Returns:** `(optional { tier: uint, registered-at: uint })`

---

#### `get-total-features`

Returns the total number of feature requests that have been submitted.

**Parameters:** None.

**Returns:** `uint`

---

#### `get-total-voters`

Returns the total number of registered voters.

**Parameters:** None.

**Returns:** `uint`

---

#### `are-submissions-open`

Returns whether the contract is currently accepting new feature submissions.

**Parameters:** None.

**Returns:** `bool`

---

#### `is-contract-admin`

Checks whether a given principal has admin privileges (either the contract owner or an added admin).

| Parameter | Type | Description |
|---|---|---|
| `who` | `principal` | The principal to check. |

**Returns:** `bool`

---

## Error Codes

| Code | Constant | Description |
|---|---|---|
| `u100` | `ERR-NOT-AUTHORIZED` | Caller lacks the required permissions for this action. |
| `u101` | `ERR-FEATURE-NOT-FOUND` | The specified feature ID does not exist. |
| `u102` | `ERR-ALREADY-VOTED` | The caller has already voted on this feature. |
| `u103` | `ERR-INVALID-STATUS` | The provided status code is outside the valid range (u1-u5). |
| `u104` | `ERR-INVALID-TIER` | The provided tier value is not one of the allowed tiers. |
| `u105` | `ERR-EMPTY-TITLE` | The feature title must contain at least one character. |
| `u106` | `ERR-FEATURE-CLOSED` | The feature is no longer open for voting (status is not Proposed or Approved). |
| `u107` | `ERR-NOT-VOTER` | The principal is not a registered voter. |
| `u108` | `ERR-ALREADY-REGISTERED` | The principal is already registered in the voter registry. |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) (v2.0 or later)
- [Stacks CLI](https://docs.stacks.co/references/stacks-cli) (for mainnet/testnet deployment)
- Node.js 18+ (optional, for integration testing)

### Project Setup

1. Create a new Clarinet project:

```bash
clarinet new feature-forge
cd feature-forge
```

2. Create the contract file:

```bash
mkdir -p contracts
```

Save the FeatureForge contract source to `contracts/feature-forge.clar`.

3. Register the contract in `Clarinet.toml`:

```toml
[contracts.feature-forge]
path = "contracts/feature-forge.clar"
clarity_version = 2
epoch = 2.5
```

4. Verify the project compiles:

```bash
clarinet check
```

---

## Testing

### Running the Console

Launch an interactive REPL to test contract functions manually:

```bash
clarinet console
```

Example console session:

```clarity
;; Register a voter
(contract-call? .feature-forge register-voter 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5 u1)

;; Submit a feature as that voter
(contract-call? .feature-forge submit-feature u"Dark mode support" u"Add a system-wide dark mode toggle to reduce eye strain.")

;; Vote on the feature
(contract-call? .feature-forge vote-on-feature u0)

;; Check the score
(contract-call? .feature-forge get-feature-score u0)
```

### Unit Tests

Create test files in the `tests/` directory. Example using the Clarinet test framework with TypeScript:

```bash
mkdir -p tests
```

Create `tests/feature-forge.test.ts`:

```typescript
import { describe, it, expect } from "vitest";
import { Cl } from "@stacks/transactions";

describe("FeatureForge", () => {
  it("allows admin to register a voter", () => {
    const accounts = simnet.getAccounts();
    const deployer = accounts.get("deployer")!;
    const wallet1 = accounts.get("wallet_1")!;

    const result = simnet.callPublicFn(
      "feature-forge",
      "register-voter",
      [Cl.standardPrincipal(wallet1), Cl.uint(1)],
      deployer
    );

    expect(result.result).toBeOk(Cl.bool(true));
  });

  it("allows registered voter to submit a feature", () => {
    const accounts = simnet.getAccounts();
    const deployer = accounts.get("deployer")!;
    const wallet1 = accounts.get("wallet_1")!;

    simnet.callPublicFn(
      "feature-forge",
      "register-voter",
      [Cl.standardPrincipal(wallet1), Cl.uint(3)],
      deployer
    );

    const result = simnet.callPublicFn(
      "feature-forge",
      "submit-feature",
      [Cl.utf8("API rate limiting"), Cl.utf8("Implement configurable rate limits.")],
      wallet1
    );

    expect(result.result).toBeOk(Cl.uint(0));
  });

  it("prevents double voting", () => {
    const accounts = simnet.getAccounts();
    const deployer = accounts.get("deployer")!;
    const wallet1 = accounts.get("wallet_1")!;

    simnet.callPublicFn("feature-forge", "register-voter",
      [Cl.standardPrincipal(wallet1), Cl.uint(1)], deployer);
    simnet.callPublicFn("feature-forge", "submit-feature",
      [Cl.utf8("Feature A"), Cl.utf8("Description A")], wallet1);
    simnet.callPublicFn("feature-forge", "vote-on-feature",
      [Cl.uint(0)], wallet1);

    const secondVote = simnet.callPublicFn("feature-forge", "vote-on-feature",
      [Cl.uint(0)], wallet1);

    expect(secondVote.result).toBeErr(Cl.uint(102));
  });
});
```

Run the tests:

```bash
clarinet test
```

---

## Deployment

### Devnet (Local)

Start a local Stacks devnet with Clarinet:

```bash
clarinet devnet start
```

The contract will be automatically deployed to the local devnet using the settings in `settings/Devnet.toml`.

### Testnet

1. Configure your testnet settings in `settings/Testnet.toml` with your deployer address and mnemonic.

2. Ensure your deployer address has testnet STX. Obtain testnet tokens from the [Stacks Testnet Faucet](https://explorer.hiro.so/sandbox/faucet?chain=testnet).

3. Generate a deployment plan:

```bash
clarinet deployments generate --testnet
```

4. Deploy to testnet:

```bash
clarinet deployments apply --testnet
```

### Mainnet

1. Configure your mainnet settings in `settings/Mainnet.toml`. Ensure the deployer wallet is funded with sufficient STX to cover transaction fees.

2. Generate the deployment plan:

```bash
clarinet deployments generate --mainnet
```

3. Review the generated deployment plan carefully before applying.

4. Deploy to mainnet:

```bash
clarinet deployments apply --mainnet
```

**Important:** The `CONTRACT-OWNER` is set to `tx-sender` at deployment time. The principal that deploys the contract becomes the permanent owner. Ensure you deploy from the intended wallet.

---

## Usage Examples

### Typical Workflow

```
1. Deploy contract           --> Owner is set to deployer
2. add-admin(adminAddr)      --> Delegate admin rights
3. register-voter(voterA, u1)--> Register Basic tier voter
4. register-voter(voterB, u5)--> Register Enterprise tier voter
5. submit-feature(...)       --> voterA submits "SSO Integration"  (ID: u0)
6. vote-on-feature(u0)       --> voterA votes (score += 1)
7. vote-on-feature(u0)       --> voterB votes (score += 5)
8. get-feature-score(u0)     --> Returns (ok u6)
9. update-feature-status     --> Admin approves feature (status -> u2)
```

### Calculating Priority

The `total-weighted-score` field on each feature provides a direct comparison metric. A feature with 2 Enterprise votes (score: 10) outranks a feature with 8 Basic votes (score: 8), reflecting the higher-value signal from Enterprise stakeholders.

---

## License

This project is unlicensed. Specify your preferred license before distribution.