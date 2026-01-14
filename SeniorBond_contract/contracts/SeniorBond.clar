;; title: SeniorBond
;; version: 1.0.0
;; summary: Synthetic assets protocol for seniorcare tokens
;; description: Issues seniorcare tokens pegged to demographic and eldercare service demand oracles with yield tied to aging population metrics

;; ========================================
;; TRAITS
;; ========================================

;; ========================================
;; TOKEN DEFINITIONS
;; ========================================

;; SeniorBond Token (SBT) - The main synthetic asset token
(define-fungible-token senior-bond-token)

;; ========================================
;; CONSTANTS
;; ========================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-INVALID-AMOUNT (err u101))
(define-constant ERR-INSUFFICIENT-BALANCE (err u102))
(define-constant ERR-ORACLE-NOT-SET (err u103))
(define-constant ERR-INVALID-ORACLE-DATA (err u104))
(define-constant ERR-COOLDOWN-NOT-MET (err u105))
(define-constant ERR-MAX-SUPPLY-REACHED (err u106))
(define-constant ERR-POSITION-NOT-FOUND (err u107))
(define-constant ERR-INVALID-YIELD-RATE (err u108))
(define-constant ERR-CONTRACT-PAUSED (err u109))
(define-constant ERR-ALREADY-CLAIMED (err u110))

;; Protocol constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MAX-SUPPLY u1000000000000000) ;; 1 trillion micro-tokens (1 million tokens with 6 decimals)
(define-constant YIELD-PRECISION u1000000) ;; 6 decimal precision for yield calculations
(define-constant BLOCKS-PER-YEAR u52560) ;; Approximate blocks per year (assuming ~10 min blocks)
(define-constant MIN-STAKE-AMOUNT u1000000) ;; Minimum 1 token to stake
(define-constant COOLDOWN-BLOCKS u144) ;; ~24 hours cooldown for unstaking

;; ========================================
;; DATA VARIABLES
;; ========================================

;; Oracle data for demographic metrics
(define-data-var demographic-index uint u100000000) ;; Base index of 100 with 6 decimals
(define-data-var eldercare-demand-index uint u100000000) ;; Base index of 100 with 6 decimals
(define-data-var aging-population-rate uint u50000) ;; 5% base rate with 6 decimals (50000/1000000)

;; Protocol state
(define-data-var base-yield-rate uint u80000) ;; 8% base APY with 6 decimals
(define-data-var total-staked uint u0)
(define-data-var last-oracle-update uint u0)
(define-data-var oracle-admin principal CONTRACT-OWNER)
(define-data-var protocol-paused bool false)
(define-data-var total-yield-distributed uint u0)
(define-data-var collateral-ratio uint u1500000) ;; 150% collateralization with 6 decimals

;; ========================================
;; DATA MAPS
;; ========================================

;; User staking positions
(define-map staking-positions
    principal
    {
        staked-amount: uint,
        stake-block: uint,
        last-claim-block: uint,
        accumulated-yield: uint
    }
)

;; User collateral deposits (STX backing for synthetic tokens)
(define-map collateral-deposits
    principal
    {
        stx-deposited: uint,
        tokens-minted: uint,
        deposit-block: uint
    }
)

;; Authorized oracle providers
(define-map oracle-providers
    principal
    bool
)

;; User yield claim history
(define-map yield-claims
    { user: principal, claim-id: uint }
    {
        amount: uint,
        block: uint,
        demographic-index-at-claim: uint
    }
)

;; User claim counters
(define-map user-claim-counter
    principal
    uint
)

;; ========================================
;; PRIVATE FUNCTIONS
;; ========================================

;; Calculate current yield rate based on oracle metrics
(define-private (calculate-yield-rate)
    (let
        (
            (base-rate (var-get base-yield-rate))
            (aging-rate (var-get aging-population-rate))
            (demand-multiplier (/ (var-get eldercare-demand-index) u100000000))
        )
        ;; Yield = base-rate + (aging-rate * demand-multiplier)
        ;; Higher aging population and eldercare demand = higher yields
        (+ base-rate (* aging-rate demand-multiplier))
    )
)

;; Calculate pending yield for a user
(define-private (calculate-pending-yield (user principal))
    (match (map-get? staking-positions user)
        position
        (let
            (
                (staked (get staked-amount position))
                (last-claim (get last-claim-block position))
                (blocks-elapsed (- stacks-block-height last-claim))
                (current-yield-rate (calculate-yield-rate))
                ;; yield = staked * rate * blocks / blocks-per-year / precision
                (yield-amount (/ (* (* staked current-yield-rate) blocks-elapsed) (* BLOCKS-PER-YEAR YIELD-PRECISION)))
            )
            yield-amount
        )
        u0
    )
)

;; Calculate mintable tokens based on collateral
(define-private (calculate-mintable-tokens (stx-amount uint))
    (let
        (
            (demographic-factor (var-get demographic-index))
            (ratio (var-get collateral-ratio))
            ;; tokens = (stx-amount * demographic-factor * YIELD-PRECISION) / ratio
            (mintable (/ (* (* stx-amount demographic-factor) YIELD-PRECISION) (* ratio u100000000)))
        )
        mintable
    )
)

;; ========================================
;; PUBLIC FUNCTIONS
;; ========================================

;; Deposit STX collateral and mint SeniorBond tokens
(define-public (deposit-collateral-and-mint (stx-amount uint))
    (let
        (
            (caller tx-sender)
            (tokens-to-mint (calculate-mintable-tokens stx-amount))
            (current-supply (ft-get-supply senior-bond-token))
            (existing-deposit (default-to
                { stx-deposited: u0, tokens-minted: u0, deposit-block: u0 }
                (map-get? collateral-deposits caller)))
        )
        ;; Validations
        (asserts! (not (var-get protocol-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (> stx-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= (+ current-supply tokens-to-mint) MAX-SUPPLY) ERR-MAX-SUPPLY-REACHED)

        ;; Transfer STX to contract
        (try! (stx-transfer? stx-amount caller (as-contract tx-sender)))

        ;; Mint tokens to user
        (try! (ft-mint? senior-bond-token tokens-to-mint caller))

        ;; Update collateral record
        (map-set collateral-deposits caller
            {
                stx-deposited: (+ (get stx-deposited existing-deposit) stx-amount),
                tokens-minted: (+ (get tokens-minted existing-deposit) tokens-to-mint),
                deposit-block: stacks-block-height
            }
        )

        (ok tokens-to-mint)
    )
)

;; Burn SeniorBond tokens and redeem STX collateral
(define-public (burn-and-redeem (token-amount uint))
    (let
        (
            (caller tx-sender)
            (deposit (unwrap! (map-get? collateral-deposits caller) ERR-POSITION-NOT-FOUND))
            (deposited-stx (get stx-deposited deposit))
            (minted-tokens (get tokens-minted deposit))
            ;; Calculate proportional STX to return
            (stx-to-return (/ (* deposited-stx token-amount) minted-tokens))
        )
        ;; Validations
        (asserts! (not (var-get protocol-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (> token-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= token-amount minted-tokens) ERR-INSUFFICIENT-BALANCE)

        ;; Burn tokens
        (try! (ft-burn? senior-bond-token token-amount caller))

        ;; Return STX
        (try! (as-contract (stx-transfer? stx-to-return tx-sender caller)))

        ;; Update collateral record
        (map-set collateral-deposits caller
            {
                stx-deposited: (- deposited-stx stx-to-return),
                tokens-minted: (- minted-tokens token-amount),
                deposit-block: (get deposit-block deposit)
            }
        )

        (ok stx-to-return)
    )
)

;; Stake SeniorBond tokens to earn yield
(define-public (stake-tokens (amount uint))
    (let
        (
            (caller tx-sender)
            (existing-position (default-to
                { staked-amount: u0, stake-block: u0, last-claim-block: stacks-block-height, accumulated-yield: u0 }
                (map-get? staking-positions caller)))
            (pending-yield (calculate-pending-yield caller))
        )
        ;; Validations
        (asserts! (not (var-get protocol-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (>= amount MIN-STAKE-AMOUNT) ERR-INVALID-AMOUNT)

        ;; Transfer tokens to contract for staking
        (try! (ft-transfer? senior-bond-token amount caller (as-contract tx-sender)))

        ;; Update staking position
        (map-set staking-positions caller
            {
                staked-amount: (+ (get staked-amount existing-position) amount),
                stake-block: stacks-block-height,
                last-claim-block: stacks-block-height,
                accumulated-yield: (+ (get accumulated-yield existing-position) pending-yield)
            }
        )

        ;; Update total staked
        (var-set total-staked (+ (var-get total-staked) amount))

        (ok true)
    )
)

;; Unstake SeniorBond tokens
(define-public (unstake-tokens (amount uint))
    (let
        (
            (caller tx-sender)
            (position (unwrap! (map-get? staking-positions caller) ERR-POSITION-NOT-FOUND))
            (staked (get staked-amount position))
            (stake-block (get stake-block position))
        )
        ;; Validations
        (asserts! (not (var-get protocol-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount staked) ERR-INSUFFICIENT-BALANCE)
        (asserts! (>= (- stacks-block-height stake-block) COOLDOWN-BLOCKS) ERR-COOLDOWN-NOT-MET)

        ;; Auto-claim pending yield before unstaking
        (let
            (
                (pending-yield (calculate-pending-yield caller))
                (total-yield (+ pending-yield (get accumulated-yield position)))
            )
            ;; Mint yield as new tokens if any
            (if (> total-yield u0)
                (try! (as-contract (ft-mint? senior-bond-token total-yield caller)))
                true
            )
        )

        ;; Transfer staked tokens back to user
        (try! (as-contract (ft-transfer? senior-bond-token amount tx-sender caller)))

        ;; Update position
        (let
            (
                (new-staked (- staked amount))
            )
            (if (is-eq new-staked u0)
                (map-delete staking-positions caller)
                (map-set staking-positions caller
                    {
                        staked-amount: new-staked,
                        stake-block: (get stake-block position),
                        last-claim-block: stacks-block-height,
                        accumulated-yield: u0
                    }
                )
            )
        )

        ;; Update total staked
        (var-set total-staked (- (var-get total-staked) amount))

        (ok amount)
    )
)

;; Claim accumulated yield
(define-public (claim-yield)
    (let
        (
            (caller tx-sender)
            (position (unwrap! (map-get? staking-positions caller) ERR-POSITION-NOT-FOUND))
            (pending-yield (calculate-pending-yield caller))
            (accumulated (get accumulated-yield position))
            (total-yield (+ pending-yield accumulated))
            (claim-count (default-to u0 (map-get? user-claim-counter caller)))
        )
        ;; Validations
        (asserts! (not (var-get protocol-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (> total-yield u0) ERR-INVALID-AMOUNT)

        ;; Mint yield tokens to user
        (try! (as-contract (ft-mint? senior-bond-token total-yield caller)))

        ;; Record claim
        (map-set yield-claims
            { user: caller, claim-id: claim-count }
            {
                amount: total-yield,
                block: stacks-block-height,
                demographic-index-at-claim: (var-get demographic-index)
            }
        )

        ;; Update claim counter
        (map-set user-claim-counter caller (+ claim-count u1))

        ;; Reset accumulated yield and update last claim block
        (map-set staking-positions caller
            {
                staked-amount: (get staked-amount position),
                stake-block: (get stake-block position),
                last-claim-block: stacks-block-height,
                accumulated-yield: u0
            }
        )

        ;; Update total yield distributed
        (var-set total-yield-distributed (+ (var-get total-yield-distributed) total-yield))

        (ok total-yield)
    )
)

;; ========================================
;; ORACLE FUNCTIONS
;; ========================================

;; Update demographic index (oracle function)
(define-public (update-demographic-index (new-index uint))
    (begin
        (asserts! (or
            (is-eq tx-sender (var-get oracle-admin))
            (default-to false (map-get? oracle-providers tx-sender))
        ) ERR-NOT-AUTHORIZED)
        (asserts! (> new-index u0) ERR-INVALID-ORACLE-DATA)

        (var-set demographic-index new-index)
        (var-set last-oracle-update stacks-block-height)
        (ok true)
    )
)

;; Update eldercare demand index (oracle function)
(define-public (update-eldercare-demand-index (new-index uint))
    (begin
        (asserts! (or
            (is-eq tx-sender (var-get oracle-admin))
            (default-to false (map-get? oracle-providers tx-sender))
        ) ERR-NOT-AUTHORIZED)
        (asserts! (> new-index u0) ERR-INVALID-ORACLE-DATA)

        (var-set eldercare-demand-index new-index)
        (var-set last-oracle-update stacks-block-height)
        (ok true)
    )
)

;; Update aging population rate (oracle function)
(define-public (update-aging-population-rate (new-rate uint))
    (begin
        (asserts! (or
            (is-eq tx-sender (var-get oracle-admin))
            (default-to false (map-get? oracle-providers tx-sender))
        ) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-rate YIELD-PRECISION) ERR-INVALID-YIELD-RATE) ;; Max 100%

        (var-set aging-population-rate new-rate)
        (var-set last-oracle-update stacks-block-height)
        (ok true)
    )
)

;; Batch update all oracle metrics
(define-public (update-all-oracle-metrics
    (new-demographic-index uint)
    (new-eldercare-demand uint)
    (new-aging-rate uint))
    (begin
        (asserts! (or
            (is-eq tx-sender (var-get oracle-admin))
            (default-to false (map-get? oracle-providers tx-sender))
        ) ERR-NOT-AUTHORIZED)
        (asserts! (> new-demographic-index u0) ERR-INVALID-ORACLE-DATA)
        (asserts! (> new-eldercare-demand u0) ERR-INVALID-ORACLE-DATA)
        (asserts! (<= new-aging-rate YIELD-PRECISION) ERR-INVALID-YIELD-RATE)

        (var-set demographic-index new-demographic-index)
        (var-set eldercare-demand-index new-eldercare-demand)
        (var-set aging-population-rate new-aging-rate)
        (var-set last-oracle-update stacks-block-height)
        (ok true)
    )
)

;; ========================================
;; ADMIN FUNCTIONS
;; ========================================

;; Set oracle admin
(define-public (set-oracle-admin (new-admin principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set oracle-admin new-admin)
        (ok true)
    )
)

;; Add oracle provider
(define-public (add-oracle-provider (provider principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-set oracle-providers provider true)
        (ok true)
    )
)

;; Remove oracle provider
(define-public (remove-oracle-provider (provider principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (map-delete oracle-providers provider)
        (ok true)
    )
)

;; Update base yield rate
(define-public (set-base-yield-rate (new-rate uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (<= new-rate YIELD-PRECISION) ERR-INVALID-YIELD-RATE) ;; Max 100%
        (var-set base-yield-rate new-rate)
        (ok true)
    )
)

;; Update collateral ratio
(define-public (set-collateral-ratio (new-ratio uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (>= new-ratio YIELD-PRECISION) ERR-INVALID-AMOUNT) ;; Min 100%
        (var-set collateral-ratio new-ratio)
        (ok true)
    )
)

;; Pause/unpause protocol
(define-public (set-protocol-paused (paused bool))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set protocol-paused paused)
        (ok true)
    )
)

;; ========================================
;; READ-ONLY FUNCTIONS
;; ========================================

;; Get token info
(define-read-only (get-token-name)
    (ok "SeniorBond Token")
)

(define-read-only (get-token-symbol)
    (ok "SBT")
)

(define-read-only (get-token-decimals)
    (ok u6)
)

(define-read-only (get-total-supply)
    (ok (ft-get-supply senior-bond-token))
)

(define-read-only (get-balance (account principal))
    (ok (ft-get-balance senior-bond-token account))
)

;; Get oracle metrics
(define-read-only (get-demographic-index)
    (ok (var-get demographic-index))
)

(define-read-only (get-eldercare-demand-index)
    (ok (var-get eldercare-demand-index))
)

(define-read-only (get-aging-population-rate)
    (ok (var-get aging-population-rate))
)

(define-read-only (get-last-oracle-update)
    (ok (var-get last-oracle-update))
)

;; Get all oracle metrics in one call
(define-read-only (get-all-oracle-metrics)
    (ok {
        demographic-index: (var-get demographic-index),
        eldercare-demand-index: (var-get eldercare-demand-index),
        aging-population-rate: (var-get aging-population-rate),
        last-update: (var-get last-oracle-update)
    })
)

;; Get protocol state
(define-read-only (get-protocol-state)
    (ok {
        total-staked: (var-get total-staked),
        total-supply: (ft-get-supply senior-bond-token),
        base-yield-rate: (var-get base-yield-rate),
        current-yield-rate: (calculate-yield-rate),
        collateral-ratio: (var-get collateral-ratio),
        total-yield-distributed: (var-get total-yield-distributed),
        is-paused: (var-get protocol-paused)
    })
)

;; Get user staking position
(define-read-only (get-staking-position (user principal))
    (ok (map-get? staking-positions user))
)

;; Get user collateral deposit
(define-read-only (get-collateral-deposit (user principal))
    (ok (map-get? collateral-deposits user))
)

;; Get pending yield for user
(define-read-only (get-pending-yield (user principal))
    (let
        (
            (position (map-get? staking-positions user))
        )
        (match position
            pos
            (ok (+ (calculate-pending-yield user) (get accumulated-yield pos)))
            (ok u0)
        )
    )
)

;; Get current effective yield rate
(define-read-only (get-current-yield-rate)
    (ok (calculate-yield-rate))
)

;; Calculate how many tokens can be minted for given STX
(define-read-only (get-mintable-for-stx (stx-amount uint))
    (ok (calculate-mintable-tokens stx-amount))
)

;; Check if oracle provider is authorized
(define-read-only (is-oracle-provider (provider principal))
    (ok (default-to false (map-get? oracle-providers provider)))
)

;; Get user claim history
(define-read-only (get-user-claim (user principal) (claim-id uint))
    (ok (map-get? yield-claims { user: user, claim-id: claim-id }))
)

;; Get user total claims count
(define-read-only (get-user-claim-count (user principal))
    (ok (default-to u0 (map-get? user-claim-counter user)))
)

;; Get contract owner
(define-read-only (get-contract-owner)
    (ok CONTRACT-OWNER)
)
