;; Medication Reminder with Rewards Smart Contract
;; Tracks medication adherence and rewards compliant users

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-already-taken (err u105))
(define-constant err-too-early (err u106))
(define-constant err-insufficient-funds (err u107))
(define-constant err-streak-not-met (err u108))

;; Data Variables
(define-data-var reward-pool uint u0)
(define-data-var base-reward uint u100)
(define-data-var streak-bonus uint u50)
(define-data-var min-streak-for-bonus uint u7)

;; Data Maps
(define-map medications
  { med-id: uint }
  {
    patient: principal,
    name: (string-ascii 50),
    dosage: (string-ascii 30),
    frequency-hours: uint,
    start-block: uint,
    active: bool,
    total-doses: uint
  }
)

(define-map adherence-records
  { patient: principal, med-id: uint, dose-number: uint }
  {
    taken-block: uint,
    on-time: bool,
    verified: bool
  }
)

(define-map patient-stats
  { patient: principal }
  {
    total-medications: uint,
    current-streak: uint,
    longest-streak: uint,
    total-rewards: uint,
    pending-rewards: uint
  }
)

(define-map medication-counter
  { patient: principal }
  { count: uint }
)

;; Read-only functions
(define-read-only (get-medication (med-id uint))
  (map-get? medications { med-id: med-id })
)

(define-read-only (get-adherence-record (patient principal) (med-id uint) (dose-number uint))
  (map-get? adherence-records { patient: patient, med-id: med-id, dose-number: dose-number })
)

(define-read-only (get-patient-stats (patient principal))
  (default-to
    { total-medications: u0, current-streak: u0, longest-streak: u0, total-rewards: u0, pending-rewards: u0 }
    (map-get? patient-stats { patient: patient })
  )
)

(define-read-only (get-reward-pool)
  (ok (var-get reward-pool))
)

(define-read-only (get-base-reward)
  (ok (var-get base-reward))
)

(define-read-only (calculate-reward (streak uint))
  (let
    (
      (base (var-get base-reward))
      (bonus (var-get streak-bonus))
      (min-streak (var-get min-streak-for-bonus))
    )
    (if (>= streak min-streak)
      (ok (+ base (* bonus (/ streak min-streak))))
      (ok base)
    )
  )
)

(define-read-only (is-dose-due (med-id uint))
  (match (get-medication med-id)
    medication
    (let
      (
        (last-dose (get total-doses medication))
        (frequency (get frequency-hours medication))
        (start (get start-block medication))
        (blocks-per-dose (* frequency u10))
        (expected-block (+ start (* last-dose blocks-per-dose)))
      )
      (ok (>= block-height expected-block))
    )
    (err err-not-found)
  )
)

;; Private functions
(define-private (get-next-med-id (patient principal))
  (let
    (
      (counter (default-to { count: u0 } (map-get? medication-counter { patient: patient })))
      (next-id (+ (get count counter) u1))
    )
    (map-set medication-counter { patient: patient } { count: next-id })
    next-id
  )
)

(define-private (update-streak (patient principal) (on-time bool))
  (let
    (
      (stats (get-patient-stats patient))
      (current (get current-streak stats))
      (longest (get longest-streak stats))
      (new-streak (if on-time (+ current u1) u0))
      (new-longest (if (> new-streak longest) new-streak longest))
    )
    (map-set patient-stats
      { patient: patient }
      (merge stats { 
        current-streak: new-streak,
        longest-streak: new-longest
      })
    )
    (ok new-streak)
  )
)

;; Public functions
(define-public (add-medication (name (string-ascii 50)) (dosage (string-ascii 30)) (frequency-hours uint))
  (let
    (
      (med-id (get-next-med-id tx-sender))
      (stats (get-patient-stats tx-sender))
    )
    (asserts! (> frequency-hours u0) err-invalid-input)
    (asserts! (> (len name) u0) err-invalid-input)
    (map-set medications
      { med-id: med-id }
      {
        patient: tx-sender,
        name: name,
        dosage: dosage,
        frequency-hours: frequency-hours,
        start-block: block-height,
        active: true,
        total-doses: u0
      }
    )
    (map-set patient-stats
      { patient: tx-sender }
      (merge stats { total-medications: (+ (get total-medications stats) u1) })
    )
    (ok med-id)
  )
)

(define-public (record-dose (med-id uint))
  (let
    (
      (medication (unwrap! (get-medication med-id) err-not-found))
      (patient (get patient medication))
      (dose-num (+ (get total-doses medication) u1))
      (frequency (get frequency-hours medication))
      (blocks-per-dose (* frequency u10))
      (expected-block (+ (get start-block medication) (* (get total-doses medication) blocks-per-dose)))
      (grace-period u20)
      (on-time (<= block-height (+ expected-block grace-period)))
    )
    (asserts! (is-eq tx-sender patient) err-unauthorized)
    (asserts! (get active medication) err-not-found)
    (asserts! (is-none (get-adherence-record patient med-id dose-num)) err-already-taken)
    (asserts! (>= block-height expected-block) err-too-early)
    
    (map-set adherence-records
      { patient: patient, med-id: med-id, dose-number: dose-num }
      {
        taken-block: block-height,
        on-time: on-time,
        verified: true
      }
    )
    (map-set medications
      { med-id: med-id }
      (merge medication { total-doses: dose-num })
    )
    (unwrap! (update-streak patient on-time) err-not-found)
    (if on-time
      (add-pending-reward patient)
      (ok true)
    )
  )
)

(define-public (add-pending-reward (patient principal))
  (let
    (
      (stats (get-patient-stats patient))
      (streak (get current-streak stats))
      (reward (unwrap! (calculate-reward streak) err-invalid-input))
    )
    (map-set patient-stats
      { patient: patient }
      (merge stats { pending-rewards: (+ (get pending-rewards stats) reward) })
    )
    (ok true)
  )
)

(define-public (claim-rewards)
  (let
    (
      (stats (get-patient-stats tx-sender))
      (pending (get pending-rewards stats))
      (pool (var-get reward-pool))
    )
    (asserts! (> pending u0) err-invalid-input)
    (asserts! (>= pool pending) err-insufficient-funds)
    (asserts! (>= (get current-streak stats) (var-get min-streak-for-bonus)) err-streak-not-met)
    
    (var-set reward-pool (- pool pending))
    (map-set patient-stats
      { patient: tx-sender }
      (merge stats {
        pending-rewards: u0,
        total-rewards: (+ (get total-rewards stats) pending)
      })
    )
    (ok pending)
  )
)

(define-public (deactivate-medication (med-id uint))
  (let
    (
      (medication (unwrap! (get-medication med-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get patient medication)) err-unauthorized)
    (map-set medications
      { med-id: med-id }
      (merge medication { active: false })
    )
    (ok true)
  )
)

(define-public (fund-reward-pool (amount uint))
  (begin
    (asserts! (> amount u0) err-invalid-input)
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (var-set reward-pool (+ (var-get reward-pool) amount))
    (ok true)
  )
)

(define-public (set-base-reward (new-reward uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-reward u0) err-invalid-input)
    (var-set base-reward new-reward)
    (ok true)
  )
)

(define-public (set-streak-bonus (new-bonus uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set streak-bonus new-bonus)
    (ok true)
  )
)

(define-public (set-min-streak (new-min uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-min u0) err-invalid-input)
    (var-set min-streak-for-bonus new-min)
    (ok true)
  )
)