#lang racket
(contract-stronger? (</c 1) string?)          ; #t, should be #f
(contract-stronger? (between/c 0 1) string?)  ; #f

(define (wrapped n)
  (for/fold ([f (lambda (x) 0)]) ([i n])
    (contract (-> any/c (>/c -1)) f 'a 'b)))
((contract (-> any/c list?) (wrapped 9) 'lib 'client) 1)   ; contract error, correct
((contract (-> any/c list?) (wrapped 10) 'lib 'client) 1)  ; returns 0, which is not a list
