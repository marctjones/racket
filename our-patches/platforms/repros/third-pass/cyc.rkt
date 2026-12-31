#lang racket/base
(define t (thread (lambda () (with-handlers ([void (lambda (x) (displayln (exn-message x)))]) (read (open-input-string "#0=#1=#0#"))))))
(printf "main still runs? ~a\n" (sync/timeout 1 t))
