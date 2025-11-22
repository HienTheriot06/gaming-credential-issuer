;; title: credential-issuer-registry
;; version: 1.0.0
;; summary: On-chain registry maintaining records for credential-issuers and proofs
;; description: This contract provides a comprehensive registry system for managing credential
;;              issuers and maintaining permanent on-chain records of issued credentials with
;;              cryptographic proofs for the gaming ecosystem.

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-issuer-not-found (err u102))
(define-constant err-issuer-exists (err u103))
(define-constant err-credential-not-found (err u104))
(define-constant err-credential-exists (err u105))
(define-constant err-already-revoked (err u106))
(define-constant err-invalid-proof (err u107))
(define-constant err-issuer-inactive (err u108))
(define-constant err-invalid-data (err u109))

;; Data Variables
(define-data-var credential-id-nonce uint u0)
(define-data-var issuer-count uint u0)
(define-data-var registry-paused bool false)

;; Data Maps

;; Registered credential issuers
(define-map credential-issuers
  principal
  {
    name: (string-ascii 64),
    description: (string-utf8 256),
    registered-at: uint,
    active: bool,
    credentials-issued: uint,
    metadata-uri: (string-ascii 256)
  }
)

;; Credential records with proofs
(define-map credentials
  uint
  {
    issuer: principal,
    recipient: principal,
    credential-type: (string-ascii 32),
    proof-hash: (buff 32),
    issued-at: uint,
    expires-at: (optional uint),
    revoked: bool,
    revoked-at: (optional uint),
    revoked-by: (optional principal),
    metadata-uri: (string-ascii 256)
  }
)

;; Track credentials by recipient and type
(define-map recipient-credentials
  { recipient: principal, credential-type: (string-ascii 32) }
  (list 100 uint)
)

;; Track credentials by issuer
(define-map issuer-credentials
  principal
  (list 500 uint)
)

;; Administrator access control
(define-map administrators
  principal
  bool
)

;; Proof verification tracking
(define-map proof-registry
  (buff 32)
  { credential-id: uint, verified: bool }
)

;; Oracle addresses for off-chain verification
(define-map oracle-registry
  principal
  { active: bool, registered-at: uint }
)

;; Private Functions

(define-private (is-contract-owner (caller principal))
  (is-eq caller contract-owner)
)

(define-private (is-administrator (caller principal))
  (default-to false (map-get? administrators caller))
)

(define-private (is-registered-issuer (issuer principal))
  (is-some (map-get? credential-issuers issuer))
)

(define-private (is-active-issuer (issuer principal))
  (match (map-get? credential-issuers issuer)
    issuer-data (get active issuer-data)
    false
  )
)

(define-private (increment-credential-id)
  (let ((current-id (var-get credential-id-nonce)))
    (var-set credential-id-nonce (+ current-id u1))
    current-id
  )
)

(define-private (increment-issuer-credentials (issuer principal))
  (match (map-get? credential-issuers issuer)
    issuer-data 
      (begin
        (map-set credential-issuers issuer 
          (merge issuer-data { credentials-issued: (+ (get credentials-issued issuer-data) u1) })
        )
        true
      )
    false
  )
)

;; Public Functions

;; Initialize contract owner as administrator
(map-set administrators contract-owner true)

;; Add or remove administrators
(define-public (set-administrator (admin principal) (status bool))
  (begin
    (asserts! (is-contract-owner tx-sender) err-owner-only)
    (ok (map-set administrators admin status))
  )
)

;; Pause or unpause the registry
(define-public (set-registry-status (paused bool))
  (begin
    (asserts! (or (is-contract-owner tx-sender) (is-administrator tx-sender)) err-not-authorized)
    (ok (var-set registry-paused paused))
  )
)

;; Register a new credential issuer
(define-public (register-issuer
    (issuer principal)
    (name (string-ascii 64))
    (description (string-utf8 256))
    (metadata-uri (string-ascii 256))
  )
  (begin
    (asserts! (not (var-get registry-paused)) err-not-authorized)
    (asserts! (or (is-contract-owner tx-sender) (is-administrator tx-sender)) err-not-authorized)
    (asserts! (not (is-registered-issuer issuer)) err-issuer-exists)
    (asserts! (> (len name) u0) err-invalid-data)
    (var-set issuer-count (+ (var-get issuer-count) u1))
    (ok (map-set credential-issuers issuer
      {
        name: name,
        description: description,
        registered-at: stacks-block-height,
        active: true,
        credentials-issued: u0,
        metadata-uri: metadata-uri
      }
    ))
  )
)

;; Update issuer status
(define-public (set-issuer-status (issuer principal) (active bool))
  (let
    (
      (issuer-data (unwrap! (map-get? credential-issuers issuer) err-issuer-not-found))
    )
    (asserts! (or (is-contract-owner tx-sender) (is-administrator tx-sender)) err-not-authorized)
    (ok (map-set credential-issuers issuer (merge issuer-data { active: active })))
  )
)

;; Register oracle for off-chain verification
(define-public (register-oracle (oracle principal))
  (begin
    (asserts! (or (is-contract-owner tx-sender) (is-administrator tx-sender)) err-not-authorized)
    (ok (map-set oracle-registry oracle { active: true, registered-at: stacks-block-height }))
  )
)

;; Deactivate oracle
(define-public (deactivate-oracle (oracle principal))
  (begin
    (asserts! (or (is-contract-owner tx-sender) (is-administrator tx-sender)) err-not-authorized)
    (match (map-get? oracle-registry oracle)
      oracle-data (ok (map-set oracle-registry oracle (merge oracle-data { active: false })))
      err-not-authorized
    )
  )
)

;; Issue a credential
(define-public (issue-credential
    (recipient principal)
    (credential-type (string-ascii 32))
    (proof-hash (buff 32))
    (metadata-uri (string-ascii 256))
    (expires-at (optional uint))
  )
  (let
    (
      (credential-id (increment-credential-id))
      (recipient-key { recipient: recipient, credential-type: credential-type })
      (existing-creds (default-to (list) (map-get? recipient-credentials recipient-key)))
      (issuer-creds (default-to (list) (map-get? issuer-credentials tx-sender)))
    )
    (asserts! (not (var-get registry-paused)) err-not-authorized)
    (asserts! (is-active-issuer tx-sender) err-issuer-inactive)
    (asserts! (> (len credential-type) u0) err-invalid-data)
    (asserts! (is-none (map-get? proof-registry proof-hash)) err-credential-exists)
    
    (map-set credentials credential-id
      {
        issuer: tx-sender,
        recipient: recipient,
        credential-type: credential-type,
        proof-hash: proof-hash,
        issued-at: stacks-block-height,
        expires-at: expires-at,
        revoked: false,
        revoked-at: none,
        revoked-by: none,
        metadata-uri: metadata-uri
      }
    )
    
    (map-set proof-registry proof-hash { credential-id: credential-id, verified: true })
    (map-set recipient-credentials recipient-key (unwrap-panic (as-max-len? (append existing-creds credential-id) u100)))
    (map-set issuer-credentials tx-sender (unwrap-panic (as-max-len? (append issuer-creds credential-id) u500)))
    (increment-issuer-credentials tx-sender)
    (ok credential-id)
  )
)

;; Revoke a credential
(define-public (revoke-credential (credential-id uint) (reason (string-utf8 256)))
  (let
    (
      (credential (unwrap! (map-get? credentials credential-id) err-credential-not-found))
    )
    (asserts! (not (get revoked credential)) err-already-revoked)
    (asserts! (or
      (is-contract-owner tx-sender)
      (is-administrator tx-sender)
      (is-eq tx-sender (get issuer credential))
    ) err-not-authorized)
    
    (ok (map-set credentials credential-id (merge credential
      {
        revoked: true,
        revoked-at: (some stacks-block-height),
        revoked-by: (some tx-sender)
      }
    )))
  )
)

;; Verify credential proof
(define-public (verify-credential-proof (proof-hash (buff 32)))
  (match (map-get? proof-registry proof-hash)
    proof-data (ok (get verified proof-data))
    err-invalid-proof
  )
)

;; Read-only Functions

;; Get issuer information
(define-read-only (get-issuer-info (issuer principal))
  (map-get? credential-issuers issuer)
)

;; Get credential information
(define-read-only (get-credential (credential-id uint))
  (map-get? credentials credential-id)
)

;; Get credentials for recipient by type
(define-read-only (get-recipient-credentials (recipient principal) (credential-type (string-ascii 32)))
  (map-get? recipient-credentials { recipient: recipient, credential-type: credential-type })
)

;; Get all credentials issued by an issuer
(define-read-only (get-issuer-credential-list (issuer principal))
  (map-get? issuer-credentials issuer)
)

;; Verify if credential is valid (exists, not revoked, not expired)
(define-read-only (is-credential-valid (credential-id uint))
  (match (map-get? credentials credential-id)
    credential
      (let
        (
          (not-revoked (not (get revoked credential)))
          (not-expired 
            (match (get expires-at credential)
              expiry (< stacks-block-height expiry)
              true
            )
          )
        )
        (ok (and not-revoked not-expired))
      )
    err-credential-not-found
  )
)

;; Check if principal is an administrator
(define-read-only (is-admin (address principal))
  (default-to false (map-get? administrators address))
)

;; Check if issuer is registered and active
(define-read-only (check-issuer-status (issuer principal))
  (ok { 
    registered: (is-registered-issuer issuer),
    active: (is-active-issuer issuer)
  })
)

;; Get oracle status
(define-read-only (get-oracle-info (oracle principal))
  (map-get? oracle-registry oracle)
)

;; Check if proof exists in registry
(define-read-only (proof-exists (proof-hash (buff 32)))
  (is-some (map-get? proof-registry proof-hash))
)

;; Get total issuer count
(define-read-only (get-issuer-count)
  (var-get issuer-count)
)

;; Get next credential ID
(define-read-only (get-next-credential-id)
  (var-get credential-id-nonce)
)

;; Check if registry is paused
(define-read-only (is-registry-paused)
  (var-get registry-paused)
)

;; Get contract owner
(define-read-only (get-contract-owner)
  contract-owner
)

