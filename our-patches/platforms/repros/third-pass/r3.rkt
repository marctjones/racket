#lang racket/base
(define s (vector-ref (current-command-line-arguments) 0))
(printf "~s => " s) (flush-output)
(with-handlers ([exn:fail? (lambda (x) (printf "EXN ~a ~a" (exn:fail:read? x) (exn-message x)))]) (let ([t (current-inexact-milliseconds)] [v (read (open-input-string s))]) (printf "~a ~a ms" (if (hash? v) (list (hash-count v) (for/list ([(k v) v]) v)) "ok") (- (current-inexact-milliseconds) t))))
(printf "  peak ~aMB\n" (quotient (current-memory-use 'peak) 1000000))
