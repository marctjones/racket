#lang racket/base
;; Issue 25: RFC 2822 dates had the wrong minutes for some negative time zone offsets.
(require racket/date "check.rkt")
(define (offset seconds)
  (parameterize ([date-display-format 'rfc2822])
    (define s (date->string (make-date 0 0 12 1 1 2020 3 0 #f seconds) #t))
    (substring s (- (string-length s) 5))))
(check-equal "-17100 seconds" (offset -17100) "-0445")
(check-equal "-900 seconds" (offset -900) "-0015")
(check "every offset that is a whole number of minutes, up to a day"
       (for/and ([m (in-range -1439 1440)])
         (define s (offset (* 60 m)))
         (= m (* (if (char=? #\- (string-ref s 0)) -1 1)
                 (+ (* 60 (string->number (substring s 1 3))) (string->number (substring s 3)))))))
(finish)
