#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(require racket/treelist racket/list)
(define l (range 10000))
(define t (list->treelist l))
(define (map-by-vector) (vector->treelist (for/vector #:length (treelist-length t) ([x (in-treelist t)]) (add1 x))))
(printf "same result: ~a\n" (equal? (map-by-vector) (treelist-map t add1)))
(printf "treelist-map ~a ms, through a vector ~a ms\n" (ms 200 (treelist-map t add1)) (ms 200 (map-by-vector)))
(printf "for/treelist ~a ms, list->treelist ~a ms\n" (ms 200 (for/treelist ([x (in-list l)]) x)) (ms 200 (list->treelist l)))
