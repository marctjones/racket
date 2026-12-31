#lang racket/base
;; Measures what the patch for issue 281 changed: making and calling functions with rest arguments. For before-after.rkt.
(require racket/contract)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(measure "make ->* with #:rest" 200000 (->* (integer?) #:rest (listof integer?) integer?))
(measure "make ->" 200000 (-> integer? integer?))
(define f (contract (->* (integer?) #:rest (listof integer?) integer?) (lambda (a . r) a) 'pos 'neg))
(measure "call with rest arguments" 300000 (f 1 2 3))
