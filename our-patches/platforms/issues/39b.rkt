#lang racket/base
; use.rkt
(require "m.rkt")
(f)            ; #t
(map (lambda (p) (p)) (list f))
; f: contract violation, received: 0 arguments, expected: 1 non-keyword argument, in: (-> any/c boolean?)
