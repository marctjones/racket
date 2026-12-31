#lang racket/base
; m.rkt
(require racket/contract/base)
(provide (contract-out [f (->* () (any/c) boolean?)]))
(define (f [x 1]) #t)
