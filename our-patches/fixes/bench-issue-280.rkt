#lang racket/base
;; Measures what the patch for issue 280 changed: calls through dynamic->*. For before-after.rkt.
(require racket/contract)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define c (dynamic->* #:mandatory-domain-contracts (list integer?) #:optional-domain-contracts (list integer? integer?)
                      #:rest-contract (listof integer?) #:range-contracts (list integer? integer?)))
(define f (contract c (lambda (a [b 1] [c 2] . r) (values a b)) 'pos 'neg))
(measure "all arguments" 100000 (f 1 2 3))
(measure "with rest arguments" 100000 (f 1 2 3 4 5))
(measure "apply the contract" 100000 (contract c (lambda (a [b 1] [c 2] . r) (values a b)) 'pos 'neg))
