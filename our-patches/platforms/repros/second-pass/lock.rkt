#lang racket/base
(require ffi/unsafe)
(define c (get-ffi-obj "abs" #f _fpointer))
(for ([k '(1 8 9 10)])
  (define f (cast c _pointer (_cprocedure (for/list ([i k]) _int) _int #:lock-name "zz")))
  (define g (cast c _pointer (_cprocedure (for/list ([i k]) _int) _int)))
  (define args (for/list ([i k]) -3))
  (define (tm f) (define t0 (current-inexact-milliseconds)) (for ([i 200000]) (apply f args)) (- (current-inexact-milliseconds) t0))
  (printf "~a args: ~a with lock ~a, without ~a\n" k (apply f args) (tm f) (tm g)))
