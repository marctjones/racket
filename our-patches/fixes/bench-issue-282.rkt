#lang racket/base
;; Measures what the patch for issue 282 changed: opt/c with struct/dc. For before-after.rkt.
;; A module with such a contract doesn't compile without the patch, but `eval` accepts it, since
;; there an unknown name is an error only when it is used.
(define ns (make-base-empty-namespace))
(parameterize ([current-namespace ns])
  (namespace-require 'racket/base)
  (namespace-require 'racket/contract)
  (for-each
   eval
   '((define-syntax-rule (measure name n body)
       (let ()
         (define (go times) (for ([i (in-range times)]) body))
         (go (max 1 (quotient n 10)))
         (collect-garbage)
         (define t (current-inexact-milliseconds))
         (go n)
         (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))
     (struct p (a b))
     (define flat (opt/c (struct/dc p [a integer?] [b string?])))
     (define higher (opt/c (struct/dc p [a integer?] [b (-> string? string?)])))
     (define v (p 1 ""))
     (define h (p 1 values))
     (measure "apply, flat fields" 1000000 (contract flat v 'pos 'neg))
     (measure "apply, a function in a field" 100000 (contract higher h 'pos 'neg)))))
