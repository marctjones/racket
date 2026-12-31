#lang racket
(contract (box/c any/c integer? #:immutable #t) (box-immutable "x") 'p 'n)
; accepted, although the contents are not an integer
(contract (box/c integer? any/c #:immutable #t) (box-immutable "x") 'p 'n)
; rejected, although any/c is the contract for reading
