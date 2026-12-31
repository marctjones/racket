#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(define h (for/hash ([i 10000]) (values i i)))
(define m (hash-copy h))
(printf "immutable: hash-keys ~a ms, hash-values ~a ms\n" (ms 200 (hash-keys h)) (ms 200 (hash-values h)))
(printf "mutable: hash-keys ~a ms, hash-values ~a ms\n" (ms 200 (hash-keys m)) (ms 200 (hash-values m)))
