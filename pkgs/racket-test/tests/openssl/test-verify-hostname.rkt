#lang racket/base
(require openssl
         racket/runtime-path
         racket/tcp
         rackunit)

;; Host name verification must not be skipped for an empty name, and it
;; must not stop at a nul character

(define-runtime-path server-key "server_key.pem")
(define-runtime-path server-crt "server_crt.pem")
(define-runtime-path cacert "cacert.pem")

(define server-context (ssl-make-server-context))
(ssl-load-private-key! server-context server-key)
(ssl-load-certificate-chain! server-context server-crt)

;; Connects to a server in this process, calls `proc` with the ports of both ends
(define (call-with-connection context hostname proc)
  (define l (tcp-listen 0 5 #t "127.0.0.1"))
  (define-values (addr port other-addr other-port) (tcp-addresses l #t))
  (define cust (make-custodian))
  (dynamic-wind
   void
   (lambda ()
     (parameterize ([current-custodian cust])
       (define server
         (thread #:keep 'results
                 (lambda ()
                   (define-values (i o) (tcp-accept l))
                   (with-handlers ([exn:fail? (lambda (exn) (values #f #f))])
                     (ports->ssl-ports i o #:mode 'accept #:context server-context)))))
       (define-values (i o) (tcp-connect "127.0.0.1" port))
       (define-values (ci co)
         (ports->ssl-ports i o #:mode 'connect #:context context #:hostname hostname))
       (define-values (si so) (thread-wait server))
       (proc ci co si so)))
   (lambda ()
     (custodian-shutdown-all cust)
     (tcp-close l))))

(define (connect hostname verify?)
  (define context (ssl-make-client-context))
  (ssl-load-verify-source! context cacert)
  (ssl-set-verify! context verify?)
  (ssl-set-verify-hostname! context #t)
  (call-with-connection context hostname (lambda (ci co si so) 'connected)))

(for ([verify? (in-list '(#t #f))])
  (check-equal? (connect "server.example.com" verify?) 'connected)
  (for ([hostname (in-list '("" "server.example.com\0.other" "\0server.example.com" "other.example.com" #f))])
    (check-exn exn:fail? (lambda () (connect hostname verify?)) (format "~s" hostname))))
