#lang racket/base
(parameterize ([read-case-sensitive #f])
  (define o (open-output-string))
  (write 'straße o)
  (read (open-input-string (get-output-string o))))
