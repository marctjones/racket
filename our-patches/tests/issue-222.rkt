#lang racket/base
;; Issue 222: a vector couldn't be passed to COM for a type like (array ? int).
;; A Scripting.Dictionary takes its arguments in boxes.
(require ffi/com "check.rkt")
(define d (com-create-instance "Scripting.Dictionary"))
(define n 0)
(define (through v type)
  (set! n (add1 n))
  (raised (lambda () (com-invoke d "Add" (box n) (box (if type (type-describe v type) v))) (com-get-property d (list "Item" (box n))))))
(check-equal "a vector without a type" (through (vector 1 2 3) #f) '(#(1 2 3)))
(check-equal "(array 3 int)" (through (vector 1 2 3) '(array 3 int)) '(#(1 2 3)))
(check-equal "(array ? int)" (through (vector 1 2 3) '(array ? int)) '(#(1 2 3)))
(check-equal "(array ? string)" (through (vector "a" "b") '(array ? string)) '(#("a" "b")))
(check-equal "(array ? any)" (through (vector 1 "b") '(array ? any)) '(#(1 "b")))
(check-equal "(array 2 (array 3 int))" (through (vector (vector 1 2 3) (vector 4 5 6)) '(array 2 (array 3 int))) '(#(#(1 2 3) #(4 5 6))))
(check-equal "(array ? (array ? int))" (through (vector (vector 1 2 3) (vector 4 5 6)) '(array ? (array ? int))) '(#(#(1 2 3) #(4 5 6))))
(check-equal "(array 2 (array ? int))" (through (vector (vector 1 2 3) (vector 4 5 6)) '(array 2 (array ? int))) '(#(#(1 2 3) #(4 5 6))))
(com-release d)
(finish)
