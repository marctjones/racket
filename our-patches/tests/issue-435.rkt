#lang racket/base
;; Issue 435: shifting 0 left by a large number ran out of memory.
(require "check.rkt")
(define big (expt 10 30))
(define f (if (zero? (random 1)) arithmetic-shift #f)) ; not known to the compiler
(define zero (random 1))
(for ([n (list 61 1000 (expt 2 40) (sub1 (expt 2 60)) big)])
  (check-equal (format "0 shifted left by ~a" n) (raised (lambda () (f zero n))) '(0)))
(check-equal "0 right" (list (f zero -5) (f zero (- big))) '(0 0))
(check-equal "1 right by a lot" (f 1 (- big)) 0)
(check-equal "-1 right by a lot" (f -1 (- big)) -1)
(check-equal "a large number right by a lot" (list (f big (- big)) (f (- big) (- big))) '(0 -1))
(check "1 left by a lot is refused" (string? (raised (lambda () (f 1 big)))))
(check-equal "ordinary" (list (f 1 100) (f -3 70) (f 5 3) (f (expt 2 100) -98) (f -5 -1)) (list (expt 2 100) (* -3 (expt 2 70)) 40 4 -3))
(finish)
