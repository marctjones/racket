#lang racket/base
;; Issue 75: `string-split`, `string-trim` and `string-replace` don't keep the strings they are given
(require racket/include racket/string)
(define test-name "string-caches")
(include "check.rktl")
(define (new i) (string->immutable-string (format "sep~a" i)))
(check-no-growth "string-split" 5000 (λ (i) (string-split "a b" (new i))))
(check-no-growth "string-split, repeat" 5000 (λ (i) (string-split "a b" (new i) #:repeat? #t)))
(check-no-growth "string-trim" 5000 (λ (i) (string-trim "a b" (new i))))
(check-no-growth "string-replace" 5000 (λ (i) (string-replace "a b" (new i) "x")))
(check-no-growth "string-replace, mutable" 5000 (λ (i) (string-replace "a b" (format "sep~a" i) "x")))
(check-equal "still replaces" (string-replace "a.b.c" "." "-") "a-b-c")
(finish)
