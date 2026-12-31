#lang racket/base
(require json)
(define (ms f) (define t (current-inexact-monotonic-milliseconds)) (f) (round (- (current-inexact-monotonic-milliseconds) t)))
(for ([n '(25000 50000 100000 200000)])
  (define s (make-string n #\7))
  (printf "~a digits: read-json ~a ms, 0.777... ~a ms, 777...e5 ~a ms, string->number ~a ms\n" n
    (ms (lambda () (string->jsexpr s))) (ms (lambda () (string->jsexpr (string-append "0." s)))) (ms (lambda () (string->jsexpr (string-append s "e5")))) (ms (lambda () (string->number s)))))
