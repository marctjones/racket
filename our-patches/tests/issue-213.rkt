#lang racket/base
;; Loading the system's certificates again and again must not use more and more memory. Windows and macOS.
(require openssl "../fixes/native-memory.rkt")

(define (load n)
  (for ([_ n])
    (ssl-load-default-verify-sources! (ssl-make-client-context 'auto))
    ;; frees the last context, so that only what is lost adds up
    (collect-garbage)))

(load 40)
(define before (native-memory))
(load 40)
(define kb (quotient (- (native-memory) before) (* 40 1024)))
(define ok? (< kb 300))
(printf "~a  each load of the system's certificates loses ~a KB\n" (if ok? "ok   " "FAULT") kb)
(exit (if ok? 0 1))
