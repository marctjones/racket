#lang racket/base
(require racket/system)
(define (sh s) (system s))
(sh "tzutil /g")(newline)
(for ([z '("Pacific Standard Time" "AUS Eastern Standard Time")])
  (sh (format "tzutil /s \"~a\"" z)) 
  (define-values (p o i e) (subprocess #f #f 'stdout (find-system-path 'exec-file) "-e"
    "(for ([s '(1783000000 1768000000 1500000000)]) (define d (seconds->date s)) (printf \"~a: hour ~a offset ~a zone ~s dst? ~a~n\" s (date-hour d) (date-time-zone-offset d) (date*-time-zone-name d) (date-dst? d)))"))
  (subprocess-wait p) (printf "~a\n~a\n" z (read-string 2000 o)))
(sh "tzutil /s UTC")
