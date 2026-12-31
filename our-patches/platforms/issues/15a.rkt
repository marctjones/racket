#lang racket/base
(require racket/udp)
(define v (udp-open-socket))
(udp-connect! v "127.0.0.1" 9)
(with-handlers ([exn:fail? (lambda (e) (eprintf "~a\n" (exn-message e)))])
  (sync/timeout 1 (udp-send-to-evt v "127.0.0.1" 9 #"abc"))) ; "udp socket is connected"
(sleep 0.05) ; internal-error: attempt to deschedule the current thread in atomic mode
