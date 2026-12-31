#lang racket/base
;; Measures loading the git client, and an attempt with it that fails at once on a closed port of this
;; machine, for the no-code-download patch and issue 97. For before-after.rkt.
(define t0 (current-inexact-milliseconds))
(define git-checkout (dynamic-require 'net/git-checkout 'git-checkout))
(printf "loading net/git-checkout\t~a\tms\n" (- (current-inexact-milliseconds) t0))
(define (attempt)
  (with-handlers ([exn:fail? void])
    (git-checkout "127.0.0.1" "x/y" #:dest-dir #f #:port 1 #:transport 'git #:status-printf void)))
(attempt)
(define n 5000)
(define t (current-inexact-milliseconds))
(for ([i (in-range n)]) (attempt))
(printf "git-checkout from a closed port\t~a\tus\n" (/ (* 1e3 (- (current-inexact-milliseconds) t)) n))
