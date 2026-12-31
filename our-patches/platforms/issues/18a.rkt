#lang racket/base
(require racket/treelist)
(define a (treelist-append (vector->treelist (make-vector 1100 0))
                           (vector->treelist (make-vector 40 0))))
(define t (treelist-add (treelist-take a 1088) 'x))
(treelist-ref t 1088) ; 0, should be 'x
