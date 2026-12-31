#lang racket/base
;; Issue 23: tanh of a complex number with a large real part was nan.
(require racket/math "check.rkt")
(define (close? a b) (< (magnitude (- a b)) 1e-12))
(for ([z (list 200.0+1.0i 400.0+1.0i 800.0+2.0i 1e10+3.0i 1e300+1.0i 178.0+1.5i)])
  (check (format "tanh ~a is 1 (~a)" z (tanh z)) (close? (tanh z) 1.0))
  (check (format "tanh ~a is -1" (- z)) (close? (tanh (- z)) -1.0)))
(check "tanh 1.0+1.0i" (close? (tanh 1.0+1.0i) 1.0839233273386946+0.2717525853195118i))
(check "tanh 170.0+1.0i" (close? (tanh 170.0+1.0i) 1.0))
(check "tanh 0.5+0.0i" (close? (tanh 0.5+0.0i) (tanh 0.5)))
(finish)
