#lang racket
(require racket/treelist)
(define tl (contract (treelist/c integer? #:lazy? #t #:flat? #f) (treelist 9) 'p 'n))
(treelist-ref (treelist-append (treelist 'x 'y 'z) tl) 3)
; treelist-ref: index is out of range (from an internal list), should be 9
