;; WasteDAO - Smart Waste Proposals Contract
;; Manages cleanup proposals, funding, and rewards

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-proposal (err u103))
(define-constant err-proposal-closed (err u104))
(define-constant err-insufficient-funds (err u105))
(define-constant err-invalid-status (err u106))
(define-constant err-already-participant (err u107))
(define-constant err-not-participant (err u108))
(define-constant err-invalid-amount (err u109))
(define-constant err-reward-already-claimed (err u110))

;; Proposal statuses
(define-constant status-proposed "proposed")
(define-constant status-approved "approved")
(define-constant status-rejected "rejected")
(define-constant status-in-progress "in-progress")
(define-constant status-completed "completed")
(define-constant status-rewards-distributed "rewards-distributed")

;; Configuration constants
(define-constant min-proposal-deposit u10000) ;; 0.01 STX
(define-constant max-participants u50)
(define-constant proposal-title-max-len u100)
(define-constant proposal-desc-max-len u500)
(define-constant proposal-location-max-len u200)

;; Data Variables
(define-data-var next-proposal-id uint u1)
(define-data-var total-proposals uint u0)
(define-data-var total-funding-allocated uint u0)
(define-data-var contract-balance uint u0)

;; Data Maps
(define-map proposals
  { proposal-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    location: (string-ascii 200),
    budget-requested: uint,
    budget-allocated: uint,
    status: (string-ascii 20),
    created-at: uint,
    updated-at: uint,
    participant-count: uint,
    total-rewards-pool: uint,
    rewards-per-participant: uint,
    completion-verified: bool
  }
)

(define-map proposal-participants
  { proposal-id: uint, participant: principal }
  {
    joined-at: uint,
    contribution-score: uint,
    reward-claimed: bool
  }
)

(define-map participant-proposals
  { participant: principal }
  {
    active-proposals: (list 20 uint),
    completed-proposals: (list 50 uint),
    total-participation: uint,
    total-rewards-earned: uint
  }
)

(define-map proposal-funding
  { proposal-id: uint }
  {
    total-funded: uint,
    funding-sources: (list 10 { funder: principal, amount: uint }),
    funding-deadline: uint,
    funding-goal-met: bool
  }
)

;; Read-only functions
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals { proposal-id: proposal-id })
)

(define-read-only (get-proposal-participants (proposal-id uint))
  (let ((proposal-data (unwrap! (get-proposal proposal-id) err-not-found)))
    (ok (get participant-count proposal-data))
  )
)

(define-read-only (is-participant (proposal-id uint) (participant principal))
  (is-some (map-get? proposal-participants { proposal-id: proposal-id, participant: participant }))
)

(define-read-only (get-participant-info (proposal-id uint) (participant principal))
  (map-get? proposal-participants { proposal-id: proposal-id, participant: participant })
)

(define-read-only (get-participant-proposals (participant principal))
  (map-get? participant-proposals { participant: participant })
)

(define-read-only (get-proposal-funding (proposal-id uint))
  (map-get? proposal-funding { proposal-id: proposal-id })
)

(define-read-only (get-contract-stats)
  {
    next-proposal-id: (var-get next-proposal-id),
    total-proposals: (var-get total-proposals),
    total-funding-allocated: (var-get total-funding-allocated),
    contract-balance: (var-get contract-balance)
  }
)

(define-read-only (calculate-rewards (proposal-id uint))
  (let ((proposal-data (unwrap! (get-proposal proposal-id) err-not-found)))
    (let ((participant-count (get participant-count proposal-data))
          (total-rewards (get total-rewards-pool proposal-data)))
      (if (> participant-count u0)
        (ok (/ total-rewards participant-count))
        (ok u0)
      )
    )
  )
)

;; Private functions
(define-private (is-valid-status (status (string-ascii 20)))
  (or
    (is-eq status status-proposed)
    (or
      (is-eq status status-approved)
      (or
        (is-eq status status-rejected)
        (or
          (is-eq status status-in-progress)
          (or
            (is-eq status status-completed)
            (is-eq status status-rewards-distributed)
          )
        )
      )
    )
  )
)

(define-private (validate-proposal-input (title (string-ascii 100)) (description (string-ascii 500)) (location (string-ascii 200)) (budget uint))
  (and
    (> (len title) u0)
    (> (len description) u10)
    (> (len location) u0)
    (> budget u0)
    (<= (len title) proposal-title-max-len)
    (<= (len description) proposal-desc-max-len)
    (<= (len location) proposal-location-max-len)
  )
)

(define-private (update-participant-stats (participant principal) (proposal-id uint) (reward-amount uint))
  (let ((current-stats (default-to 
                        { active-proposals: (list), completed-proposals: (list), total-participation: u0, total-rewards-earned: u0 }
                        (get-participant-proposals participant))))
    (let ((new-completed (unwrap! (as-max-len? (append (get completed-proposals current-stats) proposal-id) u50) err-invalid-proposal)))
      (map-set participant-proposals
        { participant: participant }
        {
          active-proposals: (get active-proposals current-stats),
          completed-proposals: new-completed,
          total-participation: (+ (get total-participation current-stats) u1),
          total-rewards-earned: (+ (get total-rewards-earned current-stats) reward-amount)
        }
      )
      (ok true)
    )
  )
)

;; Public functions
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (location (string-ascii 200)) (budget-requested uint))
  (let ((proposal-id (var-get next-proposal-id))
        (creator tx-sender))
    (asserts! (validate-proposal-input title description location budget-requested) err-invalid-proposal)
    (asserts! (>= (stx-get-balance creator) min-proposal-deposit) err-insufficient-funds)
    
    ;; Transfer proposal deposit
    (try! (stx-transfer? min-proposal-deposit creator (as-contract tx-sender)))
    
    ;; Create proposal
    (map-set proposals
      { proposal-id: proposal-id }
      {
        creator: creator,
        title: title,
        description: description,
        location: location,
        budget-requested: budget-requested,
        budget-allocated: u0,
        status: status-proposed,
        created-at: stacks-block-height,
        updated-at: stacks-block-height,
        participant-count: u0,
        total-rewards-pool: u0,
        rewards-per-participant: u0,
        completion-verified: false
      }
    )
    
    ;; Initialize funding record
    (map-set proposal-funding
      { proposal-id: proposal-id }
      {
        total-funded: u0,
        funding-sources: (list),
        funding-deadline: (+ stacks-block-height u144), ;; ~24 hours in blocks
        funding-goal-met: false
      }
    )
    
    ;; Update counters
    (var-set next-proposal-id (+ proposal-id u1))
    (var-set total-proposals (+ (var-get total-proposals) u1))
    (var-set contract-balance (+ (var-get contract-balance) min-proposal-deposit))
    
    (ok proposal-id)
  )
)

(define-public (update-proposal-status (proposal-id uint) (new-status (string-ascii 20)))
  (let ((proposal-data (unwrap! (get-proposal proposal-id) err-not-found))
        (caller tx-sender))
    (asserts! (is-valid-status new-status) err-invalid-status)
    (asserts! (or (is-eq caller (get creator proposal-data)) (is-eq caller contract-owner)) err-unauthorized)
    
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal-data { status: new-status, updated-at: stacks-block-height })
    )
    
    (ok true)
  )
)

(define-public (join-proposal (proposal-id uint))
  (let ((proposal-data (unwrap! (get-proposal proposal-id) err-not-found))
        (participant tx-sender))
    (asserts! (is-eq (get status proposal-data) status-approved) err-invalid-status)
    (asserts! (not (is-participant proposal-id participant)) err-already-participant)
    (asserts! (< (get participant-count proposal-data) max-participants) err-invalid-proposal)
    
    ;; Add participant
    (map-set proposal-participants
      { proposal-id: proposal-id, participant: participant }
      {
        joined-at: stacks-block-height,
        contribution-score: u100, ;; Base contribution score
        reward-claimed: false
      }
    )
    
    ;; Update participant count
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal-data 
        { 
          participant-count: (+ (get participant-count proposal-data) u1),
          updated-at: stacks-block-height
        }
      )
    )
    
    ;; Update participant's active proposals
    (let ((current-stats (default-to 
                          { active-proposals: (list), completed-proposals: (list), total-participation: u0, total-rewards-earned: u0 }
                          (get-participant-proposals participant))))
      (let ((new-active (unwrap! (as-max-len? (append (get active-proposals current-stats) proposal-id) u20) err-invalid-proposal)))
        (map-set participant-proposals
          { participant: participant }
          (merge current-stats { active-proposals: new-active })
        )
      )
    )
    
    (ok true)
  )
)

(define-public (fund-proposal (proposal-id uint) (amount uint))
  (let ((proposal-data (unwrap! (get-proposal proposal-id) err-not-found))
        (funding-data (unwrap! (get-proposal-funding proposal-id) err-not-found))
        (funder tx-sender))
    (asserts! (> amount u0) err-invalid-amount)
    (asserts! (is-eq (get status proposal-data) status-approved) err-invalid-status)
    (asserts! (>= (stx-get-balance funder) amount) err-insufficient-funds)
    
    ;; Transfer funding
    (try! (stx-transfer? amount funder (as-contract tx-sender)))
    
    ;; Update funding record
    (let ((new-total (+ (get total-funded funding-data) amount))
          (new-source { funder: funder, amount: amount })
          (new-sources (unwrap! (as-max-len? (append (get funding-sources funding-data) new-source) u10) err-invalid-proposal)))
      (map-set proposal-funding
        { proposal-id: proposal-id }
        {
          total-funded: new-total,
          funding-sources: new-sources,
          funding-deadline: (get funding-deadline funding-data),
          funding-goal-met: (>= new-total (get budget-requested proposal-data))
        }
      )
      
      ;; Update proposal with allocated budget
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal-data 
          { 
            budget-allocated: new-total,
            total-rewards-pool: (/ (* new-total u30) u100), ;; 30% for rewards
            updated-at: stacks-block-height
          }
        )
      )
    )
    
    ;; Update contract balance
    (var-set contract-balance (+ (var-get contract-balance) amount))
    (var-set total-funding-allocated (+ (var-get total-funding-allocated) amount))
    
    (ok true)
  )
)

(define-public (mark-proposal-completed (proposal-id uint))
  (let ((proposal-data (unwrap! (get-proposal proposal-id) err-not-found))
        (caller tx-sender))
    (asserts! (or (is-eq caller (get creator proposal-data)) (is-eq caller contract-owner)) err-unauthorized)
    (asserts! (is-eq (get status proposal-data) status-in-progress) err-invalid-status)
    
    ;; Update proposal status and calculate rewards per participant
    (let ((participant-count (get participant-count proposal-data))
          (total-rewards (get total-rewards-pool proposal-data)))
      (map-set proposals
        { proposal-id: proposal-id }
        (merge proposal-data 
          {
            status: status-completed,
            completion-verified: true,
            rewards-per-participant: (if (> participant-count u0) (/ total-rewards participant-count) u0),
            updated-at: stacks-block-height
          }
        )
      )
    )
    
    (ok true)
  )
)

(define-public (claim-reward (proposal-id uint))
  (let ((proposal-data (unwrap! (get-proposal proposal-id) err-not-found))
        (participant-data (unwrap! (get-participant-info proposal-id tx-sender) err-not-participant)))
    (asserts! (is-eq (get status proposal-data) status-completed) err-invalid-status)
    (asserts! (not (get reward-claimed participant-data)) err-reward-already-claimed)
    (asserts! (get completion-verified proposal-data) err-invalid-status)
    
    (let ((reward-amount (get rewards-per-participant proposal-data)))
      (asserts! (> reward-amount u0) err-invalid-amount)
      (asserts! (>= (var-get contract-balance) reward-amount) err-insufficient-funds)
      
      ;; Transfer reward
      (try! (as-contract (stx-transfer? reward-amount tx-sender tx-sender)))
      
      ;; Mark reward as claimed
      (map-set proposal-participants
        { proposal-id: proposal-id, participant: tx-sender }
        (merge participant-data { reward-claimed: true })
      )
      
      ;; Update participant stats
      (try! (update-participant-stats tx-sender proposal-id reward-amount))
      
      ;; Update contract balance
      (var-set contract-balance (- (var-get contract-balance) reward-amount))
      
      (ok reward-amount)
    )
  )
)

(define-public (finalize-proposal (proposal-id uint))
  (let ((proposal-data (unwrap! (get-proposal proposal-id) err-not-found))
        (caller tx-sender))
    (asserts! (or (is-eq caller (get creator proposal-data)) (is-eq caller contract-owner)) err-unauthorized)
    (asserts! (is-eq (get status proposal-data) status-completed) err-invalid-status)
    
    ;; Mark as rewards distributed
    (map-set proposals
      { proposal-id: proposal-id }
      (merge proposal-data 
        {
          status: status-rewards-distributed,
          updated-at: stacks-block-height
        }
      )
    )
    
    (ok true)
  )
)

;; Owner-only functions
(define-public (emergency-withdraw (amount uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (<= amount (var-get contract-balance)) err-insufficient-funds)
    
    (try! (as-contract (stx-transfer? amount tx-sender contract-owner)))
    (var-set contract-balance (- (var-get contract-balance) amount))
    
    (ok amount)
  )
)

;; title: waste-proposals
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

