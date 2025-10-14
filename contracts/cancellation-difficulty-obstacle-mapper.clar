;; title: cancellation-difficulty-obstacle-mapper
;; version: 1.0.0
;; summary: Maps cancellation process complexity and obstacles
;; description: Documents labyrinthine customer service journeys required to stop subscriptions

;; constants
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-ATTEMPT-NOT-FOUND (err u404))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-STATUS (err u422))
(define-constant ERR-MAX-ATTEMPTS-REACHED (err u429))
(define-constant CONTRACT-OWNER tx-sender)

;; Maximum cancellation attempts per service
(define-constant MAX-ATTEMPTS-PER-SERVICE u20)
(define-constant MAX-OBSTACLES-PER-ATTEMPT u10)

;; Difficulty scoring constants
(define-constant DIFFICULTY-EASY u1)
(define-constant DIFFICULTY-MEDIUM u2)
(define-constant DIFFICULTY-HARD u3)
(define-constant DIFFICULTY-NIGHTMARE u4)

;; Interaction types scoring
(define-constant PHONE-CALL-SCORE u3)
(define-constant EMAIL-SCORE u2)
(define-constant CHAT-SCORE u2)
(define-constant FORM-SCORE u1)
(define-constant IN-PERSON-SCORE u5)

;; data vars
(define-data-var total-cancellation-attempts uint u0)
(define-data-var total-successful-cancellations uint u0)
(define-data-var contract-active bool true)
(define-data-var next-attempt-id uint u1)

;; data maps
;; Main cancellation attempt tracking
(define-map cancellation-attempts
  { attempt-id: uint }
  {
    user: principal,
    service-name: (string-ascii 50),
    start-timestamp: uint,
    end-timestamp: (optional uint),
    status: (string-ascii 20), ;; "active", "cancelled", "abandoned", "failed"
    total-interactions: uint,
    total-obstacles: uint,
    difficulty-score: uint,
    estimated-time-spent: uint, ;; in minutes
    retention-tactics-encountered: uint,
    hidden-fees-discovered: uint,
    success: bool
  }
)

;; Individual customer service interactions log
(define-map service-interactions
  { attempt-id: uint, interaction-id: uint }
  {
    interaction-type: (string-ascii 20), ;; "phone-call", "email", "chat", "form", "in-person"
    duration-minutes: uint,
    outcome: (string-ascii 50),
    agent-helpfulness: uint, ;; 1-5 scale
    timestamp: uint,
    notes: (string-ascii 500)
  }
)

;; Obstacles encountered during cancellation
(define-map cancellation-obstacles
  { attempt-id: uint, obstacle-id: uint }
  {
    obstacle-type: (string-ascii 30), ;; "hidden-fee", "retention-offer", "transfer-runaround", "missing-info"
    description: (string-ascii 200),
    severity: uint, ;; 1-5 scale
    time-cost: uint, ;; additional minutes spent
    resolved: bool,
    timestamp: uint
  }
)

;; Service-level cancellation analytics
(define-map service-cancellation-stats
  (string-ascii 50)
  {
    total-attempts: uint,
    success-rate: uint, ;; percentage
    average-difficulty-score: uint,
    average-time-to-cancel: uint, ;; in days
    most-common-obstacle: (string-ascii 30),
    last-updated: uint
  }
)

;; User cancellation history
(define-map user-cancellation-history
  principal
  {
    total-attempts: uint,
    successful-cancellations: uint,
    average-difficulty-faced: uint,
    total-time-spent: uint, ;; in minutes
    worst-experience-score: uint,
    last-attempt-timestamp: uint
  }
)

;; Attempt counters for rate limiting
(define-map attempt-counters
  { user: principal, service-name: (string-ascii 50) }
  uint
)

;; public functions

;; Initiate a new cancellation attempt
(define-public (initiate-cancellation-attempt
    (service-name (string-ascii 50))
    (estimated-start-date uint))
  (let (
    (user tx-sender)
    (attempt-id (var-get next-attempt-id))
    (current-attempts (default-to u0 (map-get? attempt-counters { user: user, service-name: service-name })))
    )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (> (len service-name) u0) ERR-INVALID-INPUT)
    (asserts! (< current-attempts MAX-ATTEMPTS-PER-SERVICE) ERR-MAX-ATTEMPTS-REACHED)
    
    ;; Create the cancellation attempt
    (map-set cancellation-attempts
      { attempt-id: attempt-id }
      {
        user: user,
        service-name: service-name,
        start-timestamp: estimated-start-date,
        end-timestamp: none,
        status: "active",
        total-interactions: u0,
        total-obstacles: u0,
        difficulty-score: u0,
        estimated-time-spent: u0,
        retention-tactics-encountered: u0,
        hidden-fees-discovered: u0,
        success: false
      })
    
    ;; Update counters
    (var-set next-attempt-id (+ attempt-id u1))
    (var-set total-cancellation-attempts (+ (var-get total-cancellation-attempts) u1))
    (map-set attempt-counters { user: user, service-name: service-name } (+ current-attempts u1))
    
    ;; Update service stats
    (update-service-stats service-name)
    
    (ok attempt-id)
  )
)

;; Log a customer service interaction
(define-public (log-customer-service-interaction
    (attempt-id uint)
    (interaction-type (string-ascii 20))
    (duration-minutes uint)
    (outcome (string-ascii 50))
    (agent-helpfulness uint)
    (notes (string-ascii 500)))
  (let (
    (attempt-data (unwrap! (map-get? cancellation-attempts { attempt-id: attempt-id }) ERR-ATTEMPT-NOT-FOUND))
    (interaction-id (+ (get total-interactions attempt-data) u1))
    )
    (asserts! (is-eq tx-sender (get user attempt-data)) ERR-UNAUTHORIZED)
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status attempt-data) "active") ERR-INVALID-STATUS)
    (asserts! (and (>= agent-helpfulness u1) (<= agent-helpfulness u5)) ERR-INVALID-INPUT)
    
    ;; Log the interaction
    (map-set service-interactions
      { attempt-id: attempt-id, interaction-id: interaction-id }
      {
        interaction-type: interaction-type,
        duration-minutes: duration-minutes,
        outcome: outcome,
        agent-helpfulness: agent-helpfulness,
        timestamp: stacks-block-height,
        notes: notes
      })
    
    ;; Update attempt data
    (map-set cancellation-attempts
      { attempt-id: attempt-id }
      (merge attempt-data {
        total-interactions: interaction-id,
        estimated-time-spent: (+ (get estimated-time-spent attempt-data) duration-minutes),
        difficulty-score: (calculate-interaction-difficulty-score interaction-type duration-minutes agent-helpfulness)
      }))
    
    (ok interaction-id)
  )
)

;; Document an obstacle encountered
(define-public (document-obstacle
    (attempt-id uint)
    (obstacle-type (string-ascii 30))
    (description (string-ascii 200))
    (severity uint)
    (time-cost uint))
  (let (
    (attempt-data (unwrap! (map-get? cancellation-attempts { attempt-id: attempt-id }) ERR-ATTEMPT-NOT-FOUND))
    (obstacle-id (+ (get total-obstacles attempt-data) u1))
    )
    (asserts! (is-eq tx-sender (get user attempt-data)) ERR-UNAUTHORIZED)
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status attempt-data) "active") ERR-INVALID-STATUS)
    (asserts! (< (get total-obstacles attempt-data) MAX-OBSTACLES-PER-ATTEMPT) ERR-MAX-ATTEMPTS-REACHED)
    (asserts! (and (>= severity u1) (<= severity u5)) ERR-INVALID-INPUT)
    
    ;; Document the obstacle
    (map-set cancellation-obstacles
      { attempt-id: attempt-id, obstacle-id: obstacle-id }
      {
        obstacle-type: obstacle-type,
        description: description,
        severity: severity,
        time-cost: time-cost,
        resolved: false,
        timestamp: stacks-block-height
      })
    
    ;; Update attempt data
    (let (
      (updated-attempt (merge attempt-data {
        total-obstacles: obstacle-id,
        estimated-time-spent: (+ (get estimated-time-spent attempt-data) time-cost),
        retention-tactics-encountered: (if (is-eq obstacle-type "retention-offer")
          (+ (get retention-tactics-encountered attempt-data) u1)
          (get retention-tactics-encountered attempt-data)),
        hidden-fees-discovered: (if (is-eq obstacle-type "hidden-fee")
          (+ (get hidden-fees-discovered attempt-data) u1)
          (get hidden-fees-discovered attempt-data))
      }))
      )
      (map-set cancellation-attempts { attempt-id: attempt-id } updated-attempt)
    )
    
    (ok obstacle-id)
  )
)

;; Complete a cancellation attempt
(define-public (complete-cancellation-attempt
    (attempt-id uint)
    (final-status (string-ascii 20))
    (success bool))
  (let (
    (attempt-data (unwrap! (map-get? cancellation-attempts { attempt-id: attempt-id }) ERR-ATTEMPT-NOT-FOUND))
    )
    (asserts! (is-eq tx-sender (get user attempt-data)) ERR-UNAUTHORIZED)
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (is-eq (get status attempt-data) "active") ERR-INVALID-STATUS)
    
    ;; Update attempt with completion data
    (map-set cancellation-attempts
      { attempt-id: attempt-id }
      (merge attempt-data {
        end-timestamp: (some stacks-block-height),
        status: final-status,
        success: success,
        difficulty-score: (calculate-final-difficulty-score attempt-id)
      }))
    
    ;; Update global success counter
    (if success
      (var-set total-successful-cancellations (+ (var-get total-successful-cancellations) u1))
      true
    )
    
    ;; Update user history
    (update-user-cancellation-history tx-sender)
    
    ;; Update service statistics
    (update-service-stats (get service-name attempt-data))
    
    (ok success)
  )
)

;; Emergency function to pause contract
(define-public (toggle-contract-status)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set contract-active (not (var-get contract-active)))
    (ok (var-get contract-active))
  )
)

;; read only functions

;; Get cancellation attempt details
(define-read-only (get-cancellation-attempt (attempt-id uint))
  (map-get? cancellation-attempts { attempt-id: attempt-id })
)

;; Get service interaction details
(define-read-only (get-service-interaction (attempt-id uint) (interaction-id uint))
  (map-get? service-interactions { attempt-id: attempt-id, interaction-id: interaction-id })
)

;; Get obstacle details
(define-read-only (get-obstacle-details (attempt-id uint) (obstacle-id uint))
  (map-get? cancellation-obstacles { attempt-id: attempt-id, obstacle-id: obstacle-id })
)

;; Get cancellation analytics for a service
(define-read-only (get-cancellation-analytics (service-name (string-ascii 50)))
  (map-get? service-cancellation-stats service-name)
)

;; Get user cancellation history
(define-read-only (get-user-history (user principal))
  (map-get? user-cancellation-history user)
)

;; Calculate difficulty score for a specific attempt
(define-read-only (calculate-difficulty-score (attempt-id uint))
  (match (map-get? cancellation-attempts { attempt-id: attempt-id })
    attempt-data (some (get difficulty-score attempt-data))
    none
  )
)

;; Get overall cancellation statistics
(define-read-only (get-overall-stats)
  {
    total-attempts: (var-get total-cancellation-attempts),
    successful-cancellations: (var-get total-successful-cancellations),
    success-rate: (if (> (var-get total-cancellation-attempts) u0)
      (/ (* (var-get total-successful-cancellations) u100) (var-get total-cancellation-attempts))
      u0
    )
  }
)

;; Get contract status
(define-read-only (get-contract-status)
  (var-get contract-active)
)

;; private functions

;; Calculate difficulty score based on interaction type
(define-private (calculate-interaction-difficulty-score 
    (interaction-type (string-ascii 20))
    (duration-minutes uint)
    (agent-helpfulness uint))
  (let (
    (base-score (if (is-eq interaction-type "phone-call")
      PHONE-CALL-SCORE
      (if (is-eq interaction-type "email")
        EMAIL-SCORE
        (if (is-eq interaction-type "chat")
          CHAT-SCORE
          (if (is-eq interaction-type "in-person")
            IN-PERSON-SCORE
            FORM-SCORE
          )
        )
      )
    ))
    (duration-factor (/ duration-minutes u10)) ;; Every 10 minutes adds to difficulty
    (helpfulness-penalty (- u6 agent-helpfulness)) ;; Lower helpfulness = higher difficulty
    )
    (+ base-score duration-factor helpfulness-penalty)
  )
)

;; Calculate final difficulty score for completed attempt
(define-private (calculate-final-difficulty-score (attempt-id uint))
  (match (map-get? cancellation-attempts { attempt-id: attempt-id })
    attempt-data 
      (let (
        (interaction-score (* (get total-interactions attempt-data) u2))
        (obstacle-score (* (get total-obstacles attempt-data) u3))
        (time-penalty (/ (get estimated-time-spent attempt-data) u60)) ;; Every hour adds difficulty
        (retention-penalty (* (get retention-tactics-encountered attempt-data) u5))
        )
        (+ interaction-score obstacle-score time-penalty retention-penalty)
      )
    u0
  )
)

;; Update service-level statistics
(define-private (update-service-stats (service-name (string-ascii 50)))
  (let (
    (current-stats (default-to
      { total-attempts: u0, success-rate: u0, average-difficulty-score: u0, average-time-to-cancel: u0, most-common-obstacle: "", last-updated: u0 }
      (map-get? service-cancellation-stats service-name)
    ))
    )
    (map-set service-cancellation-stats
      service-name
      (merge current-stats {
        total-attempts: (+ (get total-attempts current-stats) u1),
        last-updated: stacks-block-height
        ;; Other fields would be calculated by iterating through attempts in real implementation
      })
    )
    true
  )
)

;; Update user cancellation history
(define-private (update-user-cancellation-history (user principal))
  (let (
    (current-history (default-to
      { total-attempts: u0, successful-cancellations: u0, average-difficulty-faced: u0, total-time-spent: u0, worst-experience-score: u0, last-attempt-timestamp: u0 }
      (map-get? user-cancellation-history user)
    ))
    )
    (map-set user-cancellation-history
      user
      (merge current-history {
        last-attempt-timestamp: stacks-block-height
        ;; Other fields would be calculated by iterating through user's attempts in real implementation
      })
    )
    true
  )
)
