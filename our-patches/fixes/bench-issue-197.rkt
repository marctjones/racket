#lang racket/base
;; Measures what the patch for issue 197 changed: expanding a module with except-in. For before-after.rkt.
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define ns (make-base-namespace))
(define (try form) (parameterize ([current-namespace ns]) (expand form)))
(measure "racket/list, except-in, after a definition" 40
         (try '(module m racket/base (define first 1) (require (except-in racket/list second)))))
(measure "racket, except-in" 10 (try '(module m racket/base (define first 1) (require (except-in racket second third)))))
(measure "racket, all" 10 (try '(module m racket/base (require racket))))
