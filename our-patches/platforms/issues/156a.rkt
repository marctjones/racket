#lang racket/base
(define s "\u0D4E\" (evil 1) \u0D4E\"")
(define in (open-input-string (format "~s" s)))
(read in) ; the string "\u0D4E", not s
(read in) ; '(evil 1)
