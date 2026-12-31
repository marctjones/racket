#lang racket/base
;; Issue 195: a small function that assigns to its own parameter lost the assignment when it was inlined
;; into another module, or anywhere for a rest argument.
(require "check.rkt")
(module lib racket/base
  (provide (all-defined-out))
  (define (step x by) (set! x (+ x by)) x)
  (define (counter n s z) (lambda () (set! n (+ n s)) n))
  (define (first-of a b . more) (set! more (cons a more)) more)
  (define inner (lambda (a b c d) (let ([y a]) (set! y (+ y b)) y)))
  (define many (case-lambda [(x) (set! x (list x)) x] [(x . r) (set! r (cons x r)) r]))
  (define (plain x y) (+ x y)))
(require 'lib)
(define (local-rest a b . more) (set! more (cons a more)) more)
(check-equal "a parameter" (step 1 2) 3)
(check-equal "a parameter that a closure assigns" (let ([c (counter 0 1 0)]) (c) (c) (c)) 3)
(check-equal "a rest argument" (first-of 1 2 3) '(1 3))
(check-equal "a rest argument in the same module" (local-rest 1 2 3) '(1 3))
(check-equal "a local variable" (inner 1 2 3 4) 3)
(check-equal "case-lambda" (list (many 1) (many 1 2)) '((1) (1 2)))
(check-equal "two calls don't share" (let ([a (counter 0 1 0)] [b (counter 10 1 0)]) (a) (b) (list (a) (b))) '(2 12))
(check-equal "no assignment" (plain 1 2) 3)
(finish)
