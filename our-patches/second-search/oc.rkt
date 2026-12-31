#lang racket/base
(require racket/class racket/contract)
(define c% (class object% (field [x 1]) (super-new)))
(define r (class-field-accessor c% x)) (define w (class-field-mutator c% x))
(define/contract o (object/c (field [x integer?])) (new c%))
(define n/a (contract (object/c (field [x string?])) (new c%) (quote p) (quote n))) (displayln (with-handlers ([exn:fail:contract:blame? (lambda (e) (quote blamed))]) (r n/a))) (displayln (with-handlers ([exn:fail:contract:blame? (lambda (e) 'blamed)]) (w o "a") 'not-checked))
