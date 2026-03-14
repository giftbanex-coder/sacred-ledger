;; Sacred Ledger - On-Chain Religious & Community Donations System
;; A transparent platform for tracking tithes, zakat, and community contributions

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-invalid-amount (err u102))
(define-constant err-campaign-not-found (err u103))
(define-constant err-campaign-expired (err u104))
(define-constant err-campaign-not-expired (err u105))
(define-constant err-unauthorized (err u106))
(define-constant err-already-withdrawn (err u107))
(define-constant err-goal-not-met (err u108))
(define-constant err-invalid-donation-type (err u109))
(define-constant err-contract-paused (err u110))
(define-constant err-invalid-deadline (err u111))
(define-constant err-campaign-active (err u112))

;; Donation types as constants
(define-constant donation-type-tithe u1)
(define-constant donation-type-zakat u2)
(define-constant donation-type-sadaqah u3)
(define-constant donation-type-general u4)

;; Data Variables
(define-data-var donation-counter uint u0)
(define-data-var campaign-counter uint u0)
(define-data-var contract-paused bool false)
(define-data-var total-donations-all-time uint u0)
(define-data-var total-donors-count uint u0)

;; Data Maps

;; Store individual donation records
(define-map donations
  uint
  {
    donor: principal,
    amount: uint,
    donation-type: uint,
    campaign-id: (optional uint),
    timestamp: uint,
    block-height: uint,
    is-anonymous: bool,
    note: (string-utf8 256)
  }
)

;; Store campaign information
(define-map campaigns
  uint
  {
    creator: principal,
    title: (string-utf8 128),
    description: (string-utf8 512),
    beneficiary: principal,
    goal-amount: uint,
    raised-amount: uint,
    deadline: uint,
    created-at: uint,
    is-active: bool,
    withdrawn: bool,
    donor-count: uint
  }
)

;; Track donor statistics
(define-map donor-stats
  principal
  {
    total-donated: uint,
    donation-count: uint,
    campaigns-supported: uint,
    first-donation-block: uint,
    last-donation-block: uint
  }
)

;; Track donations per campaign per donor
(define-map campaign-donor-contributions
  { campaign-id: uint, donor: principal }
  {
    total-amount: uint,
    donation-count: uint
  }
)

;; Track donor's donation IDs for history lookup
(define-map donor-donation-ids
  { donor: principal, index: uint }
  uint
)

;; Track campaign donation IDs
(define-map campaign-donation-ids
  { campaign-id: uint, index: uint }
  uint
)

;; Track donations by type
(define-map donation-type-totals
  uint
  uint
)

;; Read-only functions

;; Get donation details by ID
(define-read-only (get-donation (donation-id uint))
  (map-get? donations donation-id)
)

;; Get campaign details by ID
(define-read-only (get-campaign (campaign-id uint))
  (map-get? campaigns campaign-id)
)

;; Get donor statistics
(define-read-only (get-donor-stats (donor principal))
  (map-get? donor-stats donor)
)

;; Get total donations count
(define-read-only (get-total-donations-count)
  (var-get donation-counter)
)

;; Get total campaigns count
(define-read-only (get-total-campaigns-count)
  (var-get campaign-counter)
)

;; Get contract pause status
(define-read-only (is-paused)
  (var-get contract-paused)
)

;; Get campaign progress percentage (scaled by 100)
(define-read-only (get-campaign-progress (campaign-id uint))
  (match (map-get? campaigns campaign-id)
    campaign
    (if (> (get goal-amount campaign) u0)
      (ok (/ (* (get raised-amount campaign) u10000) (get goal-amount campaign)))
      (ok u0)
    )
    err-campaign-not-found
  )
)

;; Check if campaign has reached its goal
(define-read-only (has-campaign-met-goal (campaign-id uint))
  (match (map-get? campaigns campaign-id)
    campaign
    (ok (>= (get raised-amount campaign) (get goal-amount campaign)))
    err-campaign-not-found
  )
)

;; Check if campaign has expired
(define-read-only (is-campaign-expired (campaign-id uint) (current-block uint))
  (match (map-get? campaigns campaign-id)
    campaign
    (ok (>= current-block (get deadline campaign)))
    err-campaign-not-found
  )
)

;; Get donor's contribution to specific campaign
(define-read-only (get-campaign-donor-contribution (campaign-id uint) (donor principal))
  (map-get? campaign-donor-contributions { campaign-id: campaign-id, donor: donor })
)

;; Get total donations by type
(define-read-only (get-donation-type-total (donation-type uint))
  (default-to u0 (map-get? donation-type-totals donation-type))
)

;; Get all-time total donations
(define-read-only (get-total-donations-all-time)
  (var-get total-donations-all-time)
)

;; Get donor's donation ID at specific index
(define-read-only (get-donor-donation-id (donor principal) (index uint))
  (map-get? donor-donation-ids { donor: donor, index: index })
)

;; Get campaign's donation ID at specific index
(define-read-only (get-campaign-donation-id (campaign-id uint) (index uint))
  (map-get? campaign-donation-ids { campaign-id: campaign-id, index: index })
)

;; Public functions

;; Record a new donation
(define-public (record-donation (amount uint) (donation-type uint) (campaign-id (optional uint)) (is-anonymous bool) (note (string-utf8 256)))
  (let
    (
      (donation-id (+ (var-get donation-counter) u1))
      (donor tx-sender)
      (current-stats (default-to 
        { total-donated: u0, donation-count: u0, campaigns-supported: u0, first-donation-block: stacks-block-height, last-donation-block: stacks-block-height }
        (map-get? donor-stats donor)
      ))
    )
    ;; Validations
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (or (is-eq donation-type donation-type-tithe)
                  (is-eq donation-type donation-type-zakat)
                  (is-eq donation-type donation-type-sadaqah)
                  (is-eq donation-type donation-type-general))
              err-invalid-donation-type)
    
    ;; If campaign specified, validate and update campaign
    (match campaign-id
      cid
      (begin
        (match (map-get? campaigns cid)
          campaign
          (begin
            (asserts! (get is-active campaign) err-campaign-not-found)
            (asserts! (< stacks-block-height (get deadline campaign)) err-campaign-expired)
            
            ;; Update campaign
            (map-set campaigns cid
              (merge campaign {
                raised-amount: (+ (get raised-amount campaign) amount),
                donor-count: (+ (get donor-count campaign) u1)
              })
            )
            
            ;; Update campaign-donor contribution
            (let
              (
                (current-contribution (default-to
                  { total-amount: u0, donation-count: u0 }
                  (map-get? campaign-donor-contributions { campaign-id: cid, donor: donor })
                ))
              )
              (map-set campaign-donor-contributions
                { campaign-id: cid, donor: donor }
                {
                  total-amount: (+ (get total-amount current-contribution) amount),
                  donation-count: (+ (get donation-count current-contribution) u1)
                }
              )
            )
            
            ;; Store campaign donation ID
            (map-set campaign-donation-ids
              { campaign-id: cid, index: (get donor-count campaign) }
              donation-id
            )
            
            true
          )
          (asserts! false err-campaign-not-found)
        )
      )
      true
    )
    
    ;; Store donation record
    (map-set donations donation-id
      {
        donor: donor,
        amount: amount,
        donation-type: donation-type,
        campaign-id: campaign-id,
        timestamp: burn-block-height,
        block-height: stacks-block-height,
        is-anonymous: is-anonymous,
        note: note
      }
    )
    
    ;; Update donor stats
    (map-set donor-stats donor
      {
        total-donated: (+ (get total-donated current-stats) amount),
        donation-count: (+ (get donation-count current-stats) u1),
        campaigns-supported: (if (is-some campaign-id)
                               (+ (get campaigns-supported current-stats) u1)
                               (get campaigns-supported current-stats)),
        first-donation-block: (get first-donation-block current-stats),
        last-donation-block: stacks-block-height
      }
    )
    
    ;; Store donor donation ID
    (map-set donor-donation-ids
      { donor: donor, index: (get donation-count current-stats) }
      donation-id
    )
    
    ;; Update donation type totals
    (let
      (
        (current-type-total (default-to u0 (map-get? donation-type-totals donation-type)))
      )
      (map-set donation-type-totals donation-type (+ current-type-total amount))
    )
    
    ;; Update global counters
    (var-set donation-counter donation-id)
    (var-set total-donations-all-time (+ (var-get total-donations-all-time) amount))
    
    (ok donation-id)
  )
)

;; Create a new fundraising campaign
(define-public (create-campaign (title (string-utf8 128)) (description (string-utf8 512)) (beneficiary principal) (goal-amount uint) (duration-blocks uint))
  (let
    (
      (campaign-id (+ (var-get campaign-counter) u1))
      (deadline (+ stacks-block-height duration-blocks))
    )
    ;; Validations
    (asserts! (not (var-get contract-paused)) err-contract-paused)
    (asserts! (> goal-amount u0) err-invalid-amount)
    (asserts! (> duration-blocks u0) err-invalid-deadline)
    
    ;; Create campaign
    (map-set campaigns campaign-id
      {
        creator: tx-sender,
        title: title,
        description: description,
        beneficiary: beneficiary,
        goal-amount: goal-amount,
        raised-amount: u0,
        deadline: deadline,
        created-at: stacks-block-height,
        is-active: true,
        withdrawn: false,
        donor-count: u0
      }
    )
    
    (var-set campaign-counter campaign-id)
    (ok campaign-id)
  )
)

;; Withdraw funds from completed campaign
(define-public (withdraw-campaign-funds (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-campaign-not-found))
    )
    ;; Validations
    (asserts! (is-eq tx-sender (get creator campaign)) err-unauthorized)
    (asserts! (not (get withdrawn campaign)) err-already-withdrawn)
    (asserts! (>= stacks-block-height (get deadline campaign)) err-campaign-not-expired)
    (asserts! (>= (get raised-amount campaign) (get goal-amount campaign)) err-goal-not-met)
    
    ;; Mark as withdrawn
    (map-set campaigns campaign-id
      (merge campaign { withdrawn: true, is-active: false })
    )
    
    (ok true)
  )
)

;; Close campaign (deactivate)
(define-public (close-campaign (campaign-id uint))
  (let
    (
      (campaign (unwrap! (map-get? campaigns campaign-id) err-campaign-not-found))
    )
    ;; Only creator or contract owner can close
    (asserts! (or (is-eq tx-sender (get creator campaign)) (is-eq tx-sender contract-owner)) err-unauthorized)
    (asserts! (get is-active campaign) err-campaign-not-found)
    
    ;; Deactivate campaign
    (map-set campaigns campaign-id
      (merge campaign { is-active: false })
    )
    
    (ok true)
  )
)

;; Administrative functions

;; Pause contract (emergency)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Unpause contract
(define-public (unpause-contract)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set contract-paused false)
    (ok true)
  )
)

;; Utility read-only functions for batch queries

;; Get multiple donations at once
(define-read-only (get-donations-batch (donation-ids (list 25 uint)))
  (map get-donation donation-ids)
)

;; Get multiple campaigns at once
(define-read-only (get-campaigns-batch (campaign-ids (list 25 uint)))
  (map get-campaign campaign-ids)
)

;; Calculate donor's total across all campaigns
(define-read-only (get-donor-total-donations (donor principal))
  (match (map-get? donor-stats donor)
    stats (ok (get total-donated stats))
    (ok u0)
  )
)

;; title: donation-ledger
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

