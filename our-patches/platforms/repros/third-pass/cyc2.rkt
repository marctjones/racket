#lang racket/base
(parameterize ([read-accept-graph #f]) (with-handlers ([void (lambda (x) (eprintf "~a\n" (exn-message x)))]) (read (open-input-string "#0=#1=#0#"))))
(define a (make-placeholder #f)) (define b (make-placeholder a)) (placeholder-set! a b) (eprintf "calling\n") (make-reader-graph a)
