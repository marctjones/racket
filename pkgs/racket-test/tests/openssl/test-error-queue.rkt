#lang racket/base
(require openssl
         racket/runtime-path
         racket/tcp
         rackunit)

;; A failed operation must not make a later read or write on another
;; connection fail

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

(define other-context (ssl-make-client-context))

(call-with-connection
 (ssl-make-client-context) #f
 (lambda (ci co si so)
   (for ([fail (in-list
                (list (lambda () (ssl-load-verify-source! other-context "/no/such/file.pem" #:try? #t))
                      (lambda () (check-exn exn:fail? (lambda () (ssl-load-private-key! other-context "/no/such/file.pem"))))
                      (lambda () (check-exn exn:fail? (lambda () (ssl-load-certificate-chain! other-context "/no/such/file.pem"))))))])
     (fail)
     (check-equal? (read-bytes-avail!* (make-bytes 10) ci) 0)
     (fail)
     (write-bytes #"hello" co)
     (flush-output co)
     (check-equal? (read-bytes 5 si) #"hello"))))
