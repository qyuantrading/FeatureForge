;; title: FeatureForge
;; version: 1.0.0
;; summary: Customer-signal aggregator for weighted feature-request governance
;; description: FeatureForge enables stakeholders to submit, vote on, and
;;   prioritize feature requests using a weighted governance model that drives
;;   product roadmaps based on aggregated customer signals.

;; ============================================================================
;; Constants
;; ============================================================================

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Feature status codes
(define-constant STATUS-PROPOSED u1)
(define-constant STATUS-APPROVED u2)
(define-constant STATUS-IN-PROGRESS u3)
(define-constant STATUS-COMPLETED u4)
(define-constant STATUS-REJECTED u5)

;; Voter weight tiers
(define-constant TIER-BASIC u1)
(define-constant TIER-PRO u3)
(define-constant TIER-ENTERPRISE u5)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-FEATURE-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-VOTED (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-INVALID-TIER (err u104))
(define-constant ERR-EMPTY-TITLE (err u105))
(define-constant ERR-FEATURE-CLOSED (err u106))
(define-constant ERR-NOT-VOTER (err u107))
(define-constant ERR-ALREADY-REGISTERED (err u108))

;; ============================================================================
;; Data Variables
;; ============================================================================

;; Auto-incrementing feature ID counter
(define-data-var feature-id-nonce uint u0)

;; Total number of registered voters
(define-data-var total-voters uint u0)

;; Global toggle to pause submissions
(define-data-var submissions-open bool true)

;; ============================================================================
;; Data Maps
;; ============================================================================

;; Core feature request storage
(define-map features
  uint ;; feature-id
  {
    title: (string-utf8 100),
    description: (string-utf8 500),
    submitter: principal,
    status: uint,
    total-weighted-score: uint,
    vote-count: uint,
    created-at: uint
  }
)

;; Track individual votes: (feature-id, voter) -> weight used
(define-map votes
  { feature-id: uint, voter: principal }
  { weight: uint }
)

;; Registered voters with their assigned weight tier
(define-map voter-registry
  principal
  { tier: uint, registered-at: uint }
)

;; Admin list (principals allowed to manage features alongside the owner)
(define-map admins
  principal
  bool
)

;; ============================================================================
;; Private Functions
;; ============================================================================

;; Check if caller is the contract owner or an admin
(define-private (is-admin (caller principal))
  (or (is-eq caller CONTRACT-OWNER)
      (default-to false (map-get? admins caller)))
)

;; Check if a feature is still open for voting (proposed or approved)
(define-private (is-votable-status (status uint))
  (or (is-eq status STATUS-PROPOSED) (is-eq status STATUS-APPROVED))
)

;; Validate that a tier value is within the allowed set
(define-private (is-valid-tier (tier uint))
  (or (is-eq tier TIER-BASIC)
      (or (is-eq tier TIER-PRO)
          (is-eq tier TIER-ENTERPRISE)))
)

;; Generate the next feature ID
(define-private (next-feature-id)
  (let ((current-id (var-get feature-id-nonce)))
    (var-set feature-id-nonce (+ current-id u1))
    current-id
  )
)

;; ============================================================================
;; Public Functions
;; ============================================================================

;; ----- Admin Management -----

;; Add a new admin (owner-only)
(define-public (add-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-set admins new-admin true)
    (ok true)
  )
)

;; Remove an admin (owner-only)
(define-public (remove-admin (admin-to-remove principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (map-delete admins admin-to-remove)
    (ok true)
  )
)

;; Toggle submissions open/closed (admin-only)
(define-public (set-submissions-open (open bool))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (var-set submissions-open open)
    (ok true)
  )
)

;; ----- Voter Registration -----

;; Register a voter at a given tier (admin-only)
(define-public (register-voter (voter principal) (tier uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-tier tier) ERR-INVALID-TIER)
    (asserts! (is-none (map-get? voter-registry voter)) ERR-ALREADY-REGISTERED)
    (map-set voter-registry voter { tier: tier, registered-at: stacks-block-height })
    (var-set total-voters (+ (var-get total-voters) u1))
    (ok true)
  )
)

;; Update a voter's tier (admin-only)
(define-public (update-voter-tier (voter principal) (new-tier uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-tier new-tier) ERR-INVALID-TIER)
    (let ((voter-data (unwrap! (map-get? voter-registry voter) ERR-NOT-VOTER)))
      (map-set voter-registry voter (merge voter-data { tier: new-tier }))
      (ok true)
    )
  )
)

;; ----- Feature Submission -----

;; Submit a new feature request (any registered voter)
(define-public (submit-feature
    (title (string-utf8 100))
    (description (string-utf8 500))
  )
  (begin
    (asserts! (var-get submissions-open) ERR-NOT-AUTHORIZED)
    (asserts! (> (len title) u0) ERR-EMPTY-TITLE)
    (asserts! (is-some (map-get? voter-registry tx-sender)) ERR-NOT-VOTER)
    (let ((new-id (next-feature-id)))
      (map-set features new-id {
        title: title,
        description: description,
        submitter: tx-sender,
        status: STATUS-PROPOSED,
        total-weighted-score: u0,
        vote-count: u0,
        created-at: stacks-block-height
      })
      (ok new-id)
    )
  )
)

;; ----- Voting -----

;; Cast a weighted vote on a feature request
(define-public (vote-on-feature (feature-id uint))
  (let (
    (voter-data (unwrap! (map-get? voter-registry tx-sender) ERR-NOT-VOTER))
    (feature (unwrap! (map-get? features feature-id) ERR-FEATURE-NOT-FOUND))
    (weight (get tier voter-data))
  )
    ;; Feature must be open for voting
    (asserts! (is-votable-status (get status feature)) ERR-FEATURE-CLOSED)
    ;; One vote per voter per feature
    (asserts! (is-none (map-get? votes { feature-id: feature-id, voter: tx-sender })) ERR-ALREADY-VOTED)

    ;; Record the vote
    (map-set votes
      { feature-id: feature-id, voter: tx-sender }
      { weight: weight }
    )

    ;; Update aggregated score on the feature
    (map-set features feature-id
      (merge feature {
        total-weighted-score: (+ (get total-weighted-score feature) weight),
        vote-count: (+ (get vote-count feature) u1)
      })
    )
    (ok weight)
  )
)

;; ----- Feature Status Management (admin-only) -----

;; Update the status of a feature request
(define-public (update-feature-status (feature-id uint) (new-status uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (and (>= new-status STATUS-PROPOSED) (<= new-status STATUS-REJECTED)) ERR-INVALID-STATUS)
    (let ((feature (unwrap! (map-get? features feature-id) ERR-FEATURE-NOT-FOUND)))
      (map-set features feature-id (merge feature { status: new-status }))
      (ok true)
    )
  )
)

;; ============================================================================
;; Read-Only Functions
;; ============================================================================

;; Get full details of a feature request
(define-read-only (get-feature (feature-id uint))
  (map-get? features feature-id)
)

;; Get a feature's current weighted score
(define-read-only (get-feature-score (feature-id uint))
  (match (map-get? features feature-id)
    feature (ok (get total-weighted-score feature))
    ERR-FEATURE-NOT-FOUND
  )
)

;; Get a feature's current status
(define-read-only (get-feature-status (feature-id uint))
  (match (map-get? features feature-id)
    feature (ok (get status feature))
    ERR-FEATURE-NOT-FOUND
  )
)

;; Get the vote count for a feature
(define-read-only (get-vote-count (feature-id uint))
  (match (map-get? features feature-id)
    feature (ok (get vote-count feature))
    ERR-FEATURE-NOT-FOUND
  )
)

;; Check whether a principal has voted on a specific feature
(define-read-only (has-voted (feature-id uint) (voter principal))
  (is-some (map-get? votes { feature-id: feature-id, voter: voter }))
)

;; Get voter registration info
(define-read-only (get-voter-info (voter principal))
  (map-get? voter-registry voter)
)

;; Get the total number of feature requests submitted
(define-read-only (get-total-features)
  (var-get feature-id-nonce)
)

;; Get the total number of registered voters
(define-read-only (get-total-voters)
  (var-get total-voters)
)

;; Check if submissions are currently open
(define-read-only (are-submissions-open)
  (var-get submissions-open)
)

;; Check if a principal is an admin
(define-read-only (is-contract-admin (who principal))
  (is-admin who)
)
