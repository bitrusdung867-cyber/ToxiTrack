;; reporter-registry
;; A decentralized registry system for managing verified reporters and their reputation
;; Handles registration, verification, reputation scoring, and reporter status management

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-ALREADY-REGISTERED (err u201))
(define-constant ERR-NOT-REGISTERED (err u202))
(define-constant ERR-INVALID-REPUTATION (err u203))
(define-constant ERR-VERIFICATION-REQUIRED (err u204))
(define-constant ERR-INSUFFICIENT-SCORE (err u205))
(define-constant ERR-REGISTRATION-COOLDOWN (err u206))
(define-constant ERR-INVALID-STATUS (err u207))
(define-constant ERR-SELF-VERIFICATION (err u208))

;; Reporter status levels
(define-constant STATUS-PENDING u1)
(define-constant STATUS-VERIFIED u2)
(define-constant STATUS-SUSPENDED u3)
(define-constant STATUS-BANNED u4)

;; Reputation thresholds
(define-constant MIN-REPUTATION u100)
(define-constant MAX-REPUTATION u1000)
(define-constant INITIAL-REPUTATION u500)
(define-constant VERIFICATION-THRESHOLD u600)
(define-constant SUSPENSION-THRESHOLD u200)

;; Timing constants
(define-constant REGISTRATION-COOLDOWN u144)  ;; ~1 day in blocks
(define-constant VERIFICATION-PERIOD u1008)   ;; ~1 week in blocks

;; Data Variables
(define-data-var total-reporters uint u0)
(define-data-var verified-reporters uint u0)
(define-data-var registry-active bool true)
(define-data-var minimum-reports-for-verification uint u5)

;; Data Maps
;; Main reporter profile storage
(define-map reporter-profiles
  { reporter: principal }
  {
    status: uint,
    reputation-score: uint,
    registration-height: uint,
    verification-height: (optional uint),
    total-reports: uint,
    accurate-reports: uint,
    disputed-reports: uint,
    last-activity-height: uint,
    verifier: (optional principal),
    verification-notes: (string-ascii 256),
    specialty-areas: (list 10 (string-ascii 64)),
    contact-hash: (string-ascii 64)
  }
)

;; Track verification requests
(define-map verification-requests
  { reporter: principal }
  {
    requested-height: uint,
    supporting-evidence: (string-ascii 512),
    endorsements: uint,
    status: uint
  }
)

;; Track reporter endorsements
(define-map reporter-endorsements
  { endorser: principal, endorsed: principal }
  { endorsement-height: uint, active: bool }
)

;; Track verified reporters who can verify others
(define-map verifier-permissions
  { verifier: principal }
  { can-verify: bool, verifications-performed: uint, last-verification-height: uint }
)

;; Track reporter activity metrics
(define-map activity-metrics
  { reporter: principal }
  {
    reports-this-period: uint,
    votes-cast: uint,
    community-score: uint,
    last-metric-update: uint
  }
)

;; Track registration attempts to prevent spam
(define-map registration-attempts
  { reporter: principal }
  { last-attempt-height: uint, attempt-count: uint }
)

;; Private Functions

;; Check if reporter status is valid
(define-private (is-valid-status (status uint))
  (and (>= status STATUS-PENDING) (<= status STATUS-BANNED))
)

;; Check if reputation score is within valid range
(define-private (is-valid-reputation (score uint))
  (and (>= score MIN-REPUTATION) (<= score MAX-REPUTATION))
)

;; Calculate new reputation based on performance
(define-private (calculate-new-reputation (current uint) (accurate uint) (disputed uint) (total uint))
  (if (is-eq total u0)
    current
    (let (
      (accuracy-rate (/ (* accurate u1000) total))
      (dispute-rate (/ (* disputed u1000) total))
      (performance-modifier (if (> accuracy-rate u800)
        (+ current u50)  ;; Bonus for high accuracy
        (if (> dispute-rate u300)
          (- current u25)  ;; Penalty for high disputes
          current
        )
      ))
    )
      (if (< performance-modifier MIN-REPUTATION)
        MIN-REPUTATION
        (if (> performance-modifier MAX-REPUTATION)
          MAX-REPUTATION
          performance-modifier
        )
      )
    )
  )
)

;; Check if reporter can be verified based on activity
(define-private (eligible-for-verification (reporter principal))
  (match (map-get? reporter-profiles { reporter: reporter })
    profile (and 
      (>= (get total-reports profile) (var-get minimum-reports-for-verification))
      (>= (get reputation-score profile) VERIFICATION-THRESHOLD)
      (is-eq (get status profile) STATUS-PENDING)
    )
    false
  )
)

;; Update activity metrics for a reporter
(define-private (update-activity-metrics (reporter principal) (action-type uint))
  (let (
    (current-metrics (default-to 
      { reports-this-period: u0, votes-cast: u0, community-score: u0, last-metric-update: u0 }
      (map-get? activity-metrics { reporter: reporter })
    ))
  )
    (map-set activity-metrics
      { reporter: reporter }
      (merge current-metrics {
        reports-this-period: (if (is-eq action-type u1) 
          (+ (get reports-this-period current-metrics) u1)
          (get reports-this-period current-metrics)
        ),
        votes-cast: (if (is-eq action-type u2)
          (+ (get votes-cast current-metrics) u1)
          (get votes-cast current-metrics)
        ),
        last-metric-update: stacks-block-height
      })
    )
  )
)

;; Check registration cooldown
(define-private (can-register (reporter principal))
  (match (map-get? registration-attempts { reporter: reporter })
    attempts (> (- stacks-block-height (get last-attempt-height attempts)) REGISTRATION-COOLDOWN)
    true
  )
)

;; Public Functions

;; Register a new reporter
(define-public (register-reporter 
  (specialty-areas (list 10 (string-ascii 64)))
  (contact-hash (string-ascii 64))
)
  (let (
    (existing-profile (map-get? reporter-profiles { reporter: tx-sender }))
  )
    (asserts! (var-get registry-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-none existing-profile) ERR-ALREADY-REGISTERED)
    (asserts! (can-register tx-sender) ERR-REGISTRATION-COOLDOWN)
    
    ;; Create new reporter profile
    (map-set reporter-profiles
      { reporter: tx-sender }
      {
        status: STATUS-PENDING,
        reputation-score: INITIAL-REPUTATION,
        registration-height: stacks-block-height,
        verification-height: none,
        total-reports: u0,
        accurate-reports: u0,
        disputed-reports: u0,
        last-activity-height: stacks-block-height,
        verifier: none,
        verification-notes: "",
        specialty-areas: specialty-areas,
        contact-hash: contact-hash
      }
    )
    
    ;; Update registration tracking
    (map-set registration-attempts
      { reporter: tx-sender }
      { last-attempt-height: stacks-block-height, attempt-count: u1 }
    )
    
    ;; Update counters
    (var-set total-reporters (+ (var-get total-reporters) u1))
    
    (ok true)
  )
)

;; Request verification from the community
(define-public (request-verification (supporting-evidence (string-ascii 512)))
  (let (
    (reporter-profile (unwrap! (map-get? reporter-profiles { reporter: tx-sender }) ERR-NOT-REGISTERED))
  )
    (asserts! (var-get registry-active) ERR-NOT-AUTHORIZED)
    (asserts! (eligible-for-verification tx-sender) ERR-VERIFICATION-REQUIRED)
    (asserts! (is-none (map-get? verification-requests { reporter: tx-sender })) ERR-ALREADY-REGISTERED)
    
    ;; Create verification request
    (map-set verification-requests
      { reporter: tx-sender }
      {
        requested-height: stacks-block-height,
        supporting-evidence: supporting-evidence,
        endorsements: u0,
        status: STATUS-PENDING
      }
    )
    
    (ok true)
  )
)

;; Endorse a reporter for verification
(define-public (endorse-reporter (reporter principal))
  (let (
    (endorser-profile (unwrap! (map-get? reporter-profiles { reporter: tx-sender }) ERR-NOT-REGISTERED))
    (verification-request (unwrap! (map-get? verification-requests { reporter: reporter }) ERR-NOT-REGISTERED))
  )
    (asserts! (var-get registry-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-eq (get status endorser-profile) STATUS-VERIFIED) ERR-NOT-AUTHORIZED)
    (asserts! (not (is-eq tx-sender reporter)) ERR-SELF-VERIFICATION)
    (asserts! (is-none (map-get? reporter-endorsements { endorser: tx-sender, endorsed: reporter })) ERR-ALREADY-REGISTERED)
    
    ;; Record endorsement
    (map-set reporter-endorsements
      { endorser: tx-sender, endorsed: reporter }
      { endorsement-height: stacks-block-height, active: true }
    )
    
    ;; Update verification request
    (map-set verification-requests
      { reporter: reporter }
      (merge verification-request {
        endorsements: (+ (get endorsements verification-request) u1)
      })
    )
    
    (ok true)
  )
)

;; Verify a reporter (for authorized verifiers)
(define-public (verify-reporter 
  (reporter principal) 
  (verification-notes (string-ascii 256))
)
  (let (
    (verifier-perms (map-get? verifier-permissions { verifier: tx-sender }))
    (reporter-profile (unwrap! (map-get? reporter-profiles { reporter: reporter }) ERR-NOT-REGISTERED))
    (verification-request (map-get? verification-requests { reporter: reporter }))
  )
    (asserts! (var-get registry-active) ERR-NOT-AUTHORIZED)
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER)
                  (and (is-some verifier-perms) 
                       (get can-verify (unwrap! verifier-perms ERR-NOT-AUTHORIZED)))) ERR-NOT-AUTHORIZED)
    (asserts! (eligible-for-verification reporter) ERR-VERIFICATION-REQUIRED)
    
    ;; Update reporter profile to verified
    (map-set reporter-profiles
      { reporter: reporter }
      (merge reporter-profile {
        status: STATUS-VERIFIED,
        verification-height: (some stacks-block-height),
        verifier: (some tx-sender),
        verification-notes: verification-notes
      })
    )
    
    ;; Remove verification request
    (map-delete verification-requests { reporter: reporter })
    
    ;; Update verifier stats if not contract owner
    (if (not (is-eq tx-sender CONTRACT-OWNER))
      (map-set verifier-permissions
        { verifier: tx-sender }
        (merge (unwrap! verifier-perms ERR-NOT-AUTHORIZED) {
          verifications-performed: (+ (get verifications-performed (unwrap! verifier-perms ERR-NOT-AUTHORIZED)) u1),
          last-verification-height: stacks-block-height
        })
      )
      true
    )
    
    ;; Update counter
    (var-set verified-reporters (+ (var-get verified-reporters) u1))
    
    (ok true)
  )
)

;; Update reporter statistics (called by the main contract)
(define-public (update-reporter-stats 
  (reporter principal) 
  (accurate bool) 
  (total-reports-increment uint)
)
  (let (
    (reporter-profile (unwrap! (map-get? reporter-profiles { reporter: reporter }) ERR-NOT-REGISTERED))
  )
    (asserts! (var-get registry-active) ERR-NOT-AUTHORIZED)
    
    ;; Update reporter profile
    (map-set reporter-profiles
      { reporter: reporter }
      (merge reporter-profile {
        total-reports: (+ (get total-reports reporter-profile) total-reports-increment),
        accurate-reports: (if accurate 
          (+ (get accurate-reports reporter-profile) u1)
          (get accurate-reports reporter-profile)
        ),
        disputed-reports: (if (not accurate)
          (+ (get disputed-reports reporter-profile) u1)
          (get disputed-reports reporter-profile)
        ),
        last-activity-height: stacks-block-height,
        reputation-score: (calculate-new-reputation 
          (get reputation-score reporter-profile)
          (get accurate-reports reporter-profile)
          (get disputed-reports reporter-profile)
          (get total-reports reporter-profile)
        )
      })
    )
    
    ;; Update activity metrics
    (update-activity-metrics reporter u1)
    
    (ok true)
  )
)

;; Suspend a reporter (for authorities)
(define-public (suspend-reporter (reporter principal) (reason (string-ascii 256)))
  (let (
    (reporter-profile (unwrap! (map-get? reporter-profiles { reporter: reporter }) ERR-NOT-REGISTERED))
  )
    (asserts! (or (is-eq tx-sender CONTRACT-OWNER) 
                  (< (get reputation-score reporter-profile) SUSPENSION-THRESHOLD)) ERR-NOT-AUTHORIZED)
    
    ;; Update status to suspended
    (map-set reporter-profiles
      { reporter: reporter }
      (merge reporter-profile {
        status: STATUS-SUSPENDED,
        verification-notes: reason
      })
    )
    
    (ok true)
  )
)

;; Read-Only Functions

;; Get reporter profile
(define-read-only (get-reporter-profile (reporter principal))
  (map-get? reporter-profiles { reporter: reporter })
)

;; Get verification request
(define-read-only (get-verification-request (reporter principal))
  (map-get? verification-requests { reporter: reporter })
)

;; Get activity metrics
(define-read-only (get-activity-metrics (reporter principal))
  (map-get? activity-metrics { reporter: reporter })
)

;; Check if reporter is verified
(define-read-only (is-reporter-verified (reporter principal))
  (match (map-get? reporter-profiles { reporter: reporter })
    profile (is-eq (get status profile) STATUS-VERIFIED)
    false
  )
)

;; Get reporter reputation
(define-read-only (get-reporter-reputation (reporter principal))
  (match (map-get? reporter-profiles { reporter: reporter })
    profile (get reputation-score profile)
    u0
  )
)

;; Get total reporters count
(define-read-only (get-total-reporters)
  (var-get total-reporters)
)

;; Get verified reporters count
(define-read-only (get-verified-reporters-count)
  (var-get verified-reporters)
)

;; Check if registry is active
(define-read-only (is-registry-active)
  (var-get registry-active)
)

;; Get registration attempt info
(define-read-only (get-registration-attempts (reporter principal))
  (map-get? registration-attempts { reporter: reporter })
)

;; Get endorsement info
(define-read-only (get-endorsement (endorser principal) (endorsed principal))
  (map-get? reporter-endorsements { endorser: endorser, endorsed: endorsed })
)

