;; Oracle Manager Smart Contract
;; Manages trusted oracle data sources for flood monitoring and validation

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_ORACLE_NOT_FOUND (err u201))
(define-constant ERR_ALREADY_EXISTS (err u202))
(define-constant ERR_INVALID_DATA (err u203))
(define-constant ERR_ORACLE_INACTIVE (err u204))
(define-constant ERR_INSUFFICIENT_CONFIRMATIONS (err u205))
(define-constant ERR_INVALID_LOCATION (err u206))
(define-constant ERR_DATA_TOO_OLD (err u207))
(define-constant ERR_SEVERITY_OUT_OF_RANGE (err u208))

;; Data Structures
(define-map trusted-oracles
    { oracle: principal }
    {
        name: (string-ascii 50),
        is-active: bool,
        reputation-score: uint,
        total-reports: uint,
        correct-reports: uint,
        registered-at: uint,
        last-report-time: uint
    }
)

(define-map flood-reports
    { location: (string-ascii 100), report-id: uint }
    {
        oracle: principal,
        severity-level: uint,
        water-level: uint,
        affected-population: uint,
        report-time: uint,
        confidence-level: uint,
        weather-data: (string-ascii 200),
        is-verified: bool
    }
)

(define-map location-consensus
    { location: (string-ascii 100) }
    {
        current-severity: uint,
        confirmation-count: uint,
        required-confirmations: uint,
        last-updated: uint,
        consensus-reached: bool,
        total-reports: uint
    }
)

(define-map oracle-validations
    { oracle: principal, location: (string-ascii 100), report-id: uint }
    {
        validation-time: uint,
        is-accurate: bool,
        validator: principal
    }
)

(define-map flood-thresholds
    { location: (string-ascii 100) }
    {
        minor-flood-level: uint,
        moderate-flood-level: uint,
        major-flood-level: uint,
        critical-flood-level: uint,
        population-density: uint,
        risk-factor: uint
    }
)

;; Data Variables
(define-data-var next-report-id uint u1)
(define-data-var total-oracles uint u0)
(define-data-var minimum-confirmations uint u2)
(define-data-var data-validity-window uint u144) ;; ~24 hours in blocks
(define-data-var system-active bool true)

;; Private Functions
(define-private (is-valid-severity (severity uint))
    (and (>= severity u1) (<= severity u10))
)

(define-private (calculate-reputation-score (total-reports uint) (correct-reports uint))
    (if (> total-reports u0)
        (/ (* correct-reports u100) total-reports)
        u0
    )
)

(define-private (is-data-fresh (report-time uint))
    (>= (+ report-time (var-get data-validity-window)) burn-block-height)
)

(define-private (update-oracle-stats (oracle principal) (is-accurate bool))
    (let
        (
            (oracle-data (unwrap-panic (map-get? trusted-oracles { oracle: oracle })))
        )
        (begin
            (map-set trusted-oracles
                { oracle: oracle }
                (merge oracle-data {
                    total-reports: (+ (get total-reports oracle-data) u1),
                    correct-reports: (if is-accurate (+ (get correct-reports oracle-data) u1) (get correct-reports oracle-data)),
                    reputation-score: (calculate-reputation-score 
                        (+ (get total-reports oracle-data) u1)
                        (if is-accurate (+ (get correct-reports oracle-data) u1) (get correct-reports oracle-data))
                    ),
                    last-report-time: burn-block-height
                })
            )
            true
        )
    )
)

;; Public Functions

;; Register a new trusted oracle
(define-public (register-oracle (oracle principal) (name (string-ascii 50)))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (is-none (map-get? trusted-oracles { oracle: oracle })) ERR_ALREADY_EXISTS)
        (asserts! (> (len name) u0) ERR_INVALID_DATA)
        
        ;; Register oracle
        (map-set trusted-oracles
            { oracle: oracle }
            {
                name: name,
                is-active: true,
                reputation-score: u100,
                total-reports: u0,
                correct-reports: u0,
                registered-at: burn-block-height,
                last-report-time: u0
            }
        )
        
        (var-set total-oracles (+ (var-get total-oracles) u1))
        
        (ok true)
    )
)

;; Submit flood report (oracle only)
(define-public (submit-flood-report
    (location (string-ascii 100))
    (severity-level uint)
    (water-level uint)
    (affected-population uint)
    (confidence-level uint)
    (weather-data (string-ascii 200))
)
    (let
        (
            (report-id (var-get next-report-id))
            (oracle-data (unwrap! (map-get? trusted-oracles { oracle: tx-sender }) ERR_ORACLE_NOT_FOUND))
        )
        (asserts! (get is-active oracle-data) ERR_ORACLE_INACTIVE)
        (asserts! (is-valid-severity severity-level) ERR_SEVERITY_OUT_OF_RANGE)
        (asserts! (> (len location) u0) ERR_INVALID_LOCATION)
        (asserts! (<= confidence-level u100) ERR_INVALID_DATA)
        (asserts! (var-get system-active) ERR_UNAUTHORIZED)
        
        ;; Submit report
        (map-set flood-reports
            { location: location, report-id: report-id }
            {
                oracle: tx-sender,
                severity-level: severity-level,
                water-level: water-level,
                affected-population: affected-population,
                report-time: burn-block-height,
                confidence-level: confidence-level,
                weather-data: weather-data,
                is-verified: false
            }
        )
        
        ;; Update location consensus
        (let
            (
                (current-consensus (default-to
                    { current-severity: u0, confirmation-count: u0, required-confirmations: (var-get minimum-confirmations), last-updated: u0, consensus-reached: false, total-reports: u0 }
                    (map-get? location-consensus { location: location })
                ))
                (new-confirmation-count (+ (get confirmation-count current-consensus) u1))
                (consensus-reached (>= new-confirmation-count (get required-confirmations current-consensus)))
            )
            (map-set location-consensus
                { location: location }
                {
                    current-severity: (if (> severity-level (get current-severity current-consensus)) severity-level (get current-severity current-consensus)),
                    confirmation-count: new-confirmation-count,
                    required-confirmations: (get required-confirmations current-consensus),
                    last-updated: burn-block-height,
                    consensus-reached: consensus-reached,
                    total-reports: (+ (get total-reports current-consensus) u1)
                }
            )
        )
        
        (var-set next-report-id (+ report-id u1))
        
        (ok report-id)
    )
)

;; Validate oracle report (admin or other oracle)
(define-public (validate-report
    (oracle principal)
    (location (string-ascii 100))
    (report-id uint)
    (is-accurate bool)
)
    (let
        (
            (report (unwrap! (map-get? flood-reports { location: location, report-id: report-id }) ERR_INVALID_DATA))
            (oracle-data (unwrap! (map-get? trusted-oracles { oracle: oracle }) ERR_ORACLE_NOT_FOUND))
        )
        (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-some (map-get? trusted-oracles { oracle: tx-sender }))) ERR_UNAUTHORIZED)
        (asserts! (is-eq oracle (get oracle report)) ERR_ORACLE_NOT_FOUND)
        
        ;; Record validation
        (map-set oracle-validations
            { oracle: oracle, location: location, report-id: report-id }
            {
                validation-time: burn-block-height,
                is-accurate: is-accurate,
                validator: tx-sender
            }
        )
        
        ;; Update oracle statistics
        (update-oracle-stats oracle is-accurate)
        
        ;; Update report verification status
        (map-set flood-reports
            { location: location, report-id: report-id }
            (merge report { is-verified: true })
        )
        
        (ok true)
    )
)

;; Set flood thresholds for a location
(define-public (set-flood-thresholds
    (location (string-ascii 100))
    (minor-level uint)
    (moderate-level uint)
    (major-level uint)
    (critical-level uint)
    (population-density uint)
    (risk-factor uint)
)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> (len location) u0) ERR_INVALID_LOCATION)
        (asserts! (< minor-level moderate-level) ERR_INVALID_DATA)
        (asserts! (< moderate-level major-level) ERR_INVALID_DATA)
        (asserts! (< major-level critical-level) ERR_INVALID_DATA)
        
        (map-set flood-thresholds
            { location: location }
            {
                minor-flood-level: minor-level,
                moderate-flood-level: moderate-level,
                major-flood-level: major-level,
                critical-flood-level: critical-level,
                population-density: population-density,
                risk-factor: risk-factor
            }
        )
        
        (ok true)
    )
)

;; Deactivate oracle
(define-public (deactivate-oracle (oracle principal))
    (let
        (
            (oracle-data (unwrap! (map-get? trusted-oracles { oracle: oracle }) ERR_ORACLE_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        
        (map-set trusted-oracles
            { oracle: oracle }
            (merge oracle-data { is-active: false })
        )
        
        (ok true)
    )
)

;; Update system settings
(define-public (update-minimum-confirmations (new-minimum uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (asserts! (> new-minimum u0) ERR_INVALID_DATA)
        (asserts! (<= new-minimum u10) ERR_INVALID_DATA)
        
        (var-set minimum-confirmations new-minimum)
        
        (ok true)
    )
)

;; Emergency system shutdown
(define-public (emergency-shutdown)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set system-active false)
        (ok true)
    )
)

;; Reactivate system
(define-public (reactivate-system)
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
        (var-set system-active true)
        (ok true)
    )
)

;; Read-only Functions

(define-read-only (get-oracle-info (oracle principal))
    (map-get? trusted-oracles { oracle: oracle })
)

(define-read-only (get-flood-report (location (string-ascii 100)) (report-id uint))
    (map-get? flood-reports { location: location, report-id: report-id })
)

(define-read-only (get-location-consensus (location (string-ascii 100)))
    (map-get? location-consensus { location: location })
)

(define-read-only (get-flood-thresholds (location (string-ascii 100)))
    (map-get? flood-thresholds { location: location })
)

(define-read-only (get-validation (oracle principal) (location (string-ascii 100)) (report-id uint))
    (map-get? oracle-validations { oracle: oracle, location: location, report-id: report-id })
)

(define-read-only (has-consensus (location (string-ascii 100)))
    (match (map-get? location-consensus { location: location })
        consensus-data
        (get consensus-reached consensus-data)
        false
    )
)

(define-read-only (get-flood-status (location (string-ascii 100)))
    (match (map-get? location-consensus { location: location })
        consensus-data
        (if (get consensus-reached consensus-data)
            (ok {
                severity: (get current-severity consensus-data),
                confirmed: true,
                last-updated: (get last-updated consensus-data),
                confirmations: (get confirmation-count consensus-data)
            })
            (ok {
                severity: (get current-severity consensus-data),
                confirmed: false,
                last-updated: (get last-updated consensus-data),
                confirmations: (get confirmation-count consensus-data)
            })
        )
        ERR_INVALID_LOCATION
    )
)

(define-read-only (get-system-status)
    {
        active: (var-get system-active),
        total-oracles: (var-get total-oracles),
        minimum-confirmations: (var-get minimum-confirmations),
        data-validity-window: (var-get data-validity-window),
        next-report-id: (var-get next-report-id)
    }
)

(define-read-only (is-oracle-trusted (oracle principal))
    (match (map-get? trusted-oracles { oracle: oracle })
        oracle-data
        (and (get is-active oracle-data) (>= (get reputation-score oracle-data) u70))
        false
    )
)

