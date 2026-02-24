;; Meta-Productivity Procrastination Loop Contract
;; Tracks time spent optimizing workflow tools instead of actually working

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-time (err u103))
(define-constant err-session-active (err u104))
(define-constant err-no-active-session (err u105))
(define-constant err-invalid-category (err u106))
(define-constant err-threshold-exceeded (err u107))

;; Category constants
(define-constant category-workflow-automation u1)
(define-constant category-tool-research u2)
(define-constant category-task-management u3)
(define-constant category-env-config u4)
(define-constant category-plugin-setup u5)

;; Data Variables
(define-data-var total-users uint u0)
(define-data-var total-time-wasted uint u0)
(define-data-var warning-threshold uint u480) ;; 8 hours in minutes

;; Data Maps
(define-map user-sessions
  principal
  {
    active: bool,
    start-time: uint,
    category: uint,
    description: (string-ascii 100),
    session-count: uint
  }
)

(define-map user-stats
  principal
  {
    total-minutes: uint,
    total-sessions: uint,
    longest-session: uint,
    tool-switches: uint,
    warning-count: uint
  }
)

(define-map category-time
  { user: principal, category: uint }
  { minutes: uint, session-count: uint }
)

(define-map user-categories
  { user: principal, category-id: uint }
  { minutes: uint }
)

(define-map global-category-stats
  uint
  { total-minutes: uint, user-count: uint }
)

;; Private Functions
(define-private (is-valid-category (category uint))
  (or
    (is-eq category category-workflow-automation)
    (is-eq category category-tool-research)
    (is-eq category category-task-management)
    (is-eq category category-env-config)
    (is-eq category category-plugin-setup)
  )
)

(define-private (calculate-duration (start uint) (end uint))
  (if (> end start)
    (ok (- end start))
    err-invalid-time
  )
)

(define-private (update-global-stats (category uint) (minutes uint))
  (let
    (
      (current-stats (default-to
        { total-minutes: u0, user-count: u0 }
        (map-get? global-category-stats category)
      ))
    )
    (map-set global-category-stats category
      {
        total-minutes: (+ (get total-minutes current-stats) minutes),
        user-count: (get user-count current-stats)
      }
    )
    (ok true)
  )
)

;; Read-only Functions
(define-read-only (get-user-session (user principal))
  (map-get? user-sessions user)
)

(define-read-only (get-user-stats (user principal))
  (map-get? user-stats user)
)

(define-read-only (get-category-time (user principal) (category uint))
  (map-get? category-time { user: user, category: category })
)

(define-read-only (get-global-category-stats (category uint))
  (map-get? global-category-stats category)
)

(define-read-only (get-total-time-wasted (user principal))
  (ok (get total-minutes (default-to
    { total-minutes: u0, total-sessions: u0, longest-session: u0, tool-switches: u0, warning-count: u0 }
    (map-get? user-stats user)
  )))
)

(define-read-only (get-warning-threshold)
  (ok (var-get warning-threshold))
)

(define-read-only (is-session-active (user principal))
  (ok (get active (default-to
    { active: false, start-time: u0, category: u0, description: "", session-count: u0 }
    (map-get? user-sessions user)
  )))
)

(define-read-only (get-total-users)
  (ok (var-get total-users))
)

(define-read-only (get-total-global-time-wasted)
  (ok (var-get total-time-wasted))
)

(define-read-only (get-user-category-minutes (user principal) (category-id uint))
  (ok (get minutes (default-to
    { minutes: u0 }
    (map-get? user-categories { user: user, category-id: category-id })
  )))
)

;; Public Functions
(define-public (start-session (category uint) (description (string-ascii 100)))
  (let
    (
      (user tx-sender)
      (current-session (map-get? user-sessions user))
      (current-time stacks-block-height)
    )
    (asserts! (is-valid-category category) err-invalid-category)
    (asserts! (not (get active (default-to
      { active: false, start-time: u0, category: u0, description: "", session-count: u0 }
      current-session
    ))) err-session-active)
    
    (if (is-none current-session)
      (var-set total-users (+ (var-get total-users) u1))
      true
    )
    
    (map-set user-sessions user
      {
        active: true,
        start-time: current-time,
        category: category,
        description: description,
        session-count: (+ (get session-count (default-to
          { active: false, start-time: u0, category: u0, description: "", session-count: u0 }
          current-session
        )) u1)
      }
    )
    (ok true)
  )
)

(define-public (end-session)
  (let
    (
      (user tx-sender)
      (session (unwrap! (map-get? user-sessions user) err-not-found))
      (current-time stacks-block-height)
      (duration (unwrap! (calculate-duration (get start-time session) current-time) err-invalid-time))
      (category (get category session))
      (current-stats (default-to
        { total-minutes: u0, total-sessions: u0, longest-session: u0, tool-switches: u0, warning-count: u0 }
        (map-get? user-stats user)
      ))
      (category-stats (default-to
        { minutes: u0, session-count: u0 }
        (map-get? category-time { user: user, category: category })
      ))
    )
    (asserts! (get active session) err-no-active-session)
    
    ;; Update user stats
    (map-set user-stats user
      {
        total-minutes: (+ (get total-minutes current-stats) duration),
        total-sessions: (+ (get total-sessions current-stats) u1),
        longest-session: (if (> duration (get longest-session current-stats))
          duration
          (get longest-session current-stats)
        ),
        tool-switches: (get tool-switches current-stats),
        warning-count: (if (>= duration (var-get warning-threshold))
          (+ (get warning-count current-stats) u1)
          (get warning-count current-stats)
        )
      }
    )
    
    ;; Update category time
    (map-set category-time { user: user, category: category }
      {
        minutes: (+ (get minutes category-stats) duration),
        session-count: (+ (get session-count category-stats) u1)
      }
    )
    
    ;; Update user category minutes
    (map-set user-categories { user: user, category-id: category }
      { minutes: (+ (get minutes category-stats) duration) }
    )
    
    ;; Update global stats
    (var-set total-time-wasted (+ (var-get total-time-wasted) duration))
    (unwrap! (update-global-stats category duration) err-not-found)
    
    ;; Deactivate session
    (map-set user-sessions user
      (merge session { active: false })
    )
    
    (if (>= duration (var-get warning-threshold))
      err-threshold-exceeded
      (ok duration)
    )
  )
)

(define-public (increment-tool-switches)
  (let
    (
      (user tx-sender)
      (current-stats (default-to
        { total-minutes: u0, total-sessions: u0, longest-session: u0, tool-switches: u0, warning-count: u0 }
        (map-get? user-stats user)
      ))
    )
    (map-set user-stats user
      (merge current-stats { tool-switches: (+ (get tool-switches current-stats) u1) })
    )
    (ok (+ (get tool-switches current-stats) u1))
  )
)

(define-public (set-warning-threshold (new-threshold uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set warning-threshold new-threshold)
    (ok new-threshold)
  )
)

;; title: meta-productivity-procrastination-loop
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

