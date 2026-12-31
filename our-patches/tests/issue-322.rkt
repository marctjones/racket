#lang racket/base
;; Issue 322: renaming a named string contract made it compare with eq?, and some new names were ignored.
(require racket/contract racket/list "check.rkt")
(define outer (flat-named-contract 'outer (flat-named-contract 'inner "abc")))
(check-equal "an equal string" (outer (string-copy "abc")) #t)
(check-equal "another string" (outer "abd") #f)
(check-equal "nan" ((flat-named-contract 'outer (flat-named-contract 'inner +nan.0)) (/ 0.0 (string->number "0.0"))) #t)
(check-equal "bytes" ((flat-named-contract 'outer (flat-named-contract 'inner #"ab")) (bytes 97 98)) #t)
(for ([x (list string? pair? cons? list? null? empty? void? byte? char? symbol? boolean? #\a '() #f #t 'x "s" 5 real? integer?)]
      [good (list "" '(1) '(1) '(1) '() '() (void) 5 #\a 'a #f #\a '() #f #t 'x "s" 5 1.5 5)]
      [bad (list 'a '() '() 5 '(1) '(1) 5 256 5 "" 5 #\b #f #t #f 'y "t" 6 'a "")])
  (define c (flat-named-contract 'n x))
  (check-equal (format "the name of ~a" x) (contract-name c) 'n)
  (check-equal (format "the values of ~a" x) (list (and (c good) #t) (c bad)) '(#t #f)))
(check "generation still works" (string? (contract-random-generate (flat-named-contract 'n string?))))
(check-equal "comparison still works" (contract-stronger? (flat-named-contract 'n string?) string?) #t)
(finish)
