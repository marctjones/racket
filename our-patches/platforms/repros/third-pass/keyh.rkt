#lang racket/base
(define h (read (open-input-string "#0=#hash((#0# . 1) (b . 2))"))) (define h2 (read (open-input-string "(#1=(1) #hash((#1# . 1) (b . 2)))")))
(printf "~a ~s\n~s ~a\n" (hash-count h) h (hash-ref (cadr h2) '(1) 'missing) (hash-count h))
