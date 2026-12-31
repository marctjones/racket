#lang racket/base
(define (go v) (parameterize ([current-namespace (make-base-namespace)]) (with-handlers ([exn:fail? (lambda (x) (printf "~s ~a\n" v (exn-message x)))]) (define c (compile (datum->syntax #f (list 'module 'm 'racket/base (list 'define 'q (list 'quote-syntax (syntax-property (datum->syntax #f 'x) 'p v #t))))))) (write c (open-output-bytes)) (printf "~s ok\n" v))))
(for-each go (list #px"a" #rx"a" #rx#"a" #px#"a"))
