#lang racket/base
(require racket/treelist)
(define a (for/treelist ([i 1200]) i))
(define j (treelist-append (treelist-take a 1100) (treelist-drop a 1060)))
(define d (treelist-drop j 1200))
(equal? (treelist->list d) (list-tail (treelist->list j) 1200)) ; #f, should be #t
