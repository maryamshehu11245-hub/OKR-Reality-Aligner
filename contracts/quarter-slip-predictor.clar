;; title: quarter-slip-predictor
;; version: 1.0.0
;; summary: Forecasts when Q2 quietly becomes Q3
;; description: Analyzes project timelines and predicts delivery slippage based on velocity and completion rates

;; constants
;;
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-invalid-percentage (err u202))
(define-constant err-unauthorized (err u203))
(define-constant err-invalid-quarter (err u204))
(define-constant err-project-exists (err u205))
(define-constant err-invalid-velocity (err u206))

;; Risk level thresholds
(define-constant low-risk-threshold u30)
(define-constant medium-risk-threshold u60)
(define-constant high-risk-threshold u85)

;; Quarter constants
(define-constant days-per-quarter u90)
(define-constant quarters-per-year u4)

;; data vars
;;
(define-data-var next-project-id uint u1)
(define-data-var total-projects uint u0)
(define-data-var total-slipped-projects uint u0)

;; data maps
;;
(define-map projects
  { project-id: uint }
  {
    owner: principal,
    name: (string-ascii 100),
    target-quarter: uint,
    target-year: uint,
    completion-percentage: uint,
    current-velocity: uint,
    predicted-quarter: uint,
    predicted-year: uint,
    risk-score: uint,
    has-slipped: bool,
    created-at: uint,
    updated-at: uint
  }
)

(define-map project-checkpoints
  { project-id: uint, checkpoint: uint }
  {
    completion-at-checkpoint: uint,
    velocity-at-checkpoint: uint,
    days-elapsed: uint,
    recorded-at: uint
  }
)

(define-map owner-projects
  { owner: principal, index: uint }
  { project-id: uint }
)

(define-map owner-project-count
  { owner: principal }
  { count: uint }
)

(define-map quarter-statistics
  { year: uint, quarter: uint }
  {
    total-projects: uint,
    completed-projects: uint,
    slipped-projects: uint,
    avg-velocity: uint
  }
)

(define-map velocity-history
  { project-id: uint, week: uint }
  {
    velocity: uint,
    completion-delta: uint,
    notes: (string-ascii 150)
  }
)

;; private functions
;;
(define-private (calculate-risk-score (completion uint) (velocity uint) (remaining-days uint))
  (let
    (
      (completion-risk (if (< completion u30) u40 (if (< completion u60) u25 u10)))
      (velocity-risk (if (< velocity u50) u35 (if (< velocity u75) u20 u5)))
      (time-risk (if (< remaining-days u30) u25 u10))
    )
    (+ completion-risk velocity-risk time-risk)
  )
)

(define-private (predict-completion-quarter (current-completion uint) (velocity uint) (target-quarter uint))
  (let
    (
      (remaining-work (- u100 current-completion))
      (quarters-needed (if (> velocity u0) (/ remaining-work velocity) u4))
    )
    (+ target-quarter quarters-needed)
  )
)

(define-private (calculate-velocity (old-completion uint) (new-completion uint) (days-elapsed uint))
  (if (is-eq days-elapsed u0)
    u0
    (/ (* (- new-completion old-completion) u100) days-elapsed)
  )
)

(define-private (is-project-owner (account principal) (project-id uint))
  (let
    ((project-data (unwrap! (map-get? projects { project-id: project-id }) false)))
    (is-eq account (get owner project-data))
  )
)

;; public functions
;;
(define-public (register-project (name (string-ascii 100)) (target-quarter uint) (target-year uint))
  (let
    (
      (project-id (var-get next-project-id))
      (owner-count (default-to u0 (get count (map-get? owner-project-count { owner: tx-sender }))))
    )
    (asserts! (<= target-quarter quarters-per-year) err-invalid-quarter)
    (asserts! (> target-year u2024) err-invalid-quarter)
    (map-set projects
      { project-id: project-id }
      {
        owner: tx-sender,
        name: name,
        target-quarter: target-quarter,
        target-year: target-year,
        completion-percentage: u0,
        current-velocity: u0,
        predicted-quarter: target-quarter,
        predicted-year: target-year,
        risk-score: u50,
        has-slipped: false,
        created-at: stacks-block-height,
        updated-at: stacks-block-height
      }
    )
    (map-set owner-projects
      { owner: tx-sender, index: owner-count }
      { project-id: project-id }
    )
    (map-set owner-project-count
      { owner: tx-sender }
      { count: (+ owner-count u1) }
    )
    (var-set next-project-id (+ project-id u1))
    (var-set total-projects (+ (var-get total-projects) u1))
    (ok project-id)
  )
)

(define-public (update-progress (project-id uint) (new-completion uint))
  (let
    (
      (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (old-completion (get completion-percentage project-data))
      (new-velocity (calculate-velocity old-completion new-completion u7))
      (predicted-q (predict-completion-quarter new-completion new-velocity (get target-quarter project-data)))
      (has-slipped (> predicted-q (get target-quarter project-data)))
      (risk (calculate-risk-score new-completion new-velocity u45))
    )
    (asserts! (is-eq tx-sender (get owner project-data)) err-unauthorized)
    (asserts! (<= new-completion u100) err-invalid-percentage)
    (map-set projects
      { project-id: project-id }
      (merge project-data {
        completion-percentage: new-completion,
        current-velocity: new-velocity,
        predicted-quarter: predicted-q,
        risk-score: risk,
        has-slipped: has-slipped,
        updated-at: stacks-block-height
      })
    )
    (if (and has-slipped (not (get has-slipped project-data)))
      (var-set total-slipped-projects (+ (var-get total-slipped-projects) u1))
      true
    )
    (ok true)
  )
)

(define-public (record-checkpoint (project-id uint) (checkpoint uint) (completion uint) (velocity uint) (days uint))
  (let
    ((project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
    (asserts! (is-eq tx-sender (get owner project-data)) err-unauthorized)
    (asserts! (<= completion u100) err-invalid-percentage)
    (map-set project-checkpoints
      { project-id: project-id, checkpoint: checkpoint }
      {
        completion-at-checkpoint: completion,
        velocity-at-checkpoint: velocity,
        days-elapsed: days,
        recorded-at: stacks-block-height
      }
    )
    (ok true)
  )
)

(define-public (record-velocity (project-id uint) (week uint) (velocity uint) (delta uint) (notes (string-ascii 150)))
  (let
    ((project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
    (asserts! (is-eq tx-sender (get owner project-data)) err-unauthorized)
    (asserts! (<= velocity u100) err-invalid-velocity)
    (map-set velocity-history
      { project-id: project-id, week: week }
      {
        velocity: velocity,
        completion-delta: delta,
        notes: notes
      }
    )
    (ok true)
  )
)

(define-public (update-quarter-stats (year uint) (quarter uint) (total uint) (completed uint) (slipped uint) (avg-vel uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= quarter quarters-per-year) err-invalid-quarter)
    (map-set quarter-statistics
      { year: year, quarter: quarter }
      {
        total-projects: total,
        completed-projects: completed,
        slipped-projects: slipped,
        avg-velocity: avg-vel
      }
    )
    (ok true)
  )
)

(define-public (mark-project-complete (project-id uint))
  (let
    ((project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
    (asserts! (is-eq tx-sender (get owner project-data)) err-unauthorized)
    (map-set projects
      { project-id: project-id }
      (merge project-data {
        completion-percentage: u100,
        updated-at: stacks-block-height
      })
    )
    (ok true)
  )
)

;; read only functions
;;
(define-read-only (get-project (project-id uint))
  (ok (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
)

(define-read-only (predict-slippage (project-id uint))
  (let
    ((project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
    (ok {
      predicted-quarter: (get predicted-quarter project-data),
      predicted-year: (get predicted-year project-data),
      target-quarter: (get target-quarter project-data),
      quarters-slipped: (- (get predicted-quarter project-data) (get target-quarter project-data)),
      has-slipped: (get has-slipped project-data)
    })
  )
)

(define-read-only (get-risk-score (project-id uint))
  (let
    ((project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
    (ok (get risk-score project-data))
  )
)

(define-read-only (get-risk-level (project-id uint))
  (let
    (
      (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (risk (get risk-score project-data))
    )
    (ok
      (if (< risk low-risk-threshold)
        "low"
        (if (< risk medium-risk-threshold)
          "medium"
          (if (< risk high-risk-threshold)
            "high"
            "critical"
          )
        )
      )
    )
  )
)

(define-read-only (get-project-velocity (project-id uint))
  (let
    ((project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
    (ok (get current-velocity project-data))
  )
)

(define-read-only (get-checkpoint (project-id uint) (checkpoint uint))
  (ok (map-get? project-checkpoints { project-id: project-id, checkpoint: checkpoint }))
)

(define-read-only (get-velocity-data (project-id uint) (week uint))
  (ok (map-get? velocity-history { project-id: project-id, week: week }))
)

(define-read-only (get-quarter-stats (year uint) (quarter uint))
  (ok (map-get? quarter-statistics { year: year, quarter: quarter }))
)

(define-read-only (get-owner-projects (owner principal))
  (ok (default-to u0 (get count (map-get? owner-project-count { owner: owner }))))
)

(define-read-only (get-owner-project-at-index (owner principal) (index uint))
  (ok (map-get? owner-projects { owner: owner, index: index }))
)

(define-read-only (get-total-stats)
  (ok {
    total-projects: (var-get total-projects),
    slipped-projects: (var-get total-slipped-projects),
    next-id: (var-get next-project-id)
  })
)

(define-read-only (is-project-on-track (project-id uint))
  (let
    ((project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found)))
    (ok (not (get has-slipped project-data)))
  )
)

(define-read-only (get-completion-status (project-id uint))
  (let
    (
      (project-data (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (completion (get completion-percentage project-data))
    )
    (ok {
      completion: completion,
      is-complete: (is-eq completion u100),
      remaining: (- u100 completion)
    })
  )
)

