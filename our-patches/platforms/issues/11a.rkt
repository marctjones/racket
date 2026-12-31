#lang racket/base
(require racket/serialize)
(serializable-struct pt (x y) #:transparent)
(displayln (deserialize (serialize (pt 1 2))))
