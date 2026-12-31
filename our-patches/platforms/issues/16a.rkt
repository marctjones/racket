#lang racket/base
(require racket/udp)
(define u (udp-open-socket)) (define r (udp-open-socket))
(udp-bind! r "127.0.0.1" 0)
(define-values (h p h2 p2) (udp-addresses r #t))
(with-handlers ([exn:fail? (lambda (e) (eprintf "~a\n" (exn-message e)))])
  (udp-send-to u "127.0.0.1" p (make-bytes 70000 1)))
; string-append: contract violation, expected: string?, given: 35000
(define-values (n from port) (udp-receive! r (make-bytes 70000)))
n ; 35000
