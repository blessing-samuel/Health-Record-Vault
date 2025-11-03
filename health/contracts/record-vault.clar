;; Health Record Vault Smart Contract
;; A secure system for managing patient health records with access control

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-input (err u104))
(define-constant err-expired (err u105))
(define-constant err-not-verified (err u106))

;; Data Variables
(define-data-var record-counter uint u0)
(define-data-var access-request-counter uint u0)
(define-data-var audit-counter uint u0)

;; Data Maps
(define-map health-records
  { record-id: uint }
  {
    patient: principal,
    record-hash: (string-ascii 64),
    record-type: (string-ascii 50),
    timestamp: uint,
    encrypted: bool,
    verified: bool,
    metadata: (string-utf8 256)
  }
)

(define-map patient-records
  { patient: principal }
  { record-ids: (list 100 uint), total-records: uint }
)

(define-map access-permissions
  { patient: principal, provider: principal }
  { 
    granted: bool,
    expiry: uint,
    permission-level: (string-ascii 20),
    granted-at: uint
  }
)

(define-map access-requests
  { request-id: uint }
  {
    provider: principal,
    patient: principal,
    reason: (string-utf8 256),
    status: (string-ascii 20),
    requested-at: uint,
    responded-at: (optional uint)
  }
)

(define-map healthcare-providers
  { provider: principal }
  { 
    verified: bool,
    name: (string-utf8 100),
    specialization: (string-utf8 50),
    registered-at: uint
  }
)

(define-map audit-log
  { log-id: uint }
  {
    actor: principal,
    action: (string-ascii 50),
    record-id: (optional uint),
    timestamp: uint
  }
)

;; Private Functions
(define-private (log-audit (action (string-ascii 50)) (record-id (optional uint)))
  (let ((log-id (+ (var-get audit-counter) u1)))
    (map-set audit-log
      { log-id: log-id }
      {
        actor: tx-sender,
        action: action,
        record-id: record-id,
        timestamp: block-height
      }
    )
    (var-set audit-counter log-id)
    (ok true)
  )
)

(define-private (is-valid-principal (address principal))
  (not (is-eq address tx-sender))
)

;; Public Functions - Provider Management
(define-public (register-provider (name (string-utf8 100)) (specialization (string-utf8 50)))
  (let ((provider tx-sender))
    (asserts! (> (len name) u0) err-invalid-input)
    (asserts! (<= (len name) u100) err-invalid-input)
    (asserts! (> (len specialization) u0) err-invalid-input)
    (asserts! (<= (len specialization) u50) err-invalid-input)
    (asserts! (is-none (map-get? healthcare-providers { provider: provider })) err-already-exists)
    (map-set healthcare-providers
      { provider: provider }
      {
        verified: false,
        name: name,
        specialization: specialization,
        registered-at: block-height
      }
    )
    (log-audit "PROVIDER_REGISTERED" none)
  )
)

(define-public (verify-provider (provider principal))
  (let (
    (provider-data (unwrap! (map-get? healthcare-providers { provider: provider }) err-not-found))
    (validated-provider provider)
  )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-some (map-get? healthcare-providers { provider: validated-provider })) err-not-found)
    (map-set healthcare-providers
      { provider: validated-provider }
      (merge provider-data { verified: true })
    )
    (log-audit "PROVIDER_VERIFIED" none)
  )
)

;; Public Functions - Record Management
(define-public (create-record 
  (record-hash (string-ascii 64))
  (record-type (string-ascii 50))
  (encrypted bool)
  (metadata (string-utf8 256)))
  (let (
    (record-id (+ (var-get record-counter) u1))
    (patient tx-sender)
    (current-records (default-to 
      { record-ids: (list), total-records: u0 }
      (map-get? patient-records { patient: patient })
    ))
  )
    (asserts! (> (len record-hash) u0) err-invalid-input)
    (asserts! (is-eq (len record-hash) u64) err-invalid-input)
    (asserts! (> (len record-type) u0) err-invalid-input)
    (asserts! (<= (len record-type) u50) err-invalid-input)
    (asserts! (<= (len metadata) u256) err-invalid-input)
    
    (map-set health-records
      { record-id: record-id }
      {
        patient: patient,
        record-hash: record-hash,
        record-type: record-type,
        timestamp: block-height,
        encrypted: encrypted,
        verified: false,
        metadata: metadata
      }
    )
    
    (map-set patient-records
      { patient: patient }
      {
        record-ids: (unwrap-panic (as-max-len? 
          (append (get record-ids current-records) record-id) u100)),
        total-records: (+ (get total-records current-records) u1)
      }
    )
    
    (var-set record-counter record-id)
    (log-audit "RECORD_CREATED" (some record-id))
  )
)

(define-public (verify-record (record-id uint))
  (let ((record (unwrap! (map-get? health-records { record-id: record-id }) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> record-id u0) err-invalid-input)
    (asserts! (<= record-id (var-get record-counter)) err-invalid-input)
    (map-set health-records
      { record-id: record-id }
      (merge record { verified: true })
    )
    (log-audit "RECORD_VERIFIED" (some record-id))
  )
)

;; Public Functions - Access Control
(define-public (grant-access 
  (provider principal)
  (expiry uint)
  (permission-level (string-ascii 20)))
  (let (
    (patient tx-sender)
    (provider-data (unwrap! (map-get? healthcare-providers { provider: provider }) err-not-found))
  )
    (asserts! (get verified provider-data) err-not-verified)
    (asserts! (> expiry block-height) err-invalid-input)
    (asserts! (> (len permission-level) u0) err-invalid-input)
    (asserts! (<= (len permission-level) u20) err-invalid-input)
    
    (map-set access-permissions
      { patient: patient, provider: provider }
      {
        granted: true,
        expiry: expiry,
        permission-level: permission-level,
        granted-at: block-height
      }
    )
    (log-audit "ACCESS_GRANTED" none)
  )
)

(define-public (revoke-access (provider principal))
  (let ((patient tx-sender))
    (asserts! 
      (is-some (map-get? access-permissions { patient: patient, provider: provider }))
      err-not-found
    )
    (map-delete access-permissions { patient: patient, provider: provider })
    (log-audit "ACCESS_REVOKED" none)
  )
)

(define-public (request-access (patient principal) (reason (string-utf8 256)))
  (let (
    (request-id (+ (var-get access-request-counter) u1))
    (provider tx-sender)
    (provider-data (unwrap! (map-get? healthcare-providers { provider: provider }) err-unauthorized))
  )
    (asserts! (> (len reason) u0) err-invalid-input)
    (asserts! (<= (len reason) u256) err-invalid-input)
    (asserts! (get verified provider-data) err-not-verified)
    
    (map-set access-requests
      { request-id: request-id }
      {
        provider: provider,
        patient: patient,
        reason: reason,
        status: "pending",
        requested-at: block-height,
        responded-at: none
      }
    )
    (var-set access-request-counter request-id)
    (log-audit "ACCESS_REQUESTED" none)
  )
)

(define-public (respond-to-request 
  (request-id uint)
  (approved bool)
  (expiry uint)
  (permission-level (string-ascii 20)))
  (let (
    (request (unwrap! (map-get? access-requests { request-id: request-id }) err-not-found))
    (patient tx-sender)
  )
    (asserts! (> request-id u0) err-invalid-input)
    (asserts! (<= request-id (var-get access-request-counter)) err-invalid-input)
    (asserts! (is-eq patient (get patient request)) err-unauthorized)
    (asserts! (is-eq (get status request) "pending") err-invalid-input)
    (asserts! (> expiry block-height) err-invalid-input)
    (asserts! (> (len permission-level) u0) err-invalid-input)
    (asserts! (<= (len permission-level) u20) err-invalid-input)
    
    (map-set access-requests
      { request-id: request-id }
      (merge request {
        status: (if approved "approved" "rejected"),
        responded-at: (some block-height)
      })
    )
    
    (if approved
      (map-set access-permissions
        { patient: patient, provider: (get provider request) }
        {
          granted: true,
          expiry: expiry,
          permission-level: permission-level,
          granted-at: block-height
        }
      )
      true
    )
    (log-audit "REQUEST_RESPONDED" none)
  )
)

;; Read-Only Functions
(define-read-only (get-record (record-id uint))
  (map-get? health-records { record-id: record-id })
)

(define-read-only (get-patient-records (patient principal))
  (map-get? patient-records { patient: patient })
)

(define-read-only (check-access (patient principal) (provider principal))
  (match (map-get? access-permissions { patient: patient, provider: provider })
    permission (and 
      (get granted permission)
      (> (get expiry permission) block-height)
    )
    false
  )
)

(define-read-only (get-provider-info (provider principal))
  (map-get? healthcare-providers { provider: provider })
)

(define-read-only (get-access-request (request-id uint))
  (map-get? access-requests { request-id: request-id })
)

(define-read-only (get-audit-entry (log-id uint))
  (map-get? audit-log { log-id: log-id })
)

(define-read-only (get-total-records)
  (ok (var-get record-counter))
)

(define-read-only (get-total-requests)
  (ok (var-get access-request-counter))
)

(define-read-only (get-permission-details (patient principal) (provider principal))
  (map-get? access-permissions { patient: patient, provider: provider })
)