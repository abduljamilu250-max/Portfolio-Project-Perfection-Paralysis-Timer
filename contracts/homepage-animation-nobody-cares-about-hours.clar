;; Homepage Animation Nobody Cares About Hours Contract
;; Tracks time wasted on elaborate portfolio features that recruiters skip

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-already-exists (err u202))
(define-constant err-invalid-hours (err u203))
(define-constant err-invalid-rating (err u204))
(define-constant err-feature-limit (err u205))
(define-constant err-unauthorized (err u206))

;; Feature type constants
(define-constant type-parallax u1)
(define-constant type-custom-cursor u2)
(define-constant type-loading-animation u3)
(define-constant type-hover-effect u4)
(define-constant type-scroll-animation u5)
(define-constant type-hero-section u6)

;; Data Variables
(define-data-var total-hours-wasted uint u0)
(define-data-var total-features uint u0)
(define-data-var average-roi uint u0)
(define-data-var total-deployments uint u0)
(define-data-var max-features-per-user uint u50)

;; Data Maps
(define-map animation-features
  { user: principal, feature-id: uint }
  {
    feature-name: (string-ascii 100),
    feature-type: uint,
    hours-spent: uint,
    recruiter-engagement: uint,
    deployment-count: uint,
    created-at: uint,
    last-updated: uint,
    active: bool
  }
)

(define-map user-feature-count
  principal
  { count: uint, total-hours: uint }
)

(define-map user-perfectionism-index
  principal
  {
    total-hours: uint,
    total-features: uint,
    total-tweaks: uint,
    avg-hours-per-feature: uint,
    roi-score: uint
  }
)

(define-map feature-impact
  { user: principal, feature-id: uint }
  {
    views: uint,
    interactions: uint,
    time-on-page: uint,
    bounce-rate: uint
  }
)

(define-map global-feature-stats
  uint
  {
    total-hours: uint,
    feature-count: uint,
    avg-engagement: uint
  }
)

(define-map deployment-history
  { user: principal, deployment-id: uint }
  {
    feature-id: uint,
    timestamp: uint,
    reason: (string-ascii 100),
    was-minor-tweak: bool
  }
)

;; Private Functions
(define-private (is-valid-feature-type (feature-type uint))
  (or
    (is-eq feature-type type-parallax)
    (is-eq feature-type type-custom-cursor)
    (is-eq feature-type type-loading-animation)
    (is-eq feature-type type-hover-effect)
    (is-eq feature-type type-scroll-animation)
    (is-eq feature-type type-hero-section)
  )
)

(define-private (calculate-roi (hours uint) (engagement uint))
  (if (is-eq hours u0)
    u0
    (/ (* engagement u100) hours)
  )
)

(define-private (update-perfectionism-index (user principal) (hours uint))
  (let
    (
      (current-index (default-to
        { total-hours: u0, total-features: u0, total-tweaks: u0, avg-hours-per-feature: u0, roi-score: u0 }
        (map-get? user-perfectionism-index user)
      ))
      (new-total-hours (+ (get total-hours current-index) hours))
      (new-total-features (+ (get total-features current-index) u1))
    )
    (map-set user-perfectionism-index user
      {
        total-hours: new-total-hours,
        total-features: new-total-features,
        total-tweaks: (get total-tweaks current-index),
        avg-hours-per-feature: (/ new-total-hours new-total-features),
        roi-score: (get roi-score current-index)
      }
    )
    (ok true)
  )
)

(define-private (increment-global-stats (feature-type uint) (hours uint))
  (let
    (
      (current-stats (default-to
        { total-hours: u0, feature-count: u0, avg-engagement: u0 }
        (map-get? global-feature-stats feature-type)
      ))
    )
    (map-set global-feature-stats feature-type
      {
        total-hours: (+ (get total-hours current-stats) hours),
        feature-count: (+ (get feature-count current-stats) u1),
        avg-engagement: (get avg-engagement current-stats)
      }
    )
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-feature (user principal) (feature-id uint))
  (map-get? animation-features { user: user, feature-id: feature-id })
)

(define-read-only (get-user-feature-count (user principal))
  (map-get? user-feature-count user)
)

(define-read-only (get-user-perfectionism-index (user principal))
  (map-get? user-perfectionism-index user)
)

(define-read-only (get-feature-impact (user principal) (feature-id uint))
  (map-get? feature-impact { user: user, feature-id: feature-id })
)

(define-read-only (get-global-feature-stats (feature-type uint))
  (map-get? global-feature-stats feature-type)
)

(define-read-only (get-total-hours-wasted)
  (ok (var-get total-hours-wasted))
)

(define-read-only (get-total-features)
  (ok (var-get total-features))
)

(define-read-only (get-average-roi)
  (ok (var-get average-roi))
)

(define-read-only (get-deployment-history (user principal) (deployment-id uint))
  (map-get? deployment-history { user: user, deployment-id: deployment-id })
)

(define-read-only (calculate-user-roi (user principal))
  (let
    (
      (index (default-to
        { total-hours: u0, total-features: u0, total-tweaks: u0, avg-hours-per-feature: u0, roi-score: u0 }
        (map-get? user-perfectionism-index user)
      ))
    )
    (ok (get roi-score index))
  )
)

;; Public Functions
(define-public (log-animation-work (feature-name (string-ascii 100)) (feature-type uint) (hours uint))
  (let
    (
      (user tx-sender)
      (user-count (default-to { count: u0, total-hours: u0 } (map-get? user-feature-count user)))
      (feature-id (+ (get count user-count) u1))
    )
    (asserts! (is-valid-feature-type feature-type) err-invalid-hours)
    (asserts! (> hours u0) err-invalid-hours)
    (asserts! (< (get count user-count) (var-get max-features-per-user)) err-feature-limit)
    
    ;; Create feature record
    (map-set animation-features { user: user, feature-id: feature-id }
      {
        feature-name: feature-name,
        feature-type: feature-type,
        hours-spent: hours,
        recruiter-engagement: u0,
        deployment-count: u1,
        created-at: stacks-block-height,
        last-updated: stacks-block-height,
        active: true
      }
    )
    
    ;; Update user feature count
    (map-set user-feature-count user
      {
        count: feature-id,
        total-hours: (+ (get total-hours user-count) hours)
      }
    )
    
    ;; Update global stats
    (var-set total-hours-wasted (+ (var-get total-hours-wasted) hours))
    (var-set total-features (+ (var-get total-features) u1))
    (unwrap! (increment-global-stats feature-type hours) err-not-found)
    (unwrap! (update-perfectionism-index user hours) err-not-found)
    
    (ok feature-id)
  )
)

(define-public (update-feature-hours (feature-id uint) (additional-hours uint))
  (let
    (
      (user tx-sender)
      (feature (unwrap! (map-get? animation-features { user: user, feature-id: feature-id }) err-not-found))
      (new-hours (+ (get hours-spent feature) additional-hours))
    )
    (asserts! (> additional-hours u0) err-invalid-hours)
    (asserts! (get active feature) err-not-found)
    
    (map-set animation-features { user: user, feature-id: feature-id }
      (merge feature
        {
          hours-spent: new-hours,
          deployment-count: (+ (get deployment-count feature) u1),
          last-updated: stacks-block-height
        }
      )
    )
    
    ;; Update user totals
    (let
      (
        (user-count (unwrap! (map-get? user-feature-count user) err-not-found))
      )
      (map-set user-feature-count user
        (merge user-count { total-hours: (+ (get total-hours user-count) additional-hours) })
      )
    )
    
    ;; Update global hours
    (var-set total-hours-wasted (+ (var-get total-hours-wasted) additional-hours))
    (var-set total-deployments (+ (var-get total-deployments) u1))
    
    (ok new-hours)
  )
)

(define-public (record-engagement (feature-id uint) (engagement-score uint))
  (let
    (
      (user tx-sender)
      (feature (unwrap! (map-get? animation-features { user: user, feature-id: feature-id }) err-not-found))
    )
    (asserts! (<= engagement-score u100) err-invalid-rating)
    
    (map-set animation-features { user: user, feature-id: feature-id }
      (merge feature { recruiter-engagement: engagement-score })
    )
    
    ;; Update user ROI score
    (let
      (
        (roi (calculate-roi (get hours-spent feature) engagement-score))
        (current-index (default-to
          { total-hours: u0, total-features: u0, total-tweaks: u0, avg-hours-per-feature: u0, roi-score: u0 }
          (map-get? user-perfectionism-index user)
        ))
      )
      (map-set user-perfectionism-index user
        (merge current-index { roi-score: roi })
      )
    )
    
    (ok true)
  )
)

(define-public (log-deployment (feature-id uint) (reason (string-ascii 100)) (is-minor-tweak bool))
  (let
    (
      (user tx-sender)
      (deployment-id (+ (var-get total-deployments) u1))
    )
    (map-set deployment-history { user: user, deployment-id: deployment-id }
      {
        feature-id: feature-id,
        timestamp: stacks-block-height,
        reason: reason,
        was-minor-tweak: is-minor-tweak
      }
    )
    
    (if is-minor-tweak
      (let
        (
          (current-index (default-to
            { total-hours: u0, total-features: u0, total-tweaks: u0, avg-hours-per-feature: u0, roi-score: u0 }
            (map-get? user-perfectionism-index user)
          ))
        )
        (map-set user-perfectionism-index user
          (merge current-index { total-tweaks: (+ (get total-tweaks current-index) u1) })
        )
        (ok true)
      )
      (ok true)
    )
  )
)

(define-public (deactivate-feature (feature-id uint))
  (let
    (
      (user tx-sender)
      (feature (unwrap! (map-get? animation-features { user: user, feature-id: feature-id }) err-not-found))
    )
    (asserts! (get active feature) err-not-found)
    
    (map-set animation-features { user: user, feature-id: feature-id }
      (merge feature { active: false })
    )
    (ok true)
  )
)

(define-public (set-max-features (new-max uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set max-features-per-user new-max)
    (ok new-max)
  )
)

;; title: homepage-animation-nobody-cares-about-hours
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

