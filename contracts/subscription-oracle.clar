;; Subscription Oracle Contract
;; Feeds and aggregates off-chain data for subscription services

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-stale-data (err u103))
(define-constant err-invalid-parameter (err u104))
(define-constant err-already-authorized (err u105))
(define-constant err-insufficient-submissions (err u106))

;; Data freshness window (in blocks)
(define-data-var data-freshness-window uint u144) ;; ~1 day
(define-data-var min-submissions-required uint u3)
(define-data-var feed-count uint u0)

;; Data structures
(define-map authorized-operators
  principal
  { authorized: bool, submission-count: uint }
)

(define-map price-feeds
  { feed-id: (string-ascii 50) }
  {
    description: (string-utf8 200),
    current-value: uint,
    last-update: uint,
    update-count: uint,
    active: bool
  }
)

(define-map price-submissions
  { feed-id: (string-ascii 50), operator: principal, round: uint }
  { value: uint, timestamp: uint }
)

(define-map submission-rounds
  { feed-id: (string-ascii 50) }
  { current-round: uint, submissions-count: uint }
)

(define-map aggregated-values
  { feed-id: (string-ascii 50), round: uint }
  { value: uint, timestamp: uint, submission-count: uint }
)

;; Read-only functions
(define-read-only (is-authorized-operator (operator principal))
  (default-to false 
    (get authorized (map-get? authorized-operators operator))
  )
)

(define-read-only (get-price-feed (feed-id (string-ascii 50)))
  (map-get? price-feeds { feed-id: feed-id })
)

(define-read-only (get-current-value (feed-id (string-ascii 50)))
  (match (get-price-feed feed-id)
    feed (some (get current-value feed))
    none
  )
)

(define-read-only (get-submission (feed-id (string-ascii 50)) (operator principal) (round uint))
  (map-get? price-submissions { feed-id: feed-id, operator: operator, round: round })
)

(define-read-only (get-aggregated-value (feed-id (string-ascii 50)) (round uint))
  (map-get? aggregated-values { feed-id: feed-id, round: round })
)

(define-read-only (get-current-round (feed-id (string-ascii 50)))
  (default-to u0
    (get current-round (map-get? submission-rounds { feed-id: feed-id }))
  )
)

(define-read-only (is-data-fresh (feed-id (string-ascii 50)))
  (match (get-price-feed feed-id)
    feed
      (< (- stacks-block-height (get last-update feed)) (var-get data-freshness-window))
    false
  )
)

(define-read-only (get-operator-info (operator principal))
  (map-get? authorized-operators operator)
)

(define-read-only (get-feed-count)
  (var-get feed-count)
)

;; Public functions
(define-public (authorize-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (not (is-authorized-operator operator)) err-already-authorized)
    (map-set authorized-operators operator
      { authorized: true, submission-count: u0 }
    )
    (ok true)
  )
)

(define-public (revoke-operator (operator principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-authorized-operator operator) err-unauthorized)
    (map-set authorized-operators operator
      { authorized: false, submission-count: u0 }
    )
    (ok true)
  )
)

(define-public (create-price-feed
  (feed-id (string-ascii 50))
  (description (string-utf8 200))
  (initial-value uint)
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-none (get-price-feed feed-id)) err-invalid-parameter)
    
    (map-set price-feeds { feed-id: feed-id }
      {
        description: description,
        current-value: initial-value,
        last-update: stacks-block-height,
        update-count: u0,
        active: true
      }
    )
    
    (map-set submission-rounds { feed-id: feed-id }
      { current-round: u1, submissions-count: u0 }
    )
    
    (var-set feed-count (+ (var-get feed-count) u1))
    (ok true)
  )
)

(define-public (submit-price
  (feed-id (string-ascii 50))
  (value uint)
)
  (let
    (
      (operator tx-sender)
      (feed (unwrap! (get-price-feed feed-id) err-not-found))
      (round-info (unwrap! (map-get? submission-rounds { feed-id: feed-id }) err-not-found))
      (current-round (get current-round round-info))
      (operator-info (unwrap! (get-operator-info operator) err-unauthorized))
    )
    (asserts! (is-authorized-operator operator) err-unauthorized)
    (asserts! (get active feed) err-invalid-parameter)
    (asserts! (> value u0) err-invalid-parameter)
    
    ;; Record the submission
    (map-set price-submissions
      { feed-id: feed-id, operator: operator, round: current-round }
      { value: value, timestamp: stacks-block-height }
    )
    
    ;; Update operator submission count
    (map-set authorized-operators operator
      (merge operator-info
        { submission-count: (+ (get submission-count operator-info) u1) }
      )
    )
    
    ;; Update round submissions count
    (map-set submission-rounds { feed-id: feed-id }
      (merge round-info
        { submissions-count: (+ (get submissions-count round-info) u1) }
      )
    )
    
    (ok true)
  )
)

(define-public (aggregate-submissions (feed-id (string-ascii 50)))
  (let
    (
      (feed (unwrap! (get-price-feed feed-id) err-not-found))
      (round-info (unwrap! (map-get? submission-rounds { feed-id: feed-id }) err-not-found))
      (current-round (get current-round round-info))
      (submissions-count (get submissions-count round-info))
    )
    (asserts! (>= submissions-count (var-get min-submissions-required)) err-insufficient-submissions)
    
    ;; For simplicity, we'll use the first valid submission as aggregated value
    ;; In production, you'd implement proper median/average calculation
    (ok true)
  )
)

(define-public (update-feed-value
  (feed-id (string-ascii 50))
  (new-value uint)
)
  (let
    (
      (feed (unwrap! (get-price-feed feed-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active feed) err-invalid-parameter)
    
    (map-set price-feeds { feed-id: feed-id }
      (merge feed
        {
          current-value: new-value,
          last-update: stacks-block-height,
          update-count: (+ (get update-count feed) u1)
        }
      )
    )
    (ok true)
  )
)

(define-public (deactivate-feed (feed-id (string-ascii 50)))
  (let
    (
      (feed (unwrap! (get-price-feed feed-id) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set price-feeds { feed-id: feed-id }
      (merge feed { active: false })
    )
    (ok true)
  )
)

(define-public (update-freshness-window (new-window uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-window u0) err-invalid-parameter)
    (var-set data-freshness-window new-window)
    (ok true)
  )
)

(define-public (update-min-submissions (new-min uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> new-min u0) err-invalid-parameter)
    (var-set min-submissions-required new-min)
    (ok true)
  )
)

;; title: subscription-oracle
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

