#lang racket/base
;; Measures what the patch for issue 213 changed: loading the system's certificates. For before-after.rkt.
(require openssl)
(define (once) (ssl-load-default-verify-sources! (ssl-make-client-context 'auto)))
(for ([_ 5]) (once))
(collect-garbage)
(define ms
  (for/list ([_ 30])
    (define t (current-inexact-milliseconds))
    (once)
    (- (current-inexact-milliseconds) t)))
(printf "load the system's certificates\t~a\tms\n" (list-ref (sort ms <) 15))
