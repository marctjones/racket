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
;; 5,000 attempts, or as many as start within 1 s: Windows takes about 2 s to refuse one
(define t (current-inexact-milliseconds))
(define n (for/last ([i (in-range 1 5001)])
            (attempt)
            #:final (> (- (current-inexact-milliseconds) t) 1000)
            i))
(printf "git-checkout from a closed port\t~a\tus\n" (/ (* 1e3 (- (current-inexact-milliseconds) t)) n))
