#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(for ([n '(63 64 1000 8000)])
  (define s (make-string n #\a))
  (define b (make-bytes n 97))
  (printf "~a characters: string ~a ms, bytes ~a ms\n" n
          (ms 10 (regexp-match? #rx"a*b" s)) (ms 10 (regexp-match? #rx#"a*b" b))))
