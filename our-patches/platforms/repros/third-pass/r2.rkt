#lang racket/base
(define s (vector-ref (current-command-line-arguments) 0))
(printf "~s => " s) (flush-output)
(with-handlers ([exn:fail? (lambda (x) (printf "EXN ~a ~a" (exn:fail:read? x) (exn-message x)))]) (parameterize ([print-graph #t]) (printf "~s" (read (open-input-string s)))))
(printf "  peak ~aMB\n" (quotient (current-memory-use 'peak) 1000000))
