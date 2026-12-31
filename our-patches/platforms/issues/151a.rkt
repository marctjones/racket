#lang racket
(require file/ico)
(ico->argb (argb->ico 20 20 (make-bytes (* 4 20 20) 255) #:depth 32))
