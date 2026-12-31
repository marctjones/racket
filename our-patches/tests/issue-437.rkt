#lang racket/base
;; Issue 437: a string passed to COM in a box was freed twice. Windows ends the program for a long string.
(require compiler/find-exe racket/port "check.rkt")
(define (run . es)
  (define-values (p o i e) (apply subprocess #f #f 'stdout (find-exe) "-l" "racket/base" "-l" "ffi/com"
                                  "-e" "(define d (com-create-instance \"Scripting.Dictionary\"))"
                                  (for*/list ([x es] [y (list "-e" (format "~s" x))]) y)))
  (close-output-port i)
  (define out (port->string o))
  (subprocess-wait p)
  (close-input-port o)
  (list (subprocess-status p) out))
(check-equal "20 long strings" (run '(for ([i 20]) (com-invoke d "Exists" (box (make-string 40000 #\a)))) '(write 'done)) '(0 "done"))
(check-equal "a vector with long strings"
             (run '(define v (vector (make-string 40000 #\a) (make-string 50000 #\b)))
                  '(for ([i 20]) (com-invoke d "Add" (box i) (box v)))
                  '(write (equal? v (com-get-property d (list "Item" (box 3))))))
             '(0 "#t"))
(check-equal "the box keeps its string" (run '(define b (box "abc")) '(void (com-invoke d "Exists" b)) '(write b)) '(0 "#&\"abc\""))
(finish)
