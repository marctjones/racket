#lang racket/base
(require racket/tcp ffi/unsafe/port)
(define l (tcp-listen 0 4 #t "127.0.0.1"))
(define-values (h p h2 p2) (tcp-addresses l #t))
(define-values (i o) (tcp-connect "127.0.0.1" p))
(define-values (si so) (tcp-accept l))
(define-values (i2 o2) (unsafe-socket->port (unsafe-port->socket i) #"x" '(no-close)))
(write-string "hi\n" so) (flush-output so)
(read-line i2) ; should be "hi"
