# Brewline

A coffee bean traceability protocol deployed on the Stacks blockchain. Brewline creates an immutable, auditable chain of custody for coffee batches — recording origin, processing method, roast profile, certifications, and custody transfers at every step from plantation to point of sale.

---

## Table of Contents

- [Overview](#overview)
- [Features](#features)
- [Architecture](#architecture)
  - [Actors](#actors)
  - [Batch Lifecycle](#batch-lifecycle)
  - [Data Model](#data-model)
- [Contract Reference](#contract-reference)
  - [Auditor Management](#auditor-management)
  - [Plantation Registration](#plantation-registration)
  - [Roaster Registration](#roaster-registration)
  - [Retailer Registration](#retailer-registration)
  - [Batch Management](#batch-management)
  - [Roasting](#roasting)
  - [Custody Transfers](#custody-transfers)
  - [Packaging and Distribution](#packaging-and-distribution)
  - [Retail](#retail)
  - [Auditing and Certification](#auditing-and-certification)
  - [Read-Only Queries](#read-only-queries)
- [Constants and Enumerations](#constants-and-enumerations)
- [Error Codes](#error-codes)
- [Installation](#installation)
- [Deployment](#deployment)
- [Usage Examples](#usage-examples)

---

## Overview

Brewline is a Clarity smart contract that provides end-to-end provenance tracking for coffee. Each coffee batch is assigned an on-chain record that travels through a defined lifecycle: harvested, processed, roasted, packaged, distributed, and sold. At every stage, participants — plantations, roasters, and retailers — append verified data. Third-party auditors approved by the contract owner can submit independent certifications for fair-trade and organic status, producing a tamper-proof record consumers and buyers can trust.

---

## Features

- **Plantation registry** — Records origin metadata including country, region, GPS coordinates, altitude, fair-trade status, and organic status.
- **Roaster registry** — Tracks roasters with an optional certification flag granted by the contract owner.
- **Retailer registry** — Registers point-of-sale participants in the supply chain.
- **Batch creation and lifecycle management** — Each coffee batch progresses through six immutable stages gated by role checks.
- **Roast profiles** — Captures roast level, duration, temperature, first-crack timing, development ratio, and tasting notes.
- **Custody transfer log** — Records every custody handoff between parties with quantity and stage snapshots.
- **Third-party audits** — Approved auditors submit verifiable fair-trade, organic, or quality assessments that can flip batch certification flags.
- **Full provenance query** — A single call returns a batch's origin, roast profile, transfer count, and audit count.
- **Human-readable label helpers** — Read-only functions decode numeric stage, roast-level, and processing-method codes into strings.
- **Protocol statistics** — A global stats call returns aggregate totals for all registered entities and events.

---

## Architecture

### Actors

| Actor | Role |
|---|---|
| Contract Owner | Deploys the contract, manages auditor approvals, and certifies roasters. |
| Plantation Owner | Registers their plantation, creates batches, and advances batch stage from harvested to processed. |
| Roaster | Registers as a roaster, records roast profiles, marks batches as packaged and distributed. |
| Retailer | Registers as a retailer and marks batches as sold. |
| Auditor | Approved by the contract owner. Submits third-party audit records against batches. |

Each actor role is derived from `tx-sender`. One principal maps to at most one plantation, one roaster registration, or one retailer registration.

### Batch Lifecycle

Batches move forward through stages sequentially. No stage can be skipped.

```
HARVESTED (1) --> PROCESSED (2) --> ROASTED (3) --> PACKAGED (4) --> DISTRIBUTED (5) --> SOLD (6)
```

| Stage | Triggered By |
|---|---|
| HARVESTED | `create-batch` (plantation owner) |
| PROCESSED | `advance-batch-stage` (plantation owner) |
| ROASTED | `record-roast-profile` (roaster) |
| PACKAGED | `mark-packaged` (roaster) |
| DISTRIBUTED | `mark-distributed` (roaster) |
| SOLD | `mark-sold` (retailer) |

### Data Model

**Plantations** — Keyed by auto-incrementing `plantation-id`. Indexed by owner principal via `PlantationByOwner`.

**Roasters** — Keyed by auto-incrementing `roaster-id`. Indexed by owner principal via `RoasterByOwner`.

**Retailers** — Keyed by auto-incrementing `retailer-id`. Indexed by owner principal via `RetailerByOwner`.

**Batches** — Keyed by auto-incrementing `batch-id`. Stores all harvest metadata plus current lifecycle stage.

**RoastProfiles** — Keyed by `batch-id`. One profile per batch. Written once and immutable.

**Transfers** — Keyed by auto-incrementing `transfer-id`. Each batch maintains a sequential index of its transfer IDs via `BatchTransferIndex` and `BatchTransferCount`.

**Audits** — Keyed by auto-incrementing `audit-id`. Each batch maintains a sequential index of its audit IDs via `BatchAuditIndex` and `BatchAuditCount`.

**ApprovedAuditors** — Keyed by principal. Set and unset by the contract owner.

---

## Contract Reference

### Auditor Management

#### `add-auditor`

```clarity
(define-public (add-auditor (auditor principal)))
```

Adds a principal to the approved auditors set. Only callable by the contract owner.

| Parameter | Type | Description |
|---|---|---|
| auditor | principal | The Stacks address to approve as an auditor. |

Returns `(ok true)` on success. Errors with `ERR-NOT-AUTHORIZED` if called by any address other than the contract owner.

---

#### `remove-auditor`

```clarity
(define-public (remove-auditor (auditor principal)))
```

Revokes auditor approval for the given principal. Only callable by the contract owner. Sets the `approved` flag to `false` rather than deleting the record.

| Parameter | Type | Description |
|---|---|---|
| auditor | principal | The Stacks address to remove from the approved auditor set. |

Returns `(ok true)` on success. Errors with `ERR-NOT-AUTHORIZED` if called by any address other than the contract owner.

---

### Plantation Registration

#### `register-plantation`

```clarity
(define-public (register-plantation
    (name       (string-ascii 80))
    (country    (string-ascii 40))
    (region     (string-ascii 60))
    (altitude-m uint)
    (latitude   int)
    (longitude  int)
    (fair-trade bool)
    (organic    bool)))
```

Registers the calling principal as a plantation owner. Each principal may register only one plantation.

| Parameter | Type | Description |
|---|---|---|
| name | string-ascii 80 | Display name of the plantation. |
| country | string-ascii 40 | Country of origin. |
| region | string-ascii 60 | Sub-national region or province. |
| altitude-m | uint | Growing altitude in meters above sea level. |
| latitude | int | Latitude in signed integer form (e.g., degrees times 1000000). |
| longitude | int | Longitude in signed integer form. |
| fair-trade | bool | Whether the plantation holds fair-trade status at registration time. |
| organic | bool | Whether the plantation holds organic certification at registration time. |

Returns `(ok plantation-id)` on success. Errors with `ERR-ALREADY-REGISTERED` if the caller already has a plantation.

---

#### `update-plantation-fair-trade`

```clarity
(define-public (update-plantation-fair-trade (fair-trade bool)))
```

Updates the fair-trade flag on the caller's plantation record. Callable only by the plantation owner.

| Parameter | Type | Description |
|---|---|---|
| fair-trade | bool | New fair-trade status. |

Returns `(ok true)` on success. Errors with `ERR-PLANTATION-NOT-FOUND` if the caller has no registered plantation.

---

#### `deactivate-plantation`

```clarity
(define-public (deactivate-plantation))
```

Sets the `active` flag on the caller's plantation to `false`. Inactive plantations cannot create new batches. Returns `(ok true)` on success.

---

### Roaster Registration

#### `register-roaster`

```clarity
(define-public (register-roaster
    (name     (string-ascii 80))
    (location (string-ascii 80))))
```

Registers the calling principal as a roaster. Each principal may register only one roaster entry. New roasters are initially uncertified.

| Parameter | Type | Description |
|---|---|---|
| name | string-ascii 80 | Display name of the roastery. |
| location | string-ascii 80 | Physical location or city. |

Returns `(ok roaster-id)` on success. Errors with `ERR-ALREADY-REGISTERED` if the caller is already registered.

---

#### `certify-roaster`

```clarity
(define-public (certify-roaster (roaster-principal principal)))
```

Sets the `certified` flag to `true` on a roaster record. Only callable by the contract owner.

| Parameter | Type | Description |
|---|---|---|
| roaster-principal | principal | The Stacks address of the roaster to certify. |

Returns `(ok true)` on success. Errors with `ERR-NOT-AUTHORIZED` if called by anyone other than the contract owner, or `ERR-ROASTER-NOT-FOUND` if the principal has no roaster record.

---

### Retailer Registration

#### `register-retailer`

```clarity
(define-public (register-retailer
    (name     (string-ascii 80))
    (location (string-ascii 80))))
```

Registers the calling principal as a retailer. Each principal may register only one retailer entry.

| Parameter | Type | Description |
|---|---|---|
| name | string-ascii 80 | Display name of the retail business. |
| location | string-ascii 80 | Physical location or city. |

Returns `(ok retailer-id)` on success. Errors with `ERR-ALREADY-REGISTERED` if the caller is already registered.

---

### Batch Management

#### `create-batch`

```clarity
(define-public (create-batch
    (variety            (string-ascii 40))
    (harvest-year       uint)
    (harvest-month      uint)
    (process-method     uint)
    (raw-quantity-grams uint)
    (grade              uint)
    (cupping-score      uint)
    (notes              (string-ascii 200))))
```

Creates a new coffee batch record linked to the caller's plantation. The batch is initialized at the `HARVESTED` stage. The caller must be an active plantation owner.

| Parameter | Type | Description |
|---|---|---|
| variety | string-ascii 40 | Coffee variety or cultivar name (e.g., "Gesha", "Bourbon"). |
| harvest-year | uint | Four-digit harvest year. |
| harvest-month | uint | Harvest month as an integer from 1 to 12. |
| process-method | uint | Processing method constant: 1=Washed, 2=Natural, 3=Honey, 4=Wet-Hulled. |
| raw-quantity-grams | uint | Green bean quantity in grams. Must be greater than zero. |
| grade | uint | Quality grade on a scale of 1 to 5. |
| cupping-score | uint | SCA-style cupping score represented as an integer from 0 to 10000, where 10000 equals 100.00. |
| notes | string-ascii 200 | Free-text harvest notes. |

Returns `(ok batch-id)` on success. Fair-trade and organic verification flags are inherited from the plantation record at creation time.

---

#### `advance-batch-stage`

```clarity
(define-public (advance-batch-stage (batch-id uint)))
```

Advances the batch from `HARVESTED` (stage 1) to `PROCESSED` (stage 2). Only the plantation owner who owns the batch may call this. The batch must currently be at a stage below `ROASTED`.

| Parameter | Type | Description |
|---|---|---|
| batch-id | uint | The ID of the batch to advance. |

Returns `(ok new-stage)` on success.

---

### Roasting

#### `record-roast-profile`

```clarity
(define-public (record-roast-profile
    (batch-id               uint)
    (roast-level            uint)
    (roast-duration-secs    uint)
    (roast-temp-celsius     uint)
    (roasted-quantity-grams uint)
    (first-crack-secs       uint)
    (development-ratio      uint)
    (tasting-notes          (string-ascii 200))))
```

Attaches a roast profile to a batch and advances it to the `ROASTED` stage. The batch must be at `PROCESSED` or later. A roast profile can only be written once per batch. Caller must be a registered roaster.

| Parameter | Type | Description |
|---|---|---|
| batch-id | uint | The batch being roasted. |
| roast-level | uint | Roast level constant: 1=Light, 2=Medium, 3=Dark, 4=Espresso. |
| roast-duration-secs | uint | Total roast duration in seconds. |
| roast-temp-celsius | uint | Peak roast temperature in degrees Celsius. |
| roasted-quantity-grams | uint | Output roasted bean weight in grams. Must be greater than zero. |
| first-crack-secs | uint | Time in seconds from roast start to first crack. |
| development-ratio | uint | Development time ratio as a percentage multiplied by 100 (e.g., 2250 represents 22.50%). Range 0 to 10000. |
| tasting-notes | string-ascii 200 | Flavor and aroma descriptors. |

Returns `(ok true)` on success.

---

### Custody Transfers

#### `record-transfer`

```clarity
(define-public (record-transfer
    (batch-id       uint)
    (to-party       principal)
    (quantity-grams uint)
    (notes          (string-ascii 160))))
```

Logs a custody transfer of a quantity of the batch from the caller to another party. Any participant who holds custody can call this function. The transfer record captures the current batch stage at the time of transfer.

| Parameter | Type | Description |
|---|---|---|
| batch-id | uint | The batch being transferred. |
| to-party | principal | The receiving party's Stacks address. |
| quantity-grams | uint | Quantity transferred in grams. Must be greater than zero. |
| notes | string-ascii 160 | Transfer notes or shipment references. |

Returns `(ok transfer-id)` on success.

---

### Packaging and Distribution

#### `mark-packaged`

```clarity
(define-public (mark-packaged (batch-id uint)))
```

Advances the batch from `ROASTED` to `PACKAGED`. The batch must have a roast profile and must be at the `ROASTED` stage. Caller must be a registered roaster.

| Parameter | Type | Description |
|---|---|---|
| batch-id | uint | The batch to mark as packaged. |

Returns `(ok true)` on success.

---

#### `mark-distributed`

```clarity
(define-public (mark-distributed (batch-id uint)))
```

Advances the batch from `PACKAGED` to `DISTRIBUTED`. Caller must be a registered roaster.

| Parameter | Type | Description |
|---|---|---|
| batch-id | uint | The batch to mark as distributed. |

Returns `(ok true)` on success.

---

### Retail

#### `mark-sold`

```clarity
(define-public (mark-sold (batch-id uint)))
```

Advances the batch from `DISTRIBUTED` to `SOLD`. Caller must be a registered retailer.

| Parameter | Type | Description |
|---|---|---|
| batch-id | uint | The batch to mark as sold. |

Returns `(ok true)` on success.

---

### Auditing and Certification

#### `submit-audit`

```clarity
(define-public (submit-audit
    (batch-id   uint)
    (audit-type (string-ascii 40))
    (result     bool)
    (score      uint)
    (remarks    (string-ascii 200))))
```

Submits a third-party audit record against a batch. Caller must be an approved auditor. Multiple audits per batch are supported. If the `audit-type` is `"fair-trade"` and `result` is `true`, the batch's `fair-trade-verified` flag is set to `true`. If the `audit-type` is `"organic"` and `result` is `true`, the batch's `organic-verified` flag is set to `true`.

| Parameter | Type | Description |
|---|---|---|
| batch-id | uint | The batch being audited. |
| audit-type | string-ascii 40 | Audit category. Common values: `"fair-trade"`, `"organic"`, `"quality"`. |
| result | bool | Whether the audit passed. |
| score | uint | Numeric score from 0 to 10000. |
| remarks | string-ascii 200 | Auditor's observations or comments. |

Returns `(ok audit-id)` on success. Errors with `ERR-NOT-AUTHORIZED` if the caller is not an approved auditor.

---

### Read-Only Queries

#### `is-approved-auditor`

```clarity
(define-read-only (is-approved-auditor (auditor principal)))
```

Returns `true` if the given principal is an approved auditor, `false` otherwise.

---

#### `get-plantation`

```clarity
(define-read-only (get-plantation (plantation-id uint)))
```

Returns the full plantation record for the given ID, or `none` if not found.

---

#### `get-plantation-by-owner`

```clarity
(define-read-only (get-plantation-by-owner (owner principal)))
```

Returns the full plantation record for the given owner principal, or `none` if not registered.

---

#### `get-roaster`

```clarity
(define-read-only (get-roaster (roaster-id uint)))
```

Returns the full roaster record for the given ID, or `none` if not found.

---

#### `get-roaster-by-owner`

```clarity
(define-read-only (get-roaster-by-owner (owner principal)))
```

Returns the full roaster record for the given owner principal, or `none` if not registered.

---

#### `get-retailer`

```clarity
(define-read-only (get-retailer (retailer-id uint)))
```

Returns the full retailer record for the given ID, or `none` if not found.

---

#### `get-batch`

```clarity
(define-read-only (get-batch (batch-id uint)))
```

Returns the full batch record for the given ID, or `none` if not found.

---

#### `get-roast-profile`

```clarity
(define-read-only (get-roast-profile (batch-id uint)))
```

Returns the roast profile attached to the given batch, or `none` if the batch has not been roasted yet.

---

#### `get-transfer`

```clarity
(define-read-only (get-transfer (transfer-id uint)))
```

Returns the full transfer record for the given transfer ID, or `none` if not found.

---

#### `get-transfer-by-index`

```clarity
(define-read-only (get-transfer-by-index (batch-id uint) (seq uint)))
```

Returns the transfer record at position `seq` in the ordered transfer history of a batch. `seq` is zero-indexed. Returns `none` if the index is out of range.

| Parameter | Type | Description |
|---|---|---|
| batch-id | uint | The batch whose transfer history is being queried. |
| seq | uint | Zero-based sequence index. |

---

#### `get-batch-transfer-total`

```clarity
(define-read-only (get-batch-transfer-total (batch-id uint)))
```

Returns the total number of custody transfers recorded against the given batch as a `uint`.

---

#### `get-audit`

```clarity
(define-read-only (get-audit (audit-id uint)))
```

Returns the full audit record for the given audit ID, or `none` if not found.

---

#### `get-audit-by-index`

```clarity
(define-read-only (get-audit-by-index (batch-id uint) (seq uint)))
```

Returns the audit record at position `seq` in the ordered audit history of a batch. `seq` is zero-indexed. Returns `none` if the index is out of range.

| Parameter | Type | Description |
|---|---|---|
| batch-id | uint | The batch whose audit history is being queried. |
| seq | uint | Zero-based sequence index. |

---

#### `get-batch-audit-total`

```clarity
(define-read-only (get-batch-audit-total (batch-id uint)))
```

Returns the total number of audits recorded against the given batch as a `uint`.

---

#### `get-batch-provenance`

```clarity
(define-read-only (get-batch-provenance (batch-id uint)))
```

Returns a composite provenance snapshot for a batch containing:

- `batch` — The full batch record.
- `plantation` — The originating plantation record (optional).
- `roast` — The roast profile (optional, absent if not yet roasted).
- `transfer-count` — Total number of custody transfers.
- `audit-count` — Total number of audit submissions.

Returns `(some {...})` if the batch exists, or `none` otherwise. This is the primary query for end-to-end provenance verification.

---

#### `roast-level-label`

```clarity
(define-read-only (roast-level-label (level uint)))
```

Decodes a numeric roast level constant into a human-readable string. Returns one of `"light"`, `"medium"`, `"dark"`, `"espresso"`, or `"unknown"`.

---

#### `process-method-label`

```clarity
(define-read-only (process-method-label (method uint)))
```

Decodes a numeric processing method constant into a human-readable string. Returns one of `"washed"`, `"natural"`, `"honey"`, `"wet-hulled"`, or `"unknown"`.

---

#### `stage-label`

```clarity
(define-read-only (stage-label (stage uint)))
```

Decodes a numeric lifecycle stage constant into a human-readable string. Returns one of `"harvested"`, `"processed"`, `"roasted"`, `"packaged"`, `"distributed"`, `"sold"`, or `"unknown"`.

---

#### `get-stats`

```clarity
(define-read-only (get-stats))
```

Returns a tuple of protocol-wide aggregate counts:

```
{
  total-plantations: uint,
  total-batches:     uint,
  total-roasters:    uint,
  total-retailers:   uint,
  total-transfers:   uint,
  total-audits:      uint
}
```

---

## Constants and Enumerations

### Roast Levels

| Constant | Value | Label |
|---|---|---|
| ROAST-LIGHT | 1 | light |
| ROAST-MEDIUM | 2 | medium |
| ROAST-DARK | 3 | dark |
| ROAST-ESPRESSO | 4 | espresso |

### Lifecycle Stages

| Constant | Value | Label |
|---|---|---|
| STAGE-HARVESTED | 1 | harvested |
| STAGE-PROCESSED | 2 | processed |
| STAGE-ROASTED | 3 | roasted |
| STAGE-PACKAGED | 4 | packaged |
| STAGE-DISTRIBUTED | 5 | distributed |
| STAGE-SOLD | 6 | sold |

### Processing Methods

| Constant | Value | Label |
|---|---|---|
| METHOD-WASHED | 1 | washed |
| METHOD-NATURAL | 2 | natural |
| METHOD-HONEY | 3 | honey |
| METHOD-WET-HULLED | 4 | wet-hulled |

### Cupping Score Encoding

Cupping scores are stored as integers in the range 0 to 10000, representing a decimal score from 0.00 to 100.00. Divide by 100 to obtain the conventional SCA scale value. For example, a stored value of `8475` represents a score of `84.75`.

### Development Ratio Encoding

The roast development ratio is stored as a percentage multiplied by 100. For example, a stored value of `2250` represents `22.50%`.

---

## Error Codes

| Constant | Code | Cause |
|---|---|---|
| ERR-NOT-AUTHORIZED | u100 | Caller does not have permission for the operation. |
| ERR-ALREADY-REGISTERED | u101 | The calling principal is already registered for this entity type. |
| ERR-BATCH-NOT-FOUND | u102 | No batch exists with the given ID. |
| ERR-PLANTATION-NOT-FOUND | u103 | No plantation exists for the given ID or owner. |
| ERR-ROASTER-NOT-FOUND | u104 | No roaster exists for the given ID or owner. |
| ERR-RETAILER-NOT-FOUND | u105 | No retailer exists for the given ID or owner. |
| ERR-INVALID-STATUS | u106 | The batch is not in the required stage for this operation, or an invalid enum value was supplied. |
| ERR-INVALID-GRADE | u107 | Grade value is outside the valid range of 1 to 5. |
| ERR-BATCH-ALREADY-ROASTED | u108 | A roast profile already exists for this batch. |
| ERR-BATCH-NOT-ROASTED | u109 | Operation requires a roast profile that does not yet exist. |
| ERR-INVALID-SCORE | u110 | Score value exceeds the maximum of 10000. |
| ERR-TRANSFER-NOT-FOUND | u111 | No transfer exists with the given ID. |
| ERR-ALREADY-VERIFIED | u112 | Reserved for future use. |
| ERR-INVALID-QUANTITY | u113 | Quantity must be greater than zero. |

---

## Installation

### Prerequisites

- [Clarinet](https://github.com/hirosystems/clarinet) v2.0 or later
- [Node.js](https://nodejs.org) v18 or later (optional, for frontend or scripting integrations)
- A [Hiro Wallet](https://wallet.hiro.so) or compatible Stacks wallet for mainnet and testnet deployments

### Install Clarinet

Using Homebrew on macOS:

```bash
brew install clarinet
```

Using the installer script on Linux:

```bash
curl -L https://github.com/hirosystems/clarinet/releases/latest/download/clarinet-linux-x64.tar.gz | tar xz
sudo mv clarinet /usr/local/bin
```

Verify installation:

```bash
clarinet --version
```

### Clone the Repository

```bash
git clone https://github.com/your-org/brewline.git
cd brewline
```

### Initialize Clarinet Project

If not already scaffolded:

```bash
clarinet new brewline
cd brewline
```

Place the contract file at:

```
contracts/brewline.clar
```

Register the contract in `Clarinet.toml`:

```toml
[contracts.brewline]
path = "contracts/brewline.clar"
clarity_version = 2
epoch = "3.0"
```

### Check the Contract

```bash
clarinet check
```

This validates syntax and type correctness without deploying.

---

## Deployment

### Local Development (Devnet)

Start a local Stacks devnet:

```bash
clarinet devnet start
```

The contract is deployed automatically to devnet using the deployer address configured in `settings/Devnet.toml`. The deployer address becomes `CONTRACT-OWNER` and is the only address authorized to add auditors and certify roasters.

Open the Clarinet console to interact:

```bash
clarinet console
```

### Testnet Deployment

Ensure your `settings/Testnet.toml` contains a funded deployer account mnemonic. Then deploy using the Stacks CLI or the Hiro platform:

```bash
stx deploy_contract brewline contracts/brewline.clar \
  --testnet \
  --fee 2000 \
  --nonce <nonce> \
  --private_key <your-private-key>
```

Alternatively, use the Hiro web platform at [platform.hiro.so](https://platform.hiro.so) to deploy via a GUI.

### Mainnet Deployment

Deployment to mainnet follows the same process as testnet. Substitute `--testnet` with `--mainnet`. Ensure the deployer wallet holds sufficient STX to cover transaction fees.

```bash
stx deploy_contract brewline contracts/brewline.clar \
  --mainnet \
  --fee 5000 \
  --nonce <nonce> \
  --private_key <your-private-key>
```

After deployment, record the contract identifier in the format `<deployer-address>.brewline`. This identifier is required for all subsequent function calls.

### Post-Deployment Setup

After the contract is live, the contract owner should perform initial configuration:

1. Approve auditors who are authorized to submit certifications:

```clarity
(contract-call? '<deployer>.brewline add-auditor '<auditor-address>)
```

2. Plantations, roasters, and retailers can begin self-registering:

```clarity
(contract-call? '<deployer>.brewline register-plantation
  "Finca El Paraiso" "Colombia" "Cauca" u1750 i2861000 i-76550000 true true)

(contract-call? '<deployer>.brewline register-roaster
  "Highpoint Roasters" "Portland, OR")

(contract-call? '<deployer>.brewline register-retailer
  "Third Wave Collective" "Seattle, WA")
```

3. Optionally certify roasters:

```clarity
(contract-call? '<deployer>.brewline certify-roaster '<roaster-address>)
```

---

## Usage Examples

### Creating and Advancing a Batch

```clarity
;; Plantation owner creates a batch (returns batch-id u0)
(contract-call? '<deployer>.brewline create-batch
  "Gesha" u2024 u11 u1 u50000000 u5 u9050
  "Shade grown, hand sorted")

;; Advance from HARVESTED to PROCESSED
(contract-call? '<deployer>.brewline advance-batch-stage u0)
```

### Recording a Roast Profile

```clarity
;; Roaster records the roast profile, advances batch to ROASTED
(contract-call? '<deployer>.brewline record-roast-profile
  u0 u1 u720 u195 u42000000 u390 u2250
  "Jasmine, peach, light citrus finish")
```

### Querying Full Provenance

```clarity
;; Returns batch, plantation, roast profile, transfer count, and audit count
(contract-call? '<deployer>.brewline get-batch-provenance u0)
```

### Submitting an Audit

```clarity
;; Approved auditor submits a fair-trade certification
(contract-call? '<deployer>.brewline submit-audit
  u0 "fair-trade" true u9500
  "All premium paid, cooperative verified")
```