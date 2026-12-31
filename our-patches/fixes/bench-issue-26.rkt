#lang racket/base
;; Measures what the patch for issue 26 changed: string->number. For before-after.rkt.
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))
(define-syntax-rule (num s n) (measure (format "string->number ~s" s) n (string->number s)))
(num "12345" 1000000) (num "3.14159" 500000) (num "1.5@2.5" 200000) (num "#e1.5@2.5" 100000) (num "#e1.5" 200000)
