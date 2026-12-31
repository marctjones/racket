#lang racket/base
(require rackunit
         ffi/com)

;; Setting a property that takes an index; this object takes its arguments in boxes
(when (eq? 'windows (system-type))
  (define d (com-create-instance "Scripting.Dictionary"))
  (com-set-property! d (list "Item" (box "a")) (box "first"))
  (check-equal? (com-get-property d (list "Item" (box "a"))) "first")
  (com-set-property! d (list "Item" (box "a")) (box "second"))
  (check-equal? (com-get-property d (list "Item" (box "a"))) "second")
  (com-set-property! d (list "Key" (box "a")) (box "b"))
  (check-equal? (com-get-property d (list "Item" (box "b"))) "second")
  (com-release d))
