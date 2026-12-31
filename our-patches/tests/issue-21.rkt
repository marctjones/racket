#lang racket/base
;; Issue 21: a lookbehind inside a lookbehind didn't see far enough back.
(require "check.rkt")
(define-syntax-rule (m rx s arg ... want) (check-equal (format "~s ~s" rx s) (regexp-match-positions rx s arg ...) want))
(define (from-port rx s) (regexp-match rx (open-input-bytes s)))
(check-equal "how far (?<=(?<=ab)c) looks back" (regexp-max-lookbehind #px"(?<=(?<=ab)c)d") 3)
(check-equal "three levels" (regexp-max-lookbehind #px"(?<=(?<=(?<=ab)c)d)e") 4)
(check-equal "negative" (regexp-max-lookbehind #px"(?<!(?<!ab)c)d") 3)
(check-equal "one level" (regexp-max-lookbehind #px"(?<=abc)d") 3)
(check-equal "beside each other" (regexp-max-lookbehind #px"(?<=ab)(?<=b)c") 2)
(check-equal "begin of line in one" (regexp-max-lookbehind #px"(?m:(?<=^ab)c)") 3)
(m #px"(?<=(?<=ab)c)d" "abcd" '((3 . 4)))
(m #px"(?<=(?<=ab)c)d" "xbcd" #f)
;; matching again from where the last match ended keeps only the part that is said to be needed
(check-equal "regexp-match* on a port"
             (regexp-match* #px"(?<=(?<=ab)c)d|abc" (open-input-string "abcd")) '(#"abc" #"d"))
(check-equal "regexp-replace*" (regexp-replace* #px"(?<=(?<=ab)c)d|abc" "abcd" "<&>") "<abc><d>")
(finish)
