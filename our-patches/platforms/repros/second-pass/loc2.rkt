#lang racket/base
(define-syntax-rule (t e) (begin (write 'e) (display " => ") (with-handlers ([exn? (lambda (x) (display (exn-message x)))]) (write e)) (newline)))
(t (current-locale))
(t (string-locale-upcase "hello"))
(t (sort '("b" "a") string-locale<?))
