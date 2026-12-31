#lang racket/base
(define-syntax-rule (ms n e) (begin (collect-garbage) (let ([a (current-inexact-monotonic-milliseconds)]) (for ([_ (in-range n)]) e) (- (current-inexact-monotonic-milliseconds) a))))
(define p (string->path "/usr/share/racket/collects/racket/base.rkt"))
(define (all label)
  (printf "~a: path->string ~a ms, string->path ~a ms, build-path ~a ms\n" label
    (ms 100000 (path->string p)) (ms 100000 (string->path "/usr/share/racket/collects/racket/base.rkt")) (ms 100000 (build-path "/usr/share" "racket" "base.rkt"))))
(all "default locale")
(parameterize ([current-locale #f]) (all "current-locale #f (UTF-8)"))
