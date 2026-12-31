#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(require json)
(define plain (make-string 8000 #\a))
(define lines (make-string 8000 #\newline))
(printf "8000 letters: ~a ms\n8000 newlines: ~a ms\n" (ms 50 (jsexpr->string plain)) (ms 50 (jsexpr->string lines)))
