#lang racket/base
(require racket/class)
(define c% (class object% (field [x 1]) (super-new)))
(define o (new c%)) (struct s (x) #:mutable) (define so (s 1))
(define c->x (class-field-accessor c% x)) (define set-x (class-field-mutator c% x))
(define-syntax-rule (T l i e) (let ([n 10000000]) (define t (current-inexact-milliseconds)) (for ([i (in-range n)]) e) (printf "~a: ~a ns\n" l (/ (- (current-inexact-milliseconds) t) 10))))
(T "loop" i i) (T "struct field" i (s-x so)) (T "class-field-accessor" i (c->x o)) (T "class-field-mutator" i (set-x o i)) (T "get-field" i (get-field x o))
(T "object?" i (object? o)) (T "is-a?" i (is-a? o c%))
