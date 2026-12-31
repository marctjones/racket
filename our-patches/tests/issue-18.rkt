#lang racket/base
;; Issue 18: a list from treelist-take broke when it was added to.
(require racket/treelist racket/list "check.rkt")
(define a (treelist-append (vector->treelist (make-vector 1100 0))
                           (vector->treelist (make-vector 40 0))))
(define t (treelist-add (treelist-take a 1088) 'x))
(check-equal "last element after take and add" (treelist-ref t 1088) 'x)
(check "take at every position, then add"
       (for/and ([i (in-range 1 1141 3)])
         (define t (treelist-add (treelist-take a i) 'x))
         (and (= (treelist-length t) (add1 i)) (eq? 'x (treelist-ref t i)))))
(finish)
