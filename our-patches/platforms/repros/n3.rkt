#lang racket/base
(require racket/udp)
(define u (udp-open-socket)) (define r (udp-open-socket)) (udp-bind! r "127.0.0.1" 0)
(define-values (h p a b) (udp-addresses r #t))
(eprintf "~a\n" (with-handlers ([exn:fail? exn-message]) (udp-send-to u "127.0.0.1" p (make-bytes 70000 1))))
(define-values (n h2 p2) (udp-receive! r (make-bytes 70000))) (eprintf "receiver got ~a bytes\n" n)
(sleep 0.05) (eprintf "slept\n")
