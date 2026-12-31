#lang racket/base
;; Measures what the patch for issue 276 changed: comparing function contracts. For before-after.rkt.
(require racket/contract)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define a (->* (integer?) #:rest (listof integer?) integer?)) (define a2 (->* (integer?) #:rest (listof integer?) integer?))
(define b (-> integer? integer? integer?)) (define b2 (-> integer? integer? integer?))
(measure "stronger, with #:rest" 200000 (contract-stronger? a a2))
(measure "stronger, without" 200000 (contract-stronger? b b2))
(measure "equivalent, without" 200000 (contract-equivalent? b b2))
(define g (contract (-> any/c b) (lambda (x) +) 'm 'm)) (define f (contract (-> any/c b2) (lambda (x) (g x)) 'm 'm))
(measure "tail call with a function as its result" 100000 (f 1))
