#lang racket/base
;; Issue 223: setting a COM property that takes an index described the call wrongly.
;; A Scripting.Dictionary takes its arguments in boxes.
(require ffi/com "check.rkt")
(define d (com-create-instance "Scripting.Dictionary"))
(com-invoke d "Add" (box "a") (box "first"))
(define (set-item) (raised (lambda () (com-set-property! d (list "Item" (box "a")) (box "second")) (com-get-property d (list "Item" (box "a"))))))
(check-equal "set an item that exists" (set-item) '("second"))
(check-equal "the same 100 times" (for/and ([i 100]) (equal? (set-item) '("second"))) #t)
(check-equal "set an item that is new"
             (raised (lambda () (com-set-property! d (list "Item" (box "b")) (box 7)) (com-get-property d (list "Item" (box "b"))))) '(7))
(check-equal "rename a key"
             (raised (lambda () (com-set-property! d (list "Key" (box "b")) (box "c")) (com-get-property d (list "Item" (box "c"))))) '(7))
(check-equal "a property without an index" (raised (lambda () (com-set-property! (com-create-instance "Scripting.Dictionary") "CompareMode" 1) 'ok)) '(ok))
(com-release d)
(finish)
