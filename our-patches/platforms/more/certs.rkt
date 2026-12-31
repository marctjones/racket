#lang racket/base
(require "../p.rkt" openssl)
(define (try label n f) (f) (f) (gc) (define m (native-memory)) (for ([k 4]) (for ([_ n]) (f)) (for ([_ 3]) (gc) (sleep 0.05)) (printf "~a, after ~a: +~a KB\n" label (* n (add1 k)) (quotient (- (native-memory) m) 1024)) (flush-output)))
(printf "sources ~s\n" (ssl-default-verify-sources))
(try "context alone" 10 (lambda () (ssl-make-client-context 'auto)))
(try "context with the system's certificates" 5 (lambda () (ssl-load-default-verify-sources! (ssl-make-client-context 'auto))))
(try "ssl-secure-client-context, with a collection between" 5 (lambda () (ssl-secure-client-context) (gc)))
