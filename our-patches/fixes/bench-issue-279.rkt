#lang racket/base
;; Measures what the patch for issue 279 changed: random values. For before-after.rkt.
(require racket/contract)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(struct p (a b))
(define s (struct/dc p [a integer?] [b string?])) (define f (-> integer? integer?))
(measure "make a contract for a struct" 200000 (struct/dc p [a integer?] [b string?]))
(measure "random struct" 20000 (contract-random-generate s 5))
(measure "random function" 20000 (contract-random-generate f 5))
(define g (contract-random-generate f 5))
(measure "call a random function" 50000 (g 1))
