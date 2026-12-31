#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(require racket/string)
(define s (string-join (for/list ([i 10000]) (format "key~a" i)) " "))
(define (through-bytes) (map bytes->string/utf-8 (regexp-split #rx#" " (string->bytes/utf-8 s))))
(printf "same result: ~a\n" (equal? (through-bytes) (regexp-split #rx" " s)))
(printf "string: ~a ms\nthrough bytes: ~a ms\n" (ms 10 (regexp-split #rx" " s)) (ms 10 (through-bytes)))
