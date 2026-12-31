#lang racket/base
(define ns (make-base-namespace)) (parameterize ([current-namespace ns]) (namespace-require '(for-syntax racket/base)))
(define t (thread (lambda () (parameterize ([current-namespace ns]) (with-handlers ([exn:break? (lambda (x) (displayln "broke"))]) (eval '(letrec-syntaxes ([(a) (make-rename-transformer #'b)] [(b) (make-rename-transformer #'a)]) a)))))))
(sleep 2) (printf "dead? ~a mem ~aMB\n" (thread-dead? t) (quotient (current-memory-use) 1000000)) (break-thread t) (printf "~a\n" (and (sync/timeout 3 t) 'stopped))
