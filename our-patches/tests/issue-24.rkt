#lang racket/base
;; Issue 24: Julian day numbers were wrong before 1900 and after 2099.
(require racket/date "check.rkt")
(define (d y m day) (date 0 0 0 day m y 0 0 #f 0))
(define-syntax-rule (jd y m day want) (check-equal (format "~a-~a-~a" y m day) (date->julian/scaliger (d y m day)) want))
(jd 2000 1 1 2451545) (jd 2006 5 4 2453860) (jd 1970 1 1 2440588) (jd 1900 1 1 2415021)
(jd 1899 1 1 2414656) (jd 1858 11 17 2400001) (jd 1800 1 1 2378497) (jd 1582 10 15 2299161)
(jd 2100 2 28 2488128) (jd 2100 3 1 2488129) (jd 2400 1 1 2597642) (jd 1600 2 29 2305507)
;; every day from 1970 in both directions is one more than the day before
(define day0 (find-seconds 0 0 12 1 1 1970 #f))
(define wrong
  (for*/first ([n (in-range -200000 200000 97)]
               [dt (in-value (seconds->date (+ day0 (* n 86400)) #f))]
               #:unless (= (date->julian/scaliger dt) (+ 2440588 n)))
    (list (date-year dt) (date-month dt) (date-day dt))))
(check-equal "4,124 days from 1422 to 2517" wrong #f)
(check-equal "before year 0" (date->julian/scaliger (d -4713 11 24)) 0)
(finish)
