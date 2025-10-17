;; WasteDAO - Smart Waste Governance Contract
;; Manages DAO governance, voting, and member management

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u200))
(define-constant err-not-found (err u201))
(define-constant err-unauthorized (err u202))
(define-constant err-already-member (err u203))
(define-constant err-not-member (err u204))
(define-constant err-invalid-vote (err u205))
(define-constant err-voting-closed (err u206))
(define-constant err-already-voted (err u207))
(define-constant err-insufficient-balance (err u208))
(define-constant err-invalid-proposal (err u209))
(define-constant err-voting-active (err u210))
(define-constant err-insufficient-voting-power (err u211))
(define-constant err-invalid-member (err u212))

;; Governance constants
(define-constant voting-duration u1008) ;; ~7 days in blocks
(define-constant min-voting-power u1000) ;; Minimum power to vote
(define-constant member-registration-fee u5000) ;; 0.005 STX
(define-constant proposal-approval-threshold u60) ;; 60% approval needed
(define-constant quorum-requirement u10) ;; 10% of total members needed for valid vote
(define-constant max-active-proposals u100)
(define-constant initial-voting-power u1000)

;; Member types
(define-constant member-type-regular "regular")
(define-constant member-type-trusted "trusted")
(define-constant member-type-admin "admin")

;; Vote types
(define-constant vote-yes true)
(define-constant vote-no false)

;; Data Variables
(define-data-var next-member-id uint u1)
(define-data-var total-members uint u0)
(define-data-var total-voting-power uint u0)
(define-data-var active-proposals-count uint u0)
(define-data-var dao-treasury uint u0)
(define-data-var governance-token-supply uint u0)

;; Data Maps
(define-map members
  { member-id: uint }
  {
    address: principal,
    member-type: (string-ascii 20),
    voting-power: uint,
    reputation-score: uint,
    join-block: uint,
    last-activity: uint,
    proposals-voted: uint,
    proposals-created: uint,
    is-active: bool
  }
)

(define-map member-addresses
  { address: principal }
  {
    member-id: uint,
    join-date: uint
  }
)

(define-map governance-proposals
  { proposal-id: uint }
  {
    proposer: principal,
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposal-type: (string-ascii 30),
    target-contract: principal,
    function-call: (string-ascii 100),
    parameters: (string-ascii 200),
    votes-for: uint,
    votes-against: uint,
    total-votes: uint,
    voting-deadline: uint,
    status: (string-ascii 20),
    created-at: uint,
    executed: bool,
    execution-block: uint
  }
)

(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  {
    vote: bool,
    voting-power-used: uint,
    vote-block: uint
  }
)

(define-map member-voting-history
  { member-id: uint }
  {
    total-votes-cast: uint,
    recent-proposals-voted: (list 20 uint),
    voting-streak: uint,
    last-vote-block: uint,
    participation-rate: uint
  }
)

(define-map governance-tokens
  { holder: principal }
  {
    balance: uint,
    earned-tokens: uint,
    staked-tokens: uint,
    last-claim-block: uint
  }
)

;; Read-only functions
(define-read-only (get-member-by-id (member-id uint))
  (map-get? members { member-id: member-id })
)

(define-read-only (get-member-by-address (address principal))
  (let ((member-data (map-get? member-addresses { address: address })))
    (match member-data
      member-info (get-member-by-id (get member-id member-info))
      none
    )
  )
)

(define-read-only (is-member (address principal))
  (is-some (map-get? member-addresses { address: address }))
)

(define-read-only (get-governance-proposal (proposal-id uint))
  (map-get? governance-proposals { proposal-id: proposal-id })
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (has-voted (proposal-id uint) (voter principal))
  (is-some (get-vote proposal-id voter))
)

(define-read-only (get-member-voting-power (address principal))
  (match (get-member-by-address address)
    member-data (ok (get voting-power member-data))
    (err err-not-member)
  )
)

(define-read-only (calculate-voting-result (proposal-id uint))
  (match (get-governance-proposal proposal-id)
    proposal-data
      (let ((votes-for (get votes-for proposal-data))
            (votes-against (get votes-against proposal-data))
            (total-votes (get total-votes proposal-data)))
        (let ((approval-percentage (if (> total-votes u0)
                                     (/ (* votes-for u100) total-votes)
                                     u0))
              (participation-percentage (/ (* total-votes u100) (var-get total-voting-power))))
          (ok {
            approval-percentage: approval-percentage,
            participation-percentage: participation-percentage,
            votes-for: votes-for,
            votes-against: votes-against,
            total-votes: total-votes,
            meets-threshold: (>= approval-percentage proposal-approval-threshold),
            meets-quorum: (>= participation-percentage quorum-requirement)
          })
        )
      )
    (err err-not-found)
  )
)

(define-read-only (get-dao-stats)
  {
    total-members: (var-get total-members),
    total-voting-power: (var-get total-voting-power),
    active-proposals: (var-get active-proposals-count),
    dao-treasury: (var-get dao-treasury),
    governance-token-supply: (var-get governance-token-supply)
  }
)

(define-read-only (get-governance-tokens (holder principal))
  (map-get? governance-tokens { holder: holder })
)

(define-read-only (get-member-voting-history (member-id uint))
  (map-get? member-voting-history { member-id: member-id })
)

;; Private functions
(define-private (is-proposal-active (proposal-data (tuple (proposer principal) (title (string-ascii 100)) (description (string-ascii 500)) (proposal-type (string-ascii 30)) (target-contract principal) (function-call (string-ascii 100)) (parameters (string-ascii 200)) (votes-for uint) (votes-against uint) (total-votes uint) (voting-deadline uint) (status (string-ascii 20)) (created-at uint) (executed bool) (execution-block uint))))
  (and
    (< stacks-block-height (get voting-deadline proposal-data))
    (is-eq (get status proposal-data) "active")
    (not (get executed proposal-data))
  )
)

(define-private (calculate-member-reputation (member-data (tuple (address principal) (member-type (string-ascii 20)) (voting-power uint) (reputation-score uint) (join-block uint) (last-activity uint) (proposals-voted uint) (proposals-created uint) (is-active bool))))
  (let ((base-score (get reputation-score member-data))
        (voting-bonus (* (get proposals-voted member-data) u10))
        (creation-bonus (* (get proposals-created member-data) u50))
        (activity-bonus (if (< (- stacks-block-height (get last-activity member-data)) u1008) u100 u0)))
    (+ base-score voting-bonus creation-bonus activity-bonus)
  )
)

(define-private (update-member-activity (member-id uint) (activity-type (string-ascii 20)))
  (let ((member-data (unwrap! (get-member-by-id member-id) err-not-member)))
    (let ((updated-reputation (calculate-member-reputation member-data)))
      (map-set members
        { member-id: member-id }
        (merge member-data 
          {
            last-activity: stacks-block-height,
            reputation-score: updated-reputation
          }
        )
      )
      (ok true)
    )
  )
)

(define-private (distribute-voting-rewards (voter principal) (voting-power-used uint))
  (let ((current-tokens (default-to 
                        { balance: u0, earned-tokens: u0, staked-tokens: u0, last-claim-block: u0 }
                        (get-governance-tokens voter))))
    (let ((reward-amount (/ voting-power-used u10))) ;; 10% of voting power as reward
      (map-set governance-tokens
        { holder: voter }
        {
          balance: (+ (get balance current-tokens) reward-amount),
          earned-tokens: (+ (get earned-tokens current-tokens) reward-amount),
          staked-tokens: (get staked-tokens current-tokens),
          last-claim-block: stacks-block-height
        }
      )
      (var-set governance-token-supply (+ (var-get governance-token-supply) reward-amount))
      (ok reward-amount)
    )
  )
)

;; Public functions
(define-public (register-member)
  (let ((new-member-id (var-get next-member-id))
        (applicant tx-sender))
    (asserts! (not (is-member applicant)) err-already-member)
    (asserts! (>= (stx-get-balance applicant) member-registration-fee) err-insufficient-balance)
    
    ;; Transfer registration fee
    (try! (stx-transfer? member-registration-fee applicant (as-contract tx-sender)))
    
    ;; Create member record
    (map-set members
      { member-id: new-member-id }
      {
        address: applicant,
        member-type: member-type-regular,
        voting-power: initial-voting-power,
        reputation-score: u100,
        join-block: stacks-block-height,
        last-activity: stacks-block-height,
        proposals-voted: u0,
        proposals-created: u0,
        is-active: true
      }
    )
    
    ;; Create address mapping
    (map-set member-addresses
      { address: applicant }
      {
        member-id: new-member-id,
        join-date: stacks-block-height
      }
    )
    
    ;; Initialize voting history
    (map-set member-voting-history
      { member-id: new-member-id }
      {
        total-votes-cast: u0,
        recent-proposals-voted: (list),
        voting-streak: u0,
        last-vote-block: u0,
        participation-rate: u0
      }
    )
    
    ;; Initialize governance tokens
    (map-set governance-tokens
      { holder: applicant }
      {
        balance: initial-voting-power,
        earned-tokens: u0,
        staked-tokens: u0,
        last-claim-block: stacks-block-height
      }
    )
    
    ;; Update counters
    (var-set next-member-id (+ new-member-id u1))
    (var-set total-members (+ (var-get total-members) u1))
    (var-set total-voting-power (+ (var-get total-voting-power) initial-voting-power))
    (var-set dao-treasury (+ (var-get dao-treasury) member-registration-fee))
    (var-set governance-token-supply (+ (var-get governance-token-supply) initial-voting-power))
    
    (ok new-member-id)
  )
)

(define-public (create-governance-proposal 
  (title (string-ascii 100))
  (description (string-ascii 500))
  (proposal-type (string-ascii 30))
  (target-contract principal)
  (function-call (string-ascii 100))
  (parameters (string-ascii 200)))
  (let ((proposal-id (var-get active-proposals-count))
        (proposer tx-sender)
        (member-data (unwrap! (get-member-by-address proposer) err-not-member)))
    (asserts! (get is-active member-data) err-not-member)
    (asserts! (>= (get voting-power member-data) min-voting-power) err-insufficient-voting-power)
    (asserts! (< (var-get active-proposals-count) max-active-proposals) err-invalid-proposal)
    
    ;; Create proposal
    (map-set governance-proposals
      { proposal-id: proposal-id }
      {
        proposer: proposer,
        title: title,
        description: description,
        proposal-type: proposal-type,
        target-contract: target-contract,
        function-call: function-call,
        parameters: parameters,
        votes-for: u0,
        votes-against: u0,
        total-votes: u0,
        voting-deadline: (+ stacks-block-height voting-duration),
        status: "active",
        created-at: stacks-block-height,
        executed: false,
        execution-block: u0
      }
    )
    
    ;; Update member stats
    (let ((member-id (get member-id (unwrap! (map-get? member-addresses { address: proposer }) err-not-member))))
      (map-set members
        { member-id: member-id }
        (merge member-data { proposals-created: (+ (get proposals-created member-data) u1) })
      )
      (try! (update-member-activity member-id "proposal-creation"))
    )
    
    ;; Update counters
    (var-set active-proposals-count (+ (var-get active-proposals-count) u1))
    
    (ok proposal-id)
  )
)

(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let ((proposal-data (unwrap! (get-governance-proposal proposal-id) err-not-found))
        (voter tx-sender)
        (member-data (unwrap! (get-member-by-address voter) err-not-member)))
    (asserts! (is-proposal-active proposal-data) err-voting-closed)
    (asserts! (not (has-voted proposal-id voter)) err-already-voted)
    (asserts! (get is-active member-data) err-not-member)
    
    (let ((voting-power (get voting-power member-data))
          (member-id (get member-id (unwrap! (map-get? member-addresses { address: voter }) err-not-member))))
      
      ;; Record vote
      (map-set proposal-votes
        { proposal-id: proposal-id, voter: voter }
        {
          vote: vote,
          voting-power-used: voting-power,
          vote-block: stacks-block-height
        }
      )
      
      ;; Update proposal vote counts
      (let ((new-votes-for (if vote (+ (get votes-for proposal-data) voting-power) (get votes-for proposal-data)))
            (new-votes-against (if vote (get votes-against proposal-data) (+ (get votes-against proposal-data) voting-power)))
            (new-total-votes (+ (get total-votes proposal-data) voting-power)))
        (map-set governance-proposals
          { proposal-id: proposal-id }
          (merge proposal-data 
            {
              votes-for: new-votes-for,
              votes-against: new-votes-against,
              total-votes: new-total-votes
            }
          )
        )
      )
      
      ;; Update member voting stats
      (map-set members
        { member-id: member-id }
        (merge member-data { proposals-voted: (+ (get proposals-voted member-data) u1) })
      )
      
      ;; Update voting history
      (let ((voting-history (default-to 
                            { total-votes-cast: u0, recent-proposals-voted: (list), voting-streak: u0, last-vote-block: u0, participation-rate: u0 }
                            (get-member-voting-history member-id))))
        (let ((new-recent-votes (unwrap! (as-max-len? (append (get recent-proposals-voted voting-history) proposal-id) u20) err-invalid-proposal)))
          (map-set member-voting-history
            { member-id: member-id }
            {
              total-votes-cast: (+ (get total-votes-cast voting-history) u1),
              recent-proposals-voted: new-recent-votes,
              voting-streak: (+ (get voting-streak voting-history) u1),
              last-vote-block: stacks-block-height,
              participation-rate: (/ (* (+ (get total-votes-cast voting-history) u1) u100) (var-get active-proposals-count))
            }
          )
        )
      )
      
      ;; Distribute voting rewards
      (let ((reward-result (distribute-voting-rewards voter voting-power))) true)
      
      ;; Update member activity
      (try! (update-member-activity member-id "voting"))
      
      (ok true)
    )
  )
)

(define-public (execute-proposal (proposal-id uint))
  (let ((proposal-data (unwrap! (get-governance-proposal proposal-id) err-not-found))
        (executor tx-sender))
    (asserts! (is-member executor) err-not-member)
    (asserts! (not (get executed proposal-data)) err-invalid-proposal)
    (asserts! (>= stacks-block-height (get voting-deadline proposal-data)) err-voting-active)
    
    (let ((voting-result (unwrap! (calculate-voting-result proposal-id) err-not-found)))
      (asserts! (get meets-threshold voting-result) err-invalid-vote)
      (asserts! (get meets-quorum voting-result) err-invalid-vote)
      
      ;; Mark as executed
      (map-set governance-proposals
        { proposal-id: proposal-id }
        (merge proposal-data 
          {
            status: "executed",
            executed: true,
            execution-block: stacks-block-height
          }
        )
      )
      
      ;; Update active proposals count
      (var-set active-proposals-count (- (var-get active-proposals-count) u1))
      
      (ok true)
    )
  )
)

(define-public (update-member-type (member-id uint) (new-type (string-ascii 20)))
  (let ((member-data (unwrap! (get-member-by-id member-id) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    ;; Update member type and potentially voting power
    (let ((new-voting-power (if (is-eq new-type member-type-trusted)
                             (* (get voting-power member-data) u2)
                             (if (is-eq new-type member-type-admin)
                               (* (get voting-power member-data) u3)
                               (get voting-power member-data)))))
      (map-set members
        { member-id: member-id }
        (merge member-data 
          {
            member-type: new-type,
            voting-power: new-voting-power
          }
        )
      )
      
      ;; Update total voting power
      (var-set total-voting-power (+ (- (var-get total-voting-power) (get voting-power member-data)) new-voting-power))
      
      (ok true)
    )
  )
)

(define-public (stake-tokens (amount uint))
  (let ((member-tokens (unwrap! (get-governance-tokens tx-sender) err-not-member)))
    (asserts! (>= (get balance member-tokens) amount) err-insufficient-balance)
    
    ;; Update token balances
    (map-set governance-tokens
      { holder: tx-sender }
      {
        balance: (- (get balance member-tokens) amount),
        earned-tokens: (get earned-tokens member-tokens),
        staked-tokens: (+ (get staked-tokens member-tokens) amount),
        last-claim-block: (get last-claim-block member-tokens)
      }
    )
    
    ;; Increase voting power based on staked tokens
    (let ((member-data (unwrap! (get-member-by-address tx-sender) err-not-member))
          (member-id (get member-id (unwrap! (map-get? member-addresses { address: tx-sender }) err-not-member))))
      (let ((additional-power (/ amount u10))) ;; 10 tokens = 1 voting power
        (map-set members
          { member-id: member-id }
          (merge member-data { voting-power: (+ (get voting-power member-data) additional-power) })
        )
        (var-set total-voting-power (+ (var-get total-voting-power) additional-power))
      )
    )
    
    (ok amount)
  )
)

;; Owner functions
(define-public (emergency-pause)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    ;; Emergency pause logic could be implemented here
    (ok true)
  )
)

;; title: waste-governance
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

