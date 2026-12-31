#lang racket/base
; shared.rkt
(provide shared)
(sleep 0.3)
(define shared (list 'shared))
(set! shared (cons 'whole shared))
