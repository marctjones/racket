#lang racket/base
;; Measures what the patch for issue 278 changed: comparing struct contracts. For before-after.rkt.
(require racket/contract)
(define-syntax-rule (measure name n body)
  (let ()
    (define (go times) (for ([i (in-range times)]) body))
    (go (max 1 (quotient n 10)))
    (collect-garbage)
    (define t (current-inexact-milliseconds))
    (go n)
    (printf "~a\t~a\tns\n" name (/ (* 1e6 (- (current-inexact-milliseconds) t)) n))))

(struct p (a b)) (struct w (a b c d e f g h))
(define a (struct/dc p [a integer?] [b string?])) (define a2 (struct/dc p [a integer?] [b string?]))
(define-syntax-rule (wide) (struct/dc w [a any/c] [b any/c] [c any/c] [d any/c] [e any/c] [f any/c] [g any/c] [h any/c]))
(define b (wide)) (define b2 (wide))
(measure "stronger, 2 fields" 300000 (contract-stronger? a a2))
(measure "stronger, 8 fields" 100000 (contract-stronger? b b2))
(measure "equivalent, 8 fields" 100000 (contract-equivalent? b b2))
