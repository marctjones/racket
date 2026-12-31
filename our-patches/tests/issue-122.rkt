#lang racket/base
;; Issue 122: box/c checked an immutable box against the contract for writing.
(require racket/contract "check.rkt")
(define (accepts? c v)
  (with-handlers ([exn:fail:contract:blame? (lambda (e) #f)]) (contract c v 'pos 'neg) #t))
(define b (box-immutable "x"))
(define reads-integers (box/c any/c integer? #:immutable #t))
(define writes-integers (box/c integer? any/c #:immutable #t))
(check "a box that breaks the contract for reading is refused" (not (accepts? reads-integers b)))
(check "the contract for writing doesn't matter" (accepts? writes-integers b))
(check "`contract` agrees with the contract's own predicate"
       (for/and ([c (list reads-integers writes-integers)])
         (eq? (accepts? c b) ((flat-contract-predicate c) b))))
(finish)
