#lang racket/base
;; Shared by the issue-<number>.rkt tests: each prints a line for each check, and exits with 1 if one fails
(provide check check-equal short raised finish)
(define failures 0)
(define (check what ok?)
  (unless ok? (set! failures (add1 failures)))
  (printf "~a ~a\n" (if ok? "ok  " "FAIL") what)
  (flush-output))
(define (check-equal what got want)
  (define ok? (equal? got want))
  (check (if ok? what (format "~a\n     got  ~a\n     want ~a" what (short got) (short want))) ok?))
(define (short v)
  (define s (format "~s" v))
  (if (> (string-length s) 160) (string-append (substring s 0 160) "...") s))
;; -> the message of the exception that `thunk` raises, or a list with its result
(define (raised thunk)
  (with-handlers ([exn:fail? exn-message]) (list (thunk))))
(define (finish) (exit (if (zero? failures) 0 1)))
