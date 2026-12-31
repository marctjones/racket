#lang racket/base
;; Measures what the patch for issue 105 changed: format. For before-after.rkt.
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))
(measure "~a" 500000 (format "~a" 'x))
(measure "~x" 500000 (format "~x" 255))
(measure "~x ~c ~a" 300000 (format "~x ~c ~a" 255 #\z 'x))
(measure "a wrong argument" 20000 (with-handlers ([exn:fail? void]) (format "~x" 'x)))
