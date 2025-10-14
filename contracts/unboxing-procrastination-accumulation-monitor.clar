;; title: unboxing-procrastination-accumulation-monitor
;; version: 1.0.0
;; summary: Tracks subscription box accumulation and procrastination patterns
;; description: Monitors growing stacks of subscription boxes that lost their mystery appeal

;; constants
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-BOX-NOT-FOUND (err u404))
(define-constant ERR-INVALID-INPUT (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-STATUS (err u422))
(define-constant CONTRACT-OWNER tx-sender)

;; Maximum boxes that can be tracked per user to prevent spam
(define-constant MAX-BOXES-PER-USER u100)

;; Procrastination severity levels
(define-constant SEVERITY-LOW u1)
(define-constant SEVERITY-MEDIUM u2)
(define-constant SEVERITY-HIGH u3)
(define-constant SEVERITY-CRITICAL u4)

;; data vars
(define-data-var total-boxes-registered uint u0)
(define-data-var total-boxes-unopened uint u0)
(define-data-var contract-active bool true)

;; data maps
;; Main subscription box tracking
(define-map subscription-boxes 
  { box-id: (string-ascii 64) }
  {
    owner: principal,
    service-name: (string-ascii 50),
    description: (string-ascii 200),
    delivery-timestamp: uint,
    unboxed: bool,
    unbox-timestamp: (optional uint),
    procrastination-days: uint,
    mystery-appeal-lost: bool,
    storage-location: (string-ascii 50),
    estimated-value: uint
  }
)

;; User box counts for limiting spam
(define-map user-box-counts principal uint)

;; Procrastination analytics per user
(define-map user-procrastination-stats
  principal
  {
    total-boxes: uint,
    unopened-boxes: uint,
    average-procrastination-days: uint,
    severity-level: uint,
    last-updated: uint
  }
)

;; Alerts configuration per user
(define-map procrastination-alerts
  principal
  {
    enabled: bool,
    threshold-days: uint,
    threshold-count: uint,
    last-alert-timestamp: uint
  }
)

;; Service tracking for analytics
(define-map service-statistics
  (string-ascii 50)
  {
    total-boxes: uint,
    average-unbox-time: uint,
    abandonment-rate: uint
  }
)

;; public functions

;; Register a new subscription box
(define-public (register-subscription-box 
    (box-id (string-ascii 64))
    (service-name (string-ascii 50))
    (description (string-ascii 200))
    (estimated-value uint))
  (let (
    (user tx-sender)
    (current-count (default-to u0 (map-get? user-box-counts user)))
    )
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (> (len box-id) u0) ERR-INVALID-INPUT)
    (asserts! (> (len service-name) u0) ERR-INVALID-INPUT)
    (asserts! (< current-count MAX-BOXES-PER-USER) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? subscription-boxes { box-id: box-id })) ERR-ALREADY-EXISTS)
    
    ;; Register the box
    (map-set subscription-boxes 
      { box-id: box-id }
      {
        owner: user,
        service-name: service-name,
        description: description,
        delivery-timestamp: stacks-block-height,
        unboxed: false,
        unbox-timestamp: none,
        procrastination-days: u0,
        mystery-appeal-lost: false,
        storage-location: "unknown",
        estimated-value: estimated-value
      })
    
    ;; Update counters
    (map-set user-box-counts user (+ current-count u1))
    (var-set total-boxes-registered (+ (var-get total-boxes-registered) u1))
    (var-set total-boxes-unopened (+ (var-get total-boxes-unopened) u1))
    
    ;; Update service statistics
    (update-service-stats service-name true)
    
    (ok box-id)
  )
)

;; Update unboxing status
(define-public (update-unboxing-status 
    (box-id (string-ascii 64))
    (unboxed bool)
    (storage-location (string-ascii 50)))
  (let (
    (box-data (unwrap! (map-get? subscription-boxes { box-id: box-id }) ERR-BOX-NOT-FOUND))
    (days-elapsed (- stacks-block-height (get delivery-timestamp box-data)))
    )
    (asserts! (is-eq tx-sender (get owner box-data)) ERR-UNAUTHORIZED)
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    
    ;; Update box status
    (map-set subscription-boxes
      { box-id: box-id }
      (merge box-data {
        unboxed: unboxed,
        unbox-timestamp: (if unboxed (some stacks-block-height) none),
        procrastination-days: days-elapsed,
        mystery-appeal-lost: (> days-elapsed u30), ;; 30 blocks = lost appeal
        storage-location: storage-location
      }))
    
    ;; Update global counters
    (if (and unboxed (not (get unboxed box-data)))
      (var-set total-boxes-unopened (- (var-get total-boxes-unopened) u1))
      true
    )
    
    ;; Update user stats
    (update-user-procrastination-stats tx-sender)
    
    (ok unboxed)
  )
)

;; Set procrastination alert configuration
(define-public (set-procrastination-alert 
    (threshold-days uint)
    (threshold-count uint)
    (enabled bool))
  (begin
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (asserts! (and (> threshold-days u0) (< threshold-days u365)) ERR-INVALID-INPUT)
    (asserts! (and (> threshold-count u0) (< threshold-count u50)) ERR-INVALID-INPUT)
    
    (map-set procrastination-alerts
      tx-sender
      {
        enabled: enabled,
        threshold-days: threshold-days,
        threshold-count: threshold-count,
        last-alert-timestamp: u0
      })
    
    (ok true)
  )
)

;; Calculate procrastination metrics for a user
(define-public (calculate-procrastination-metrics (user principal))
  (begin
    (asserts! (var-get contract-active) ERR-UNAUTHORIZED)
    (update-user-procrastination-stats user)
    (ok true)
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

;; Get box details
(define-read-only (get-box-details (box-id (string-ascii 64)))
  (map-get? subscription-boxes { box-id: box-id })
)

;; Get user's procrastination statistics
(define-read-only (get-user-stats (user principal))
  (map-get? user-procrastination-stats user)
)

;; Get accumulation statistics
(define-read-only (get-accumulation-stats)
  {
    total-registered: (var-get total-boxes-registered),
    total-unopened: (var-get total-boxes-unopened),
    accumulation-rate: (if (> (var-get total-boxes-registered) u0)
      (/ (* (var-get total-boxes-unopened) u100) (var-get total-boxes-registered))
      u0
    )
  }
)

;; Get service statistics
(define-read-only (get-service-stats (service-name (string-ascii 50)))
  (map-get? service-statistics service-name)
)

;; Check if user needs procrastination alert
(define-read-only (check-alert-needed (user principal))
  (let (
    (alert-config (map-get? procrastination-alerts user))
    (user-stats (map-get? user-procrastination-stats user))
    )
    (match alert-config
      config (match user-stats
        stats (and 
          (get enabled config)
          (or
            (>= (get unopened-boxes stats) (get threshold-count config))
            (>= (get average-procrastination-days stats) (get threshold-days config))
          )
        )
        false
      )
      false
    )
  )
)

;; Get contract status
(define-read-only (get-contract-status)
  (var-get contract-active)
)

;; private functions

;; Update user procrastination statistics
(define-private (update-user-procrastination-stats (user principal))
  (let (
    (user-box-count (default-to u0 (map-get? user-box-counts user)))
    (current-stats (default-to 
      { total-boxes: u0, unopened-boxes: u0, average-procrastination-days: u0, severity-level: u1, last-updated: u0 }
      (map-get? user-procrastination-stats user)
    ))
    )
    ;; Calculate new statistics
    (let (
      (severity (calculate-severity-level user))
      )
      (map-set user-procrastination-stats
        user
        {
          total-boxes: user-box-count,
          unopened-boxes: (count-unopened-boxes user),
          average-procrastination-days: (calculate-avg-procrastination user),
          severity-level: severity,
          last-updated: stacks-block-height
        })
    )
    true
  )
)

;; Calculate severity level based on procrastination patterns
(define-private (calculate-severity-level (user principal))
  (let (
    (unopened-count (count-unopened-boxes user))
    (avg-days (calculate-avg-procrastination user))
    )
    (if (or (> unopened-count u20) (> avg-days u90))
      SEVERITY-CRITICAL
      (if (or (> unopened-count u10) (> avg-days u60))
        SEVERITY-HIGH
        (if (or (> unopened-count u5) (> avg-days u30))
          SEVERITY-MEDIUM
          SEVERITY-LOW
        )
      )
    )
  )
)

;; Count unopened boxes for a user
(define-private (count-unopened-boxes (user principal))
  ;; Simplified count - in real implementation would iterate through user's boxes
  u0
)

;; Calculate average procrastination days for a user
(define-private (calculate-avg-procrastination (user principal))
  ;; Simplified calculation - in real implementation would iterate through user's boxes
  u0
)

;; Update service statistics
(define-private (update-service-stats (service-name (string-ascii 50)) (new-box bool))
  (let (
    (current-stats (default-to 
      { total-boxes: u0, average-unbox-time: u0, abandonment-rate: u0 }
      (map-get? service-statistics service-name)
    ))
    )
    (map-set service-statistics
      service-name
      {
        total-boxes: (if new-box (+ (get total-boxes current-stats) u1) (get total-boxes current-stats)),
        average-unbox-time: (get average-unbox-time current-stats), ;; Would calculate in real implementation
        abandonment-rate: (get abandonment-rate current-stats) ;; Would calculate in real implementation
      })
    true
  )
)
