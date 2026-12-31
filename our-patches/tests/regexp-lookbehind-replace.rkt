#lang racket/base
;; `regexp-replace*` finds a match whose lookbehind text comes before the place where the search goes on
(require racket/include)
(define test-name "regexp-lookbehind-replace")
(include "check.rktl")
(define tail (make-string 80 #\x))
(check-equal "string" (regexp-replace* #rx"(?<=bb)b*?b" "bbbbb" "-") "bb---")
(check-equal "bytes" (regexp-replace* #rx#"(?<=bb)b*?b" #"bbbbb" #"-") #"bb---")
(check-equal "long string" (regexp-replace* #rx"(?<=bb)b*?b" (string-append "bbbbb" tail) "-")
             (string-append "bb---" tail))
(check-equal "no more than that" (regexp-replace* #rx"(?<=bb)c*?b" "bbabb" "-") "bbabb")
(finish)
