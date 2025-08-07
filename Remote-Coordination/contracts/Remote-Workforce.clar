;; Distributed Workforce Management Protocol Smart Contract
;; A comprehensive blockchain-based ecosystem for managing remote teams, coordinating
;; work assignments, tracking deliverables, measuring team performance, maintaining
;; contributor reputation scores, and executing automated cryptocurrency payments
;; in a fully decentralized and trustless environment for global workforce collaboration

;; ERROR HANDLING CONSTANTS

(define-constant ERR-ACCESS-DENIED (err u100))
(define-constant ERR-WORKSPACE-NOT-EXISTS (err u101))
(define-constant ERR-DELIVERABLE-NOT-EXISTS (err u102))
(define-constant ERR-INVALID-STATE-TRANSITION (err u103))
(define-constant ERR-INSUFFICIENT-WORKSPACE-FUNDS (err u104))
(define-constant ERR-WORKSPACE-ALREADY-EXISTS (err u105))
(define-constant ERR-DELIVERABLE-ALREADY-EXISTS (err u106))
(define-constant ERR-INVALID-INPUT-DATA (err u107))
(define-constant ERR-CONTRIBUTOR-ALREADY-REGISTERED (err u108))
(define-constant ERR-WORKSPACE-CAPACITY-EXCEEDED (err u109))

;; PROTOCOL CONFIGURATION CONSTANTS

(define-constant max-workspace-contributors u20)
(define-constant min-contributor-rating u1)
(define-constant max-contributor-rating u5)
(define-constant workspace-sequence-key "workspace-counter")
(define-constant active-workspace-state "active")
(define-constant pending-deliverable-state "pending")
(define-constant finalized-deliverable-state "completed")

;; CORE DATA REPOSITORIES

;; Primary workspace registry for collaborative project management
(define-map distributed-workspace-registry
    { workspace-sequence-id: uint }
    {
        workspace-administrator-principal: principal,
        workspace-display-title: (string-ascii 50),
        workspace-comprehensive-description: (string-ascii 500),
        workspace-total-budget-allocation: uint,
        workspace-current-operational-status: (string-ascii 20),
        workspace-creation-block-height: uint,
        workspace-authorized-contributor-roster: (list 20 principal)
    }
)

;; Deliverable tracking system for work item management
(define-map workspace-deliverable-registry
    { workspace-parent-id: uint, deliverable-sequence-id: uint }
    {
        deliverable-assigned-contributor: principal,
        deliverable-descriptive-title: (string-ascii 50),
        deliverable-detailed-specification: (string-ascii 500),
        deliverable-completion-deadline-block: uint,
        deliverable-compensation-amount: uint,
        deliverable-current-status: (string-ascii 20),
        deliverable-creation-block-height: uint
    }
)

;; Global sequence tracking for unique identifier generation - FIXED: increased string length
(define-map protocol-sequence-tracking-registry
    { sequence-identifier-type: (string-ascii 20) }
    { sequence-current-value: uint }
)

;; Workspace-specific deliverable sequence tracking
(define-map workspace-deliverable-sequence-registry
    { workspace-parent-id: uint }
    { next-deliverable-sequence-number: uint }
)

;; Contributor performance and reputation tracking system
(define-map contributor-reputation-analytics-registry
    { contributor-principal-address: principal }
    {
        contributor-completed-deliverables-count: uint,
        contributor-total-earnings-accumulated: uint,
        contributor-weighted-average-rating: uint,
        contributor-total-ratings-received: uint
    }
)


;; ACCESS CONTROL AND VALIDATION UTILITIES


;; Validate workspace administrative privileges
(define-private (validate-workspace-administrative-access (workspace-id uint) (requesting-principal principal))
    (match (map-get? distributed-workspace-registry { workspace-sequence-id: workspace-id })
        workspace-data (is-eq (get workspace-administrator-principal workspace-data) requesting-principal)
        false
    )
)

;; Verify workspace participation privileges (admin or authorized contributor)
(define-private (verify-workspace-participation-privileges (workspace-id uint) (requesting-principal principal))
    (match (map-get? distributed-workspace-registry { workspace-sequence-id: workspace-id })
        workspace-data (or
            (is-eq (get workspace-administrator-principal workspace-data) requesting-principal)
            (is-some (index-of (get workspace-authorized-contributor-roster workspace-data) requesting-principal))
        )
        false
    )
)

;; Validate workspace initialization parameters
(define-private (validate-workspace-initialization-parameters (workspace-title (string-ascii 50)) (workspace-description (string-ascii 500)) (initial-budget uint))
    (and 
        (> (len workspace-title) u0)
        (> (len workspace-description) u0)
        (> initial-budget u0)
    )
)

;; Validate deliverable creation parameters
(define-private (validate-deliverable-creation-parameters (workspace-data {workspace-administrator-principal: principal, workspace-display-title: (string-ascii 50), workspace-comprehensive-description: (string-ascii 500), workspace-total-budget-allocation: uint, workspace-current-operational-status: (string-ascii 20), workspace-creation-block-height: uint, workspace-authorized-contributor-roster: (list 20 principal)}) (deliverable-title (string-ascii 50)) (deliverable-description (string-ascii 500)) (assigned-contributor principal) (completion-deadline uint) (compensation uint))
    (and 
        (> (len deliverable-title) u0)
        (> (len deliverable-description) u0)
        (> completion-deadline block-height)
        (> compensation u0)
        (or
            (is-eq assigned-contributor (get workspace-administrator-principal workspace-data))
            (is-some (index-of (get workspace-authorized-contributor-roster workspace-data) assigned-contributor))
        )
    )
)

;; Comprehensive input parameter validation system
(define-private (execute-comprehensive-parameter-validation (title-param (optional (string-ascii 50))) (description-param (optional (string-ascii 500))) (budget-param (optional uint)) (workspace-id-param (optional uint)) (deliverable-id-param (optional uint)) (status-param (optional (string-ascii 20))) (principal-param (optional principal)) (rating-param (optional uint)))
    (let ((title-validation-status (match title-param
                                     validated-title (> (len validated-title) u0)
                                     true))
          (description-validation-status (match description-param
                                           validated-description (> (len validated-description) u0)
                                           true))
          (budget-validation-status (match budget-param
                                     validated-budget (> validated-budget u0)
                                     true))
          (workspace-id-validation-status (match workspace-id-param
                                            validated-id (>= validated-id u0)
                                            true))
          (deliverable-id-validation-status (match deliverable-id-param
                                              validated-id (>= validated-id u0)
                                              true))
          (status-validation-status (match status-param
                                      validated-status (> (len validated-status) u0)
                                      true))
          (rating-validation-status (match rating-param
                                      validated-rating (and (>= validated-rating min-contributor-rating) 
                                                           (<= validated-rating max-contributor-rating))
                                      true)))
        (and title-validation-status description-validation-status budget-validation-status 
             workspace-id-validation-status deliverable-id-validation-status status-validation-status rating-validation-status)))

;; UNIQUE IDENTIFIER GENERATION SYSTEM

;; Generate sequential workspace identifier
(define-private (generate-sequential-workspace-identifier)
    (let ((current-sequence-state (default-to { sequence-current-value: u0 } 
                                             (map-get? protocol-sequence-tracking-registry { sequence-identifier-type: workspace-sequence-key }))))
        (begin
            (map-set protocol-sequence-tracking-registry 
                    { sequence-identifier-type: workspace-sequence-key } 
                    { sequence-current-value: (+ (get sequence-current-value current-sequence-state) u1) })
            (get sequence-current-value current-sequence-state)
        )
    )
)

;; Generate sequential deliverable identifier within workspace scope
(define-private (generate-workspace-scoped-deliverable-identifier (parent-workspace-id uint))
    (match (map-get? distributed-workspace-registry { workspace-sequence-id: parent-workspace-id })
        workspace-data 
            (let ((deliverable-sequence-state (default-to { next-deliverable-sequence-number: u0 } 
                                                         (map-get? workspace-deliverable-sequence-registry { workspace-parent-id: parent-workspace-id }))))
                (begin
                    (map-set workspace-deliverable-sequence-registry 
                            { workspace-parent-id: parent-workspace-id } 
                            { next-deliverable-sequence-number: (+ (get next-deliverable-sequence-number deliverable-sequence-state) u1) })
                    (ok (get next-deliverable-sequence-number deliverable-sequence-state))
                )
            )
        ERR-WORKSPACE-NOT-EXISTS
    )
)

;; WORKSPACE LIFECYCLE MANAGEMENT

;; Initialize new distributed workspace
(define-public (initialize-distributed-workspace (workspace-title (string-ascii 50)) (workspace-description (string-ascii 500)) (workspace-budget uint))
    (let ((generated-workspace-id (generate-sequential-workspace-identifier))
          (workspace-creator tx-sender))
        (asserts! (execute-comprehensive-parameter-validation (some workspace-title) (some workspace-description) 
                                                            (some workspace-budget) none none none none none) 
                 ERR-INVALID-INPUT-DATA)
        (asserts! (validate-workspace-initialization-parameters workspace-title workspace-description workspace-budget)
                 ERR-INVALID-INPUT-DATA)
        (map-set distributed-workspace-registry
            { workspace-sequence-id: generated-workspace-id }
            {
                workspace-administrator-principal: workspace-creator,
                workspace-display-title: workspace-title,
                workspace-comprehensive-description: workspace-description,
                workspace-total-budget-allocation: workspace-budget,
                workspace-current-operational-status: active-workspace-state,
                workspace-creation-block-height: block-height,
                workspace-authorized-contributor-roster: (list)
            }
        )
        (ok generated-workspace-id)
    )
)

;; Register authorized workspace contributor
(define-public (register-workspace-contributor (target-workspace-id uint) (new-contributor-principal principal))
    (let ((requesting-administrator tx-sender))
        (asserts! (execute-comprehensive-parameter-validation none none none (some target-workspace-id) 
                                                            none none (some new-contributor-principal) none)
                 ERR-INVALID-INPUT-DATA)
        (match (map-get? distributed-workspace-registry { workspace-sequence-id: target-workspace-id })
            workspace-data
                (begin
                    (asserts! (is-eq (get workspace-administrator-principal workspace-data) requesting-administrator)
                             ERR-ACCESS-DENIED)
                    (asserts! (is-none (index-of (get workspace-authorized-contributor-roster workspace-data) new-contributor-principal))
                             ERR-CONTRIBUTOR-ALREADY-REGISTERED)
                    (asserts! (< (len (get workspace-authorized-contributor-roster workspace-data)) max-workspace-contributors)
                             ERR-WORKSPACE-CAPACITY-EXCEEDED)
                    (let ((updated-contributor-roster (unwrap! (as-max-len? 
                                                              (append (get workspace-authorized-contributor-roster workspace-data) new-contributor-principal) 
                                                              u20) 
                                                             ERR-WORKSPACE-CAPACITY-EXCEEDED)))
                        (map-set distributed-workspace-registry
                            { workspace-sequence-id: target-workspace-id }
                            (merge workspace-data { workspace-authorized-contributor-roster: updated-contributor-roster })
                        )
                        (ok true)
                    )
                )
            ERR-WORKSPACE-NOT-EXISTS
        )
    )
)

;; DELIVERABLE MANAGEMENT SYSTEM

;; Create and assign workspace deliverable
(define-public (create-workspace-deliverable (parent-workspace-id uint) (deliverable-title (string-ascii 50)) (deliverable-description (string-ascii 500)) (assigned-contributor principal) (completion-deadline uint) (compensation-amount uint))
    (let ((requesting-administrator tx-sender))
        (asserts! (execute-comprehensive-parameter-validation (some deliverable-title) (some deliverable-description) 
                                                            (some compensation-amount) (some parent-workspace-id) 
                                                            none none (some assigned-contributor) none)
                 ERR-INVALID-INPUT-DATA)
        (asserts! (> completion-deadline block-height) ERR-INVALID-INPUT-DATA)
        (match (map-get? distributed-workspace-registry { workspace-sequence-id: parent-workspace-id })
            workspace-data
                (begin
                    (asserts! (is-eq (get workspace-administrator-principal workspace-data) requesting-administrator)
                             ERR-ACCESS-DENIED)
                    (asserts! (validate-deliverable-creation-parameters workspace-data 
                                                                       deliverable-title 
                                                                       deliverable-description 
                                                                       assigned-contributor 
                                                                       completion-deadline 
                                                                       compensation-amount)
                             ERR-INVALID-INPUT-DATA)
                    (match (generate-workspace-scoped-deliverable-identifier parent-workspace-id)
                        generated-deliverable-id
                            (begin
                                (map-set workspace-deliverable-registry
                                    { workspace-parent-id: parent-workspace-id, deliverable-sequence-id: generated-deliverable-id }
                                    {
                                        deliverable-assigned-contributor: assigned-contributor,
                                        deliverable-descriptive-title: deliverable-title,
                                        deliverable-detailed-specification: deliverable-description,
                                        deliverable-completion-deadline-block: completion-deadline,
                                        deliverable-compensation-amount: compensation-amount,
                                        deliverable-current-status: pending-deliverable-state,
                                        deliverable-creation-block-height: block-height
                                    }
                                )
                                (ok generated-deliverable-id)
                            )
                        deliverable-creation-error ERR-WORKSPACE-NOT-EXISTS
                    )
                )
            ERR-WORKSPACE-NOT-EXISTS
        )
    )
)

;; Update deliverable operational status
(define-public (update-deliverable-status (parent-workspace-id uint) (target-deliverable-id uint) (updated-status (string-ascii 20)))
    (let ((requesting-user tx-sender))
        (asserts! (execute-comprehensive-parameter-validation none none none (some parent-workspace-id) 
                                                            (some target-deliverable-id) (some updated-status) none none)
                 ERR-INVALID-INPUT-DATA)
        (match (map-get? distributed-workspace-registry { workspace-sequence-id: parent-workspace-id })
            workspace-data
                (match (map-get? workspace-deliverable-registry { workspace-parent-id: parent-workspace-id, deliverable-sequence-id: target-deliverable-id })
                    deliverable-data
                        (begin
                            (asserts! (or (is-eq (get workspace-administrator-principal workspace-data) requesting-user) 
                                         (is-eq (get deliverable-assigned-contributor deliverable-data) requesting-user))
                                     ERR-ACCESS-DENIED)
                            (map-set workspace-deliverable-registry
                                { workspace-parent-id: parent-workspace-id, deliverable-sequence-id: target-deliverable-id }
                                (merge deliverable-data { deliverable-current-status: updated-status })
                            )
                            (ok true)
                        )
                    ERR-DELIVERABLE-NOT-EXISTS
                )
            ERR-WORKSPACE-NOT-EXISTS
        )
    )
)

;; Execute deliverable completion and payment processing
(define-public (execute-deliverable-completion-workflow (parent-workspace-id uint) (target-deliverable-id uint))
    (let ((requesting-contributor tx-sender))
        (asserts! (execute-comprehensive-parameter-validation none none none (some parent-workspace-id) 
                                                            (some target-deliverable-id) none none none)
                 ERR-INVALID-INPUT-DATA)
        (match (map-get? distributed-workspace-registry { workspace-sequence-id: parent-workspace-id })
            workspace-data
                (match (map-get? workspace-deliverable-registry { workspace-parent-id: parent-workspace-id, deliverable-sequence-id: target-deliverable-id })
                    deliverable-data
                        (begin
                            (asserts! (is-eq (get deliverable-assigned-contributor deliverable-data) requesting-contributor)
                                     ERR-ACCESS-DENIED)
                            (asserts! (is-eq (get deliverable-current-status deliverable-data) pending-deliverable-state)
                                     ERR-INVALID-STATE-TRANSITION)
                            ;; Process cryptocurrency payment transfer
                            (try! (stx-transfer? (get deliverable-compensation-amount deliverable-data) 
                                               (get workspace-administrator-principal workspace-data) 
                                               requesting-contributor))
                            ;; Update deliverable status to completed
                            (map-set workspace-deliverable-registry
                                { workspace-parent-id: parent-workspace-id, deliverable-sequence-id: target-deliverable-id }
                                (merge deliverable-data { deliverable-current-status: finalized-deliverable-state })
                            )
                            ;; Update contributor performance metrics
                            (update-contributor-performance-analytics requesting-contributor (get deliverable-compensation-amount deliverable-data))
                            (ok true)
                        )
                    ERR-DELIVERABLE-NOT-EXISTS
                )
            ERR-WORKSPACE-NOT-EXISTS
        )
    )
)

;; CONTRIBUTOR REPUTATION AND ANALYTICS SYSTEM

;; Update contributor performance and analytics data
(define-private (update-contributor-performance-analytics (contributor-address principal) (compensation-earned uint))
    (let ((current-analytics (default-to
            { contributor-completed-deliverables-count: u0, contributor-total-earnings-accumulated: u0, contributor-weighted-average-rating: u0, contributor-total-ratings-received: u0 }
            (map-get? contributor-reputation-analytics-registry { contributor-principal-address: contributor-address })
        )))
        (map-set contributor-reputation-analytics-registry
            { contributor-principal-address: contributor-address }
            {
                contributor-completed-deliverables-count: (+ (get contributor-completed-deliverables-count current-analytics) u1),
                contributor-total-earnings-accumulated: (+ (get contributor-total-earnings-accumulated current-analytics) compensation-earned),
                contributor-weighted-average-rating: (get contributor-weighted-average-rating current-analytics),
                contributor-total-ratings-received: (get contributor-total-ratings-received current-analytics)
            }
        )
    )
)

;; Submit contributor performance evaluation
(define-public (submit-contributor-performance-evaluation (evaluated-contributor principal) (performance-rating uint))
    (begin
        (asserts! (execute-comprehensive-parameter-validation none none none none none none 
                                                            (some evaluated-contributor) (some performance-rating))
                 ERR-INVALID-INPUT-DATA)
        (let ((current-analytics (default-to
                { contributor-completed-deliverables-count: u0, contributor-total-earnings-accumulated: u0, contributor-weighted-average-rating: u0, contributor-total-ratings-received: u0 }
                (map-get? contributor-reputation-analytics-registry { contributor-principal-address: evaluated-contributor })
            )))
            (map-set contributor-reputation-analytics-registry
                { contributor-principal-address: evaluated-contributor }
                {
                    contributor-completed-deliverables-count: (get contributor-completed-deliverables-count current-analytics),
                    contributor-total-earnings-accumulated: (get contributor-total-earnings-accumulated current-analytics),
                    contributor-weighted-average-rating: (/ (+ (* (get contributor-weighted-average-rating current-analytics) 
                                                                (get contributor-total-ratings-received current-analytics)) 
                                                              performance-rating) 
                                                           (+ (get contributor-total-ratings-received current-analytics) u1)),
                    contributor-total-ratings-received: (+ (get contributor-total-ratings-received current-analytics) u1)
                }
            )
            (ok true)
        )
    )
)

;; READ-ONLY DATA RETRIEVAL INTERFACE

;; Retrieve complete workspace information
(define-read-only (retrieve-workspace-comprehensive-data (workspace-id uint))
    (begin
        (asserts! (execute-comprehensive-parameter-validation none none none (some workspace-id) 
                                                            none none none none) 
                 none)
        (map-get? distributed-workspace-registry { workspace-sequence-id: workspace-id })
    )
)

;; Retrieve complete deliverable information
(define-read-only (retrieve-deliverable-comprehensive-data (parent-workspace-id uint) (deliverable-id uint))
    (begin
        (asserts! (execute-comprehensive-parameter-validation none none none (some parent-workspace-id) 
                                                            (some deliverable-id) none none none)
                 none)
        (map-get? workspace-deliverable-registry { workspace-parent-id: parent-workspace-id, deliverable-sequence-id: deliverable-id })
    )
)

;; Retrieve contributor reputation and performance analytics
(define-read-only (retrieve-contributor-reputation-analytics (contributor-address principal))
    (map-get? contributor-reputation-analytics-registry { contributor-principal-address: contributor-address })
)

;; Verify workspace access authorization
(define-read-only (verify-workspace-access-authorization (workspace-id uint) (requesting-principal principal))
    (begin
        (asserts! (execute-comprehensive-parameter-validation none none none (some workspace-id) 
                                                            none none (some requesting-principal) none)
                 false)
        (verify-workspace-participation-privileges workspace-id requesting-principal)
    )
)

;; Confirm workspace administrative privileges
(define-read-only (confirm-workspace-administrative-privileges (workspace-id uint) (requesting-principal principal))
    (begin
        (asserts! (execute-comprehensive-parameter-validation none none none (some workspace-id) 
                                                            none none (some requesting-principal) none)
                 false)
        (validate-workspace-administrative-access workspace-id requesting-principal)
    )
)
