;; Forest - Revival Initiative Smart Contract

;; Error codes
(define-constant ERR-ADMIN-ONLY (err u100))
(define-constant ERR-PLANTER-EXISTS (err u101))
(define-constant ERR-PLANTER-NOT-FOUND (err u102))
(define-constant ERR-INVALID-OBJECTIVE (err u103))
(define-constant ERR-TREASURY-DEPLETED (err u104))
(define-constant ERR-INVALID-DEPOSIT (err u105))
(define-constant ERR-INVALID-PLANTING (err u106))
(define-constant ERR-INVALID-CAMPAIGN (err u107))

;; Data variables
(define-data-var forest-admin principal tx-sender)
(define-data-var green-treasury uint u0)
(define-data-var planter-registry uint u0)

;; Data maps
(define-map tree-planters
    principal
    {
        green-credits: uint,
        planting-days: uint,
        forester-level: uint,
        last-planting-date: uint,
        harvested-rewards: uint,
        ongoing-campaigns: uint
    }
)

(define-map planting-campaigns
    {planter: principal, campaign-id: uint}
    {
        tree-objective: uint,
        trees-planted: uint,
        campaign-deadline: uint,
        campaign-fulfilled: bool,
        reward-amount: uint,
        forest-region: (string-ascii 20)
    }
)

(define-map forester-medals
    principal
    (list 10 (string-ascii 30))
)

;; Public functions

;; Planter registration
(define-public (become-tree-planter)
    (let
        ((new-planter tx-sender))
        (asserts! (is-none (map-get? tree-planters new-planter)) (err ERR-PLANTER-EXISTS))
        (map-set tree-planters
            new-planter
            {
                green-credits: u0,
                planting-days: u0,
                forester-level: u1,
                last-planting-date: burn-block-height,
                harvested-rewards: u0,
                ongoing-campaigns: u0
            }
        )
        (var-set planter-registry (+ (var-get planter-registry) u1))
        (ok true)
    )
)

;; Start planting campaign
(define-public (initiate-campaign (tree-goal uint) (end-date uint) (region (string-ascii 20)))
    (let
        ((planter tx-sender)
         (planter-data (unwrap! (map-get? tree-planters planter) ERR-PLANTER-NOT-FOUND))
         (campaign-id (+ (get ongoing-campaigns planter-data) u1)))
        
        (asserts! (> tree-goal u0) ERR-INVALID-OBJECTIVE)
        (asserts! (> end-date burn-block-height) ERR-INVALID-OBJECTIVE)
        (asserts! (<= (len region) u20) ERR-INVALID-OBJECTIVE)
        
        (map-set planting-campaigns
            {planter: planter, campaign-id: campaign-id}
            {
                tree-objective: tree-goal,
                trees-planted: u0,
                campaign-deadline: end-date,
                campaign-fulfilled: false,
                reward-amount: (calculate-tree-reward tree-goal),
                forest-region: region
            }
        )
        
        (map-set tree-planters
            planter
            (merge planter-data {ongoing-campaigns: campaign-id})
        )
        (ok campaign-id)
    )
)

;; Log planting activity
(define-public (record-tree-planting (campaign-id uint) (trees-count uint))
    (let
        ((planter tx-sender)
         (planter-data (unwrap! (map-get? tree-planters planter) ERR-PLANTER-NOT-FOUND)))
        
        (asserts! (> trees-count u0) ERR-INVALID-PLANTING)
        (asserts! (<= campaign-id (get ongoing-campaigns planter-data)) ERR-INVALID-CAMPAIGN)
        
        (let
            ((campaign-data (unwrap! (map-get? planting-campaigns {planter: planter, campaign-id: campaign-id}) ERR-INVALID-CAMPAIGN))
             (timestamp burn-block-height))
            
            (asserts! (not (get campaign-fulfilled campaign-data)) ERR-INVALID-OBJECTIVE)
            (asserts! (<= timestamp (get campaign-deadline campaign-data)) ERR-INVALID-OBJECTIVE)
            
            (let
                ((total-planted (+ (get trees-planted campaign-data) trees-count))
                 (goal-reached (>= total-planted (get tree-objective campaign-data)))
                 (credits-earned (calculate-green-credits trees-count))
                 (updated-credits (+ (get green-credits planter-data) credits-earned)))
                
                ;; Update campaign
                (map-set planting-campaigns
                    {planter: planter, campaign-id: campaign-id}
                    (merge campaign-data {
                        trees-planted: total-planted,
                        campaign-fulfilled: goal-reached
                    })
                )
                
                ;; Update planter
                (map-set tree-planters
                    planter
                    (merge planter-data {
                        green-credits: updated-credits,
                        planting-days: (+ (get planting-days planter-data) u1),
                        last-planting-date: timestamp,
                        forester-level: (calculate-forester-level updated-credits)
                    })
                )
                
                ;; Award medal if goal reached
                (if goal-reached
                    (bestow-forester-medal planter (concat "Reforested" (get forest-region campaign-data)))
                    true
                )
                
                (ok {
                    planted: total-planted,
                    fulfilled: goal-reached,
                    credits: updated-credits
                })
            )
        )
    )
)

;; Claim planting rewards
(define-public (withdraw-tree-rewards (campaign-id uint))
    (let
        ((planter tx-sender)
         (planter-data (unwrap! (map-get? tree-planters planter) ERR-PLANTER-NOT-FOUND)))
        
        (asserts! (<= campaign-id (get ongoing-campaigns planter-data)) ERR-INVALID-CAMPAIGN)
        
        (let
            ((campaign-data (unwrap! (map-get? planting-campaigns {planter: planter, campaign-id: campaign-id}) ERR-INVALID-CAMPAIGN)))
            
            (asserts! (get campaign-fulfilled campaign-data) ERR-INVALID-OBJECTIVE)
            (asserts! (>= (var-get green-treasury) (get reward-amount campaign-data)) ERR-TREASURY-DEPLETED)
            
            ;; Transfer rewards
            (var-set green-treasury (- (var-get green-treasury) (get reward-amount campaign-data)))
            (map-set tree-planters
                planter
                (merge planter-data {
                    harvested-rewards: (+ (get harvested-rewards planter-data) (get reward-amount campaign-data))
                })
            )
            
            (ok (get reward-amount campaign-data))
        )
    )
)

;; Private functions

(define-private (calculate-tree-reward (tree-goal uint))
    (let
        ((reward-multiplier u100))
        (* reward-multiplier (/ tree-goal u100))
    )
)

(define-private (calculate-green-credits (trees-count uint))
    (* trees-count u10)
)

(define-private (calculate-forester-level (total-credits uint))
    (+ u1 (/ total-credits u1000))
)

(define-private (bestow-forester-medal (planter principal) (medal-name (string-ascii 30)))
    (let
        ((existing-medals (default-to (list) (map-get? forester-medals planter))))
        (map-set forester-medals
            planter
            (unwrap-panic (as-max-len? (append existing-medals medal-name) u10))
        )
    )
)

;; Read-only functions

(define-read-only (get-planter-profile (planter principal))
    (map-get? tree-planters planter)
)

(define-read-only (get-campaign-status (planter principal) (campaign-id uint))
    (map-get? planting-campaigns {planter: planter, campaign-id: campaign-id})
)

(define-read-only (get-planter-medals (planter principal))
    (map-get? forester-medals planter)
)

(define-read-only (get-initiative-metrics)
    {
        registered-planters: (var-get planter-registry),
        treasury-balance: (var-get green-treasury)
    }
)

;; Administrative functions

(define-public (fund-green-treasury (amount uint))
    (begin
        (asserts! (is-eq tx-sender (var-get forest-admin)) ERR-ADMIN-ONLY)
        (asserts! (> amount u0) ERR-INVALID-DEPOSIT)
        (var-set green-treasury (+ (var-get green-treasury) amount))
        (ok true)
    )
)

(define-public (reassign-forest-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender (var-get forest-admin)) ERR-ADMIN-ONLY)
        (asserts! (not (is-eq new-admin (var-get forest-admin))) ERR-ADMIN-ONLY)
        (var-set forest-admin new-admin)
        (ok true)
    )
)