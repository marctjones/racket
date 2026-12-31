#lang racket/base
;; Measures what the patch for issue 227 changed: starting a listener. For before-after.rkt.
(require racket/tcp)
(define (median l) (list-ref (sort l <) (quotient (length l) 2)))
(define (measure name n f)
  (for ([_ 50]) (f))
  (printf "~a\t~a\tus\n" name
          (median (for/list ([_ 9])
                    (define t (current-inexact-milliseconds))
                    (for ([_ n]) (f))
                    (/ (* 1000 (- (current-inexact-milliseconds) t)) n)))))
(measure "listen on 127.0.0.1 and close" 200 (lambda () (tcp-close (tcp-listen 0 5 #t "127.0.0.1"))))
(measure "listen on all addresses and close" 200 (lambda () (tcp-close (tcp-listen 0 5 #t))))
(define l (tcp-listen 0 5 #t "127.0.0.1"))
(define-values (_a port _b _c) (tcp-addresses l #t))
(measure "connect, accept and close" 100
         (lambda ()
           (define-values (i o) (tcp-connect "127.0.0.1" port))
           (define-values (i2 o2) (tcp-accept l))
           (close-output-port o) (close-output-port o2) (close-input-port i) (close-input-port i2)))
