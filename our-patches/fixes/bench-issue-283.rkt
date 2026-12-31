#lang racket/base
;; Measures what the patch for issue 283 changed: the combinators in the issue. For before-after.rkt.
(require racket/contract racket/math)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define b (>=/c 5)) (define i (-> integer? integer?)) (define o (first-or/c i string?)) (define o2 (first-or/c i string?))
(measure "and/c natural? with a bound" 200000 (and/c natural? b))
(measure "compare first-or/c" 100000 (contract-stronger? o o2))
(define po (parametric->/c [a] (-> a a))) (define f (contract po values 'pos 'neg))
(measure "call through parametric->/c" 30000 (f 1))
(define c (contract (case-> (-> integer? integer?)) values 'pos 'neg))
(measure "call through case->" 500000 (c 1))
