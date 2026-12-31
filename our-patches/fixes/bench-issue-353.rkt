#lang racket/base
;; Measures what the patch for issue 353 changed: contract-out with a struct. For before-after.rkt.
(module lib racket/base
  (require racket/contract)
  (struct plain (a b))
  (provide (contract-out (struct plain ([a integer?] [b string?])))))
(require 'lib)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))
(define v (plain 1 "b")) (define mk (car (list plain)))
(measure "construct, 2 fields" 1000000 (plain 1 "b"))
(measure "read a field" 3000000 (plain-a v))
(measure "construct, through a value" 1000000 (mk 1 "b"))
