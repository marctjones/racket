#lang racket
(define add1/c (make-contract #:name 'add1/c #:late-neg-projection (lambda (blame) (lambda (v neg) (add1 v)))))
(define (try c) (with-handlers ([exn:fail? (lambda (x) (car (regexp-split #rx"\n" (exn-message x))))]) (hash-ref (contract c (make-hash '((a . 1))) 'p 'n) 'a)))
(try (hash/c any/c add1/c #:kind 'impersonator))
(try (hash/dc [k any/c] [v (k) add1/c] #:kind 'impersonator))
