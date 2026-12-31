#lang racket/base
(require racket/tcp)
(define l (tcp-listen 0 5 #t "127.0.0.1"))
(define-values (h p h2 p2) (tcp-addresses l #t))
(with-handlers ([exn:fail? (lambda (e) (eprintf "~a\n" (exn-message e)))])
  (tcp-connect "127.0.0.1" p "8.8.8.8" 5555)) ; invalid memory reference
(sleep 0.05) ; internal-error: attempt to deschedule the current thread in atomic mode
