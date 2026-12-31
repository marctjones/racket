#lang racket/base
;; Issue 76: `regexp-split` and `regexp-match*` don't keep the patterns they are given
(require racket/include)
(define test-name "regexp-caches")
(include "check.rktl")
(check-no-growth "regexp-split" 5000 (λ (i) (regexp-split (regexp (format "(x~a)*" i)) "abc")))
(check-no-growth "regexp-split, string pattern" 5000 (λ (i) (regexp-split (format "(y~a)*" i) "abc")))
(check-no-growth "regexp-match*" 5000 (λ (i) (regexp-match* (byte-regexp (string->bytes/utf-8 (format "(z~a)*" i))) #"abc")))
(define rx #rx"b*")
(for ([i 2])
  (check-equal "split" (regexp-split rx "abc") '("" "a" "" "c" ""))
  (check-equal "match" (regexp-match* rx "abbc") '("" "bb" "" ""))
  (check-equal "lookbehind of 3" (regexp-match-positions* #rx"(?<=abb)c*" "abbcc") '((3 . 5))))
(finish)
