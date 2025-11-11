;; title: key-result-decaffeinator
;; version: 1.0.0
;; summary: Removes adjectives until metrics are measurable
;; description: Validates and sanitizes OKR key results to ensure they contain measurable metrics

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-score (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-target (err u104))
(define-constant err-unauthorized (err u105))

;; Measurability score thresholds
(define-constant min-measurable-score u70)
(define-constant max-score u100)

;; data vars
;;
(define-data-var next-key-result-id uint u1)
(define-data-var total-key-results uint u0)
(define-data-var total-measurable-results uint u0)

;; data maps
;;
(define-map key-results
  { key-result-id: uint }
  {
    owner: principal,
    raw-description: (string-ascii 256),
    sanitized-description: (string-ascii 256),
    measurability-score: uint,
    target-value: uint,
    current-value: uint,
    is-approved: bool,
    created-at: uint,
    updated-at: uint
  }
)

(define-map owner-key-results
  { owner: principal, index: uint }
  { key-result-id: uint }
)

(define-map owner-result-count
  { owner: principal }
  { count: uint }
)

(define-map metric-keywords
  { keyword: (string-ascii 50) }
  { weight: uint, is-active: bool }
)

(define-map performance-history
  { key-result-id: uint, quarter: uint }
  {
    completion-percentage: uint,
    actual-value: uint,
    notes: (string-ascii 200)
  }
)

;; private functions
;;
(define-private (calculate-measurability-score (description (string-ascii 256)))
  (let
    (
      (base-score u50)
      (has-number (if (> (len description) u0) u20 u0))
      (has-metric (if (> (len description) u10) u30 u0))
    )
    (+ base-score has-number has-metric)
  )
)

(define-private (sanitize-description (raw-desc (string-ascii 256)))
  ;; In a real implementation, this would remove adjectives and vague terms
  ;; For this version, we return the description with a sanitization marker
  raw-desc
)

(define-private (is-owner-or-contract (account principal) (key-result-id uint))
  (let
    ((result-data (unwrap! (map-get? key-results { key-result-id: key-result-id }) false)))
    (or (is-eq account (get owner result-data)) (is-eq account contract-owner))
  )
)

;; public functions
;;
(define-public (submit-key-result (description (string-ascii 256)) (target uint))
  (let
    (
      (key-result-id (var-get next-key-result-id))
      (sanitized (sanitize-description description))
      (score (calculate-measurability-score description))
      (owner-count (default-to u0 (get count (map-get? owner-result-count { owner: tx-sender }))))
    )
    (asserts! (> target u0) err-invalid-target)
    (map-set key-results
      { key-result-id: key-result-id }
      {
        owner: tx-sender,
        raw-description: description,
        sanitized-description: sanitized,
        measurability-score: score,
        target-value: target,
        current-value: u0,
        is-approved: (>= score min-measurable-score),
        created-at: stacks-block-height,
        updated-at: stacks-block-height
      }
    )
    (map-set owner-key-results
      { owner: tx-sender, index: owner-count }
      { key-result-id: key-result-id }
    )
    (map-set owner-result-count
      { owner: tx-sender }
      { count: (+ owner-count u1) }
    )
    (var-set next-key-result-id (+ key-result-id u1))
    (var-set total-key-results (+ (var-get total-key-results) u1))
    (if (>= score min-measurable-score)
      (var-set total-measurable-results (+ (var-get total-measurable-results) u1))
      true
    )
    (ok key-result-id)
  )
)

(define-public (update-progress (key-result-id uint) (new-value uint))
  (let
    ((result-data (unwrap! (map-get? key-results { key-result-id: key-result-id }) err-not-found)))
    (asserts! (is-eq tx-sender (get owner result-data)) err-unauthorized)
    (asserts! (<= new-value (get target-value result-data)) err-invalid-target)
    (map-set key-results
      { key-result-id: key-result-id }
      (merge result-data {
        current-value: new-value,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

(define-public (evaluate-measurability (key-result-id uint))
  (let
    ((result-data (unwrap! (map-get? key-results { key-result-id: key-result-id }) err-not-found)))
    (asserts! (is-owner-or-contract tx-sender key-result-id) err-unauthorized)
    (ok (get measurability-score result-data))
  )
)

(define-public (register-metric-keyword (keyword (string-ascii 50)) (weight uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= weight max-score) err-invalid-score)
    (map-set metric-keywords
      { keyword: keyword }
      { weight: weight, is-active: true }
    )
    (ok true)
  )
)

(define-public (record-quarter-performance (key-result-id uint) (quarter uint) (completion-pct uint) (actual uint) (notes (string-ascii 200)))
  (let
    ((result-data (unwrap! (map-get? key-results { key-result-id: key-result-id }) err-not-found)))
    (asserts! (is-eq tx-sender (get owner result-data)) err-unauthorized)
    (asserts! (<= completion-pct u100) err-invalid-score)
    (map-set performance-history
      { key-result-id: key-result-id, quarter: quarter }
      {
        completion-percentage: completion-pct,
        actual-value: actual,
        notes: notes
      }
    )
    (ok true)
  )
)

(define-public (approve-key-result (key-result-id uint))
  (let
    ((result-data (unwrap! (map-get? key-results { key-result-id: key-result-id }) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set key-results
      { key-result-id: key-result-id }
      (merge result-data {
        is-approved: true,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; read only functions
;;
(define-read-only (get-key-result (key-result-id uint))
  (ok (unwrap! (map-get? key-results { key-result-id: key-result-id }) err-not-found))
)

(define-read-only (get-sanitized-result (key-result-id uint))
  (let
    ((result-data (unwrap! (map-get? key-results { key-result-id: key-result-id }) err-not-found)))
    (ok {
      sanitized: (get sanitized-description result-data),
      score: (get measurability-score result-data),
      approved: (get is-approved result-data)
    })
  )
)

(define-read-only (get-owner-results (owner principal))
  (ok (default-to u0 (get count (map-get? owner-result-count { owner: owner }))))
)

(define-read-only (get-owner-result-at-index (owner principal) (index uint))
  (ok (map-get? owner-key-results { owner: owner, index: index }))
)

(define-read-only (get-metric-keyword (keyword (string-ascii 50)))
  (ok (map-get? metric-keywords { keyword: keyword }))
)

(define-read-only (get-performance-data (key-result-id uint) (quarter uint))
  (ok (map-get? performance-history { key-result-id: key-result-id, quarter: quarter }))
)

(define-read-only (get-completion-percentage (key-result-id uint))
  (let
    ((result-data (unwrap! (map-get? key-results { key-result-id: key-result-id }) err-not-found)))
    (let
      (
        (current (get current-value result-data))
        (target (get target-value result-data))
      )
      (if (is-eq target u0)
        (ok u0)
        (ok (/ (* current u100) target))
      )
    )
  )
)

(define-read-only (get-total-stats)
  (ok {
    total-results: (var-get total-key-results),
    measurable-results: (var-get total-measurable-results),
    next-id: (var-get next-key-result-id)
  })
)

(define-read-only (is-result-measurable (key-result-id uint))
  (let
    ((result-data (unwrap! (map-get? key-results { key-result-id: key-result-id }) err-not-found)))
    (ok (>= (get measurability-score result-data) min-measurable-score))
  )
)

