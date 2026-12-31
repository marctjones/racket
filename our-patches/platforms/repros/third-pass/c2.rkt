#lang racket/base
(module m racket
  (provide (contract-out [f (-> number? ... string? any)] [e (evt/c integer?)] [e2 (evt/c integer?)] [h (hash/c symbol? (-> any))] [v (vectorof (-> any))] [tl (treelist/c integer? #:lazy? #t #:flat? #f)]
     [g (->* () () #:rest (*list/c integer? string?) any)]))
  (require racket/treelist)
  (define (f . x) x) (define (g . x) x) (define e (wrap-evt always-evt (lambda (x) 'no))) (define e2 (wrap-evt always-evt (lambda (x) (values 1 2))))
  (define h (make-hash)) (define v (vector)) (define tl (treelist 'a)) )
(require 'm racket/treelist racket/contract)
(define-syntax-rule (t e) (begin (write 'e) (display "\n   => ") (with-handlers ([exn? (lambda (x) (printf "EXN ~a ~s" (exn:fail:contract:blame? x) (exn-message x)))]) (write e)) (newline) (flush-output)))
(t (f)) (t (f 1 2 "a")) (t (f 1 'a "a")) (t (g)) (t (g 'x))
(t (sync e)) (t (sync e2)) (t (blame-missing-party? (value-blame h))) (t (blame-missing-party? (value-blame v)))
(t (treelist-ref tl 0)) (t (value-blame tl))
