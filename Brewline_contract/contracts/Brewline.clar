;; Brewline - Coffee Bean Traceability Protocol
;; Maps origin, roast profile, and fair trade status from plantation to pour

;; ============================================================
;; CONSTANTS
;; ============================================================

(define-constant CONTRACT-OWNER tx-sender)

(define-constant ERR-NOT-AUTHORIZED        (err u100))
(define-constant ERR-ALREADY-REGISTERED   (err u101))
(define-constant ERR-BATCH-NOT-FOUND      (err u102))
(define-constant ERR-PLANTATION-NOT-FOUND (err u103))
(define-constant ERR-ROASTER-NOT-FOUND    (err u104))
(define-constant ERR-RETAILER-NOT-FOUND   (err u105))
(define-constant ERR-INVALID-STATUS       (err u106))
(define-constant ERR-INVALID-GRADE        (err u107))
(define-constant ERR-BATCH-ALREADY-ROASTED (err u108))
(define-constant ERR-BATCH-NOT-ROASTED    (err u109))
(define-constant ERR-INVALID-SCORE        (err u110))
(define-constant ERR-TRANSFER-NOT-FOUND   (err u111))
(define-constant ERR-ALREADY-VERIFIED     (err u112))
(define-constant ERR-INVALID-QUANTITY     (err u113))

;; Roast levels
(define-constant ROAST-LIGHT    u1)
(define-constant ROAST-MEDIUM   u2)
(define-constant ROAST-DARK     u3)
(define-constant ROAST-ESPRESSO u4)

;; Batch lifecycle stages
(define-constant STAGE-HARVESTED   u1)
(define-constant STAGE-PROCESSED   u2)
(define-constant STAGE-ROASTED     u3)
(define-constant STAGE-PACKAGED    u4)
(define-constant STAGE-DISTRIBUTED u5)
(define-constant STAGE-SOLD        u6)

;; Processing methods
(define-constant METHOD-WASHED     u1)
(define-constant METHOD-NATURAL    u2)
(define-constant METHOD-HONEY      u3)
(define-constant METHOD-WET-HULLED u4)

;; ============================================================
;; DATA VARS
;; ============================================================

(define-data-var next-plantation-id uint u1)
(define-data-var next-batch-id      uint u1)
(define-data-var next-roaster-id    uint u1)
(define-data-var next-retailer-id   uint u1)
(define-data-var next-transfer-id   uint u1)
(define-data-var next-audit-id      uint u1)

;; ============================================================
;; DATA MAPS
;; ============================================================

;; Plantation registry
(define-map Plantations
  { plantation-id: uint }
  {
    owner:           principal,
    name:            (string-ascii 80),
    country:         (string-ascii 40),
    region:          (string-ascii 60),
    altitude-meters: uint,
    latitude:        int,
    longitude:       int,
    fair-trade:      bool,
    organic:         bool,
    registered-at:   uint,
    active:          bool
  }
)

;; Index: owner -> plantation-id
(define-map PlantationByOwner
  { owner: principal }
  { plantation-id: uint }
)

;; Roaster registry
(define-map Roasters
  { roaster-id: uint }
  {
    owner:         principal,
    name:          (string-ascii 80),
    location:      (string-ascii 80),
    certified:     bool,
    registered-at: uint,
    active:        bool
  }
)

(define-map RoasterByOwner
  { owner: principal }
  { roaster-id: uint }
)

;; Retailer registry
(define-map Retailers
  { retailer-id: uint }
  {
    owner:         principal,
    name:          (string-ascii 80),
    location:      (string-ascii 80),
    registered-at: uint,
    active:        bool
  }
)

(define-map RetailerByOwner
  { owner: principal }
  { retailer-id: uint }
)

;; Coffee batch - core traceability record
(define-map Batches
  { batch-id: uint }
  {
    plantation-id:       uint,
    variety:             (string-ascii 40),
    harvest-year:        uint,
    harvest-month:       uint,
    process-method:      uint,
    raw-quantity-grams:  uint,
    grade:               uint,
    cupping-score:       uint,    ;; 0-10000 representing 0.00-100.00
    fair-trade-verified: bool,
    organic-verified:    bool,
    stage:               uint,
    created-at:          uint,
    notes:               (string-ascii 200)
  }
)

;; Roast profile - attached to a batch once roasted
(define-map RoastProfiles
  { batch-id: uint }
  {
    roaster-id:             uint,
    roast-level:            uint,
    roast-duration-secs:    uint,
    roast-temp-celsius:     uint,
    roasted-quantity-grams: uint,
    first-crack-secs:       uint,
    development-ratio:      uint,  ;; percentage * 100 (e.g. 2250 = 22.50%)
    roasted-at:             uint,
    tasting-notes:          (string-ascii 200)
  }
)

;; Custody transfer log
(define-map Transfers
  { transfer-id: uint }
  {
    batch-id:          uint,
    from-party:        principal,
    to-party:          principal,
    quantity-grams:    uint,
    stage-at-transfer: uint,
    transferred-at:    uint,
    notes:             (string-ascii 160)
  }
)

;; All transfer IDs for a given batch (indexed by sequence)
(define-map BatchTransferIndex
  { batch-id: uint, seq: uint }
  { transfer-id: uint }
)

(define-map BatchTransferCount
  { batch-id: uint }
  { count: uint }
)

;; Third-party audits / certifications
(define-map Audits
  { audit-id: uint }
  {
    batch-id:   uint,
    auditor:    principal,
    audit-type: (string-ascii 40),   ;; e.g. "fair-trade", "organic", "quality"
    result:     bool,
    score:      uint,
    audited-at: uint,
    remarks:    (string-ascii 200)
  }
)

(define-map BatchAuditIndex
  { batch-id: uint, seq: uint }
  { audit-id: uint }
)

(define-map BatchAuditCount
  { batch-id: uint }
  { count: uint }
)

;; Approved auditors (set by contract owner)
(define-map ApprovedAuditors
  { auditor: principal }
  { approved: bool, added-at: uint }
)

;; ============================================================
;; PRIVATE HELPERS
;; ============================================================

(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (valid-roast-level (level uint))
  (or
    (is-eq level ROAST-LIGHT)
    (is-eq level ROAST-MEDIUM)
    (is-eq level ROAST-DARK)
    (is-eq level ROAST-ESPRESSO)
  )
)

(define-private (valid-process-method (method uint))
  (or
    (is-eq method METHOD-WASHED)
    (is-eq method METHOD-NATURAL)
    (is-eq method METHOD-HONEY)
    (is-eq method METHOD-WET-HULLED)
  )
)

(define-private (get-batch-transfer-count (batch-id uint))
  (default-to u0
    (get count (map-get? BatchTransferCount { batch-id: batch-id }))
  )
)

(define-private (get-batch-audit-count (batch-id uint))
  (default-to u0
    (get count (map-get? BatchAuditCount { batch-id: batch-id }))
  )
)

;; ============================================================
;; AUDITOR MANAGEMENT
;; ============================================================

(define-public (add-auditor (auditor principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set ApprovedAuditors
      { auditor: auditor }
      { approved: true, added-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-public (remove-auditor (auditor principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set ApprovedAuditors
      { auditor: auditor }
      { approved: false, added-at: stacks-block-height }
    )
    (ok true)
  )
)

(define-read-only (is-approved-auditor (auditor principal))
  (default-to false
    (get approved (map-get? ApprovedAuditors { auditor: auditor }))
  )
)

;; ============================================================
;; PLANTATION REGISTRATION
;; ============================================================

(define-public (register-plantation
    (name       (string-ascii 80))
    (country    (string-ascii 40))
    (region     (string-ascii 60))
    (altitude-m uint)
    (latitude   int)
    (longitude  int)
    (fair-trade bool)
    (organic    bool)
  )
  (let (
    (pid (var-get next-plantation-id))
  )
    (asserts! (is-none (map-get? PlantationByOwner { owner: tx-sender })) ERR-ALREADY-REGISTERED)
    (map-set Plantations
      { plantation-id: pid }
      {
        owner:           tx-sender,
        name:            name,
        country:         country,
        region:          region,
        altitude-meters: altitude-m,
        latitude:        latitude,
        longitude:       longitude,
        fair-trade:      fair-trade,
        organic:         organic,
        registered-at:   stacks-block-height,
        active:          true
      }
    )
    (map-set PlantationByOwner { owner: tx-sender } { plantation-id: pid })
    (var-set next-plantation-id (+ pid u1))
    (ok pid)
  )
)

(define-public (update-plantation-fair-trade (fair-trade bool))
  (let (
    (entry (unwrap! (map-get? PlantationByOwner { owner: tx-sender }) ERR-PLANTATION-NOT-FOUND))
    (pid   (get plantation-id entry))
    (p     (unwrap! (map-get? Plantations { plantation-id: pid }) ERR-PLANTATION-NOT-FOUND))
  )
    (map-set Plantations
      { plantation-id: pid }
      (merge p { fair-trade: fair-trade })
    )
    (ok true)
  )
)

(define-public (deactivate-plantation)
  (let (
    (entry (unwrap! (map-get? PlantationByOwner { owner: tx-sender }) ERR-PLANTATION-NOT-FOUND))
    (pid   (get plantation-id entry))
    (p     (unwrap! (map-get? Plantations { plantation-id: pid }) ERR-PLANTATION-NOT-FOUND))
  )
    (map-set Plantations { plantation-id: pid } (merge p { active: false }))
    (ok true)
  )
)

;; ============================================================
;; ROASTER REGISTRATION
;; ============================================================

(define-public (register-roaster
    (name     (string-ascii 80))
    (location (string-ascii 80))
  )
  (let (
    (rid (var-get next-roaster-id))
  )
    (asserts! (is-none (map-get? RoasterByOwner { owner: tx-sender })) ERR-ALREADY-REGISTERED)
    (map-set Roasters
      { roaster-id: rid }
      {
        owner:         tx-sender,
        name:          name,
        location:      location,
        certified:     false,
        registered-at: stacks-block-height,
        active:        true
      }
    )
    (map-set RoasterByOwner { owner: tx-sender } { roaster-id: rid })
    (var-set next-roaster-id (+ rid u1))
    (ok rid)
  )
)

(define-public (certify-roaster (roaster-principal principal))
  (let (
    (entry (unwrap! (map-get? RoasterByOwner { owner: roaster-principal }) ERR-ROASTER-NOT-FOUND))
    (rid   (get roaster-id entry))
    (r     (unwrap! (map-get? Roasters { roaster-id: rid }) ERR-ROASTER-NOT-FOUND))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (map-set Roasters { roaster-id: rid } (merge r { certified: true }))
    (ok true)
  )
)

;; ============================================================
;; RETAILER REGISTRATION
;; ============================================================

(define-public (register-retailer
    (name     (string-ascii 80))
    (location (string-ascii 80))
  )
  (let (
    (rtid (var-get next-retailer-id))
  )
    (asserts! (is-none (map-get? RetailerByOwner { owner: tx-sender })) ERR-ALREADY-REGISTERED)
    (map-set Retailers
      { retailer-id: rtid }
      {
        owner:         tx-sender,
        name:          name,
        location:      location,
        registered-at: stacks-block-height,
        active:        true
      }
    )
    (map-set RetailerByOwner { owner: tx-sender } { retailer-id: rtid })
    (var-set next-retailer-id (+ rtid u1))
    (ok rtid)
  )
)

;; ============================================================
;; BATCH CREATION (by plantation owner)
;; ============================================================

(define-public (create-batch
    (variety            (string-ascii 40))
    (harvest-year       uint)
    (harvest-month      uint)
    (process-method     uint)
    (raw-quantity-grams uint)
    (grade              uint)
    (cupping-score      uint)   ;; 0-10000 representing 0.00-100.00
    (notes              (string-ascii 200))
  )
  (let (
    (bid   (var-get next-batch-id))
    (entry (unwrap! (map-get? PlantationByOwner { owner: tx-sender }) ERR-PLANTATION-NOT-FOUND))
    (pid   (get plantation-id entry))
    (p     (unwrap! (map-get? Plantations { plantation-id: pid }) ERR-PLANTATION-NOT-FOUND))
  )
    (asserts! (get active p) ERR-NOT-AUTHORIZED)
    (asserts! (valid-process-method process-method) ERR-INVALID-STATUS)
    (asserts! (and (>= grade u1) (<= grade u5)) ERR-INVALID-GRADE)
    (asserts! (<= cupping-score u10000) ERR-INVALID-SCORE)
    (asserts! (> raw-quantity-grams u0) ERR-INVALID-QUANTITY)
    (asserts! (and (>= harvest-month u1) (<= harvest-month u12)) ERR-INVALID-STATUS)
    (map-set Batches
      { batch-id: bid }
      {
        plantation-id:       pid,
        variety:             variety,
        harvest-year:        harvest-year,
        harvest-month:       harvest-month,
        process-method:      process-method,
        raw-quantity-grams:  raw-quantity-grams,
        grade:               grade,
        cupping-score:       cupping-score,
        fair-trade-verified: (get fair-trade p),
        organic-verified:    (get organic p),
        stage:               STAGE-HARVESTED,
        created-at:          stacks-block-height,
        notes:               notes
      }
    )
    (var-set next-batch-id (+ bid u1))
    (ok bid)
  )
)

;; ============================================================
;; BATCH STAGE PROGRESSION
;; ============================================================

;; Advance a batch from HARVESTED to PROCESSED (plantation owner only)
(define-public (advance-batch-stage (batch-id uint))
  (let (
    (batch         (unwrap! (map-get? Batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
    (entry         (unwrap! (map-get? PlantationByOwner { owner: tx-sender }) ERR-PLANTATION-NOT-FOUND))
    (pid           (get plantation-id entry))
    (current-stage (get stage batch))
  )
    (asserts! (is-eq pid (get plantation-id batch)) ERR-NOT-AUTHORIZED)
    (asserts! (< current-stage STAGE-ROASTED) ERR-INVALID-STATUS)
    (map-set Batches
      { batch-id: batch-id }
      (merge batch { stage: (+ current-stage u1) })
    )
    (ok (+ current-stage u1))
  )
)

;; ============================================================
;; ROASTING
;; ============================================================

(define-public (record-roast-profile
    (batch-id               uint)
    (roast-level            uint)
    (roast-duration-secs    uint)
    (roast-temp-celsius     uint)
    (roasted-quantity-grams uint)
    (first-crack-secs       uint)
    (development-ratio      uint)   ;; percentage * 100
    (tasting-notes          (string-ascii 200))
  )
  (let (
    (batch (unwrap! (map-get? Batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
    (entry (unwrap! (map-get? RoasterByOwner { owner: tx-sender }) ERR-ROASTER-NOT-FOUND))
    (rid   (get roaster-id entry))
  )
    (asserts! (valid-roast-level roast-level) ERR-INVALID-STATUS)
    (asserts! (is-none (map-get? RoastProfiles { batch-id: batch-id })) ERR-BATCH-ALREADY-ROASTED)
    (asserts! (>= (get stage batch) STAGE-PROCESSED) ERR-INVALID-STATUS)
    (asserts! (<= development-ratio u10000) ERR-INVALID-SCORE)
    (asserts! (> roasted-quantity-grams u0) ERR-INVALID-QUANTITY)
    (map-set RoastProfiles
      { batch-id: batch-id }
      {
        roaster-id:             rid,
        roast-level:            roast-level,
        roast-duration-secs:    roast-duration-secs,
        roast-temp-celsius:     roast-temp-celsius,
        roasted-quantity-grams: roasted-quantity-grams,
        first-crack-secs:       first-crack-secs,
        development-ratio:      development-ratio,
        roasted-at:             stacks-block-height,
        tasting-notes:          tasting-notes
      }
    )
    (map-set Batches
      { batch-id: batch-id }
      (merge batch { stage: STAGE-ROASTED })
    )
    (ok true)
  )
)

;; ============================================================
;; CUSTODY TRANSFERS
;; ============================================================

(define-public (record-transfer
    (batch-id       uint)
    (to-party       principal)
    (quantity-grams uint)
    (notes          (string-ascii 160))
  )
  (let (
    (batch         (unwrap! (map-get? Batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
    (tid           (var-get next-transfer-id))
    (seq           (get-batch-transfer-count batch-id))
    (current-stage (get stage batch))
  )
    (asserts! (> quantity-grams u0) ERR-INVALID-QUANTITY)
    (map-set Transfers
      { transfer-id: tid }
      {
        batch-id:          batch-id,
        from-party:        tx-sender,
        to-party:          to-party,
        quantity-grams:    quantity-grams,
        stage-at-transfer: current-stage,
        transferred-at:    stacks-block-height,
        notes:             notes
      }
    )
    (map-set BatchTransferIndex
      { batch-id: batch-id, seq: seq }
      { transfer-id: tid }
    )
    (map-set BatchTransferCount
      { batch-id: batch-id }
      { count: (+ seq u1) }
    )
    (var-set next-transfer-id (+ tid u1))
    (ok tid)
  )
)

;; ============================================================
;; PACKAGING & DISTRIBUTION (roaster marks packaged / distributed)
;; ============================================================

(define-public (mark-packaged (batch-id uint))
  (let (
    (batch (unwrap! (map-get? Batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
    (entry (unwrap! (map-get? RoasterByOwner { owner: tx-sender }) ERR-ROASTER-NOT-FOUND))
  )
    (asserts! (is-some (map-get? RoastProfiles { batch-id: batch-id })) ERR-BATCH-NOT-ROASTED)
    (asserts! (is-eq (get stage batch) STAGE-ROASTED) ERR-INVALID-STATUS)
    (map-set Batches
      { batch-id: batch-id }
      (merge batch { stage: STAGE-PACKAGED })
    )
    (ok true)
  )
)

(define-public (mark-distributed (batch-id uint))
  (let (
    (batch (unwrap! (map-get? Batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
    (entry (unwrap! (map-get? RoasterByOwner { owner: tx-sender }) ERR-ROASTER-NOT-FOUND))
  )
    (asserts! (is-eq (get stage batch) STAGE-PACKAGED) ERR-INVALID-STATUS)
    (map-set Batches
      { batch-id: batch-id }
      (merge batch { stage: STAGE-DISTRIBUTED })
    )
    (ok true)
  )
)

;; ============================================================
;; RETAIL / POINT OF SALE
;; ============================================================

(define-public (mark-sold (batch-id uint))
  (let (
    (batch (unwrap! (map-get? Batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
    (entry (unwrap! (map-get? RetailerByOwner { owner: tx-sender }) ERR-RETAILER-NOT-FOUND))
  )
    (asserts! (is-eq (get stage batch) STAGE-DISTRIBUTED) ERR-INVALID-STATUS)
    (map-set Batches
      { batch-id: batch-id }
      (merge batch { stage: STAGE-SOLD })
    )
    (ok true)
  )
)

;; ============================================================
;; AUDITING & CERTIFICATION
;; ============================================================

(define-public (submit-audit
    (batch-id   uint)
    (audit-type (string-ascii 40))
    (result     bool)
    (score      uint)
    (remarks    (string-ascii 200))
  )
  (let (
    (batch (unwrap! (map-get? Batches { batch-id: batch-id }) ERR-BATCH-NOT-FOUND))
    (aid   (var-get next-audit-id))
    (seq   (get-batch-audit-count batch-id))
  )
    (asserts! (is-approved-auditor tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (<= score u10000) ERR-INVALID-SCORE)
    (map-set Audits
      { audit-id: aid }
      {
        batch-id:   batch-id,
        auditor:    tx-sender,
        audit-type: audit-type,
        result:     result,
        score:      score,
        audited-at: stacks-block-height,
        remarks:    remarks
      }
    )
    (map-set BatchAuditIndex
      { batch-id: batch-id, seq: seq }
      { audit-id: aid }
    )
    (map-set BatchAuditCount
      { batch-id: batch-id }
      { count: (+ seq u1) }
    )
    (var-set next-audit-id (+ aid u1))
    ;; If a fair-trade audit passes, flip the batch verification flag
    (if (and result (is-eq audit-type "fair-trade"))
      (map-set Batches
        { batch-id: batch-id }
        (merge batch { fair-trade-verified: true })
      )
      false
    )
    ;; If an organic audit passes, flip the batch verification flag
    (if (and result (is-eq audit-type "organic"))
      (map-set Batches
        { batch-id: batch-id }
        (merge batch { organic-verified: true })
      )
      false
    )
    (ok aid)
  )
)

;; ============================================================
;; READ-ONLY QUERIES
;; ============================================================

(define-read-only (get-plantation (plantation-id uint))
  (map-get? Plantations { plantation-id: plantation-id })
)

(define-read-only (get-plantation-by-owner (owner principal))
  (match (map-get? PlantationByOwner { owner: owner })
    entry (map-get? Plantations { plantation-id: (get plantation-id entry) })
    none
  )
)

(define-read-only (get-roaster (roaster-id uint))
  (map-get? Roasters { roaster-id: roaster-id })
)

(define-read-only (get-roaster-by-owner (owner principal))
  (match (map-get? RoasterByOwner { owner: owner })
    entry (map-get? Roasters { roaster-id: (get roaster-id entry) })
    none
  )
)

(define-read-only (get-retailer (retailer-id uint))
  (map-get? Retailers { retailer-id: retailer-id })
)

(define-read-only (get-batch (batch-id uint))
  (map-get? Batches { batch-id: batch-id })
)

(define-read-only (get-roast-profile (batch-id uint))
  (map-get? RoastProfiles { batch-id: batch-id })
)

(define-read-only (get-transfer (transfer-id uint))
  (map-get? Transfers { transfer-id: transfer-id })
)

(define-read-only (get-transfer-by-index (batch-id uint) (seq uint))
  (match (map-get? BatchTransferIndex { batch-id: batch-id, seq: seq })
    entry (map-get? Transfers { transfer-id: (get transfer-id entry) })
    none
  )
)

(define-read-only (get-batch-transfer-total (batch-id uint))
  (get-batch-transfer-count batch-id)
)

(define-read-only (get-audit (audit-id uint))
  (map-get? Audits { audit-id: audit-id })
)

(define-read-only (get-audit-by-index (batch-id uint) (seq uint))
  (match (map-get? BatchAuditIndex { batch-id: batch-id, seq: seq })
    entry (map-get? Audits { audit-id: (get audit-id entry) })
    none
  )
)

(define-read-only (get-batch-audit-total (batch-id uint))
  (get-batch-audit-count batch-id)
)

;; Full provenance snapshot for a batch - origin + roast + chain-of-custody counts
(define-read-only (get-batch-provenance (batch-id uint))
  (match (map-get? Batches { batch-id: batch-id })
    batch
      (let (
        (plantation (map-get? Plantations { plantation-id: (get plantation-id batch) }))
        (roast      (map-get? RoastProfiles { batch-id: batch-id }))
      )
        (some {
          batch:          batch,
          plantation:     plantation,
          roast:          roast,
          transfer-count: (get-batch-transfer-count batch-id),
          audit-count:    (get-batch-audit-count batch-id)
        })
      )
    none
  )
)

;; Decode roast level to a human-readable label
(define-read-only (roast-level-label (level uint))
  (if (is-eq level ROAST-LIGHT)
    "light"
    (if (is-eq level ROAST-MEDIUM)
      "medium"
      (if (is-eq level ROAST-DARK)
        "dark"
        (if (is-eq level ROAST-ESPRESSO)
          "espresso"
          "unknown"
        )
      )
    )
  )
)

;; Decode processing method to a human-readable label
(define-read-only (process-method-label (method uint))
  (if (is-eq method METHOD-WASHED)
    "washed"
    (if (is-eq method METHOD-NATURAL)
      "natural"
      (if (is-eq method METHOD-HONEY)
        "honey"
        (if (is-eq method METHOD-WET-HULLED)
          "wet-hulled"
          "unknown"
        )
      )
    )
  )
)

;; Decode lifecycle stage to a human-readable label
(define-read-only (stage-label (stage uint))
  (if (is-eq stage STAGE-HARVESTED)
    "harvested"
    (if (is-eq stage STAGE-PROCESSED)
      "processed"
      (if (is-eq stage STAGE-ROASTED)
        "roasted"
        (if (is-eq stage STAGE-PACKAGED)
          "packaged"
          (if (is-eq stage STAGE-DISTRIBUTED)
            "distributed"
            (if (is-eq stage STAGE-SOLD)
              "sold"
              "unknown"
            )
          )
        )
      )
    )
  )
)

;; Protocol-wide statistics
(define-read-only (get-stats)
  {
    total-plantations: (- (var-get next-plantation-id) u1),
    total-batches:     (- (var-get next-batch-id)      u1),
    total-roasters:    (- (var-get next-roaster-id)    u1),
    total-retailers:   (- (var-get next-retailer-id)   u1),
    total-transfers:   (- (var-get next-transfer-id)   u1),
    total-audits:      (- (var-get next-audit-id)      u1)
  }
)
