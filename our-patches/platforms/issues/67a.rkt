#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(for ([len '(64 65 100)])
  (define keys (for/list ([i 2000]) (define v (make-vector len 0)) (vector-set! v (sub1 len) i) v))
  (define codes (hash-count (for/hasheqv ([k keys]) (values (equal-hash-code k) #t))))
  (define h (make-hash))
  (printf "2000 vectors of ~a: ~a codes, ~a ms to fill a table\n" len codes
          (ms 1 (for ([k (in-list keys)]) (hash-set! h k #t)))))
