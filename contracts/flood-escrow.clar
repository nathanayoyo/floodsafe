;; Flood Escrow Smart Contract
;; Manages emergency fund deposits and automatic releases triggered by flood detection

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_FUND_NOT_FOUND (err u101))
(define-constant ERR_INSUFFICIENT_BALANCE (err u102))
(define-constant ERR_BENEFICIARY_NOT_FOUND (err u103))
(define-constant ERR_ALREADY_REGISTERED (err u104))
(define-constant ERR_INVALID_AMOUNT (err u105))
(define-constant ERR_FLOOD_NOT_ACTIVE (err u106))
(define-constant ERR_ALREADY_DISTRIBUTED (err u107))
(define-constant ERR_INVALID_LOCATION (err u108))
(define-constant ERR_FUND_LOCKED (err u109))
(define-constant ERR_DISTRIBUTION_FAILED (err u110))

;; Data Structures
(define-map relief-funds
    { fund-id: uint }
    {
        depositor: principal,
        total-amount: uint,
        available-amount: uint,
        location: (string-ascii 100),
        description: (string-ascii 200),
        created-at: uint,
        is-active: bool,
        min-severity: uint,
        max-per-beneficiary: uint
    }
)

(define-map beneficiaries
    { beneficiary: principal, location: (string-ascii 100) }
    {
        registered-at: uint,
        max-claim-amount: uint,
        total-received: uint,
        verification-status: (string-ascii 20),
        contact-info: (string-ascii 150)
    }
)

(define-map flood-events
    { location: (string-ascii 100), event-id: uint }
    {
        severity-level: uint,
        start-time: uint,
        end-time: (optional uint),
        total-affected: uint,
        funds-released: uint,
        is-active: bool,
        oracle-confirmed: bool
    }
)

(define-map distributions
    { fund-id: uint, beneficiary: principal }
    {
        amount: uint,
        distributed-at: uint,
        flood-event-id: uint,
        status: (string-ascii 20)
    }
)

(define-map location-stats
    { location: (string-ascii 100) }
    {
        total-funds-available: uint,
        total-beneficiaries: uint,
        total-events: uint,
        last-event-time: uint
    }
)

;; Data Variables
(define-data-var next-fund-id uint u1)
(define-data-var next-event-id uint u1)
(define-data-var total-relief-deposited uint u0)
(define-data-var total-relief-distributed uint u0)
(define-data-var emergency-mode bool false)

;; Private Functions
(define-private (is-valid-location (location (string-ascii 100)))
    (> (len location) u0)
)

(define-private (calculate-distribution-amount (fund-id uint) (beneficiary-max uint) (fund-max uint))
    (if (<= beneficiary-max fund-max)
        beneficiary-max
        fund-max
    )
)

(define-private (update-location-stats (location (string-ascii 100)) (amount uint))
    (let
        (
            (current-stats (default-to
                { total-funds-available: u0, total-beneficiaries: u0, total-events: u0, last-event-time: u0 }
                (map-get? location-stats { location: location })
            ))
        )
        (map-set location-stats
            { location: location }
            (merge current-stats { total-funds-available: (+ (get total-funds-available current-stats) amount) })
        )
    )
)

(define-private (validate-flood-trigger (location (string-ascii 100)) (severity uint))
    (and 
        (is-valid-location location)
        (> severity u0)
        (<= severity u10)  ;; Severity scale 1-10
    )
)

;; Public Functions

;; Deposit relief funds
(define-public (deposit-relief-funds 
    (amount uint) 
    (location (string-ascii 100)) 
    (description (string-ascii 200))
    (min-severity uint)
    (max-per-beneficiary uint)
)
    (let
        (
            (fund-id (var-get next-fund-id))
        )
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)
        (asserts! (is-valid-location location) ERR_INVALID_LOCATION)
        (asserts! (> min-severity u0) ERR_INVALID_AMOUNT)
        (asserts! (> max-per-beneficiary u0) ERR_INVALID_AMOUNT)
        
        ;; Transfer funds to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
        
        ;; Create fund record
        (map-set relief-funds
            { fund-id: fund-id }
            {
                depositor: tx-sender,
                total-amount: amount,
                available-amount: amount,
                location: location,
                description: description,
                created-at: burn-block-height,
                is-active: true,
                min-severity: min-severity,
                max-per-beneficiary: max-per-beneficiary
            }
        )
        
        ;; Update statistics
        (update-location-stats location amount)
        (var-set total-relief-deposited (+ (var-get total-relief-deposited) amount))
        (var-set next-fund-id (+ fund-id u1))
        
        (ok fund-id)
    )
)

;; Register as beneficiary for flood relief
(define-public (register-beneficiary 
    (location (string-ascii 100)) 
    (max-claim-amount uint)
    (contact-info (string-ascii 150))
)
    (let
        (
            (beneficiary-key { beneficiary: tx-sender, location: location })
        )
        (asserts! (is-valid-location location) ERR_INVALID_LOCATION)
        (asserts! (> max-claim-amount u0) ERR_INVALID_AMOUNT)
        (asserts! (is-none (map-get? beneficiaries beneficiary-key)) ERR_ALREADY_REGISTERED)
        
        ;; Register beneficiary
        (map-set beneficiaries
            beneficiary-key
            {
                registered-at: burn-block-height,
                max-claim-amount: max-claim-amount,
                total-received: u0,
                verification-status: "pending",
                contact-info: contact-info
            }
        )
        
        ;; Update location stats
        (let
            (
                (current-stats (default-to
                    { total-funds-available: u0, total-beneficiaries: u0, total-events: u0, last-event-time: u0 }
                    (map-get? location-stats { location: location })
                ))
            )
            (map-set location-stats
                { location: location }
                (merge current-stats { total-beneficiaries: (+ (get total-beneficiaries current-stats) u1) })
            )
        )
        
        (ok true)
    )
)

;; Trigger flood event (oracle or authorized caller)
(define-public (trigger-flood-event 
    (location (string-ascii 100)) 
    (severity-level uint)
    (affected-count uint)
)
    (let
        (
            (event-id (var-get next-event-id))
        )
        (asserts! (validate-flood-trigger location severity-level) ERR_INVALID_LOCATION)
        (asserts! (> affected-count u0) ERR_INVALID_AMOUNT)
        
        ;; Create flood event
        (map-set flood-events
            { location: location, event-id: event-id }
            {
                severity-level: severity-level,
                start-time: burn-block-height,
                end-time: none,
                total-affected: affected-count,
                funds-released: u0,
                is-active: true,
                oracle-confirmed: (is-eq tx-sender CONTRACT_OWNER)
            }
        )
        
        ;; Update location stats
        (let
            (
                (current-stats (default-to
                    { total-funds-available: u0, total-beneficiaries: u0, total-events: u0, last-event-time: u0 }
                    (map-get? location-stats { location: location })
                ))
            )
            (map-set location-stats
                { location: location }
                (merge current-stats { 
                    total-events: (+ (get total-events current-stats) u1),
                    last-event-time: burn-block-height
                })
            )
        )
        
        (var-set next-event-id (+ event-id u1))
        
        (ok event-id)
    )
)

;; Distribute emergency funds to beneficiary
(define-public (distribute-emergency-funds 
    (fund-id uint) 
    (beneficiary principal)
    (event-id uint)
)
    (let
        (
            (fund (unwrap! (map-get? relief-funds { fund-id: fund-id }) ERR_FUND_NOT_FOUND))
            (beneficiary-data (unwrap! 
                (map-get? beneficiaries { beneficiary: beneficiary, location: (get location fund) }) 
                ERR_BENEFICIARY_NOT_FOUND
            ))
            (flood-event (unwrap! 
                (map-get? flood-events { location: (get location fund), event-id: event-id })
                ERR_FLOOD_NOT_ACTIVE
            ))
            (distribution-key { fund-id: fund-id, beneficiary: beneficiary })
            (distribution-amount (calculate-distribution-amount 
                fund-id 
                (get max-claim-amount beneficiary-data)
                (get max-per-beneficiary fund)
            ))
        )
        (asserts! (get is-active fund) ERR_FUND_LOCKED)
        (asserts! (get is-active flood-event) ERR_FLOOD_NOT_ACTIVE)
        (asserts! (>= (get severity-level flood-event) (get min-severity fund)) ERR_FLOOD_NOT_ACTIVE)
        (asserts! (>= (get available-amount fund) distribution-amount) ERR_INSUFFICIENT_BALANCE)
        (asserts! (is-none (map-get? distributions distribution-key)) ERR_ALREADY_DISTRIBUTED)
        
        ;; Transfer funds to beneficiary
        (try! (as-contract (stx-transfer? distribution-amount tx-sender beneficiary)))
        
        ;; Record distribution
        (map-set distributions
            distribution-key
            {
                amount: distribution-amount,
                distributed-at: burn-block-height,
                flood-event-id: event-id,
                status: "completed"
            }
        )
        
        ;; Update fund availability
        (map-set relief-funds
            { fund-id: fund-id }
            (merge fund { available-amount: (- (get available-amount fund) distribution-amount) })
        )
        
        ;; Update beneficiary record
        (map-set beneficiaries
            { beneficiary: beneficiary, location: (get location fund) }
            (merge beneficiary-data { total-received: (+ (get total-received beneficiary-data) distribution-amount) })
        )
        
        ;; Update flood event
        (map-set flood-events
            { location: (get location fund), event-id: event-id }
            (merge flood-event { funds-released: (+ (get funds-released flood-event) distribution-amount) })
        )
        
        ;; Update global stats
        (var-set total-relief-distributed (+ (var-get total-relief-distributed) distribution-amount))
        
        (ok distribution-amount)
    )
)

;; End flood event
(define-public (end-flood-event (location (string-ascii 100)) (event-id uint))
    (let
        (
            (flood-event (unwrap! 
                (map-get? flood-events { location: location, event-id: event-id })
                ERR_FLOOD_NOT_ACTIVE
            ))
        )
        (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-eq tx-sender (get depositor (unwrap! (map-get? relief-funds { fund-id: u1 }) ERR_UNAUTHORIZED)))) ERR_UNAUTHORIZED)
        (asserts! (get is-active flood-event) ERR_FLOOD_NOT_ACTIVE)
        
        ;; Mark event as ended
        (map-set flood-events
            { location: location, event-id: event-id }
            (merge flood-event { is-active: false, end-time: (some burn-block-height) })
        )
        
        (ok true)
    )
)

;; Withdraw remaining funds (depositor only)
(define-public (withdraw-remaining-funds (fund-id uint))
    (let
        (
            (fund (unwrap! (map-get? relief-funds { fund-id: fund-id }) ERR_FUND_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender (get depositor fund)) ERR_UNAUTHORIZED)
        (asserts! (> (get available-amount fund) u0) ERR_INSUFFICIENT_BALANCE)
        
        ;; Transfer remaining funds back to depositor
        (try! (as-contract (stx-transfer? (get available-amount fund) tx-sender (get depositor fund))))
        
        ;; Update fund record
        (map-set relief-funds
            { fund-id: fund-id }
            (merge fund { available-amount: u0, is-active: false })
        )
        
        (ok (get available-amount fund))
    )
)

;; Read-only Functions

(define-read-only (get-relief-fund (fund-id uint))
    (map-get? relief-funds { fund-id: fund-id })
)

(define-read-only (get-beneficiary-info (beneficiary principal) (location (string-ascii 100)))
    (map-get? beneficiaries { beneficiary: beneficiary, location: location })
)

(define-read-only (get-flood-event (location (string-ascii 100)) (event-id uint))
    (map-get? flood-events { location: location, event-id: event-id })
)

(define-read-only (get-distribution (fund-id uint) (beneficiary principal))
    (map-get? distributions { fund-id: fund-id, beneficiary: beneficiary })
)

(define-read-only (get-location-stats (location (string-ascii 100)))
    (map-get? location-stats { location: location })
)

(define-read-only (get-total-relief-deposited)
    (var-get total-relief-deposited)
)

(define-read-only (get-total-relief-distributed)
    (var-get total-relief-distributed)
)

(define-read-only (get-next-fund-id)
    (var-get next-fund-id)
)

(define-read-only (is-emergency-mode)
    (var-get emergency-mode)
)

