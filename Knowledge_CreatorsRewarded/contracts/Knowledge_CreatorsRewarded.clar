;; Knowledge Rewards Platform
;; A decentralized platform where knowledge is accessible and creators are rewarded

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-unauthorized (err u103))
(define-constant err-insufficient-funds (err u104))
(define-constant err-invalid-amount (err u105))
(define-constant err-already-accessed (err u106))
(define-constant err-invalid-input (err u107))

;; Platform fee percentage (5% = 500 basis points)
(define-constant platform-fee-bps u500)
(define-constant basis-points u10000)

;; Data Variables
(define-data-var next-content-id uint u1)
(define-data-var platform-balance uint u0)
(define-data-var total-contents uint u0)
(define-data-var total-accesses uint u0)

;; Data Maps
(define-map contents
  { content-id: uint }
  {
    creator: principal,
    title: (string-ascii 100),
    description: (string-utf8 500),
    content-hash: (buff 32),
    price: uint,
    free-access: bool,
    total-earnings: uint,
    access-count: uint,
    created-at: uint,
    is-active: bool
  }
)

(define-map content-access
  { content-id: uint, accessor: principal }
  {
    accessed-at: uint,
    paid-amount: uint
  }
)

(define-map creator-stats
  { creator: principal }
  {
    total-contents: uint,
    total-earnings: uint,
    reputation-score: uint
  }
)

(define-map user-stats
  { user: principal }
  {
    total-accessed: uint,
    total-spent: uint
  }
)

;; Read-only functions

(define-read-only (get-content (content-id uint))
  (map-get? contents { content-id: content-id })
)

(define-read-only (get-access-record (content-id uint) (accessor principal))
  (map-get? content-access { content-id: content-id, accessor: accessor })
)

(define-read-only (get-creator-stats (creator principal))
  (default-to 
    { total-contents: u0, total-earnings: u0, reputation-score: u0 }
    (map-get? creator-stats { creator: creator })
  )
)

(define-read-only (get-user-stats (user principal))
  (default-to 
    { total-accessed: u0, total-spent: u0 }
    (map-get? user-stats { user: user })
  )
)

(define-read-only (get-platform-balance)
  (var-get platform-balance)
)

(define-read-only (get-platform-stats)
  {
    total-contents: (var-get total-contents),
    total-accesses: (var-get total-accesses),
    platform-balance: (var-get platform-balance)
  }
)

(define-read-only (has-access (content-id uint) (accessor principal))
  (match (get-content content-id)
    content (or 
      (get free-access content)
      (is-eq (get creator content) accessor)
      (is-some (get-access-record content-id accessor))
    )
    false
  )
)

(define-read-only (calculate-platform-fee (amount uint))
  (/ (* amount platform-fee-bps) basis-points)
)

(define-read-only (calculate-creator-payment (amount uint))
  (- amount (calculate-platform-fee amount))
)

;; Private functions

(define-private (update-creator-stats (creator principal) (earnings uint))
  (let (
    (current-stats (get-creator-stats creator))
  )
    (map-set creator-stats
      { creator: creator }
      {
        total-contents: (get total-contents current-stats),
        total-earnings: (+ (get total-earnings current-stats) earnings),
        reputation-score: (+ (get reputation-score current-stats) u1)
      }
    )
  )
)

(define-private (update-user-stats (user principal) (spent uint))
  (let (
    (current-stats (get-user-stats user))
  )
    (map-set user-stats
      { user: user }
      {
        total-accessed: (+ (get total-accessed current-stats) u1),
        total-spent: (+ (get total-spent current-stats) spent)
      }
    )
  )
)

;; Public functions

(define-public (create-content 
  (title (string-ascii 100))
  (description (string-utf8 500))
  (content-hash (buff 32))
  (price uint)
  (free-access bool)
)
  (let (
    (content-id (var-get next-content-id))
    (creator-current-stats (get-creator-stats tx-sender))
  )
    ;; Validate inputs
    (asserts! (> (len title) u0) err-invalid-input)
    (asserts! (> (len description) u0) err-invalid-input)
    (asserts! (or free-access (> price u0)) err-invalid-amount)
    
    ;; Create content
    (map-set contents
      { content-id: content-id }
      {
        creator: tx-sender,
        title: title,
        description: description,
        content-hash: content-hash,
        price: price,
        free-access: free-access,
        total-earnings: u0,
        access-count: u0,
        created-at: stacks-block-height,
        is-active: true
      }
    )
    
    ;; Update creator stats
    (map-set creator-stats
      { creator: tx-sender }
      {
        total-contents: (+ (get total-contents creator-current-stats) u1),
        total-earnings: (get total-earnings creator-current-stats),
        reputation-score: (get reputation-score creator-current-stats)
      }
    )
    
    ;; Update global stats
    (var-set next-content-id (+ content-id u1))
    (var-set total-contents (+ (var-get total-contents) u1))
    
    (ok content-id)
  )
)

(define-public (access-content (content-id uint))
  (let (
    (content (unwrap! (get-content content-id) err-not-found))
    (creator (get creator content))
    (price (get price content))
    (is-free (get free-access content))
  )
    ;; Check if content is active
    (asserts! (get is-active content) err-not-found)
    
    ;; If free or creator accessing own content, grant access
    (if (or is-free (is-eq tx-sender creator))
      (begin
        (map-set content-access
          { content-id: content-id, accessor: tx-sender }
          {
            accessed-at: stacks-block-height,
            paid-amount: u0
          }
        )
        
        ;; Update content access count
        (map-set contents
          { content-id: content-id }
          (merge content { access-count: (+ (get access-count content) u1) })
        )
        
        ;; Update stats
        (update-user-stats tx-sender u0)
        (var-set total-accesses (+ (var-get total-accesses) u1))
        
        (ok true)
      )
      ;; Paid content
      (begin
        ;; Check if already accessed
        (asserts! (is-none (get-access-record content-id tx-sender)) err-already-accessed)
        
        ;; Calculate payments
        (let (
          (platform-fee (calculate-platform-fee price))
          (creator-payment (calculate-creator-payment price))
        )
          ;; Transfer payment to creator
          (try! (stx-transfer? creator-payment tx-sender creator))
          
          ;; Transfer platform fee
          (try! (stx-transfer? platform-fee tx-sender contract-owner))
          
          ;; Record access
          (map-set content-access
            { content-id: content-id, accessor: tx-sender }
            {
              accessed-at: stacks-block-height,
              paid-amount: price
            }
          )
          
          ;; Update content stats
          (map-set contents
            { content-id: content-id }
            (merge content { 
              total-earnings: (+ (get total-earnings content) creator-payment),
              access-count: (+ (get access-count content) u1)
            })
          )
          
          ;; Update creator and user stats
          (update-creator-stats creator creator-payment)
          (update-user-stats tx-sender price)
          
          ;; Update global stats
          (var-set platform-balance (+ (var-get platform-balance) platform-fee))
          (var-set total-accesses (+ (var-get total-accesses) u1))
          
          (ok true)
        )
      )
    )
  )
)

(define-public (update-content-price (content-id uint) (new-price uint))
  (let (
    (content (unwrap! (get-content content-id) err-not-found))
  )
    ;; Only creator can update
    (asserts! (is-eq tx-sender (get creator content)) err-unauthorized)
    
    ;; Validate new price
    (asserts! (> new-price u0) err-invalid-amount)
    
    ;; Update price
    (map-set contents
      { content-id: content-id }
      (merge content { price: new-price })
    )
    
    (ok true)
  )
)

(define-public (toggle-content-status (content-id uint))
  (let (
    (content (unwrap! (get-content content-id) err-not-found))
  )
    ;; Only creator can toggle
    (asserts! (is-eq tx-sender (get creator content)) err-unauthorized)
    
    ;; Toggle active status
    (map-set contents
      { content-id: content-id }
      (merge content { is-active: (not (get is-active content)) })
    )
    
    (ok true)
  )
)

(define-public (make-content-free (content-id uint))
  (let (
    (content (unwrap! (get-content content-id) err-not-found))
  )
    ;; Only creator can make free
    (asserts! (is-eq tx-sender (get creator content)) err-unauthorized)
    
    ;; Make content free
    (map-set contents
      { content-id: content-id }
      (merge content { free-access: true, price: u0 })
    )
    
    (ok true)
  )
)

;; Tip function - users can tip creators for free content
(define-public (tip-creator (content-id uint) (amount uint))
  (let (
    (content (unwrap! (get-content content-id) err-not-found))
    (creator (get creator content))
  )
    ;; Validate amount
    (asserts! (> amount u0) err-invalid-amount)
    
    ;; Transfer tip to creator
    (try! (stx-transfer? amount tx-sender creator))
    
    ;; Update creator stats
    (update-creator-stats creator amount)
    
    ;; Update content earnings
    (map-set contents
      { content-id: content-id }
      (merge content { total-earnings: (+ (get total-earnings content) amount) })
    )
    
    (ok true)
  )
)

;; Initialize contract
(begin
  (map-set creator-stats
    { creator: contract-owner }
    { total-contents: u0, total-earnings: u0, reputation-score: u0 }
  )
)
