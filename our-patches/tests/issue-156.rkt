#lang racket/base
;; Issue 156: `write` did not escape a quote or backslash after 14 Unicode characters.
(require "check.rkt")
(define (back s) (raised (lambda () (read (open-input-string (format "~s" s))))))
(define s "\u0D4E\" (evil 1) \u0D4E\"")
(check-equal "the string from the issue" (back s) (list s))
(check-equal "characters after which something is not escaped"
             (for*/list ([i (in-range 0 #x110000)]
                         #:unless (<= #xD800 i #xDFFF)
                         [q (in-list '("\"" "\\" "\n" "\e"))]
                         #:unless (let ([s (string-append (string (integer->char i)) q)]) (equal? (back s) (list s))))
               i)
             '())
(define family "\U1F468\u200D\U1F469\u200D\U1F467")
(check-equal "a cluster stays as it is" (format "~s" family) (string-append "\"" family "\""))
(define flag "e\u0301x") (check-equal "a combining mark" (format "~s" flag) (string-append "\"" flag "\""))
(finish)
