#lang racket/base
;; Measures what the patch for issue 122 changed. For before-after.rkt.
(require racket/contract)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (quotient n 10))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define c (box/c integer? #:immutable #t))
(define b (box-immutable 1))
(measure "contract an immutable box" 100000 (contract c b (quote pos) (quote neg)))
