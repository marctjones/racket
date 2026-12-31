#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(define (digits s)
  (let loop ([i 0] [n 0])
    (if (eqv? i (string-length s)) n
        (let ([d (- (char->integer (string-ref s i)) 48)])
          (if (<= 0 d 9) (loop (add1 i) (+ (* 10 n) d)) (string->number s))))))
(define strs (for/list ([i (in-range 100000 200000)]) (number->string i)))
(printf "string->number ~a ms, digit loop ~a ms\n" (ms 5 (for ([s (in-list strs)]) (string->number s))) (ms 5 (for ([s (in-list strs)]) (digits s))))
