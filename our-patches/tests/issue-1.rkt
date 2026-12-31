#lang racket/base
;; Issue 1: treelist-drop and treelist-sublist returned a broken list.
(require racket/treelist racket/list "check.rkt")
(define a (for/treelist ([i 1200]) i))
(define j (treelist-append (treelist-take a 1100) (treelist-drop a 1060)))
(define l (treelist->list j))
(check-equal "treelist-drop of an appended list" (treelist->list (treelist-drop j 1200)) (drop l 1200))
(check-equal "treelist-sublist of an appended list"
             (treelist->list (treelist-sublist j 1190 1230)) (take (drop l 1190) 40))
(check "treelist-drop at every position"
       (for/and ([i (in-range 0 1241 7)])
         (equal? (treelist->list (treelist-drop j i)) (drop l i))))
(finish)
