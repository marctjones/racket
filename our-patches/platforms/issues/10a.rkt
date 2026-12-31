#lang racket/base
(require racket/match)
(displayln (with-handlers ([exn:misc:match? (lambda (e) "right exception")]
                           [void exn-message])
             (match 1 ['a 1])))
