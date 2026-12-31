#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(define (drain n)
  (define h (make-hasheqv))
  (for ([i n]) (hash-set! h i i))
  (ms 1 (let loop ()
          (define i (hash-iterate-first h))
          (when i
            (hash-remove! h (hash-iterate-key h i))
            (loop)))))
(for ([n '(5000 10000 20000)]) (printf "~a keys: ~a ms\n" n (drain n)))
