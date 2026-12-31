#lang racket/base
;; Measures what the patch for issue 22 changed: making a regexp with a conditional. For before-after.rkt.
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))
(measure "make (x)?(?(1)a|b)" 30000 (pregexp "(x)?(?(1)a|b)"))
(measure "make a pattern without one" 30000 (pregexp "(x)?(?:a|b)"))
