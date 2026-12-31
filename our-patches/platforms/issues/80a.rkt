#lang racket/base
(require racket/draw racket/class)
(define dc (send (make-bitmap 400 60) make-dc))
(define s (string-append (make-string 99 #\a) "\u4e2d"))
(for ([i 200000]) (send dc draw-text s 0 0)) ; watch the process grow by about 390 MB
