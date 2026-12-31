#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(require racket/string)
(for ([n '(4000 8000 16000)])
  (define s (string-append "a" (make-string n #\space) "b"))
  (printf "~a spaces inside: ~a ms\n" n (ms 1 (string-trim s))))
(printf "100000 short strings: ~a ms\n" (ms 100000 (string-trim "  hello  ")))
