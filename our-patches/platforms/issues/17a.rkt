#lang racket/base
(require racket/treelist)
(define a (treelist-insert (for/treelist ([i 953]) i) 476 'x))
(define b (for/fold ([t a]) ([i 40]) (treelist-add t (+ 1000 i))))
(for/list ([i (in-range 954 994)]) (treelist-ref b i)) ; invalid memory reference
