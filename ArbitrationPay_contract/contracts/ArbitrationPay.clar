;; title: ArbitrationPay
;; version: 1.0.0
;; summary: A protocol for securing funds dedicated to arbitration costs and settlements
;; description: Tokenized funds are locked in escrow and released upon arbitrator's final on-chain decision

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CASE-NOT-FOUND (err u101))
(define-constant ERR-CASE-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-STATUS (err u103))
(define-constant ERR-INSUFFICIENT-FUNDS (err u104))
(define-constant ERR-TRANSFER-FAILED (err u105))
(define-constant ERR-INVALID-AMOUNT (err u106))
(define-constant ERR-INVALID-DECISION (err u107))
(define-constant ERR-CASE-ALREADY-RESOLVED (err u108))

;; Case status constants
(define-constant STATUS-PENDING u0)
(define-constant STATUS-FUNDED u1)
(define-constant STATUS-IN-ARBITRATION u2)
(define-constant STATUS-RESOLVED u3)
(define-constant STATUS-CANCELLED u4)

;; Decision constants
(define-constant DECISION-NONE u0)
(define-constant DECISION-CLAIMANT-WINS u1)
(define-constant DECISION-RESPONDENT-WINS u2)
(define-constant DECISION-SPLIT u3)

;; data vars
(define-data-var case-nonce uint u0)
(define-data-var protocol-fee-basis-points uint u100) ;; 1% fee (100 basis points)

;; data maps
(define-map cases
    { case-id: uint }
    {
        claimant: principal,
        respondent: principal,
        arbitrator: principal,
        total-amount: uint,
        claimant-deposit: uint,
        respondent-deposit: uint,
        arbitrator-fee: uint,
        status: uint,
        decision: uint,
        claimant-payout: uint,
        respondent-payout: uint,
        created-at: uint
    }
)

(define-map arbitrator-registry
    { arbitrator: principal }
    {
        is-active: bool,
        cases-resolved: uint,
        total-fees-earned: uint
    }
)

;; public functions

;; Register as an arbitrator
(define-public (register-arbitrator)
    (let
        (
            (caller tx-sender)
        )
        (ok (map-set arbitrator-registry
            { arbitrator: caller }
            {
                is-active: true,
                cases-resolved: u0,
                total-fees-earned: u0
            }
        ))
    )
)

;; Deactivate arbitrator status
(define-public (deactivate-arbitrator)
    (let
        (
            (caller tx-sender)
            (arbitrator-data (unwrap! (map-get? arbitrator-registry { arbitrator: caller }) ERR-NOT-AUTHORIZED))
        )
        (ok (map-set arbitrator-registry
            { arbitrator: caller }
            (merge arbitrator-data { is-active: false })
        ))
    )
)

;; Create a new arbitration case
(define-public (create-case
    (respondent principal)
    (arbitrator principal)
    (total-amount uint)
    (arbitrator-fee uint)
)
    (let
        (
            (case-id (var-get case-nonce))
            (claimant tx-sender)
            (arbitrator-data (unwrap! (map-get? arbitrator-registry { arbitrator: arbitrator }) ERR-NOT-AUTHORIZED))
        )
        ;; Validate inputs
        (asserts! (> total-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (get is-active arbitrator-data) ERR-NOT-AUTHORIZED)
        (asserts! (is-none (map-get? cases { case-id: case-id })) ERR-CASE-ALREADY-EXISTS)

        ;; Create the case
        (map-set cases
            { case-id: case-id }
            {
                claimant: claimant,
                respondent: respondent,
                arbitrator: arbitrator,
                total-amount: total-amount,
                claimant-deposit: u0,
                respondent-deposit: u0,
                arbitrator-fee: arbitrator-fee,
                status: STATUS-PENDING,
                decision: DECISION-NONE,
                claimant-payout: u0,
                respondent-payout: u0,
                created-at: stacks-block-height
            }
        )

        ;; Increment nonce
        (var-set case-nonce (+ case-id u1))

        (ok case-id)
    )
)

;; Deposit funds as claimant
(define-public (deposit-claimant (case-id uint) (amount uint))
    (let
        (
            (case-data (unwrap! (map-get? cases { case-id: case-id }) ERR-CASE-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Validate
        (asserts! (is-eq caller (get claimant case-data)) ERR-NOT-AUTHORIZED)
        (asserts! (or (is-eq (get status case-data) STATUS-PENDING)
                      (is-eq (get status case-data) STATUS-FUNDED)) ERR-INVALID-STATUS)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount caller (as-contract tx-sender)))

        ;; Update case with new deposit
        (let
            (
                (new-claimant-deposit (+ (get claimant-deposit case-data) amount))
                (new-total (+ new-claimant-deposit (get respondent-deposit case-data)))
                (new-status (if (>= new-total (get total-amount case-data))
                               STATUS-FUNDED
                               (get status case-data)))
            )
            (map-set cases
                { case-id: case-id }
                (merge case-data {
                    claimant-deposit: new-claimant-deposit,
                    status: new-status
                })
            )
        )

        (ok true)
    )
)

;; Deposit funds as respondent
(define-public (deposit-respondent (case-id uint) (amount uint))
    (let
        (
            (case-data (unwrap! (map-get? cases { case-id: case-id }) ERR-CASE-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Validate
        (asserts! (is-eq caller (get respondent case-data)) ERR-NOT-AUTHORIZED)
        (asserts! (or (is-eq (get status case-data) STATUS-PENDING)
                      (is-eq (get status case-data) STATUS-FUNDED)) ERR-INVALID-STATUS)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount caller (as-contract tx-sender)))

        ;; Update case with new deposit
        (let
            (
                (new-respondent-deposit (+ (get respondent-deposit case-data) amount))
                (new-total (+ (get claimant-deposit case-data) new-respondent-deposit))
                (new-status (if (>= new-total (get total-amount case-data))
                               STATUS-FUNDED
                               (get status case-data)))
            )
            (map-set cases
                { case-id: case-id }
                (merge case-data {
                    respondent-deposit: new-respondent-deposit,
                    status: new-status
                })
            )
        )

        (ok true)
    )
)

;; Start arbitration process (arbitrator only)
(define-public (start-arbitration (case-id uint))
    (let
        (
            (case-data (unwrap! (map-get? cases { case-id: case-id }) ERR-CASE-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Validate
        (asserts! (is-eq caller (get arbitrator case-data)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status case-data) STATUS-FUNDED) ERR-INVALID-STATUS)

        ;; Update status
        (map-set cases
            { case-id: case-id }
            (merge case-data { status: STATUS-IN-ARBITRATION })
        )

        (ok true)
    )
)

;; Submit final decision (arbitrator only)
(define-public (submit-decision
    (case-id uint)
    (decision uint)
    (claimant-percentage uint)
)
    (let
        (
            (case-data (unwrap! (map-get? cases { case-id: case-id }) ERR-CASE-NOT-FOUND))
            (caller tx-sender)
            (arbitrator-data (unwrap! (map-get? arbitrator-registry { arbitrator: caller }) ERR-NOT-AUTHORIZED))
        )
        ;; Validate
        (asserts! (is-eq caller (get arbitrator case-data)) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq (get status case-data) STATUS-IN-ARBITRATION) ERR-INVALID-STATUS)
        (asserts! (or (is-eq decision DECISION-CLAIMANT-WINS)
                      (is-eq decision DECISION-RESPONDENT-WINS)
                      (is-eq decision DECISION-SPLIT)) ERR-INVALID-DECISION)
        (asserts! (<= claimant-percentage u100) ERR-INVALID-AMOUNT)

        ;; Calculate payouts
        (let
            (
                (total-deposits (+ (get claimant-deposit case-data) (get respondent-deposit case-data)))
                (arbitrator-fee (get arbitrator-fee case-data))
                (distributable-amount (- total-deposits arbitrator-fee))
                (claimant-payout (/ (* distributable-amount claimant-percentage) u100))
                (respondent-payout (- distributable-amount claimant-payout))
            )

            ;; Pay arbitrator fee
            (try! (as-contract (stx-transfer? arbitrator-fee tx-sender (get arbitrator case-data))))

            ;; Pay claimant
            (if (> claimant-payout u0)
                (try! (as-contract (stx-transfer? claimant-payout tx-sender (get claimant case-data))))
                true
            )

            ;; Pay respondent
            (if (> respondent-payout u0)
                (try! (as-contract (stx-transfer? respondent-payout tx-sender (get respondent case-data))))
                true
            )

            ;; Update case
            (map-set cases
                { case-id: case-id }
                (merge case-data {
                    status: STATUS-RESOLVED,
                    decision: decision,
                    claimant-payout: claimant-payout,
                    respondent-payout: respondent-payout
                })
            )

            ;; Update arbitrator stats
            (map-set arbitrator-registry
                { arbitrator: caller }
                {
                    is-active: (get is-active arbitrator-data),
                    cases-resolved: (+ (get cases-resolved arbitrator-data) u1),
                    total-fees-earned: (+ (get total-fees-earned arbitrator-data) arbitrator-fee)
                }
            )
        )

        (ok true)
    )
)

;; Cancel case (only if not yet in arbitration, requires both parties or arbitrator)
(define-public (cancel-case (case-id uint))
    (let
        (
            (case-data (unwrap! (map-get? cases { case-id: case-id }) ERR-CASE-NOT-FOUND))
            (caller tx-sender)
        )
        ;; Validate - only claimant can cancel before arbitration starts
        (asserts! (is-eq caller (get claimant case-data)) ERR-NOT-AUTHORIZED)
        (asserts! (or (is-eq (get status case-data) STATUS-PENDING)
                      (is-eq (get status case-data) STATUS-FUNDED)) ERR-INVALID-STATUS)

        ;; Refund deposits
        (let
            (
                (claimant-deposit (get claimant-deposit case-data))
                (respondent-deposit (get respondent-deposit case-data))
            )
            ;; Refund claimant
            (if (> claimant-deposit u0)
                (try! (as-contract (stx-transfer? claimant-deposit tx-sender (get claimant case-data))))
                true
            )

            ;; Refund respondent
            (if (> respondent-deposit u0)
                (try! (as-contract (stx-transfer? respondent-deposit tx-sender (get respondent case-data))))
                true
            )

            ;; Update case status
            (map-set cases
                { case-id: case-id }
                (merge case-data { status: STATUS-CANCELLED })
            )
        )

        (ok true)
    )
)

;; read only functions

;; Get case details
(define-read-only (get-case (case-id uint))
    (map-get? cases { case-id: case-id })
)

;; Get arbitrator info
(define-read-only (get-arbitrator-info (arbitrator principal))
    (map-get? arbitrator-registry { arbitrator: arbitrator })
)

;; Check if address is registered arbitrator
(define-read-only (is-arbitrator (address principal))
    (match (map-get? arbitrator-registry { arbitrator: address })
        arbitrator-data (get is-active arbitrator-data)
        false
    )
)

;; Get current case nonce
(define-read-only (get-case-count)
    (var-get case-nonce)
)

;; Get case status as string representation
(define-read-only (get-case-status (case-id uint))
    (match (map-get? cases { case-id: case-id })
        case-data (some (get status case-data))
        none
    )
)

;; Calculate required deposits for a case
(define-read-only (get-remaining-deposits (case-id uint))
    (match (map-get? cases { case-id: case-id })
        case-data
            (let
                (
                    (total-deposited (+ (get claimant-deposit case-data) (get respondent-deposit case-data)))
                    (total-required (get total-amount case-data))
                )
                (some {
                    total-required: total-required,
                    total-deposited: total-deposited,
                    remaining: (if (> total-required total-deposited)
                                  (- total-required total-deposited)
                                  u0)
                })
            )
        none
    )
)

;; Get protocol fee
(define-read-only (get-protocol-fee-basis-points)
    (var-get protocol-fee-basis-points)
)

;; private functions
;;
