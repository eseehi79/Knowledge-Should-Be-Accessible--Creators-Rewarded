;; Test file for Knowledge Rewards Platform

;; Test constants
(define-constant deployer tx-sender)
(define-constant creator-1 'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM)
(define-constant creator-2 'ST1SJ3DTE5DN7X54YDH5D64R3BCB6A2AG2ZQ8YPD5)
(define-constant user-1 'ST2CY5V39NHDPWSXMW9QDT3HC3GD6Q6XX4CFRK9AG)
(define-constant user-2 'ST2JHG361ZXG51QTKY2NQCVBPPRRE2KZB1HR05NNC)

;; Helper function to print test results
(define-private (print-test (test-name (string-ascii 50)) (result bool))
  (begin
    (print { test: test-name, passed: result })
    result
  )
)

;; Test 1: Create free content
(define-public (test-create-free-content)
  (let (
    (result (contract-call? .knowledge-rewards create-content
      "Introduction to Blockchain"
      u"A comprehensive guide to understanding blockchain technology"
      0x0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef
      u0
      true
    ))
  )
    (ok (print-test "Create free content" (is-ok result)))
  )
)

;; Test 2: Create paid content
(define-public (test-create-paid-content)
  (let (
    (result (contract-call? .knowledge-rewards create-content
      "Advanced Smart Contracts"
      u"Deep dive into smart contract development and security"
      0xfedcba9876543210fedcba9876543210fedcba9876543210fedcba9876543210
      u1000000
      false
    ))
  )
    (ok (print-test "Create paid content" (is-ok result)))
  )
)

;; Test 3: Access free content
(define-public (test-access-free-content)
  (let (
    (result (contract-call? .knowledge-rewards access-content u1))
  )
    (ok (print-test "Access free content" (is-ok result)))
  )
)

;; Test 4: Check has-access for free content
(define-public (test-has-access-free)
  (let (
    (has-access (contract-call? .knowledge-rewards has-access u1 user-1))
  )
    (ok (print-test "Has access to free content" has-access))
  )
)

;; Test 5: Get content details
(define-public (test-get-content)
  (let (
    (content (contract-call? .knowledge-rewards get-content u1))
  )
    (ok (print-test "Get content details" (is-some content)))
  )
)

;; Test 6: Get creator stats
(define-public (test-get-creator-stats)
  (let (
    (stats (contract-call? .knowledge-rewards get-creator-stats creator-1))
  )
    (ok (print-test "Get creator stats" (> (get total-contents stats) u0)))
  )
)

;; Test 7: Update content price
(define-public (test-update-price)
  (let (
    (result (contract-call? .knowledge-rewards update-content-price u2 u2000000))
  )
    (ok (print-test "Update content price" (is-ok result)))
  )
)

;; Test 8: Make content free
(define-public (test-make-content-free)
  (let (
    (result (contract-call? .knowledge-rewards make-content-free u2))
  )
    (ok (print-test "Make content free" (is-ok result)))
  )
)

;; Test 9: Tip creator
(define-public (test-tip-creator)
  (let (
    (result (contract-call? .knowledge-rewards tip-creator u1 u500000))
  )
    (ok (print-test "Tip creator" (is-ok result)))
  )
)

;; Test 10: Toggle content status
(define-public (test-toggle-status)
  (let (
    (result (contract-call? .knowledge-rewards toggle-content-status u1))
  )
    (ok (print-test "Toggle content status" (is-ok result)))
  )
)

;; Test 11: Get platform stats
(define-public (test-get-platform-stats)
  (let (
    (stats (contract-call? .knowledge-rewards get-platform-stats))
  )
    (ok (print-test "Get platform stats" (> (get total-contents stats) u0)))
  )
)

;; Test 12: Calculate platform fee
(define-public (test-calculate-fee)
  (let (
    (fee (contract-call? .knowledge-rewards calculate-platform-fee u1000000))
  )
    (ok (print-test "Calculate platform fee" (is-eq fee u50000)))
  )
)

;; Run all tests
(define-public (run-all-tests)
  (begin
    (try! (test-create-free-content))
    (try! (test-create-paid-content))
    (try! (test-access-free-content))
    (try! (test-has-access-free))
    (try! (test-get-content))
    (try! (test-get-creator-stats))
    (try! (test-update-price))
    (try! (test-make-content-free))
    (try! (test-tip-creator))
    (try! (test-toggle-status))
    (try! (test-get-platform-stats))
    (try! (test-calculate-fee))
    (ok true)
  )
)
