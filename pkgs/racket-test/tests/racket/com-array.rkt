#lang racket/base
(require rackunit
         ffi/com)

;; Arrays whose size is given as `?`; this object takes its arguments in boxes
(when (eq? 'windows (system-type))
  (define d (com-create-instance "Scripting.Dictionary"))
  (define (through v type)
    (com-invoke d "RemoveAll")
    (com-invoke d "Add" (box "k") (box (type-describe v type)))
    (com-get-property d (list "Item" (box "k"))))
  (check-equal? (through (vector 1 2 3) '(array 3 int)) (vector 1 2 3))
  (check-equal? (through (vector 1 2 3) '(array ? int)) (vector 1 2 3))
  (check-equal? (through (vector 1 "b") '(array ? any)) (vector 1 "b"))
  (define v2 (vector (vector 1 2 3) (vector 4 5 6)))
  (for ([type '((array 2 (array 3 int)) (array 2 (array ? int)) (array ? (array ? int)))])
    (check-equal? (through v2 type) v2))
  (com-release d))
