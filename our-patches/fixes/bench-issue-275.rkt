#lang racket/base
;; Measures what the patch for issue 275 changed: calls of functions with optional and rest arguments. For before-after.rkt.
(require racket/contract)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(module lib racket/base
  (require racket/contract)
  (define (h a [b 1] . r) a)
  (define (f a [b 1] #:k [k 2] . r) a)
  (define (o a [b 1]) a)
  (define ints (listof integer?))
  (provide (contract-out [h (->* (integer?) (integer?) #:rest ints any)]
                         [f (->* (integer?) (integer? #:k integer?) #:rest ints any)]
                         [o (->* (integer?) (integer?) any)])))
(require 'lib)
(measure "optional argument left out, with #:rest" 1000000 (h 1))
(measure "all arguments, with #:rest" 1000000 (h 1 2 3))
(measure "keyword contract, optional arguments left out" 200000 (f 1))
(measure "no #:rest" 1000000 (o 1))
