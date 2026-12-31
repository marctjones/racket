#lang racket/base
;; Measures what the patch for issue 25 changed. For before-after.rkt.
(require racket/date)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (quotient n 10))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define east (make-date 0 0 12 1 1 2020 3 0 #f 20700))
(define west (make-date 0 0 12 1 1 2020 3 0 #f -17100))
(date-display-format (quote rfc2822))
(measure "date->string, rfc2822, east" 100000 (date->string east #t))
(measure "date->string, rfc2822, west" 100000 (date->string west #t))
