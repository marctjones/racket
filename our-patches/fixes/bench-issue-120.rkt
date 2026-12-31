#lang racket/base
;; Measures what the patch for issue 120 changed: comparing contracts. For before-after.rkt.
(require racket/contract)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(define a (</c 1)) (define b (</c 2)) (define c (between/c 0 1))
(measure "</c against </c" 1000000 (contract-stronger? a b))
(measure "</c against between/c" 1000000 (contract-stronger? a c))
(measure "</c against string?" 1000000 (contract-stronger? a string?))
(define f (for/fold ([f (lambda (x) 0)]) ([i 5]) (contract (-> any/c (>/c -1)) f 'a 'b)))
(measure "call a function with 5 wrappers" 500000 (f 1))
