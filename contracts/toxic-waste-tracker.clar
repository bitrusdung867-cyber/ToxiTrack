;; toxic-waste-tracker
;; A decentralized system for tracking and reporting toxic waste incidents in communities
;; Enables transparent reporting, verification, and monitoring of environmental hazards

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-ID (err u101))
(define-constant ERR-ALREADY-VOTED (err u102))
(define-constant ERR-INCIDENT-NOT-FOUND (err u103))
(define-constant ERR-INVALID-SEVERITY (err u104))
(define-constant ERR-INVALID-STATUS (err u105))
(define-constant ERR-REPORTER-NOT-FOUND (err u106))
(define-constant ERR-ALREADY-REPORTED (err u107))

;; Severity levels
(define-constant SEVERITY-LOW u1)
(define-constant SEVERITY-MEDIUM u2)
(define-constant SEVERITY-HIGH u3)
(define-constant SEVERITY-CRITICAL u4)

;; Status levels
(define-constant STATUS-REPORTED u1)
(define-constant STATUS-INVESTIGATING u2)
(define-constant STATUS-RESOLVED u3)
(define-constant STATUS-CLOSED u4)

;; Data Variables
(define-data-var next-incident-id uint u1)
(define-data-var total-incidents uint u0)
(define-data-var contract-active bool true)

;; Data Maps
;; Map to store incident reports
(define-map incidents
  { id: uint }
  {
    reporter: principal,
    location: (string-ascii 256),
    description: (string-ascii 1024),
    severity: uint,
    status: uint,
    timestamp: uint,
    evidence-hash: (string-ascii 64),
    votes-confirm: uint,
    votes-dispute: uint,
    resolved-by: (optional principal),
    resolution-notes: (string-ascii 512)
  }
)

;; Map to track who has voted on which incidents
(define-map incident-votes
  { incident-id: uint, voter: principal }
  { vote-type: bool, block-height: uint }
)

;; Map to track incident reports by location for filtering
(define-map location-incidents
  { location: (string-ascii 256) }
  { incident-ids: (list 100 uint) }
)

;; Map to track reporter activity
(define-map reporter-activity
  { reporter: principal }
  {
    total-reports: uint,
    confirmed-reports: uint,
    disputed-reports: uint,
    last-report-height: uint
  }
)

;; Map to store emergency contacts for critical incidents
(define-map emergency-contacts
  { severity: uint }
  { contact-info: (string-ascii 256), notify-threshold: uint }
)

;; Private Functions

;; Validate severity level
(define-private (is-valid-severity (severity uint))
  (and (>= severity SEVERITY-LOW) (<= severity SEVERITY-CRITICAL))
)

;; Validate status level
(define-private (is-valid-status (status uint))
  (and (>= status STATUS-REPORTED) (<= status STATUS-CLOSED))
)

;; Update reporter activity statistics
(define-private (update-reporter-activity (reporter principal) (confirmed bool))
  (let (
    (current-activity (default-to 
      { total-reports: u0, confirmed-reports: u0, disputed-reports: u0, last-report-height: u0 }
      (map-get? reporter-activity { reporter: reporter })
    ))
  )
    (map-set reporter-activity
      { reporter: reporter }
      {
        total-reports: (+ (get total-reports current-activity) u1),
        confirmed-reports: (if confirmed 
          (+ (get confirmed-reports current-activity) u1) 
          (get confirmed-reports current-activity)
        ),
        disputed-reports: (if (not confirmed) 
          (+ (get disputed-reports current-activity) u1) 
          (get disputed-reports current-activity)
        ),
        last-report-height: stacks-block-height
      }
    )
  )
)

;; Add incident to location tracking
(define-private (add-to-location-tracking (location (string-ascii 256)) (incident-id uint))
  (let (
    (existing-incidents (default-to 
      (list) 
      (get incident-ids (map-get? location-incidents { location: location }))
    ))
  )
    (match (as-max-len? (append existing-incidents incident-id) u100)
      updated-list (begin
        (map-set location-incidents
          { location: location }
          { incident-ids: updated-list }
        )
        (ok true)
      )
      (err u999)
    )
  )
)

;; Check if user has already voted on incident
(define-private (has-voted (incident-id uint) (voter principal))
  (is-some (map-get? incident-votes { incident-id: incident-id, voter: voter }))
)

;; Calculate reputation score based on confirmed vs disputed reports
(define-private (calculate-reputation (confirmed uint) (disputed uint) (total uint))
  (if (is-eq total u0)
    u500  ;; Default neutral score
    (let (
      (confirmation-rate (/ (* confirmed u1000) total))
      (dispute-penalty (/ (* disputed u200) total))
    )
      (if (>= confirmation-rate dispute-penalty)
        (- confirmation-rate dispute-penalty)
        u0
      )
    )
  )
)

;; Public Functions

;; Report a new toxic waste incident
(define-public (report-incident 
  (location (string-ascii 256))
  (description (string-ascii 1024))
  (severity uint)
  (evidence-hash (string-ascii 64))
)
  (let (
    (incident-id (var-get next-incident-id))
  )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-severity severity) ERR-INVALID-SEVERITY)
    (asserts! (> (len location) u0) ERR-INVALID-ID)
    (asserts! (> (len description) u10) ERR-INVALID-ID)
    
    ;; Store the incident
    (map-set incidents
      { id: incident-id }
      {
        reporter: tx-sender,
        location: location,
        description: description,
        severity: severity,
        status: STATUS-REPORTED,
        timestamp: stacks-block-height,
        evidence-hash: evidence-hash,
        votes-confirm: u0,
        votes-dispute: u0,
        resolved-by: none,
        resolution-notes: ""
      }
    )
    
    ;; Update tracking variables
    (var-set next-incident-id (+ incident-id u1))
    (var-set total-incidents (+ (var-get total-incidents) u1))
    
    ;; Add to location tracking
    (try! (add-to-location-tracking location incident-id))
    
    ;; Update reporter activity
    (update-reporter-activity tx-sender false)
    
    (ok incident-id)
  )
)

;; Vote on an incident (confirm or dispute)
(define-public (vote-on-incident (incident-id uint) (confirm bool))
  (let (
    (incident (unwrap! (map-get? incidents { id: incident-id }) ERR-INCIDENT-NOT-FOUND))
  )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (not (has-voted incident-id tx-sender)) ERR-ALREADY-VOTED)
    (asserts! (not (is-eq (get reporter incident) tx-sender)) ERR-NOT-AUTHORIZED)
    
    ;; Record the vote
    (map-set incident-votes
      { incident-id: incident-id, voter: tx-sender }
      { vote-type: confirm, block-height: stacks-block-height }
    )
    
    ;; Update incident vote counts
    (map-set incidents
      { id: incident-id }
      (merge incident {
        votes-confirm: (if confirm 
          (+ (get votes-confirm incident) u1) 
          (get votes-confirm incident)
        ),
        votes-dispute: (if (not confirm) 
          (+ (get votes-dispute incident) u1) 
          (get votes-dispute incident)
        )
      })
    )
    
    ;; Update reporter activity if this is a confirmation
    (if confirm
      (update-reporter-activity (get reporter incident) true)
      (update-reporter-activity (get reporter incident) false)
    )
    
    (ok true)
  )
)

;; Update incident status (for authorities or contract owner)
(define-public (update-incident-status 
  (incident-id uint) 
  (new-status uint)
  (resolution-notes (string-ascii 512))
)
  (let (
    (incident (unwrap! (map-get? incidents { id: incident-id }) ERR-INCIDENT-NOT-FOUND))
  )
    (asserts! (var-get contract-active) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
    ;; Allow reporter or contract owner to update status
    (asserts! (or (is-eq tx-sender (get reporter incident)) 
                  (is-eq tx-sender CONTRACT-OWNER)) ERR-NOT-AUTHORIZED)
    
    (map-set incidents
      { id: incident-id }
      (merge incident {
        status: new-status,
        resolved-by: (some tx-sender),
        resolution-notes: resolution-notes
      })
    )
    
    (ok true)
  )
)

;; Emergency shutdown function (contract owner only)
(define-public (emergency-shutdown)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-active false)
    (ok true)
  )
)

;; Reactivate contract (contract owner only)
(define-public (reactivate-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (var-set contract-active true)
    (ok true)
  )
)

;; Read-Only Functions

;; Get incident by ID
(define-read-only (get-incident-by-id (incident-id uint))
  (map-get? incidents { id: incident-id })
)

;; Get incidents by location
(define-read-only (get-incidents-by-location (location (string-ascii 256)))
  (map-get? location-incidents { location: location })
)

;; Get reporter activity
(define-read-only (get-reporter-activity (reporter principal))
  (map-get? reporter-activity { reporter: reporter })
)

;; Get reporter reputation score
(define-read-only (get-reporter-reputation (reporter principal))
  (match (map-get? reporter-activity { reporter: reporter })
    activity (calculate-reputation 
      (get confirmed-reports activity)
      (get disputed-reports activity)
      (get total-reports activity)
    )
    u500  ;; Default score for new reporters
  )
)

;; Check if user has voted on incident
(define-read-only (has-user-voted (incident-id uint) (voter principal))
  (is-some (map-get? incident-votes { incident-id: incident-id, voter: voter }))
)

;; Get vote information
(define-read-only (get-vote-info (incident-id uint) (voter principal))
  (map-get? incident-votes { incident-id: incident-id, voter: voter })
)

;; Get total number of incidents
(define-read-only (get-total-incidents)
  (var-get total-incidents)
)

;; Get next incident ID
(define-read-only (get-next-incident-id)
  (var-get next-incident-id)
)

;; Check if contract is active
(define-read-only (is-contract-active)
  (var-get contract-active)
)

;; Get contract owner
(define-read-only (get-contract-owner)
  CONTRACT-OWNER
)

