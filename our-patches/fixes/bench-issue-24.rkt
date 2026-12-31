#lang racket/base
;; Measures what the patch for issue 24 changed: date->julian/scaliger. For before-after.rkt.
(require racket/date)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))
(define d (date 0 0 0 4 5 2006 0 0 #f 0))
(measure "date->julian/scaliger" 1000000 (date->julian/scaliger d))
