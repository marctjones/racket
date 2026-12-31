#lang racket
(require racket/treelist)
(define add1/c (make-contract #:name 'add1/c #:late-neg-projection (lambda (blame) (lambda (v neg) (add1 v)))))
(hash-ref (contract (hash/c any/c add1/c) (make-hash '((a . 1))) 'p 'n) 'a)
(module m racket (require racket/treelist) (provide (contract-out [h (hash/c any/c (-> any))] [v (vectorof (-> any))] [tl (treelist/c any/c #:lazy? #t #:flat? #f)])) (define h (make-hash)) (define v (vector void)) (define tl (treelist 1)))
(require 'm)
(for ([x (list h v tl)]) (define b (value-blame x)) (displayln (and b (blame-missing-party? b))))
(define f (contract (cons/c any/c any/c) '(1) 'p 'n)) f
((flat-contract-predicate (<=/c +inf.0)) +nan.0)
((flat-contract-predicate (box/c any/c integer? #:immutable #t)) (box-immutable "x"))
