#lang racket/base
(require racket/date racket/sequence racket/treelist racket/list)
(define-syntax-rule (t e) (begin (write 'e) (display "\n   => ")
  (with-handlers ([exn? (lambda (x) (printf "EXN ~s" (exn-message x)))]) (write e)) (newline)))
(t (parameterize ([date-display-format 'rfc2822]) (date->string (make-date 0 0 12 1 1 2020 0 0 #f -17100) #t)))
(t (parameterize ([date-display-format 'rfc2822]) (date->string (make-date 0 0 12 1 1 2020 0 0 #f 20700) #t)))
(t (date->julian/scaliger (make-date 0 0 12 1 1 1899 0 0 #f 0)))
(t (sequence-ref (sequence-tail (list 1) 3) 0))
;; minimal treelist-add
(define a (treelist-insert (for/treelist ([i 953]) i) 476 'x))
(define b (for/fold ([t a]) ([i 40]) (treelist-add t (+ 1000 i))))
(t (for/list ([i (in-range 954 994)] #:unless (equal? (treelist-ref b i) (+ 46 i))) (cons i (treelist-ref b i))))
(t (regexp-replace* "(?<=(?<=a)b)c|b" "abc" "X"))
