#lang racket
(define add1/c
  (make-contract #:name 'add1/c
                 #:late-neg-projection (lambda (blame) (lambda (v neg) (add1 v)))))
(hash-ref (contract (hash/dc [k any/c] [v (k) add1/c] #:kind 'impersonator)
                    (make-hash '((a . 1))) 'p 'n)
          'a)
; hash-ref: non-chaperone result; received a value that is not a chaperone of the original value

((flat-contract-predicate (hash/dc [k any/c] [v (k) any/c] #:immutable #t #:kind 'flat))
 (make-hash))
; #t, although the table is mutable; `contract` rejects the same table
