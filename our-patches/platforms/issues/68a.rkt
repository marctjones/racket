#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(require racket/list racket/set)
(for ([n '(1000 2000 4000)])
  (define l (range n))
  (define (by-hash) (let ([h (make-hash)]) (for ([x (in-list l)]) (hash-set! h x #t)) (filter (lambda (x) (not (hash-ref h x #f))) l)))
  (printf "~a: remove* ~a ms, set-subtract ~a ms, with a hash ~a ms\n" n (ms 1 (remove* l l)) (ms 1 (set-subtract l l)) (ms 1 (by-hash))))
