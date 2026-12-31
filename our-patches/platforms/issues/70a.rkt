#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(define h (for/hash ([i 10000]) (values i i)))
(define m (hash-copy h))
(printf "immutable: in-hash ~a ms, in-immutable-hash ~a ms, hash-for-each ~a ms\n"
  (ms 200 (for ([(k v) (in-hash h)]) k)) (ms 200 (for ([(k v) (in-immutable-hash h)]) k)) (ms 200 (hash-for-each h (lambda (k v) k))))
(printf "mutable: in-hash ~a ms, in-mutable-hash ~a ms, hash-for-each ~a ms\n"
  (ms 200 (for ([(k v) (in-hash m)]) k)) (ms 200 (for ([(k v) (in-mutable-hash m)]) k)) (ms 200 (hash-for-each m (lambda (k v) k))))
