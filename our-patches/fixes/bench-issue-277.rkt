#lang racket/base
;; Measures what the patch for issue 277 changed: changing a field of a struct with an invariant. For before-after.rkt.
(require racket/contract)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(struct s ([a #:mutable] [b #:mutable] [c #:mutable]))
(define c (struct/dc s [a integer?] [b integer?] [c any/c] #:inv (a b) (<= a b)))
(define v (contract c (s 1 5 0) 'pos 'neg))
(measure "change a field in the invariant" 300000 (set-s-a! v 1))
(measure "change a field outside of it" 1000000 (set-s-c! v 1))
(measure "apply the contract" 100000 (contract c (s 1 5 0) 'pos 'neg))
(measure "make the contract" 100000 (struct/dc s [a integer?] [b integer?] [c any/c] #:inv (a b) (<= a b)))
