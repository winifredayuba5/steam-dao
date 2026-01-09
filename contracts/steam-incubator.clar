;; SteamDAO - Decentralized STEAM Incubator
;; A platform for funding and managing student innovation projects

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-amount (err u103))
(define-constant err-project-not-active (err u104))
(define-constant err-already-voted (err u105))
(define-constant err-voting-closed (err u106))
(define-constant err-funding-not-reached (err u107))
(define-constant err-milestone-not-completed (err u108))
(define-constant err-already-refunded (err u109))
(define-constant err-invalid-status (err u110))
(define-constant err-voting-active (err u111))
(define-constant err-invalid-milestone (err u112))

;; Project status constants
(define-constant status-pending u0)
(define-constant status-voting u1)
(define-constant status-active u2)
(define-constant status-completed u3)
(define-constant status-failed u4)

;; Voting period in blocks (approximately 7 days)
(define-constant voting-period u1000)

;; Data Variables
(define-data-var project-counter uint u0)
(define-data-var milestone-counter uint u0)

;; Data Maps

;; Project storage
(define-map projects
  { project-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    funding-goal: uint,
    funding-raised: uint,
    status: uint,
    created-at: uint,
    voting-end-block: uint,
    votes-for: uint,
    votes-against: uint,
    milestones-completed: uint,
    total-milestones: uint
  }
)

;; Milestone storage
(define-map milestones
  { project-id: uint, milestone-id: uint }
  {
    description: (string-ascii 200),
    funding-amount: uint,
    completed: bool,
    approved: bool,
    completed-at: uint
  }
)

;; Track user contributions
(define-map contributions
  { contributor: principal, project-id: uint }
  {
    amount: uint,
    refunded: bool
  }
)

;; Track voting
(define-map votes
  { voter: principal, project-id: uint }
  {
    vote: bool,
    amount: uint
  }
)

;; Project funds held in escrow
(define-map project-balances
  { project-id: uint }
  { balance: uint }
)

;; Read-only functions

(define-read-only (get-project (project-id uint))
  (map-get? projects { project-id: project-id })
)

(define-read-only (get-milestone (project-id uint) (milestone-id uint))
  (map-get? milestones { project-id: project-id, milestone-id: milestone-id })
)

(define-read-only (get-contribution (contributor principal) (project-id uint))
  (map-get? contributions { contributor: contributor, project-id: project-id })
)

(define-read-only (get-vote (voter principal) (project-id uint))
  (map-get? votes { voter: voter, project-id: project-id })
)

(define-read-only (get-project-balance (project-id uint))
  (default-to { balance: u0 } (map-get? project-balances { project-id: project-id }))
)

(define-read-only (get-project-count)
  (var-get project-counter)
)

(define-read-only (is-project-active (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project (is-eq (get status project) status-active)
    false
  )
)

(define-read-only (get-vote-count (project-id uint))
  (match (map-get? projects { project-id: project-id })
    project (ok { votes-for: (get votes-for project), votes-against: (get votes-against project) })
    err-not-found
  )
)

;; Public functions

;; Create a new project proposal
(define-public (create-project (title (string-ascii 100)) (description (string-ascii 500)) (funding-goal uint))
  (let
    (
      (project-id (+ (var-get project-counter) u1))
    )
    (asserts! (> funding-goal u0) err-invalid-amount)
    (map-set projects
      { project-id: project-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        funding-goal: funding-goal,
        funding-raised: u0,
        status: status-voting,
        created-at: stacks-block-height,
        voting-end-block: (+ stacks-block-height voting-period),
        votes-for: u0,
        votes-against: u0,
        milestones-completed: u0,
        total-milestones: u0
      }
    )
    (map-set project-balances { project-id: project-id } { balance: u0 })
    (var-set project-counter project-id)
    (ok project-id)
  )
)

;; Vote on a project proposal
(define-public (vote-on-project (project-id uint) (vote-for bool) (vote-amount uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq (get status project) status-voting) err-invalid-status)
    (asserts! (<= stacks-block-height (get voting-end-block project)) err-voting-closed)
    (asserts! (is-none (map-get? votes { voter: tx-sender, project-id: project-id })) err-already-voted)
    (asserts! (> vote-amount u0) err-invalid-amount)
    
    (map-set votes
      { voter: tx-sender, project-id: project-id }
      { vote: vote-for, amount: vote-amount }
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project {
        votes-for: (if vote-for (+ (get votes-for project) vote-amount) (get votes-for project)),
        votes-against: (if vote-for (get votes-against project) (+ (get votes-against project) vote-amount))
      })
    )
    (ok true)
  )
)

;; Finalize voting and determine project status
(define-public (finalize-voting (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq (get status project) status-voting) err-invalid-status)
    (asserts! (> stacks-block-height (get voting-end-block project)) err-voting-active)
    
    (let
      (
        (approved (> (get votes-for project) (get votes-against project)))
        (new-status (if approved status-active status-failed))
      )
      (map-set projects
        { project-id: project-id }
        (merge project { status: new-status })
      )
      (ok approved)
    )
  )
)

;; Fund a project
(define-public (fund-project (project-id uint) (amount uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (current-contribution (default-to { amount: u0, refunded: false } 
        (map-get? contributions { contributor: tx-sender, project-id: project-id })))
      (project-balance (get-project-balance project-id))
    )
    (asserts! (is-eq (get status project) status-active) err-project-not-active)
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    
    ;; Update contribution record
    (map-set contributions
      { contributor: tx-sender, project-id: project-id }
      {
        amount: (+ (get amount current-contribution) amount),
        refunded: false
      }
    )
    
    ;; Update project funding and balance
    (map-set projects
      { project-id: project-id }
      (merge project { funding-raised: (+ (get funding-raised project) amount) })
    )
    
    (map-set project-balances
      { project-id: project-id }
      { balance: (+ (get balance project-balance) amount) }
    )
    
    (ok true)
  )
)

;; Add milestone to a project
(define-public (add-milestone (project-id uint) (description (string-ascii 200)) (funding-amount uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone-id (+ (get total-milestones project) u1))
    )
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    (asserts! (is-eq (get status project) status-active) err-project-not-active)
    (asserts! (> funding-amount u0) err-invalid-amount)
    
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      {
        description: description,
        funding-amount: funding-amount,
        completed: false,
        approved: false,
        completed-at: u0
      }
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project { total-milestones: milestone-id })
    )
    
    (ok milestone-id)
  )
)

;; Complete a milestone
(define-public (complete-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get creator project)) err-unauthorized)
    (asserts! (is-eq (get status project) status-active) err-project-not-active)
    (asserts! (not (get completed milestone)) err-invalid-status)
    
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone { completed: true, completed-at: stacks-block-height })
    )
    
    (ok true)
  )
)

;; Approve milestone completion (admin only)
(define-public (approve-milestone (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get completed milestone) err-milestone-not-completed)
    (asserts! (not (get approved milestone)) err-invalid-status)
    
    (map-set milestones
      { project-id: project-id, milestone-id: milestone-id }
      (merge milestone { approved: true })
    )
    
    (map-set projects
      { project-id: project-id }
      (merge project { milestones-completed: (+ (get milestones-completed project) u1) })
    )
    
    (ok true)
  )
)

;; Release funds for approved milestone
(define-public (release-milestone-funds (project-id uint) (milestone-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (milestone (unwrap! (map-get? milestones { project-id: project-id, milestone-id: milestone-id }) err-not-found))
      (project-balance (get-project-balance project-id))
      (funding-amount (get funding-amount milestone))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get approved milestone) err-milestone-not-completed)
    (asserts! (>= (get balance project-balance) funding-amount) err-funding-not-reached)
    
    ;; Transfer funds to project creator
    (try! (as-contract (stx-transfer? funding-amount tx-sender (get creator project))))
    
    ;; Update project balance
    (map-set project-balances
      { project-id: project-id }
      { balance: (- (get balance project-balance) funding-amount) }
    )
    
    (ok true)
  )
)

;; Request refund if project fails
(define-public (request-refund (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
      (contribution (unwrap! (map-get? contributions { contributor: tx-sender, project-id: project-id }) err-not-found))
      (refund-amount (get amount contribution))
    )
    (asserts! (is-eq (get status project) status-failed) err-invalid-status)
    (asserts! (not (get refunded contribution)) err-already-refunded)
    (asserts! (> refund-amount u0) err-invalid-amount)
    
    ;; Transfer refund to contributor
    (try! (as-contract (stx-transfer? refund-amount tx-sender tx-sender)))
    
    ;; Mark as refunded
    (map-set contributions
      { contributor: tx-sender, project-id: project-id }
      (merge contribution { refunded: true })
    )
    
    (ok true)
  )
)

;; Mark project as completed
(define-public (mark-project-complete (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status project) status-active) err-invalid-status)
    (asserts! (is-eq (get milestones-completed project) (get total-milestones project)) err-milestone-not-completed)
    
    (map-set projects
      { project-id: project-id }
      (merge project { status: status-completed })
    )
    
    (ok true)
  )
)

;; Fail a project (admin only)
(define-public (fail-project (project-id uint))
  (let
    (
      (project (unwrap! (map-get? projects { project-id: project-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (is-eq (get status project) status-active) err-invalid-status)
    
    (map-set projects
      { project-id: project-id }
      (merge project { status: status-failed })
    )
    
    (ok true)
  )
)

;; title: steam-incubator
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

